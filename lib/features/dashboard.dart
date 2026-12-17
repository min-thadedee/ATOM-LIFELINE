import 'package:material_ui/material_ui.dart';

import '../localization/strings.dart';

import '../core/theme.dart';
import '../domain/models.dart';
import '../localization/labels.dart';

import '../presentation/components.dart';

class Feed extends StatelessWidget {
  const Feed(this.activity, {required this.incidents, this.open, super.key});
  final Activity activity;
  final bool incidents;
  final VoidCallback? open;
  @override
  Widget build(BuildContext context) {
    final entries = incidents ? activity.active : activity.messages;
    return Panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            children: [
              Text(
                incidents
                    ? 'Active incidents'.tr
                    : open == null
                    ? 'Message history'.tr
                    : 'Recent messages'.tr,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (open != null)
                TextButton(onPressed: open, child: Text('View all'.tr)),
            ],
          ),
          const Divider(color: line),
          if (entries.isEmpty)
            incidents
                ? EmptyState(
                    Icons.assignment_outlined,
                    'No incidents recorded'.tr,
                    'Only incidents on this device appear here.'.tr,
                  )
                : EmptyState(
                    Icons.forum_outlined,
                    'No messages yet'.tr,
                    'This device has no history in this mode.'.tr,
                  )
          else if (incidents)
            for (final item in activity.active.take(
              open == null ? entries.length : 3,
            ))
              IncidentCard(item)
          else
            for (final m in activity.messages.take(
              open == null ? entries.length : 3,
            ))
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(m.displayText),
                isThreeLine: true,
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${m.senderId} → ${m.destinationId}'),
                    if (m.mode == Mode.simulation &&
                        m.state == Delivery.sentToTransport)
                      Text(
                        'Queued in simulator'.tr,
                        style: const TextStyle(color: amber),
                      )
                    else
                      MessageStatus(m.state),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

class Dashboard extends StatelessWidget {
  const Dashboard(this.settings, this.activity, this.open, {super.key});
  final Preferences settings;
  final Activity activity;
  final ValueChanged<PageId> open;
  @override
  Widget build(BuildContext context) {
    final operator = settings.role == Role.operator;
    final messages = Feed(
      activity,
      incidents: false,
      open: () => open(PageId.messages),
    );
    final incidents = Feed(
      activity,
      incidents: true,
      open: () => open(PageId.incidents),
    );
    final status = Panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'COMMUNICATION MODE'.tr,
            style: const TextStyle(
              color: muted,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
              fontSize: 12,
            ),
          ),
          Text(
            settings.mode.label.tr,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          ConnectionStatus(settings.mode),
          const Divider(height: 28, color: line),
          Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              Text(
                activity.pending == 1
                    ? '1 pending message'.tr
                    : '{n} pending messages'.fill({'n': activity.pending}),
              ),
              Text(
                activity.active.length == 1
                    ? '1 active incident'.tr
                    : '{n} active incidents'.fill({
                        'n': activity.active.length,
                      }),
              ),
            ],
          ),
        ],
      ),
    );
    final sos = Panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Emergency assistance'.tr,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            warning.tr,
            style: const TextStyle(color: Colors.white, height: 1.4),
          ),
          gap,
          EmergencyButton(() => open(PageId.sos)),
        ],
      ),
      color: navy,
    );
    return LayoutBuilder(
      builder: (context, bounds) {
        final wide =
            bounds.maxWidth >= 740 * MediaQuery.textScalerOf(context).scale(1);
        Widget pair(Widget a, Widget b) => wide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: a),
                  const SizedBox(width: 16),
                  Expanded(child: b),
                ],
              )
            : Column(children: [a, gap, b]);
        return Column(
          children: [
            pair(status, sos),
            gap,
            pair(
              operator ? incidents : messages,
              operator ? messages : incidents,
            ),
          ],
        );
      },
    );
  }
}
