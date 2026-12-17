import 'dart:convert';
import 'dart:io';

import 'envelope.dart';
import '../domain/models.dart';

InternetAddress privateAddress(String raw) {
  final ip = InternetAddress.tryParse(raw);
  if (ip == null || ip.type != InternetAddressType.IPv4 || ip.address != raw) {
    throw const FormatException('Enter a numeric private IPv4 address.');
  }
  final b = ip.rawAddress;
  if (!(ip.isLoopback ||
      b[0] == 10 ||
      b[0] == 172 && b[1] >= 16 && b[1] <= 31 ||
      b[0] == 192 && b[1] == 168)) {
    throw const FormatException(
      'Only private IPv4 or loopback addresses are allowed.',
    );
  }
  return ip;
}

void checkPort(int port) {
  if (port < 1024 || port > 65535) {
    throw const FormatException('Use a port from 1024 to 65535.');
  }
}

void checkParticipant(String id) {
  if (!RegExp(r'^[a-zA-Z0-9_-]{1,32}$').hasMatch(id)) {
    throw const FormatException(
      'Use 1–32 letters, digits, underscores or hyphens for the test ID.',
    );
  }
}

typedef Frame = Map<String, dynamic>;
void writeFrame(Socket socket, Frame frame) =>
    socket.add(utf8.encode('${jsonEncode(frame)}\n'));
Stream<Frame> frames(Socket socket) async* {
  final line = <int>[];
  await for (final chunk in socket) {
    for (final byte in chunk) {
      if (byte != 10) {
        if (line.length >= 12288) {
          throw const FormatException('Frame too large');
        }
        line.add(byte);
        continue;
      }
      final frame = jsonDecode(utf8.decode(line));
      line.clear();
      if (frame is! Frame) {
        throw const FormatException('Invalid frame');
      }
      yield frame;
    }
  }
}

MessageEnvelope payload(Frame f, String room) {
  final encoded = f['body'] as String;
  final e = EnvelopeJson.decode(base64Decode(encoded));
  checkParticipant(e.sender);
  checkParticipant(e.destination);
  if (e.mode != Mode.lan ||
      e.conversation != room ||
      e.destination == e.sender ||
      e.created.isAfter(
        DateTime.now().toUtc().add(const Duration(minutes: 5)),
      ) ||
      !e.expires.isAfter(DateTime.now().toUtc())) {
    throw const FormatException('Invalid LAN message');
  }
  return e;
}
