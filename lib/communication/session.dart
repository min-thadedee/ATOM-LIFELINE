import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:basic_utils/basic_utils.dart' hide Signature;
import 'package:cryptography/cryptography.dart';

const authority = 'disasterlink.invalid';
final _random = Random.secure();
List<int> randomBytes() => List.generate(32, (_) => _random.nextInt(256));
String nonce() => base64UrlEncode(randomBytes());

(SecurityContext, String) serverContext() {
  final pair = CryptoUtils.generateEcKeyPair();
  final key = pair.privateKey as ECPrivateKey;
  final csr = X509Utils.generateEccCsrPem(
    {'CN': authority},
    key,
    pair.publicKey as ECPublicKey,
  );
  final cert = X509Utils.generateSelfSignedCertificate(
    key,
    csr,
    1,
    sans: [authority],
  );
  return (
    SecurityContext(withTrustedRoots: false)
      ..useCertificateChainBytes(utf8.encode(cert))
      ..usePrivateKeyBytes(
        utf8.encode(CryptoUtils.encodeEcPrivateKeyToPem(key)),
      ),
    base64UrlEncode(
      base64.decode(
        cert
            .split('\n')
            .where((s) => !s.startsWith('-'))
            .map((s) => s.trim())
            .join(),
      ),
    ),
  );
}

List<String> parseInvite(String invite) {
  if (invite.length > 4096 ||
      !RegExp(r'^[a-f0-9]{12}\.[A-Za-z0-9_-]{43}=\.[A-Za-z0-9_-]+=*$')
          .hasMatch(invite)) {
    throw const FormatException('Check the host invite.');
  }
  final parts = invite.split('.');
  base64Url.decode(parts.last);
  return parts;
}

Future<SecureSocket> secureClient(Socket raw, String invite) async {
  final der = base64Url.decode(parseInvite(invite).last);
  final pem =
      '-----BEGIN CERTIFICATE-----\n${base64.encode(der)}\n-----END CERTIFICATE-----\n';
  final context = SecurityContext(withTrustedRoots: false);
  try {
    context.setTrustedCertificatesBytes(utf8.encode(pem));
  } catch (_) {
    raw.destroy();
    rethrow;
  }
  final socket = await SecureSocket.secure(
    raw,
    host: authority,
    context: context,
  );
  if (base64UrlEncode(socket.peerCertificate!.der) !=
      parseInvite(invite).last) {
    socket.destroy();
    throw const HandshakeException('Unexpected host');
  }
  return socket;
}

final _algorithm = Ed25519();
Future<SimpleKeyPair> newDevice() =>
    _algorithm.newKeyPairFromSeed(randomBytes());
List<int> _statement(String room, String id, String challenge) =>
    utf8.encode(jsonEncode([2, room, id, challenge]));
Future<Map<String, dynamic>> proof(
  SimpleKeyPair key,
  String room,
  String id,
  String challenge,
) async {
  if (challenge.length != 44) throw const FormatException();
  final signature = await _algorithm.sign(
    _statement(room, id, challenge),
    keyPair: key,
  );
  return {
    'key': base64Encode((signature.publicKey as SimplePublicKey).bytes),
    'signature': base64Encode(signature.bytes),
  };
}

Future<String> authenticate(
  Map f,
  String room,
  String id,
  String challenge,
) async {
  final key = base64Decode(f['key'] as String);
  final sig = base64Decode(f['signature'] as String);
  if (key.length != 32 ||
      sig.length != 64 ||
      !await _algorithm.verify(
        _statement(room, id, challenge),
        signature: Signature(
          sig,
          publicKey: SimplePublicKey(key, type: KeyPairType.ed25519),
        ),
      )) {
    throw const FormatException();
  }
  return base64Encode(key);
}
