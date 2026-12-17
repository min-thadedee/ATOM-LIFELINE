import 'package:uuid/uuid.dart';
import 'package:uuid/validation.dart';

part 'chat.dart';
part 'sos.dart';
part 'location.dart';

enum Role { citizen, operator }

enum Mode { lan, simulation, hardware }

enum PageId { home, messages, sos, incidents, map, network, settings }

/// Interface languages. Myanmar uses Unicode, never Zawgyi.
enum Language { en, my }

enum MessageType { text, sos, alert, operatorAck }

enum Priority { low, normal, high, emergency }

enum ReceiptKind { relay, received, acknowledged }

enum Delivery {
  savedLocally,
  queued,
  transmissionAttempted,
  sentToTransport,
  recipientReceived,
  recipientAcknowledged,
  failed,
  expired;

  bool get pending =>
      this == queued ||
      this == transmissionAttempted ||
      this == sentToTransport;
  bool canMoveTo(Delivery next) => switch (this) {
    savedLocally => next == queued,
    queued => next == transmissionAttempted || next == failed,
    transmissionAttempted =>
      next == sentToTransport || next == failed || next == queued,
    sentToTransport => next == failed || next == queued,
    failed => next == queued,
    _ => false,
  };
}

class UserIdentity {
  const UserIdentity(this.id, this.name);
  final String id, name;
}

class DeviceIdentity {
  const DeviceIdentity(this.id, this.userId);
  final String id, userId;
}

class Conversation {
  const Conversation(this.id, this.mode);
  final String id;
  final Mode mode;
}

class EmergencyMessage {
  EmergencyMessage({
    String? id,
    this.schemaVersion = 1,
    this.chat,
    this.sos,
    this.incoming = false,
    this.unread = false,
    this.redacted = false,
    required this.senderId,
    required this.destinationId,
    required this.conversationId,
    required this.type,
    required this.priority,
    required this.content,
    required DateTime createdAt,
    required DateTime expiresAt,
    required this.mode,
    this.state = Delivery.savedLocally,
  }) : id = (id ?? const Uuid().v4()).toLowerCase(),
       createdAt = createdAt.toUtc(),
       expiresAt = expiresAt.toUtc() {
    if (!UuidValidation.isValidUUID(fromString: this.id) ||
        this.id.length != 36) {
      throw const FormatException('Invalid message UUID');
    }
    if (schemaVersion < 1 ||
        !expiresAt.isAfter(createdAt) ||
        [
          senderId,
          destinationId,
          conversationId,
          content,
        ].any((s) => s.trim().isEmpty)) {
      throw ArgumentError('Invalid message fields');
    }
  }
  final String id, senderId, destinationId, conversationId, content;
  final int schemaVersion;
  final MessageType type;
  final Priority priority;
  final DateTime createdAt, expiresAt;
  final Mode mode;
  final Delivery state;
  final Chat? chat;
  final Sos? sos;
  String get displayText => type == MessageType.operatorAck
      ? 'Operator acknowledgement · SOS ${content.substring(0, 8)} · No dispatch confirmed'
      : content;
  final bool incoming, unread, redacted;
}

class EmergencyIncident {
  EmergencyIncident(
    this.id,
    this.mode,
    this.title,
    this.details,
    DateTime created, {
    this.active = true,
    this.timeline = const [],
  }) : createdAt = created.toUtc();
  final String id, title, details;
  final Mode mode;
  final DateTime createdAt;
  final bool active;
  final List<StageChange> timeline;
  IncidentStage? get stage => timeline.lastOrNull?.stage;
}

class TransmissionQueueItem {
  TransmissionQueueItem(this.message, this.attempts, DateTime queued)
    : queuedAt = queued.toUtc();
  final EmergencyMessage message;
  final int attempts;
  final DateTime queuedAt;
}

class DeliveryReceipt {
  DeliveryReceipt(this.messageId, this.nodeId, this.kind, DateTime time)
    : at = time.toUtc();
  final String messageId, nodeId;
  final ReceiptKind kind;
  final DateTime at;
}

class CommunicationNode {
  const CommunicationNode(this.id, this.mode, this.name);
  final String id, name;
  final Mode mode;
}

class NetworkEvent {
  NetworkEvent(this.id, this.nodeId, this.mode, this.description, DateTime time)
    : at = time.toUtc();
  final String id, nodeId, description;
  final Mode mode;
  final DateTime at;
}

class LocationRecord {
  LocationRecord(
    this.id,
    this.userId,
    this.latitude,
    this.longitude,
    DateTime time,
  ) : at = time.toUtc() {
    if (!latitude.isFinite ||
        !longitude.isFinite ||
        latitude.abs() > 90 ||
        longitude.abs() > 180) {
      throw ArgumentError('Invalid coordinates');
    }
  }
  final String id, userId;
  final double latitude, longitude;
  final DateTime at;
}

enum District {
  northRiver('North · River community'),
  northHill('North · Hill community'),
  southCoast('South · Coast community'),
  southPlain('South · Plain community');

  const District(this.label);
  final String label;
}

typedef DeskEntry = ({String id, DateTime at, String note, District? district});

class Activity {
  const Activity({
    this.messages = const [],
    this.active = const [],
    this.archived = const [],
    this.entries = const [],
  });
  final List<EmergencyMessage> messages;
  final List<EmergencyIncident> active, archived;
  final List<DeskEntry> entries;
  int get pending => messages.where((m) => m.state.pending).length;
}

class ApplicationSettings {
  const ApplicationSettings({
    this.role = Role.citizen,
    this.mode = Mode.lan,
    this.large = false,
    this.language = Language.en,
  });
  final Role role;
  final Mode mode;
  final bool large;
  final Language language;
  ApplicationSettings copy({
    Role? role,
    Mode? mode,
    bool? large,
    Language? language,
  }) => ApplicationSettings(
    role: role ?? this.role,
    mode: mode ?? this.mode,
    large: large ?? this.large,
    language: language ?? this.language,
  );
}

typedef Preferences = ApplicationSettings;
