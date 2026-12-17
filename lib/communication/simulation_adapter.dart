import 'dart:async';

import 'adapter.dart';
import 'envelope.dart';
import 'simulation_graph.dart';
import '../domain/models.dart';
import '../domain/repositories.dart';

/// The graph owns virtual time. This adapter bridges its events to the app.
class SimulationAdapter implements RoutedAdapter {
  SimulationAdapter(
    this.store, {
    DateTime Function()? clock,
    this.playing = true,
  }) : _clock = clock ?? DateTime.now;
  final LocalRepository store;
  final DateTime Function() _clock;
  SimulationGraph graph = SimulationGraph(Scenario.flood);
  bool playing;
  int lifetime = 60;
  bool _initialized = false, _closed = false;
  Timer? _timer;
  String? error;
  final _changes = StreamController<void>.broadcast();
  Stream<void> get changes => _changes.stream;
  final _states = StreamController<ConnectionStatus>.broadcast();
  final _receipts = StreamController<DeliveryReceipt>.broadcast(sync: true);
  final _errors = StreamController<TransportError>.broadcast();
  @override
  Mode get mode => Mode.simulation;
  @override
  TransportCapabilities get capabilities => const TransportCapabilities(
    supported: true,
    receipts: true,
    maxContentBytes: 4096,
  );
  @override
  ConnectionStatus status = ConnectionStatus.disconnected;
  @override
  Stream<ConnectionStatus> get statusChanges => _states.stream;
  @override
  Stream<DeliveryReceipt> get receipts => _receipts.stream;
  @override
  Stream<TransportError> get errors => _errors.stream;
  // The virtual recipient shares the sender's record, never the LAN inbox.
  @override
  Stream<MessageEnvelope> get incoming => const Stream.empty();
  @override
  void stored(MessageEnvelope message) {}
  Future<void>? _tail;
  Future<T> _serial<T>(Future<T> Function() work) {
    final task = (_tail ?? Future<void>.value()).then((_) => work());
    final tail = task.then<void>(
      (_) {},
      onError: (Object _) {
        if (!_closed) {
          playing = false;
          error = 'Simulation paused. Check local storage and reset the run.';
          _errors.add(TransportError.storageFailure);
          changed();
        }
      },
    );
    _tail = tail;
    unawaited(
      tail.then((_) {
        if (identical(tail, _tail)) {
          _tail = null;
        }
      }),
    );
    return task;
  }

  @override
  Future<void> initialize() async {
    if (_initialized) {
      return;
    }
    final pending = await store.pendingSimulation();
    for (final scenario in Scenario.values) {
      final records = pending.where(
        (m) => m.conversationId == scenario.conversation,
      );
      if (records.isEmpty) {
        continue;
      }
      graph = SimulationGraph(scenario);
      for (final m in records) {
        if (m.state == Delivery.sentToTransport) {
          final remaining =
              (m.expiresAt.difference(_clock().toUtc()).inMicroseconds /
                      1000000)
                  .ceil();
          if (remaining > 0) {
            graph.enqueue(
              MessageEnvelope.fromMessage(m),
              remaining.clamp(1, lifetime),
            );
          }
        }
      }
      break;
    }
    _initialized = true;
  }

  @override
  Future<void> connect() async {
    if (_closed) {
      throw StateError('Simulator closed');
    }
    status = ConnectionStatus.connected;
    _states.add(status);
    changed();
  }

  @override
  Future<void> disconnect() async {
    status = ConnectionStatus.disconnected;
    _timer?.cancel();
    if (_tail != null) {
      await _tail;
    }
    if (!_closed) {
      _states.add(status);
      changed();
    }
  }

  @override
  Future<void> dispose() async {
    if (_closed) {
      return;
    }
    await disconnect();
    _closed = true;
    await Future.wait([
      _changes.close(),
      _states.close(),
      _receipts.close(),
      _errors.close(),
    ]);
  }

  @override
  bool eligible(EmergencyMessage message) =>
      status == ConnectionStatus.connected &&
      message.mode == mode &&
      message.conversationId == graph.scenario.conversation &&
      graph.nodes.containsKey(message.senderId) &&
      graph.nodes.containsKey(message.destinationId);
  @override
  Future<SendResult> send(MessageEnvelope message) => _serial(() async {
    if (!eligible(message.toMessage()) ||
        message.sender == message.destination) {
      return SendResult.rejected;
    }
    final remaining = message.expires
        .difference(_clock().toUtc())
        .inMilliseconds;
    if (remaining <= 0) {
      return SendResult.rejected;
    }
    graph.enqueue(message, (remaining / 1000).ceil().clamp(1, lifetime));
    changed();
    return SendResult.accepted;
  });

  void forget(Set<String> ids) {
    graph.forget(ids);
    changed();
  }

  void changed() {
    if (_closed) {
      return;
    }
    _changes.add(null);
    _timer?.cancel();
    if (playing &&
        status == ConnectionStatus.connected &&
        (graph.pending > 0 ||
            graph.restoreAt != null &&
                (graph.scenario != Scenario.partition || graph.tick > 0))) {
      _timer = Timer(const Duration(seconds: 1), () {
        unawaited(step().catchError((Object _) {}));
      });
    }
  }

  void play(bool value) {
    playing = value;
    changed();
  }

  Future<void> reset(Scenario scenario, int seed) => _serial(() async {
    await store.resetSimulation();
    graph = SimulationGraph(scenario, seed: seed);
    lifetime = 60;
    error = null;
    changed();
  });
  Future<void> step() => _serial(() async {
    if (status != ConnectionStatus.connected) {
      return;
    }
    final now = _clock().toUtc();
    final events = graph.advance(now: now);
    for (final e in events) {
      final m = e.message;
      if (m == null) {
        continue;
      }
      if (!m.expires.isAfter(now)) {
        await store.expire();
        continue;
      }
      switch (e.kind) {
        case SimEventKind.forwarded:
          if (graph.nodes[e.node]?.role == NodeRole.relay) {
            _receipts.add(
              DeliveryReceipt(m.id, e.node, ReceiptKind.relay, now),
            );
          }
        case SimEventKind.received:
          if (m.sos == null &&
              (m.type == MessageType.sos || m.type == MessageType.alert)) {
            await store.saveIncident(
              EmergencyIncident(
                'sim5.${m.id}',
                mode,
                'Simulation · ${graph.scenario.label}',
                m.content,
                now,
              ),
            );
          }
          _receipts.add(
            DeliveryReceipt(m.id, m.destination, ReceiptKind.received, now),
          );
        case SimEventKind.acknowledged:
          _receipts.add(
            DeliveryReceipt(m.id, m.destination, ReceiptKind.acknowledged, now),
          );
        case SimEventKind.expired:
          await store.expireSimulation(m.id);
        case SimEventKind.failed:
          if ((await store.message(m.id))?.state == Delivery.sentToTransport) {
            await store.transition(m.id, Delivery.failed);
            graph.allowRetry(m.id);
          }
        default:
          break;
      }
    }
    changed();
  });
}
