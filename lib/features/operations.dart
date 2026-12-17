import 'forget_location.dart';
import '../localization/strings.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../domain/models.dart';
import '../localization/labels.dart';
import '../presentation/components.dart';
import '../services/operations.dart';
import '../services/state.dart';
import 'chat_composer.dart';
import 'simulation_dashboard.dart';
import 'incident_map.dart';

enum _Section {
  overview('Overview'),
  inbox('Incoming'),
  activity('Communication'),
  news('Announcements'),
  nodes('Nodes'),
  map('Incident map'),
  audit('Audit history'),
  drill('Simulator');

  const _Section(this._title);
  final String _title;
  String get title => _title.tr;
}

String _time(DateTime at) => at.toLocal().toString().substring(0, 19);
String _short(String id) => id.length > 8 ? id.substring(0, 8) : id;

class OperationsCenter extends ConsumerStatefulWidget {
  const OperationsCenter(this.data, this.mode, this.page, {super.key});
  final Operations data;
  final Mode mode;
  final PageId page;
  @override
  ConsumerState<OperationsCenter> createState() => _Center();
}

class _Center extends ConsumerState<OperationsCenter> {
  late _Section section = switch (widget.page) {
    PageId.messages => _Section.news,
    PageId.incidents => _Section.inbox,
    PageId.map => _Section.map,
    _ => _Section.overview,
  };
  String query = '';
  String? selected;
  EmergencyCategory? category;
  Urgency? urgency;
  IncidentStage? stage;
  District? district;
  Operations get data => widget.data;
  bool get virtual => widget.mode == Mode.simulation;
  bool busy = false;
  Future<void> run(Future<void> Function() work) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await work();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Update unavailable. Check the operator role, current session and local records.'
                  .tr,
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final host = ref.watch(hostProvider);
    final lan = ref.watch(lanProvider);
    final sim = ref.watch(simulationProvider);
    return StreamBuilder<void>(
      stream: host.changes,
      builder: (context, _) => StreamBuilder<Object?>(
        stream: virtual ? sim.changes : lan.statusChanges,
        builder: (context, _) {
          final clients = widget.mode != Mode.lan
              ? <String>[]
              : host.running
              ? host.clients
              : lan.peers.toList();
          final Session session = (
            mode: widget.mode,
            me: virtual ? 'eoc' : lan.identity,
            room: virtual ? sim.graph.scenario.conversation : lan.room,
            peers: virtual ? sim.graph.nodes.keys.toSet() : lan.peers,
          );
          final metrics = data.metrics(clients.length);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 16,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    '${widget.mode.label}  /  ${'Operations center'.tr}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: blue,
                    ),
                  ),
                  ConnectionStatus(widget.mode),
                  if (widget.mode == Mode.lan)
                    Text(host.running ? 'Host running' : 'Client view'.tr),
                ],
              ),
              Text(
                'Demo access only · Synthetic records · No rescue dispatch'.tr,
                style: const TextStyle(color: amber),
              ),
              if (widget.mode == Mode.lan)
                Text(
                  session.room.isEmpty
                      ? 'Join a host as a participant in Network to receive SOS requests.'
                            .tr
                      : 'Address test SOS to ${session.me}. History includes previous sessions on this workstation.',
                ),
              gap,
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final item in _Section.values)
                    if (item != _Section.drill || virtual)
                      ChoiceChip(
                        label: Text(item.title),
                        selected: section == item,
                        onSelected: (_) => setState(() => section = item),
                      ),
                ],
              ),
              gap,
              if (section == _Section.overview) ...[
                LayoutBuilder(
                  builder: (_, box) {
                    final columns = (box.maxWidth / 136).floor().clamp(1, 7);
                    return Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final pair in metrics.entries)
                          Container(
                            width: (box.maxWidth - 8 * (columns - 1)) / columns,
                            constraints: const BoxConstraints(minHeight: 102),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: surface,
                              border: Border.all(color: line),
                              borderRadius: corner,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${pair.value}',
                                  style: TextStyle(
                                    color:
                                        pair.key == 'Failures' && pair.value > 0
                                        ? danger
                                        : ink,
                                    fontSize: 28,
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                Text(
                                  pair.key.tr,
                                  style: const TextStyle(color: muted),
                                ),
                              ],
                            ),
                          ),
                      ],
                    );
                  },
                ),
                Text(
                  'Incident counts cover incoming or virtual records. Message counts cover this device in the selected mode.'
                      .tr,
                  style: const TextStyle(color: muted),
                ),
                gap,
              ],
              switch (section) {
                _Section.overview ||
                _Section.inbox ||
                _Section.map => workspace(session),
                _Section.activity => Panel(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Recent communication · Metadata only'.tr,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      if (data.health.isEmpty)
                        Text('No communication recorded'.tr),
                      for (final row in data.health.take(100))
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text('${_time(row.at)} · ${row.type.name}'),
                          subtitle: row.incoming
                              ? Text('Received locally'.tr)
                              : MessageStatus(row.state),
                        ),
                    ],
                  ),
                ),
                _Section.audit => Panel(
                  Column(
                    children: [
                      if (data.audit.isEmpty) Text('No audit events'.tr),
                      for (final row in data.audit)
                        ListTile(
                          title: Text(row.action.tr),
                          subtitle: Text(
                            '${_time(row.at)} · ${_short(row.id)}',
                          ),
                        ),
                    ],
                  ),
                ),
                _Section.nodes => Panel(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (virtual) ...[
                        Text(
                          'Virtual exercise nodes · No physical infrastructure'
                              .tr,
                        ),
                        for (final node in sim.graph.nodes.values)
                          ListTile(
                            title: Text(node.name),
                            subtitle: Text(
                              '${(node.available ? "Online" : "Offline").tr} · ${node.battery}% ${'battery'.tr} · ${node.queued} ${'queued'.tr}',
                            ),
                          ),
                      ] else ...[
                        if (clients.isEmpty) Text('No connected clients'.tr),
                        for (final id in clients)
                          ListTile(
                            leading: const Icon(Icons.link),
                            title: Text(id),
                          ),
                      ],
                      OutlinedButton(
                        onPressed: () => ref
                            .read(pageProvider.notifier)
                            .open(PageId.network),
                        child: Text('Manage connectivity'.tr),
                      ),
                    ],
                  ),
                ),
                _Section.news => Panel(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (session.room.isNotEmpty &&
                          widget.mode != Mode.hardware)
                        FilledButton.icon(
                          onPressed: () => showDialog<String>(
                            context: context,
                            builder: (_) =>
                                ChatComposer(session, announcementOnly: true),
                          ),
                          icon: const Icon(Icons.campaign_outlined),
                          label: Text('New community announcement'.tr),
                        )
                      else
                        Text(
                          'Join a room or choose Simulation to publish an exercise bulletin.'
                              .tr,
                        ),
                      if (data.bulletins.isEmpty)
                        Text('No announcements yet'.tr),
                      for (final m in data.bulletins)
                        ListTile(
                          title: Text(m.chat!.title),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(m.content),
                              if (m.chat?.point != null) ...[
                                Text(
                                  '${'Manually entered location'.tr} · ${m.chat!.point!.latitude}, ${m.chat!.point!.longitude}',
                                ),
                                ForgetLocation(m),
                              ],
                              Text(
                                '${_time(m.createdAt)} · ${m.senderId} → ${m.destinationId}',
                              ),
                              if (!m.incoming) MessageStatus(m.state),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                _Section.drill => const SimulationDashboard(),
              },
            ],
          );
        },
      ),
    );
  }

  Widget filter<T>(
    String label,
    T? value,
    List<T> options,
    String Function(T) name,
    ValueChanged<T?> onChange,
  ) => SizedBox(
    width: 176,
    child: DropdownButton<T>(
      isExpanded: true,
      hint: Text(label),
      value: value,
      items: [
        DropdownMenuItem<T>(child: Text('${'All'.tr} · $label')),
        for (final v in options)
          DropdownMenuItem(
            value: v,
            child: Text(name(v), maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: onChange,
    ),
  );

  Widget workspace(Session session) {
    final rows = data.filter(
      search: query,
      category: category,
      urgency: urgency,
      stage: stage,
      district: district,
    );
    final chosen = rows.where((i) => i.id == selected).firstOrNull;
    final list = Panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${'Incoming incidents'.tr} · ${rows.length}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          TextFormField(
            initialValue: query,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              labelText: 'Search incidents'.tr,
            ),
            onChanged: (v) => setState(() => query = v),
          ),
          Wrap(
            spacing: 12,
            children: [
              filter(
                'Category'.tr,
                category,
                EmergencyCategory.values,
                (v) => v.label.tr,
                (v) => setState(() => category = v),
              ),
              filter(
                'Urgency'.tr,
                urgency,
                Urgency.values,
                (v) => v.label.tr,
                (v) => setState(() => urgency = v),
              ),
              filter(
                'Status'.tr,
                stage,
                IncidentStage.values,
                (v) => v.label.tr,
                (v) => setState(() => stage = v),
              ),
              filter(
                'Community'.tr,
                district,
                District.values,
                (v) => v.label.tr,
                (v) => setState(() => district = v),
              ),
            ],
          ),
          if (section == _Section.map)
            IncidentMap(
              [
                for (final i in rows)
                  if (data.messages[i.id]?.sos?.point != null)
                    data.messages[i.id]!,
              ],
              selected,
              (id) => setState(() => selected = id),
            ),
          gap,
          if (rows.isEmpty)
            Text('No matching incidents'.tr)
          else
            LayoutBuilder(
              builder: (_, box) {
                final wide = box.maxWidth >= 450;
                Widget row(
                  String title,
                  String urgency,
                  String stage, {
                  bool header = false,
                }) => Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: Text(
                        title,
                        style: TextStyle(
                          fontWeight: header
                              ? FontWeight.bold
                              : FontWeight.w600,
                        ),
                      ),
                    ),
                    if (wide)
                      Expanded(
                        flex: 2,
                        child: Text(
                          urgency,
                          style: TextStyle(
                            color: urgency == 'Critical'.tr ? danger : muted,
                          ),
                        ),
                      ),
                    Expanded(flex: 2, child: Text(stage)),
                  ],
                );
                return Column(
                  children: [
                    row('Incident'.tr, 'Urgency'.tr, 'Status'.tr, header: true),
                    const Divider(),
                    for (final i in rows)
                      InkWell(
                        onTap: () => setState(() => selected = i.id),
                        child: Container(
                          color: chosen == i ? surfaceSunken : null,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: row(
                            '${i.title.tr}\n${_short(i.id)}',
                            data.messages[i.id]?.sos?.urgency.label.tr ??
                                'Drill'.tr,
                            i.stage?.label.tr ?? 'Virtual'.tr,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
        ],
      ),
    );
    final detail = chosen == null
        ? Panel(Text('Select an incident to review its details.'.tr))
        : details(chosen, session);
    return LayoutBuilder(
      builder: (_, box) => box.maxWidth >= 830
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: list),
                const SizedBox(width: 16),
                Expanded(flex: 2, child: detail),
              ],
            )
          : Column(children: [list, gap, detail]),
    );
  }

  Widget details(EmergencyIncident i, Session session) {
    final m = data.messages[i.id];
    final reply = data.replies[i.id];
    final next = i.stage?.next;
    final matches =
        m != null &&
        session.me == m.destinationId &&
        session.room == m.conversationId;
    return Panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${'Incident details'.tr} · ${_short(i.id)}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Text(_time(i.createdAt)),
          gap,
          Text(
            m?.sos?.summary ?? i.title,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          SelectableText(i.details),
          if (m != null) ...[
            Text('${'From'.tr} ${m.senderId} → ${m.destinationId}'),
            if (m.incoming)
              Text(
                'Received on this workstation'.tr,
                style: const TextStyle(color: blue),
              )
            else
              MessageStatus(m.state),
            Text(
              m.sos!.location.isEmpty ? 'No location shared' : m.sos!.location,
            ),
            if (m.sos!.location.isNotEmpty) ForgetLocation(m),
            if (m.sos!.point != null && section != _Section.map)
              TextButton(
                onPressed: () => setState(() => section = _Section.map),
                child: Text('Locate on map'.tr),
              ),
            const Divider(),
            Text('${'Coordination'.tr} · ${i.stage!.label.tr}'),
            Text(
              'Local exercise only. No dispatch confirmed.'.tr,
              style: const TextStyle(color: amber),
            ),
            if (reply != null) ...[
              Text('Operator acknowledgement · ${_time(reply.createdAt)}'),
              MessageStatus(reply.state),
              if (reply.state == Delivery.failed && matches)
                OutlinedButton(
                  onPressed: busy
                      ? null
                      : () => run(() => ref.read(engineProvider).retry(reply)),
                  child: Text('Retry reply'.tr),
                ),
            ] else if (matches &&
                i.stage != IncidentStage.submitted &&
                i.active)
              FilledButton(
                onPressed: busy
                    ? null
                    : () => run(() async {
                        await ref
                            .read(engineProvider)
                            .acknowledge(
                              i.id,
                              room: session.room,
                              identity: session.me,
                            );
                      }),
                child: Text('Acknowledge to sender'.tr),
              )
            else
              Text(
                'Reply requires a received, active SOS in its original session.'
                    .tr,
              ),
            if (next != null && i.stage != IncidentStage.submitted)
              OutlinedButton(
                onPressed: busy
                    ? null
                    : () => run(
                        () => ref.read(repositoryProvider).advance(i, next),
                      ),
                child: Text('Mark as {stage}'.fill({'stage': next.label.tr})),
              ),
            const Divider(),
            Text('Synthetic region and community'.tr),
            DropdownButton<District>(
              isExpanded: true,
              value: data.districts[i.id],
              hint: Text('Unassigned'.tr),
              items: [
                for (final d in District.values)
                  DropdownMenuItem(value: d, child: Text(d.label.tr)),
              ],
              onChanged: busy
                  ? null
                  : (v) => run(
                      () =>
                          ref.read(repositoryProvider).annotate(i, district: v),
                    ),
            ),
            OutlinedButton.icon(
              onPressed: busy ? null : () => note(i),
              icon: const Icon(Icons.edit_note),
              label: Text('Add operator note'.tr),
            ),
            for (final entry in data.notes[i.id] ?? <DeskEntry>[])
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(entry.note),
                subtitle: Text(_time(entry.at)),
              ),
            for (final change in i.timeline)
              Text('${_time(change.at)} · ${change.stage.label.tr}'),
          ],
        ],
      ),
    );
  }

  Future<void> note(EmergencyIncident i) async {
    String value = '';
    final text = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text('Local operator note'.tr),
        content: SingleChildScrollView(
          child: TextField(
            maxLength: 320,
            maxLines: 3,
            autofocus: true,
            decoration: InputDecoration(
              hintText: 'Synthetic details only. Omit personal information.'.tr,
            ),
            onChanged: (v) => value = v,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: Text('Cancel'.tr),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, value.trim()),
            child: Text('Save note'.tr),
          ),
        ],
      ),
    );
    if (mounted && text != null && text.isNotEmpty) {
      await run(() => ref.read(repositoryProvider).annotate(i, note: text));
    }
  }
}
