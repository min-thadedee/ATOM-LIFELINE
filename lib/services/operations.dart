import '../domain/models.dart';

/// Health summaries omit private content, sender IDs and chat membership.
typedef HealthRow = ({
  DateTime at,
  MessageType type,
  Delivery state,
  bool incoming,
});
typedef AuditRow = ({DateTime at, String id, String action});

Activity citizenView(Activity data) {
  final restricted = data.messages
      .where((m) => m.sos != null && m.incoming)
      .map((m) => m.id)
      .toSet();
  bool visible(EmergencyMessage m) =>
      !restricted.contains(m.id) &&
      !(m.type == MessageType.operatorAck && !m.incoming && m.mode == Mode.lan);
  return Activity(
    messages: data.messages.where(visible).toList(),
    active: data.active.where((i) => !restricted.contains(i.id)).toList(),
    archived: data.archived.where((i) => !restricted.contains(i.id)).toList(),
  );
}

class Operations {
  Operations(Activity activity) {
    final requests = <String, EmergencyMessage>{};
    for (final m in activity.messages) {
      health.add((
        at: m.createdAt,
        type: m.type,
        state: m.state,
        incoming: m.incoming,
      ));
      if (m.sos != null && (m.incoming || m.mode == Mode.simulation)) {
        requests[m.id] = m;
      }
      if (m.type == MessageType.operatorAck && !m.incoming) {
        replies[m.content] = m;
      }
      if (m.chat?.kind == ChatKind.announcement) {
        bulletins.add(m);
      }
    }
    for (final i in [...activity.active, ...activity.archived]) {
      final m = requests[i.id];
      if (m == null && i.mode != Mode.simulation) continue;
      cases.add(i);
      if (m != null) messages[i.id] = m;
      for (final e in i.timeline) {
        audit.add((at: e.at, id: i.id, action: e.stage.label));
      }
      if (i.timeline.isEmpty) {
        audit.add((
          at: i.createdAt,
          id: i.id,
          action: 'Virtual drill recorded',
        ));
      }
      final reply = replies[i.id];
      if (reply != null) {
        audit.add((
          at: reply.createdAt,
          id: i.id,
          action: 'Operator acknowledgement created',
        ));
      }
    }
    for (final entry in activity.entries.where(
      (e) => messages.containsKey(e.id),
    )) {
      if (entry.district != null) {
        districts.putIfAbsent(entry.id, () => entry.district!);
      } else {
        (notes[entry.id] ??= []).add(entry);
      }
      audit.add((
        at: entry.at,
        id: entry.id,
        action: entry.district?.label ?? 'Operator note added',
      ));
    }
    audit.sort((a, b) => b.at.compareTo(a.at));
  }
  final cases = <EmergencyIncident>[];
  final messages = <String, EmergencyMessage>{},
      replies = <String, EmergencyMessage>{};
  final health = <HealthRow>[];
  final bulletins = <EmergencyMessage>[];
  final notes = <String, List<DeskEntry>>{};
  final districts = <String, District>{};
  final audit = <AuditRow>[];
  Map<String, int> metrics(int connected) => {
    'Total incidents': cases.length,
    'Active incidents': cases.where((i) => i.active).length,
    'Unreviewed': cases
        .where(
          (i) =>
              i.active &&
              (i.stage == null ||
                  i.stage == IncidentStage.received ||
                  i.stage == IncidentStage.submitted),
        )
        .length,
    'Resolved': cases
        .where((i) => i.timeline.any((e) => e.stage == IncidentStage.resolved))
        .length,
    'Pending messages': health.where((m) => m.state.pending).length,
    'Connected clients': connected,
    'Failures': health.where((m) => m.state == Delivery.failed).length,
  };
  List<EmergencyIncident> filter({
    String search = '',
    EmergencyCategory? category,
    Urgency? urgency,
    IncidentStage? stage,
    District? district,
  }) => cases.where((i) {
    final m = messages[i.id];
    return (category == null || m?.sos?.category == category) &&
        (urgency == null || m?.sos?.urgency == urgency) &&
        (stage == null || i.stage == stage) &&
        (district == null || districts[i.id] == district) &&
        '${i.id} ${i.title} ${i.details} ${m?.senderId ?? ""} ${districts[i.id]?.label ?? ""}'
            .toLowerCase()
            .contains(search.trim().toLowerCase());
  }).toList();
}
