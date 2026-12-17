import 'package:cryptography/cryptography.dart';

import 'session.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../domain/models.dart';
import 'adapter.dart';
import 'envelope.dart';
import 'lan_wire.dart';

class LocalNetworkAdapter implements RoutedAdapter {
  LocalNetworkAdapter({this.loadKey = newDevice});
  final Future<SimpleKeyPair> Function() loadKey;
  late final _key = loadKey();
  @override
  Mode get mode => Mode.lan;
  @override
  TransportCapabilities get capabilities => const TransportCapabilities(
    supported: true,
    receipts: true,
    maxContentBytes: 4096,
  );
  final _statuses = StreamController<ConnectionStatus>.broadcast();
  final _errors = StreamController<TransportError>.broadcast();
  final _incoming = StreamController<MessageEnvelope>.broadcast();
  final _receipts = StreamController<DeliveryReceipt>.broadcast();
  @override
  Stream<ConnectionStatus> get statusChanges => _statuses.stream;
  @override
  Stream<TransportError> get errors => _errors.stream;
  @override
  Stream<MessageEnvelope> get incoming => _incoming.stream;
  @override
  Stream<DeliveryReceipt> get receipts => _receipts.stream;
  ConnectionStatus _status = ConnectionStatus.disconnected;
  @override
  ConnectionStatus get status => _status;
  String? error;
  String _name = '', _invite = '', _room = '';
  String get identity => _name;
  String get room => _room;
  late InternetAddress _address;
  String get hostAddress => _port == 0 ? '' : _address.address;
  int get hostPort => _port;
  int _port = 0, _epoch = 0, _tries = 0;
  Timer? _retry, _ping;
  Socket? _socket;
  Set<String> _peers = {};
  Set<String> get peers => Set.unmodifiable(_peers);
  bool get retrying => _retry?.isActive ?? false;
  final _pending = <String, ({String recipient, Completer<SendResult> done})>{};
  void _statusTo(ConnectionStatus next) {
    _status = next;
    if (!_statuses.isClosed) {
      _statuses.add(next);
    }
  }

  @override
  Future<void> initialize() async {}
  @override
  Future<void> connect() async {
    // Startup and mode selection must never join a host without explicit input.
    if (_invite.isEmpty ||
        _socket != null ||
        retrying ||
        status == ConnectionStatus.connecting) {
      return;
    }
    await _dial(_epoch);
  }

  Future<void> join(String ip, int port, String name, String invite) async {
    final address = privateAddress(ip);
    checkPort(port);
    checkParticipant(name);
    parseInvite(invite);
    await disconnect();
    _address = address;
    _port = port;
    _name = name;
    _invite = invite;
    _room = '';
    _tries = 0;
    error = null;
    await connect();
  }

  Future<void> _dial(int epoch) async {
    if (epoch != _epoch) {
      return;
    }
    _statusTo(ConnectionStatus.connecting);
    try {
      final raw = await Socket.connect(
        _address,
        _port,
        timeout: const Duration(seconds: 4),
      );
      final socket = await secureClient(raw, _invite).timeout(
        const Duration(seconds: 5),
        onTimeout: () {
          raw.destroy();
          throw const FormatException();
        },
      );
      if (epoch != _epoch) {
        socket.destroy();
        return;
      }
      _socket = socket;
      unawaited(socket.done.catchError((Object _) {}));
      final joined = Completer<void>();
      unawaited(_read(socket, epoch, joined));

      await joined.future.timeout(const Duration(seconds: 5));
    } catch (_) {
      if (epoch == _epoch) {
        _lost();
      }
    }
  }

