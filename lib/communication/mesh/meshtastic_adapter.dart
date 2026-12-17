import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import '../../domain/models.dart';
import '../adapter.dart';
import '../envelope.dart';
import 'link.dart';
import 'mapping.dart';
import 'wire.dart';

/// A selected device must complete a fresh config exchange before use.
class MeshtasticAdapter implements RoutedAdapter {
  MeshtasticAdapter({
    this.link,
    this.allowText = false,
    DateTime Function()? clock,
    this.handshake = const Duration(seconds: 20),
  }) : _clock = clock ?? DateTime.now;
  final RadioLink? link;
  final bool allowText;
  final DateTime Function() _clock;
  final Duration handshake;
  final _random = Random.secure();
  final _states = StreamController<ConnectionStatus>.broadcast();
  final _errors = StreamController<TransportError>.broadcast();
  final _messages = StreamController<MessageEnvelope>.broadcast();
  final _routes = StreamController<RouteReport>.broadcast();
  final _pending = <int, ({int peer, DateTime expires})>{};
  @override
  Mode get mode => Mode.hardware;
  @override
  TransportCapabilities get capabilities => TransportCapabilities(
    supported: link != null,
    manualConnection: true,
    maxContentBytes: MeshMapping.limit,
  );
  @override
  Stream<ConnectionStatus> get statusChanges => _states.stream;
  @override
  Stream<MessageEnvelope> get incoming => _messages.stream;
  @override
  Stream<DeliveryReceipt> get receipts => const Stream.empty();
  @override
  Stream<TransportError> get errors => _errors.stream;
  Stream<RouteReport> get routing => _routes.stream;
  ConnectionStatus _status = ConnectionStatus.disconnected;
  @override
  ConnectionStatus get status =>
      link == null ? ConnectionStatus.unavailable : _status;
  int? _node;
  int? get node => _node;
  LinkFault? fault;
  int _epoch = 0;
  bool _disposed = false;
  Timer? _poll;
  bool _reading = false, _writing = false, _scanning = false;
  SerialFrames _frames = SerialFrames();
  void _state(ConnectionStatus next) {
    _status = next;
    if (!_disposed) _states.add(next);
  }

  @override
  Future<void> initialize() async {
    if (link == null) throw UnsupportedError('No radio interface');
  }

  Future<List<RadioDevice>> discover() async {
    if (_disposed || link == null || status != ConnectionStatus.disconnected) {
      throw StateError('Not available');
    }
    if (_scanning) {
      throw StateError('Discovery in progress');
    }
    _scanning = true;
    try {
      return await link!.discover();
    } finally {
      _scanning = false;
    }
  }

  // Selecting Hardware must never scan, request permissions or open a port.
  @override
  Future<void> connect() async {
    await initialize();
    if (status != ConnectionStatus.connected) {
      throw StateError('Select a radio explicitly');
    }
  }

  Future<void> attach(RadioDevice device) async {
    if (_disposed ||
        _scanning ||
        link == null ||
        status != ConnectionStatus.disconnected) {
      throw StateError('Radio busy');
    }
    final epoch = ++_epoch;
    fault = null;
    _state(ConnectionStatus.connecting);
    _frames = SerialFrames();
    final token = _random.nextInt(0x7ffffffe) + 1;
    Future<void> negotiate() async {
      await link!.open(device);
      if (epoch != _epoch) return;
      await _write(MeshWire.config(token));
      if (epoch != _epoch) return;
      bool complete = false;
      int? local;
      while (epoch == _epoch) {
        final events = await _read();
        if (epoch != _epoch) return;
        for (final event in events) {
          if (event is LocalNode && event.id > 0 && event.id < 0xffffffff) {
            local = event.id;
          }
          if (event is ConfigEnd && event.token == token) complete = true;
          if (complete && local != null) {
            _node = local;
            _handle(event);
          }
        }
        if (complete && local != null) return;
        await Future<void>.delayed(const Duration(milliseconds: 30));
      }
    }

    try {
      await negotiate().timeout(handshake);
      if (epoch != _epoch) return;
      _state(ConnectionStatus.connected);
      _poll = Timer.periodic(
        const Duration(milliseconds: 100),
        (_) => _pump(epoch),
      );
    } catch (e) {
      if (epoch != _epoch) return;
      fault = e is LinkFault ? e : LinkFault.unsupported;
      _errors.add(
        e is TimeoutException
            ? TransportError.timeout
            : TransportError.connectionFailed,
      );
      await disconnect();
      rethrow;
    }
  }

