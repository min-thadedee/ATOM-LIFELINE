part of 'models.dart';

enum ChatKind { direct, group, announcement }

typedef Coordinates = ({double latitude, double longitude});

/// A thread belongs to a transport room. Membership is fixed for its lifetime.
class Chat {
  Chat(
    this.kind,
    Iterable<String> participants, {
    this.title = '',
    String? thread,
    String? batch,
    this.point,
  }) : members = List.unmodifiable(participants.toList()..sort()),
       thread = thread ?? const Uuid().v4(),
       batch = batch ?? const Uuid().v4();
  final ChatKind kind;
  final List<String> members;
  final String title, thread, batch;
  final Coordinates? point;
  Chat next(Coordinates? location) =>
      Chat(kind, members, title: title, thread: thread, point: location);
  String key(String room, String local, String author) => [
    room,
    local,
    kind.name,
    ...members,
    if (kind != ChatKind.direct) thread,
    if (kind == ChatKind.announcement) author,
    title,
  ].join('|');
  Map<String, Object?> get json => {
    'kind': kind.name,
    'members': members,
    'title': title,
    'thread': thread,
    'batch': batch,
    'lat': point?.latitude,
    'lon': point?.longitude,
  };
  static Chat decode(Object? data) {
    if (data case {
      'kind': String kind,
      'members': List list,
      'title': String title,
      'thread': String thread,
      'batch': String batch,
      'lat': final lat,
      'lon': final lon,
    }) {
      if ((data as Map).length == 7 &&
          list.every((v) => v is String) &&
          (lat == null && lon == null || lat is num && lon is num)) {
        return Chat(
          ChatKind.values.byName(kind),
          list.cast<String>(),
          title: title,
          thread: thread,
          batch: batch,
          point: lat == null
              ? null
              : (
                  latitude: (lat as num).toDouble(),
                  longitude: (lon as num).toDouble(),
                ),
        );
      }
    }
    throw const FormatException('Invalid chat metadata');
  }

  void validate(String sender, String destination) {
    final id = RegExp(r'^[a-zA-Z0-9_-]{1,32}$');
    if (members.length > 32 ||
        members.toSet().length != members.length ||
        members.any((m) => !id.hasMatch(m)) ||
        sender == destination ||
        !members.contains(sender) ||
        !members.contains(destination) ||
        (kind == ChatKind.direct
            ? (members.length != 2 || title.isNotEmpty)
            : title.trim().isEmpty) ||
        (kind == ChatKind.group && members.length < 3) ||
        title.length > 64 ||
        RegExp(r'[|\r\n]').hasMatch(title) ||
        [thread, batch].any(
          (v) => v.length != 36 || !UuidValidation.isValidUUID(fromString: v),
        ) ||
        (point != null &&
            !(point!.latitude.abs() <= 90 && point!.longitude.abs() <= 180))) {
      throw const FormatException('Check recipients, title and coordinates');
    }
  }
}

extension MessageThread on EmergencyMessage {
  String get localId => incoming ? destinationId : senderId;
  Chat get channel =>
      chat ??
      Chat(ChatKind.direct, [senderId, destinationId], thread: id, batch: id);
  String get threadKey => channel.key(conversationId, localId, senderId);
}