  Future<void> _read(Socket socket, int epoch, Completer<void> joined) async {
    var challenged = false;
    try {
      await for (final f in frames(
        socket,
      ).timeout(const Duration(seconds: 16))) {
        if (epoch != _epoch) {
          return;
        }
        if (!joined.isCompleted) {
          if (!challenged && f['op'] == 'challenge') {
            challenged = true;
            final room = 'lan4:${_invite.split('.').first}';
            final signed = await proof(
              await _key,
              room,
              identity,
              f['nonce'] as String,
            );
            if (epoch != _epoch) return;
            writeFrame(socket, {
              'op': 'join',
              'v': 2,
              'id': identity,
              'invite': _invite,
              ...signed,
            });
            continue;
          }
          if (!challenged ||
              f['op'] != 'joined' ||
              f['room'] != 'lan4:${_invite.split('.').first}') {
            throw const FormatException();
          }
          _room = f['room'] as String;
          _tries = 0;
          error = null;
          _ping = Timer.periodic(const Duration(seconds: 5), (_) {
            writeFrame(socket, {'op': 'ping'});
          });
          _statusTo(ConnectionStatus.connected);
          joined.complete();
          continue;
        }
        switch (f['op']) {
          case 'pong':
            break;
          case 'peers':
            _peers = (f['ids'] as List).cast<String>().toSet();
            _statusTo(ConnectionStatus.connected);
          case 'message':
            final envelope = payload(f, room);
            if (envelope.destination != identity) {
              throw const FormatException();
            }
            _incoming.add(envelope);
          case 'offline':
            final p = _pending[f['id']];
            if (p != null && !p.done.isCompleted) {
              _peers.remove(p.recipient);
              p.done.complete(SendResult.temporaryFailure);
            }
          case 'stored':
            final id = f['id'] as String;
            final p = _pending[id];
            if (p == null || p.done.isCompleted) {
              continue;
            }
            if (f['by'] != p.recipient) {
              throw const FormatException();
            }
            final now = DateTime.now().toUtc();
            _receipts.add(
              DeliveryReceipt(id, p.recipient, ReceiptKind.received, now),
            );
            _receipts.add(
              DeliveryReceipt(id, p.recipient, ReceiptKind.acknowledged, now),
            );
            p.done.complete(SendResult.accepted);
          default:
            throw const FormatException();
        }
      }
    } catch (_) {
      if (epoch == _epoch) {
        _errors.add(TransportError.connectionFailed);
      }
    } finally {
      if (!joined.isCompleted) {
        joined.complete();
      }
      if (epoch == _epoch) {
        _lost();
      }
    }
  }

  void _clear() {
    _ping?.cancel();
    _retry?.cancel();
    _socket?.destroy();
    _socket = null;
    _peers = {};
    for (final p in _pending.values) {
      if (!p.done.isCompleted) {
        p.done.complete(SendResult.temporaryFailure);
      }
    }
    _pending.clear();
  }

  void _lost() {
    final epoch = ++_epoch;
    _clear();
    if (_tries < 5) {
      final seconds = 1 << _tries++;
      error = 'Connection lost or join rejected. Retrying in ${seconds}s.';
      _retry = Timer(Duration(seconds: seconds), () => unawaited(_dial(epoch)));
    } else {
      error = 'Connection failed. Check the IP, port, unique ID and invite, then reconnect.';
    }
    _statusTo(ConnectionStatus.disconnected);
  }

  @override
  bool eligible(EmergencyMessage m) =>
      status == ConnectionStatus.connected &&
      m.mode == mode &&
      m.senderId == identity &&
      m.conversationId == room &&
      _peers.contains(m.destinationId) &&
      m.destinationId != identity;
  @override
  Future<SendResult> send(MessageEnvelope message) async {
    if (!eligible(message.toMessage()) || _pending.containsKey(message.id)) {
      return SendResult.temporaryFailure;
    }
    final pending = Completer<SendResult>();
    _pending[message.id] = (recipient: message.destination, done: pending);
    try {
      writeFrame(_socket!, {
        'op': 'message',
        'body': base64Encode(EnvelopeJson.encode(message)),
      });
      final result = await pending.future.timeout(
        const Duration(seconds: 7),
        onTimeout: () => SendResult.temporaryFailure,
      );
      if (status == ConnectionStatus.connected) {
        error = result == SendResult.accepted
            ? null
            : 'Recipient storage was not confirmed. Check the queue.';
        if (error != null) {
          _errors.add(TransportError.sendFailed);
        }
        _statusTo(status);
      }
      return result;
    } finally {
      _pending.remove(message.id);
    }
  }

  @override
  void stored(MessageEnvelope message) {
    if (status == ConnectionStatus.connected &&
        message.destination == identity &&
        message.conversation == room) {
      writeFrame(_socket!, {'op': 'stored', 'id': message.id});
    }
  }

  @override
  Future<void> disconnect() async {
    _epoch++;
    _clear();
    _invite = '';
    error = null;
    _statusTo(ConnectionStatus.disconnected);
  }

  @override
  Future<void> dispose() async {
    await disconnect();
    await Future.wait([
      _statuses.close(),
      _incoming.close(),
      _receipts.close(),
      _errors.close(),
    ]);
  }
}
