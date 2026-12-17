import 'dart:convert';

import '../../domain/models.dart';
import '../envelope.dart';
import 'wire.dart';

/// Human-readable LifeLine profile over Meshtastic TEXT_MESSAGE_APP.
class MeshMapping {
  static const limit = 159; // 200 bytes less "DL1 ", UUID and separator
  static String node(int n) => n.toRadixString(16).padLeft(8, '0');
  static int? address(String name) => RegExp(r'^[0-9a-f]{8}$').hasMatch(name)
      ? int.tryParse(name, radix: 16)
      : null;
  static List<int> encode(MessageEnvelope e, int local, DateTime now) {
    final target = address(e.destination);
    if (e.mode != Mode.hardware ||
        e.type != MessageType.text ||
        e.version != 1 ||
        e.chat != null ||
        e.sos != null ||
        e.priority != Priority.normal ||
        e.sender != node(local) ||
        target == null ||
        target == local ||
        target == 0 ||
        target == 0xffffffff ||
        e.conversation != 'mesh.primary' ||
        !e.expires.isAfter(now) ||
        e.content.trim().isEmpty ||
        utf8.encode(e.content).length > limit ||
        e.content.contains('\x00')) {
      throw const FormatException('Unsupported radio message');
    }
    return utf8.encode('DL1 ${e.id} ${e.content}');
  }

  static MessageEnvelope? decode(RadioText packet, int local, DateTime now) {
    final text = packet.text;
    if (packet.to != local ||
        packet.from == local ||
        packet.from == 0 ||
        packet.from == 0xffffffff ||
        packet.id == 0 ||
        !text.startsWith('DL1 ')) {
      return null;
    }
    if (text.length < 42 ||
        text[40] != ' ' ||
        utf8.encode(text).length > 200 ||
        text.contains('\x00') ||
        text.substring(41).trim().isEmpty) {
      throw const FormatException('Invalid text profile');
    }
    final m = EmergencyMessage(
      id: text.substring(4, 40),
      senderId: node(packet.from),
      destinationId: node(local),
      conversationId: 'mesh.primary',
      type: MessageType.text,
      priority: Priority.normal,
      content: text.substring(41),
      createdAt: now,
      expiresAt: now.add(const Duration(hours: 24)),
      mode: Mode.hardware,
    );
    return MessageEnvelope.fromMessage(m);
  }
}
