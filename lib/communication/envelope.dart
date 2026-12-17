import 'dart:convert';

import '../domain/models.dart';

/// Transport-neutral payload. Local delivery state never crosses this boundary.
class MessageEnvelope {
  const MessageEnvelope._(
    this.id,
    this.version,
    this.sender,
    this.destination,
    this.conversation,
    this.type,
    this.priority,
    this.content,
    this.created,
    this.expires,
    this.mode,
    this.chat,
    this.sos,
  );
  factory MessageEnvelope.fromMessage(EmergencyMessage m) => MessageEnvelope._(
    m.id,
    m.schemaVersion,
    m.senderId,
    m.destinationId,
    m.conversationId,
    m.type,
    m.priority,
    m.content,
    m.createdAt,
    m.expiresAt,
    m.mode,
    m.chat,
    m.sos,
  );
  final String id, sender, destination, conversation, content;
  final int version;
  final MessageType type;
  final Priority priority;
  final DateTime created, expires;
  final Mode mode;
  final Chat? chat;
  final Sos? sos;
  EmergencyMessage toMessage() => EmergencyMessage(
    id: id,
    schemaVersion: version,
    senderId: sender,
    destinationId: destination,
    conversationId: conversation,
    type: type,
    priority: priority,
    content: content,
    createdAt: created,
    expiresAt: expires,
    mode: mode,
    chat: chat,
    sos: sos,
  );
}

/// Reference JSON representation, independent of adapter framing.
class EnvelopeJson {
  static const maxBytes = 8192;
  static List<int> encode(MessageEnvelope e) {
    final bytes = utf8.encode(
      jsonEncode({
        'version': e.version,
        'id': e.id,
        'sender': e.sender,
        'destination': e.destination,
        'conversation': e.conversation,
        'type': e.type.name,
        'priority': e.priority.name,
        'content': e.content,
        'created': e.created.toIso8601String(),
        'expires': e.expires.toIso8601String(),
        'mode': e.mode.name,
        if (e.sos != null) 'sos': e.sos!.json,
        if (e.chat != null) 'chat': e.chat!.json,
      }),
    );
    if (bytes.length > maxBytes) {
      throw const FormatException('Envelope too large');
    }
    return bytes;
  }

  static MessageEnvelope decode(List<int> bytes) {
    if (bytes.length > maxBytes) {
      throw const FormatException('Envelope too large');
    }
    final data = jsonDecode(utf8.decode(bytes));
    if (data is! Map<String, dynamic> ||
        data.length != (data['version'] == 1 ? 11 : 12) ||
        data['version'] is! int ||
        ![1, 2, 3, 4].contains(data['version'])) {
      throw const FormatException('Invalid envelope version or shape');
    }
    String field(String key) {
      final value = data[key];
      if (value is! String) {
        throw const FormatException('Invalid field');
      }
      return value;
    }

    DateTime date(String key) {
      final raw = field(key);
      final t = DateTime.tryParse(raw);
      if (t == null || !t.isUtc || t.toIso8601String() != raw) {
        throw const FormatException('Invalid UTC timestamp');
      }
      return t;
    }

    try {
      final e = MessageEnvelope.fromMessage(
        EmergencyMessage(
          id: field('id'),
          schemaVersion: data['version'],
          sos: [3, 4].contains(data['version'])
              ? Sos.decode(data['sos'])
              : null,
          chat: data['version'] == 2 ? Chat.decode(data['chat']) : null,
          senderId: field('sender'),
          destinationId: field('destination'),
          conversationId: field('conversation'),
          type: MessageType.values.byName(field('type')),
          priority: Priority.values.byName(field('priority')),
          content: field('content'),
          createdAt: date('created'),
          expiresAt: date('expires'),
          mode: Mode.values.byName(field('mode')),
        ),
      );
      if (e.id != field('id')) {
        throw const FormatException('Noncanonical UUID');
      }
      MessageValidationService().validate(e);
      return e;
    } on ArgumentError {
      throw const FormatException('Invalid message');
    }
  }
}

class MessageValidationService {
  static const maxContentBytes = 4096;
  static final _identifier = RegExp(r'^[a-zA-Z0-9_.:-]{1,128}$');
  void identifier(String value) {
    if (!_identifier.hasMatch(value)) {
      throw const FormatException('Invalid identifier');
    }
  }

  void fields(
    String sender,
    String destination,
    String conversation,
    String content,
    Duration ttl,
  ) {
    for (final value in [sender, destination, conversation]) {
      identifier(value);
    }
    if (content.trim().isEmpty ||
        utf8.encode(content).length > maxContentBytes ||
        ttl <= Duration.zero ||
        ttl > const Duration(days: 7)) {
      throw const FormatException('Invalid content or lifetime');
    }
  }

  void validate(MessageEnvelope e) {
    if (e.type == MessageType.operatorAck &&
        (e.version != 1 || !RegExp(r'^[a-f0-9-]{36}$').hasMatch(e.content))) {
      throw const FormatException('Invalid operator reply');
    }
    e.chat?.validate(e.sender, e.destination);
    if (e.sos != null &&
        (e.type != MessageType.sos ||
            e.chat != null ||
            e.priority != Priority.emergency ||
            e.sender == e.destination ||
            e.content.length > 400)) {
      throw const FormatException('Invalid SOS envelope');
    }
    if (e.version !=
        (e.sos != null
            ? e.sos!.info != null
                  ? 4
                  : 3
            : e.chat == null
            ? 1
            : 2)) {
      throw const FormatException('Unsupported version');
    }
    fields(
      e.sender,
      e.destination,
      e.conversation,
      e.content,
      e.expires.difference(e.created),
    );
    EnvelopeJson.encode(e);
  }
}