  Future<void> _write(Uint8List frame) => link!
      .write(
        link!.kind == LinkKind.windowsSerial ? SerialFrames.wrap(frame) : frame,
      )
      .timeout(const Duration(seconds: 6));
  Future<List<RadioEvent>> _read() async {
    final epoch = _epoch;
    final bytes = await link!.read().timeout(const Duration(seconds: 6));
    if (epoch != _epoch || bytes.isEmpty) return [];
    final packets = link!.kind == LinkKind.windowsSerial
        ? _frames.add(bytes)
        : [bytes];
    final events = <RadioEvent>[];
    for (final packet in packets) {
      try {
        final event = MeshWire.parse(packet);
        if (event != null) events.add(event);
      } on FormatException {
        if (!_disposed) _errors.add(TransportError.invalidEvent);
      }
    }
    return events;
  }

  Future<void> _pump(int epoch) async {
    if (_reading || _writing || epoch != _epoch) return;
    _reading = true;
    try {
      final events = await _read();
      if (epoch != _epoch) return;
      for (final event in events) {
        _handle(event);
      }
    } catch (_) {
      if (epoch == _epoch) {
        fault = LinkFault.disconnected;
        _errors.add(TransportError.connectionFailed);
        await disconnect();
      }
    } finally {
      _reading = false;
    }
  }

  void _handle(RadioEvent event) {
    if (!allowText || _node == null) return;
    final now = _clock().toUtc();
    if (event is RadioText) {
      try {
        final message = MeshMapping.decode(event, _node!, now);
        if (message != null) _messages.add(message);
      } on FormatException {
        _errors.add(TransportError.invalidEvent);
      }
    }
    if (event is RouteReport) {
      final pending = _pending[event.request];
      if (pending != null &&
          event.to == _node &&
          event.from == pending.peer &&
          pending.expires.isAfter(now)) {
        _pending.remove(event.request);
        _routes.add(event);
      }
    }
  }

  @override
  bool eligible(EmergencyMessage m) =>
      allowText &&
      status == ConnectionStatus.connected &&
      m.mode == mode &&
      m.senderId == MeshMapping.node(_node!) &&
      m.conversationId == 'mesh.primary';
  @override
  Future<SendResult> send(MessageEnvelope message) async {
    if (!allowText || message.mode != mode) return SendResult.rejected;
    if (_node == null || status != ConnectionStatus.connected) {
      return SendResult.temporaryFailure;
    }
    final now = _clock().toUtc();
    _pending.removeWhere((_, entry) => !entry.expires.isAfter(now));
    if (_pending.length >= 64 || _reading || _writing) {
      return SendResult.temporaryFailure;
    }
    int id;
    do {
      id = _random.nextInt(0xffffffff) + 1;
    } while (_pending.containsKey(id));
    final epoch = _epoch;
    try {
      final payload = MeshMapping.encode(message, _node!, now);
      final to = MeshMapping.address(message.destination)!;
      _pending[id] = (peer: to, expires: now.add(const Duration(minutes: 5)));
      _writing = true;
      await _write(MeshWire.text(to, id, payload));
      return epoch == _epoch
          ? SendResult.accepted
          : SendResult.temporaryFailure;
    } on FormatException {
      return SendResult.rejected;
    } catch (_) {
      _pending.remove(id);
      if (epoch == _epoch) {
        _errors.add(TransportError.sendFailed);
        await disconnect();
      }
      return SendResult.temporaryFailure;
    } finally {
      _writing = false;
    }
  }

  @override
  void stored(MessageEnvelope message) {}
  @override
  Future<void> disconnect() async {
    ++_epoch;
    _poll?.cancel();
    _node = null;
    _pending.clear();
    if (link != null &&
        (_scanning || _status != ConnectionStatus.disconnected)) {
      try {
        await link?.close();
      } catch (_) {
        fault = LinkFault.disconnected;
      } finally {
        _state(ConnectionStatus.disconnected);
      }
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    await disconnect();
    _disposed = true;
    await Future.wait([
      _states.close(),
      _errors.close(),
      _routes.close(),
      _messages.close(),
    ]);
  }
}
