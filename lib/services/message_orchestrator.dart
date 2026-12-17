import 'dart:async';
import 'dart:convert';

import '../communication/adapter.dart';
import '../communication/simulation_adapter.dart';
import '../communication/envelope.dart';
import '../domain/models.dart';
import '../domain/repositories.dart';
import 'communication_service.dart';
import 'message_queue_service.dart';

/// A single serial owner of the outbox. Adapters never directly modify storage.
class MessageOrchestrator {
  MessageOrchestrator(
    this.store,
    this.transport, {
    DateTime Function()? clock,
    this.automatic = true,
  }) : _clock = clock ?? DateTime.now,
       queue = MessageQueueService(store),
       receipts = DeliveryReceiptService(store);
  final MessageRepository store;
  final CommunicationService transport;
  final MessageQueueService queue;
  final DeliveryReceiptService receipts;
  final validation = MessageValidationService();
  final DateTime Function() _clock;
  final bool automatic;
  DateTime get _now => _clock().toUtc();
  Future<void> _tail = Future.value();
  Timer? _timer;
  Mode? _mode;
  bool _disposed = false;
  Future<T> _serial<T>(Future<T> Function() work) {
    if (_disposed) {
      return Future.error(StateError('Engine closed'));
    }
    final task = _tail.then((_) => work());
    _tail = task.then<void>((_) {}, onError: (Object _) {});
    return task;
  }

  void _background(Future<void> Function() work) {
    if (_disposed) {
      return;
    }
    unawaited(
      _serial(work).catchError((Object error) {
        transport.report(
          error is StateError || error is FormatException
              ? TransportError.invalidEvent
              : TransportError.storageFailure,
        );
      }),
    );
  }

  Future<void> activate(Mode mode) => _serial(() async {
    _timer?.cancel();
    _mode = mode;
    await transport.select(
      mode,
      receive: (envelope) {
        final source = transport.active;
        Future<void> persist() async {
          if (_mode != mode || envelope.mode != mode) {
            throw const FormatException('Wrong mode');
          }
          validation.validate(envelope);
          if (!envelope.expires.isAfter(_now)) {
            throw const FormatException('Expired');
          }
          final inserted = await store.saveMessage(
            envelope.toMessage(),
            incoming: true,
          );
          if (source is RoutedAdapter) {
            if (!inserted) {
              final previous = await store.message(envelope.id);
              if (previous == null ||
                  previous.state == Delivery.expired ||
                  base64Encode(
                        EnvelopeJson.encode(
                          MessageEnvelope.fromMessage(previous),
                        ),
                      ) !=
                      base64Encode(EnvelopeJson.encode(envelope))) {
                throw const FormatException('Conflicting duplicate');
              }
            }
            source.stored(envelope);
          }
        }

        // A pair of simultaneous sends must not block each other's storage ACK.
        if (source is RoutedAdapter) {
          unawaited(
            persist().catchError(
              (Object _) => transport.report(TransportError.storageFailure),
            ),
          );
        } else {
          _background(persist);
        }
      },
      receipt: (event) => _background(() => receipts.record(mode, event, _now)),
      ready: () => _background(_drain),
    );
    await queue.recover(mode);
    await _drain();
  });

  Future<String> submit({
    required String sender,
    required String destination,
    required String conversation,
    required String content,
    MessageType type = MessageType.text,
    Priority priority = Priority.normal,
    Duration ttl = const Duration(hours: 24),
  }) => _serial(() async {
    final mode = _mode ?? (throw StateError('Select a mode first'));
    validation.fields(sender, destination, conversation, content, ttl);
    final now = _now;
    final message = EmergencyMessage(
      senderId: sender,
      destinationId: destination,
      conversationId: conversation,
      type: type,
      priority: priority,
      content: content,
      createdAt: now,
      expiresAt: now.add(ttl),
      mode: mode,
    );
    validation.validate(MessageEnvelope.fromMessage(message));
    if (!await store.saveMessage(message, enqueue: true)) {
      throw StateError('Duplicate message ID');
    }
    await _drain();
    return message.id;
  });

