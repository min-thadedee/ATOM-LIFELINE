import 'session.dart';
import '../domain/models.dart';

import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'lan_wire.dart';

class LanHost {
  ServerSocket? _server;
  final _desks = <Socket>{};
  final _clients = <String, Socket>{};
  final _all = <Socket>{};
  final _routes = <String, ({Socket from, Socket to, DateTime until})>{};
  final _events = StreamController<void>.broadcast();
  Stream<void> get changes => _events.stream;
  String? error;
  final _bindings = <String, String>{};
  final events = <({DateTime time, String action})>[];
  void _log(String action) {
    if (events.length >= 128) events.removeAt(0);
    events.add((time: DateTime.now().toUtc(), action: action));
  }

  String operatorInvite = '';
  String _invite = '';
  String get invite => _invite;
  String get room => 'lan4:${_invite.split('.').first}';
  bool get running => _server != null;
  String get address => _server?.address.address ?? '';
  int get port => _server?.port ?? 0;
  List<String> get clients => _clients.keys.toList()..sort();
  void closeConnection(String id) => _clients[id]?.destroy();
  bool _starting = false;
  int _epoch = 0;
  void _notify() {
    if (!_events.isClosed) {
      _events.add(null);
    }
  }

  static Future<List<String>> addresses() async {
    final result = <String>{};
    for (final net in await NetworkInterface.list(
      type: InternetAddressType.IPv4,
    )) {
      for (final ip in net.addresses) {
        try {
          result.add(privateAddress(ip.address).address);
        } on FormatException {
          continue;
        }
      }
    }
    return [...result, '127.0.0.1'];
  }

  Future<void> start(String address, int port) async {
    if (running || _starting) {
      throw StateError('Already hosting');
    }
    final ip = privateAddress(address);
    if (port != 0 || !ip.isLoopback) {
      checkPort(port);
    }
    final epoch = ++_epoch;
    _starting = true;
    try {
      final (context, cert) = serverContext();
      final server = await ServerSocket.bind(ip, port, shared: false);
      if (epoch != _epoch) {
        await server.close();
        return;
      }
      _server = server;
      final random = Random.secure();
      String hex(int n) =>
          List.generate(n, (_) => random.nextInt(16).toRadixString(16)).join();
      final label = hex(12);
      _invite = '$label.${nonce()}.$cert';
      operatorInvite = '$label.${nonce()}.$cert';
      error = null;
      server.listen(
        (socket) {
          if (epoch != _epoch || _all.length >= 32) {
            _log('capacity rejected');
            socket.destroy();
            return;
          }
          unawaited(_serve(socket, context));
        },
        onError: (Object _) {
          if (epoch == _epoch) {
            error = 'Listener failed.';
            unawaited(stop());
          }
        },
      );
      _notify();
    } finally {
      _starting = false;
    }
  }

  void _roster() {
    final list = clients;
    for (final s in _clients.values.toList()) {
      writeFrame(s, {'op': 'peers', 'ids': list});
    }
    _notify();
  }

  Future<void> _serve(Socket raw, SecurityContext context) async {
    Socket s = raw;
    _all.add(s);
    unawaited(s.done.catchError((Object _) {}));
    String? id;
    final deadline = Timer(const Duration(seconds: 6), () => s.destroy());
    try {
      privateAddress(s.remoteAddress.address);
      final tls = await SecureSocket.secureServer(raw, context);
      if (!_all.remove(raw)) {
        tls.destroy();
        return;
      }
      _all.add(tls);
      s = tls;
      unawaited(s.done.catchError((Object _) {}));
      final challenge = nonce();
      writeFrame(s, {'op': 'challenge', 'nonce': challenge});
      var admin = false;
      final window = Stopwatch()..start();
      var count = 0;
      await for (final f in frames(s).timeout(const Duration(seconds: 20))) {
        if (!_all.contains(s)) {
          break;
        }
        if (window.elapsedMilliseconds >= 1000) {
          count = 0;
          window.reset();
        }
        if (++count > 64) throw const FormatException();
        if (id == null) {
          admin = f['invite'] == operatorInvite;
          if (f['op'] != 'join' ||
              (!admin && f['invite'] != _invite) ||
              f['v'] != 2) {
            throw const FormatException();
          }
          final name = f['id'] as String;
          checkParticipant(name);
          final key = await authenticate(f, room, name, challenge);
          if (!_all.contains(s) ||
              _clients.containsKey(name) ||
              (_bindings[name] ?? key) != key ||
              (!_bindings.containsKey(name) && _bindings.length >= 128)) {
            throw const FormatException();
          }
          deadline.cancel();
          if (admin) _desks.add(s);
          _bindings[name] = key;
          _log(admin ? 'desk joined' : 'participant joined');
          id = name;
          _clients[id] = s;
          writeFrame(s, {'op': 'joined', 'room': room});
          _roster();
          continue;
        }
        switch (f['op']) {
          case 'ping':
            writeFrame(s, {'op': 'pong'});
          case 'message':
            final e = payload(f, room);
            if (e.sender != id || e.type == MessageType.operatorAck && !admin) {
              throw const FormatException();
            }
            final target = _clients[e.destination];
            if (target == null || e.sos != null && !_desks.contains(target)) {
              writeFrame(s, {'op': 'offline', 'id': e.id});
              continue;
            }
            final now = DateTime.now().toUtc();
            _routes.removeWhere((_, r) => !r.until.isAfter(now));
            final existing = _routes[e.id];
            if (_routes.length >= 512 ||
                existing != null &&
                    (existing.from != s || existing.to != target)) {
              throw const FormatException();
            }
            _routes[e.id] = (
              from: s,
              to: target,
              until: now.add(const Duration(seconds: 10)),
            );
            writeFrame(target, {'op': 'message', 'body': f['body']});
          case 'stored':
            final key = f['id'] as String;
            final route = _routes[key];
            if (route == null) {
              continue;
            }
            if (route.to != s) {
              throw const FormatException();
            }
            _routes.remove(key);
            if (route.until.isAfter(DateTime.now().toUtc())) {
              writeFrame(route.from, {'op': 'stored', 'id': key, 'by': id});
            }
          default:
            throw const FormatException();
        }
      }
    } catch (_) {
      if (_all.contains(s)) {
        _log('session rejected or lost');
        error =
            'Connection dropped or invalid join, message or receipt rejected.';
        _notify();
      }
    } finally {
      deadline.cancel();
      _desks.remove(s);
      _all.remove(s);
      s.destroy();
      if (id != null && _clients[id] == s) {
        _clients.remove(id);
        _routes.removeWhere((_, r) => r.from == s || r.to == s);
        _roster();
      }
    }
  }

  Future<void> stop() async {
    _epoch++;
    final server = _server;
    _server = null;
    _invite = '';
    _desks.clear();
    _bindings.clear();
    operatorInvite = '';
    _clients.clear();
    _routes.clear();
    for (final s in _all) {
      s.destroy();
    }
    _all.clear();
    _notify();
    await server?.close();
  }

  Future<void> dispose() async {
    await stop();
    await _events.close();
  }
}
