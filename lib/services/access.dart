import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../communication/session.dart';

Future<SimpleKeyPair> deviceKey() async {
  const vault = FlutterSecureStorage();
  const label = 'disasterlink.device.v1';
  var value = await vault.read(key: label);
  if (value == null) {
    final seed = base64Encode(randomBytes());
    await vault.write(key: label, value: seed);
    value = await vault.read(key: label);
    if (value != seed) throw StateError('Device key unavailable');
  }
  final bytes = base64Decode(value!);
  if (bytes.length != 32) throw StateError('Invalid device key');
  return Ed25519().newKeyPairFromSeed(bytes);
}

class OperatorAccess {
  OperatorAccess({
    this.verifier = const String.fromEnvironment(
      'DISASTERLINK_OPERATOR_SHA256',
    ),
  });
  final String verifier;
  final _clock = Stopwatch()..start();
  Duration _next = Duration.zero, _expires = Duration.zero;
  bool get allowed => _clock.elapsed < _expires;
  static const lifetime = Duration(minutes: 15);
  void revoke() => _expires = Duration.zero;
  Future<bool> unlock(String value) async {
    if (_clock.elapsed < _next) return false;
    _next = _clock.elapsed + const Duration(seconds: 3);
    if (value.length != 44 || !RegExp(r'^[a-f0-9]{64}$').hasMatch(verifier)) {
      return false;
    }
    final digest = await Sha256().hash(utf8.encode(value));
    if (digest.bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join() !=
        verifier) {
      return false;
    }
    _expires = _clock.elapsed + lifetime;
    return true;
  }
}
