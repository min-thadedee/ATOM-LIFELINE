import 'package:material_ui/material_ui.dart';

import '../localization/strings.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../communication/adapter.dart' as link;
import '../services/state.dart';

import '../core/theme.dart';
import '../domain/models.dart';
import '../localization/labels.dart';

const gap = SizedBox(height: 16);

class Panel extends StatelessWidget {
  const Panel(this.child, {super.key, this.color = surface});
  final Widget child;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: color,
      borderRadius: corner,
      border: Border.all(color: color == surface ? line : color),
    ),
    child: Material(type: MaterialType.transparency, child: child),
  );
}

class ConnectionStatus extends ConsumerWidget {
  const ConnectionStatus(this.mode, {super.key});
  final Mode mode;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (mode == Mode.hardware) {
      final adapter = ref.watch(meshProvider);
      return StreamBuilder<link.ConnectionStatus>(
        stream: adapter.statusChanges,
        builder: (_, _) => Text(switch (adapter.status) {
          link.ConnectionStatus.connected =>
            'Hardware Integration Unverified · Device API responded'.tr,
          link.ConnectionStatus.connecting =>
            'Hardware Integration Unverified · Checking device'.tr,
          _ => 'Hardware Not Connected'.tr,
        }, style: const TextStyle(color: amber, fontWeight: FontWeight.bold)),
      );
    }
    if (mode == Mode.simulation) {
      final sim = ref.watch(simulationProvider);
      return StreamBuilder<void>(
        stream: sim.changes,
        builder: (context, _) => Text(
          sim.status != link.ConnectionStatus.connected
              ? 'Simulator inactive'.tr
              : sim.graph.route('citizen', 'eoc') == null
              ? 'Simulation • Partitioned'.tr
              : 'Simulation • Virtual path available'.tr,
          style: const TextStyle(color: amber, fontWeight: FontWeight.bold),
        ),
      );
    }
    if (mode == Mode.lan) {
      final lan = ref.watch(lanProvider);
      return StreamBuilder<link.ConnectionStatus>(
        stream: lan.statusChanges,
        builder: (context, _) {
          final connected = lan.status == link.ConnectionStatus.connected;
          final color = connected ? success : amber;
          return Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(
                connected ? Icons.link : Icons.link_off,
                color: color,
                size: 20,
              ),
              Text(switch (lan.status) {
                link.ConnectionStatus.connected =>
                  '${'Connected'.tr} • ${lan.identity}',
                link.ConnectionStatus.connecting => 'Connecting…'.tr,
                _ =>
                  lan.retrying ? 'Disconnected • Retrying' : 'Disconnected'.tr,
              }, style: TextStyle(color: color, fontWeight: FontWeight.bold)),
            ],
          );
        },
      );
    }
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      children: [
        const Icon(Icons.link_off, color: amber, size: 20),
        Text(
          mode.connection,
          style: const TextStyle(color: amber, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}

class SimulationIndicator extends StatelessWidget {
  const SimulationIndicator({super.key});
  @override
  Widget build(BuildContext context) => ColoredBox(
    color: cautionFill,
    child: Padding(
      padding: const EdgeInsets.all(10),
      child: Center(
        child: Text(
          'SIMULATION MODE  •  No radio transmission'.tr,
          style: const TextStyle(color: amber, fontWeight: FontWeight.bold),
        ),
      ),
    ),
  );
}

class EmergencyButton extends StatelessWidget {
  const EmergencyButton(this.open, {super.key});
  final VoidCallback open;
  @override
  Widget build(BuildContext context) => FilledButton.icon(
    style: FilledButton.styleFrom(
      backgroundColor: danger,
      foregroundColor: Colors.white,
    ),
    onPressed: open,
    icon: const Icon(Icons.crisis_alert),
    label: Text(
      'Emergency SOS'.tr,
      style: const TextStyle(fontWeight: FontWeight.bold),
    ),
  );
}

class MessageStatus extends StatelessWidget {
  const MessageStatus(this.status, {super.key});
  final Delivery status;
  @override
  Widget build(BuildContext context) => Text(
    switch (status) {
      Delivery.savedLocally => 'Saved locally'.tr,
      Delivery.queued => 'Queued'.tr,
      Delivery.transmissionAttempted => 'Transmission attempted'.tr,
      Delivery.sentToTransport => 'Sent to transport'.tr,
      Delivery.recipientReceived => 'Recipient received'.tr,
      Delivery.recipientAcknowledged => 'Recipient app acknowledged'.tr,
      Delivery.failed => 'Failed'.tr,
      Delivery.expired => 'Expired'.tr,
    },
    style: TextStyle(
      color: switch (status) {
        Delivery.recipientReceived || Delivery.recipientAcknowledged => success,
        Delivery.sentToTransport => blue,
        Delivery.failed => danger,
        Delivery.expired || Delivery.savedLocally => muted,
        _ => amber,
      },
    ),
  );
}

class IncidentCard extends StatelessWidget {
  const IncidentCard(this.item, {super.key});
  final EmergencyIncident item;
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: const Icon(Icons.warning_amber, color: amber),
    title: Text(item.title.tr),
    subtitle: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(item.details),
        if (item.stage != null)
          Text('${'Coordination'.tr} · ${item.stage!.label.tr}'),
      ],
    ),
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState(this.icon, this.title, this.detail, {super.key});
  final IconData icon;
  final String title, detail;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        children: [
          Icon(icon, color: muted, size: 32),
          gap,
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            detail,
            textAlign: TextAlign.center,
            style: const TextStyle(color: muted),
          ),
        ],
      ),
    ),
  );
}

/// Skeleton placeholder shown while local records load.
class LoadingState extends StatefulWidget {
  const LoadingState({super.key, this.rows = 4});
  final int rows;
  @override
  State<LoadingState> createState() => _LoadingState();
}

class _LoadingState extends State<LoadingState>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);
  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    if (still) _pulse.stop();
    Widget bar(double widthFactor, double height) => FractionallySizedBox(
      alignment: Alignment.centerLeft,
      widthFactor: widthFactor,
      child: Container(
        height: height,
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(color: line, borderRadius: corner),
      ),
    );
    return Semantics(
      label: 'Loading local records'.tr,
      liveRegion: true,
      child: ExcludeSemantics(
        child: FadeTransition(
          opacity: still
              ? const AlwaysStoppedAnimation(1)
              : Tween(begin: 0.45, end: 1.0).animate(_pulse),
          child: Column(
            key: const Key('skeleton'),
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              bar(0.4, 22),
              const SizedBox(height: 8),
              for (var i = 0; i < widget.rows; i++) ...[
                bar(i.isEven ? 0.92 : 0.78, 14),
                bar(i.isEven ? 0.55 : 0.6, 12),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class ErrorNotice extends StatelessWidget {
  const ErrorNotice(this.message, this.retry, {super.key});
  final String message;
  final VoidCallback retry;
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(message),
      TextButton(onPressed: retry, child: Text('Retry'.tr)),
    ],
  );
}

Future<bool> confirm(
  BuildContext context,
  String title,
  String detail,
  String action,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: Text(detail)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text('Cancel'.tr),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;