  /// A deliberate return message, independent of automatic transport receipts.
  Future<String> acknowledge(
    String id, {
    required String room,
    required String identity,
  }) => _serial(() async {
    final original = await store.message(id);
    if (original == null ||
        original.mode != _mode ||
        original.sos == null ||
        original.destinationId != identity ||
        original.conversationId != room ||
        !(original.mode == Mode.lan && original.incoming ||
            original.mode == Mode.simulation &&
                [
                  Delivery.recipientReceived,
                  Delivery.recipientAcknowledged,
                ].contains(original.state))) {
      throw StateError('No matching received SOS in this session');
    }
    final now = _now;
    final reply = EmergencyMessage(
      senderId: identity,
      destinationId: original.senderId,
      conversationId: room,
      type: MessageType.operatorAck,
      priority: Priority.high,
      content: id,
      createdAt: now,
      expiresAt: now.add(const Duration(hours: 24)),
      mode: original.mode,
    );
    validation.validate(MessageEnvelope.fromMessage(reply));
    if (!await store.saveMessage(reply, enqueue: true)) {
      throw StateError('Duplicate acknowledgement');
    }
    _background(_drain);
    return reply.id;
  });
  Future<String> submitSos({
    required Mode mode,
    required String sender,
    required String destination,
    required String room,
    required String description,
    required Sos request,
  }) => _serial(() async {
    if (mode != _mode || mode == Mode.hardware) {
      throw StateError('Inactive mode');
    }
    final local = room == 'exercise.local';
    if (local && mode != Mode.lan) {
      throw StateError('Invalid exercise');
    }
    final now = _now;
    final m = EmergencyMessage(
      schemaVersion: request.info == null ? 3 : 4,
      sos: request,
      senderId: sender,
      destinationId: destination,
      conversationId: room,
      type: MessageType.sos,
      priority: Priority.emergency,
      content: description,
      createdAt: now,
      expiresAt: now.add(const Duration(hours: 24)),
      mode: mode,
    );
    validation.validate(MessageEnvelope.fromMessage(m));
    if (!await store.saveMessage(m, enqueue: !local)) {
      throw StateError('Duplicate SOS');
    }
    if (!local) {
      _background(_drain);
    }
    return m.id;
  });
  Future<void> sendChat({
    required Mode mode,
    required String sender,
    required String room,
    required Chat chat,
    required String text,
    required int limit,
    Priority priority = Priority.normal,
  }) => _serial(() async {
    if (mode != _mode || mode == Mode.hardware) {
      throw StateError('Inactive mode');
    }
    if (utf8.encode(text).length > limit || chat.members.length < 2) {
      throw const FormatException('Check message length and recipients');
    }
    final now = _now;
    final copies = <EmergencyMessage>[];
    for (final recipient in chat.members.where((id) => id != sender)) {
      final m = EmergencyMessage(
        schemaVersion: 2,
        chat: chat,
        senderId: sender,
        destinationId: recipient,
        conversationId: room,
        type: MessageType.text,
        priority: priority,
        content: text,
        createdAt: now,
        expiresAt: now.add(const Duration(hours: 24)),
        mode: mode,
      );
      validation.validate(MessageEnvelope.fromMessage(m));
      copies.add(m);
    }
    await store.enqueueBatch(copies);
    _background(_drain);
  });
  Future<void> forgetLocation(EmergencyMessage m) => _serial(() async {
    if (m.mode != _mode) {
      throw StateError('Mode changed');
    }
    final ids = await store.forgetLocation(m.id);
    final adapter = transport.active;
    if (adapter is SimulationAdapter) {
      adapter.forget(ids);
    }
  });
  Future<void> retry(EmergencyMessage message) => _serial(() async {
    final current = await store.message(message.id);
    if (current == null ||
        current.mode != _mode ||
        current.incoming ||
        current.redacted ||
        current.state != Delivery.failed) {
      throw StateError('Cannot retry');
    }
    await store.transition(current.id, Delivery.queued);
    _background(_drain);
  });

  /// Also useful after app resume or when a deterministic clock advances.
  Future<void> pump() => _serial(_drain);

  void _wake(DateTime at) {
    if (!automatic || _disposed) {
      return;
    }
    _timer = Timer(at.difference(_now), () => _background(_drain));
  }

  Future<void> _drain() async {
    _timer?.cancel();
    final mode = _mode;
    if (mode == null || _disposed) {
      return;
    }
    final items = await store.queue(mode);
    if (items.isEmpty) {
      return;
    }
    final adapter = transport.active;
    final capabilities = adapter.capabilities;
    bool eligible(TransmissionQueueItem i) =>
        capabilities.supported &&
        (adapter is! RoutedAdapter || adapter.eligible(i.message));
    final item = queue.next(items.where(eligible).toList(), _now);
    if (item == null) {
      final deadlines = items.expand(
        (i) => [i.message.expiresAt, if (eligible(i)) queue.due(i)],
      );
      _wake(deadlines.reduce((a, b) => a.isBefore(b) ? a : b));
      return;
    }
    // One handoff per turn leaves room for receipts, new priority work and mode changes.
    try {
      final message = item.message;
      final envelope = MessageEnvelope.fromMessage(message);
      try {
        validation.validate(envelope);
      } on FormatException {
        await queue.failure(item, permanent: true);
        return;
      }
      if (item.attempts >= MessageQueueService.maximum ||
          utf8.encode(message.content).length > capabilities.maxContentBytes) {
        await queue.failure(item, permanent: true);
        return;
      }
      if (!message.expiresAt.isAfter(_now)) {
        await store.expire();
        return;
      }
      await store.transition(message.id, Delivery.transmissionAttempted);
      if (!message.expiresAt.isAfter(_now)) {
        await store.expire();
        return;
      }
      final result = await transport.send(envelope, _clock);
      if ((await store.message(message.id))?.state !=
          Delivery.transmissionAttempted) {
        return;
      }
      if (result == SendResult.accepted) {
        await store.transition(message.id, Delivery.sentToTransport);
      } else {
        await queue.failure(item, permanent: result == SendResult.rejected);
      }
    } finally {
      _wake(_now);
    }
  }

  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _timer?.cancel();
    await _tail;
    await transport.dispose();
  }
}
