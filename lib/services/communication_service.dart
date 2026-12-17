import 'dart:async';

import '../communication/adapter.dart';
import '../communication/envelope.dart';
import '../domain/models.dart';

class CommunicationService {
  CommunicationService(Iterable<CommunicationAdapter> adapters) {
    for (final adapter in adapters) {
      if (_adapters.containsKey(adapter.mode)) {
        throw ArgumentError('Duplicate mode');
      }
      _adapters[adapter.mode] = adapter;
    }
  }
  final _adapters = <Mode, CommunicationAdapter>{};
  final _errors = StreamController<TransportError>.broadcast();
  Stream<TransportError> get errors => _errors.stream;
  void report(TransportError error) {
    if (!_errors.isClosed) {
      _errors.add(error);
    }
  }

  final _subscriptions = <StreamSubscription<dynamic>>[];
  CommunicationAdapter? _active;
  bool _initialized = false;
  CommunicationAdapter get active =>
      _active ?? (throw StateError('No selected adapter'));
  static const timeout = Duration(seconds: 10);
  Future<void> select(
    Mode mode, {
    required void Function(MessageEnvelope) receive,
    required void Function(DeliveryReceipt) receipt,
    required void Function() ready,
  }) async {
    await _disconnect();
    final adapter = _adapters[mode] ?? (throw StateError('Missing adapter'));
    _active = adapter;
    if (!adapter.capabilities.supported) {
      report(TransportError.unavailable);
      return;
    }
    void listen<T>(Stream<T> events, void Function(T) handler) {
      _subscriptions.add(
        events.listen((event) {
          if (identical(_active, adapter)) {
            handler(event);
          }
        }, onError: (Object _) => report(TransportError.invalidEvent)),
      );
    }

    listen(adapter.incoming, receive);
    if (adapter.capabilities.receipts) {
      listen(adapter.receipts, receipt);
    }
    listen(adapter.errors, report);
    listen(adapter.statusChanges, (status) {
      if (status == ConnectionStatus.connected) {
        ready();
      }
    });
    if (!adapter.capabilities.manualConnection) {
      await _connect(adapter);
    }
  }

  Future<bool> _connect(CommunicationAdapter adapter) async {
    try {
      if (!_initialized) {
        await adapter.initialize().timeout(timeout);
        _initialized = true;
      }
      if (adapter.status != ConnectionStatus.connected) {
        await adapter.connect().timeout(timeout);
      }
      if (adapter.status == ConnectionStatus.connected) {
        return true;
      }
      report(TransportError.connectionFailed);
    } on TimeoutException {
      report(TransportError.timeout);
    } catch (_) {
      report(TransportError.connectionFailed);
    }
    return false;
  }

  Future<SendResult> send(
    MessageEnvelope envelope,
    DateTime Function() clock,
  ) async {
    final adapter = active;
    if (envelope.mode != adapter.mode || !adapter.capabilities.supported) {
      return SendResult.rejected;
    }
    if (adapter.capabilities.manualConnection &&
        adapter.status != ConnectionStatus.connected) {
      return SendResult.temporaryFailure;
    }
    if (!await _connect(adapter)) {
      return SendResult.temporaryFailure;
    }
    if (!envelope.expires.isAfter(clock())) {
      return SendResult.rejected;
    }
    try {
      final result = await adapter.send(envelope).timeout(timeout);
      if (result != SendResult.accepted) {
        report(TransportError.sendFailed);
      }
      return result;
    } on TimeoutException {
      report(TransportError.timeout);
    } catch (_) {
      report(TransportError.sendFailed);
    }
    return SendResult.temporaryFailure;
  }

  Future<void> _disconnect() async {
    final old = _active;
    _active = null;
    _initialized = false;
    for (final sub in _subscriptions) {
      await sub.cancel();
    }
    _subscriptions.clear();
    if (old != null) {
      try {
        await old.disconnect().timeout(timeout);
      } catch (_) {
        report(TransportError.connectionFailed);
      }
    }
  }

  Future<void> dispose() async {
    await _disconnect();
    for (final adapter in _adapters.values) {
      try {
        await adapter.dispose().timeout(timeout);
      } catch (_) {
        report(TransportError.connectionFailed);
      }
    }
    await _errors.close();
  }
}
