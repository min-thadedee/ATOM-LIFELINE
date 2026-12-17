import 'forget_location.dart';
import '../localization/strings.dart';

import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../domain/models.dart';
import '../presentation/components.dart';
import 'sos.dart';

class IncidentBoard extends StatelessWidget {
  const IncidentBoard(this.activity, {super.key});
  final Activity activity;
  @override
  Widget build(BuildContext context) {
    final replies = {
      for (final m in activity.messages)
        if (m.type == MessageType.operatorAck &&
            (m.incoming ||
                m.mode == Mode.simulation &&
                    [
                      Delivery.recipientReceived,
                      Delivery.recipientAcknowledged,
                    ].contains(m.state)))
          m.content: m,
    };
    final messages = {for (final m in activity.messages) m.id: m};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(prototypeNotice.tr, style: const TextStyle(color: amber)),
        gap,
        if (activity.active.isEmpty && activity.archived.isEmpty)
          Panel(Text('No incidents recorded'.tr)),
        for (final i in [...activity.active, ...activity.archived]) ...[
          if (i == activity.archived.firstOrNull)
            Text(
              'Resolved and closed'.tr,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          if (messages[i.id] case final EmergencyMessage m when m.sos != null)
            Panel(
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    m.sos!.summary,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    '${m.senderId} → ${m.destinationId} · ${m.createdAt.toLocal()}',
                  ),
                  gap,
                  Text(m.content),
                  Text(
                    m.sos!.location.isEmpty
                        ? 'No location supplied'.tr
                        : '${'Location'.tr} · ${m.sos!.location}',
                  ),
                  if (m.sos!.location.isNotEmpty) ForgetLocation(m),
                  if (m.redacted)
                    Text('Location removed locally · no further retries'.tr),
                  const Divider(),
                  Text(
                    'Communication'.tr,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  if (m.incoming)
                    Text('Received on this device'.tr)
                  else
                    MessageStatus(m.state),
                  if (replies.containsKey(i.id))
                    Text(
                      'Operator acknowledgement received · No dispatch confirmed'
                          .tr,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: blue,
                      ),
                    ),
                  if (m.conversationId == 'exercise.local')
                    Text('Local exercise only · never transmitted'.tr),
                  if (m.state == Delivery.failed)
                    Text('Check Messages → Outbox for retry options.'.tr),
                  const Divider(),
                  Text(
                    '${'Coordination'.tr} · ${i.stage?.label.tr}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text('Demo updates stay on this device.'.tr),
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: Text('Status history'.tr),
                    children: [
                      for (final change in i.timeline)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(change.stage.label.tr),
                          subtitle: Text(change.at.toLocal().toString()),
                        ),
                    ],
                  ),
                ],
              ),
            )
          else
            Panel(IncidentCard(i)),
          gap,
        ],
      ],
    );
  }
}
