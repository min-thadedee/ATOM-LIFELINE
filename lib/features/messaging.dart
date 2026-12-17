import 'forget_location.dart';
import '../localization/strings.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../communication/adapter.dart' as link;
import '../core/theme.dart';
import '../domain/models.dart';
import '../localization/labels.dart';
import '../presentation/components.dart';
import '../services/state.dart';
import 'chat_composer.dart';
import 'compose.dart';

String _time(EmergencyMessage m) =>
    m.createdAt.toLocal().toString().substring(0, 16);
String _name(EmergencyMessage m) => m.channel.kind == ChatKind.direct
    ? (m.incoming ? m.senderId : m.destinationId)
    : m.channel.title;

class Messaging extends ConsumerStatefulWidget {
  const Messaging(this.mode, this.messages, {super.key});
  final Mode mode;
  final List<EmergencyMessage> messages;
  @override
  ConsumerState<Messaging> createState() => _Messaging();
}

class _Messaging extends ConsumerState<Messaging> {
  String? current;
  String query = '';
  bool queue = false;
  Future<void> compose(Session s, [Chat? reply]) async {
    final key = await showDialog<String>(
      context: context,
      builder: (_) => ChatComposer(s, reply: reply),
    );
    if (mounted && key != null) setState(() => current = key);
  }

  void notice(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  void read(List<EmergencyMessage> history) {
    final ids = history.where((m) => m.unread).map((m) => m.id).toList();
    if (ids.isEmpty) return;
    final key = current;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || current != key) return;
      try {
        await ref.read(repositoryProvider).markRead(ids);
      } catch (_) {
        notice('Unable to save read status'.tr);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final lan = ref.watch(lanProvider);
    final sim = ref.watch(simulationProvider);
    final mode = widget.mode;
    final virtual = mode == Mode.simulation;
    final threads = <String, List<EmergencyMessage>>{};
    for (final m in widget.messages) {
      (threads[m.threadKey] ??= []).add(m);
    }
    final history = threads[current];
    if (history != null) read(history);
    return StreamBuilder<Object?>(
      stream: virtual ? sim.changes : lan.statusChanges,
      builder: (context, _) {
        final Session s = (
          mode: mode,
          room: virtual ? sim.graph.scenario.conversation : lan.room,
          me: virtual ? 'citizen' : lan.identity,
          peers: virtual ? sim.graph.nodes.keys.toSet() : lan.peers,
        );
        final offline = virtual
            ? sim.graph.route('citizen', 'eoc') == null
            : mode != Mode.lan || lan.status != link.ConnectionStatus.connected;
        final pending = widget.messages
            .where((m) => !m.incoming && m.state.pending)
            .length;
        return Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    '${'Messages'.tr} · ${mode.label}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                  ConnectionStatus(mode),
                  Text('{n} pending'.fill({'n': pending})),
                ],
              ),
              if (offline)
                Text(
                  'Offline · undelivered messages stay local until retry or expiry.'
                      .tr,
                  style: const TextStyle(color: amber),
                )
              else if (!virtual)
                Text(
                  'Development LAN · TLS to host · synthetic data only'.tr,
                  style: const TextStyle(color: amber),
                ),
              const SizedBox(height: 8),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    final wide = box.maxWidth >= 800;
                    final list = inbox(s, threads, pending);
                    final view = history == null
                        ? Center(child: Text('Select a conversation'.tr))
                        : thread(s, history);
                    return wide
                        ? Row(
                            children: [
                              SizedBox(width: 320, child: list),
                              const VerticalDivider(width: 26),
                              Expanded(child: view),
                            ],
                          )
                        : history == null
                        ? list
                        : view;
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget inbox(
    Session s,
    Map<String, List<EmergencyMessage>> threads,
    int pending,
  ) {
    final matches = threads.values.where(
      (list) => list.any(
        (m) => '${_name(m)} ${m.channel.members.join(' ')} ${m.displayText}'
            .toLowerCase()
            .contains(query),
      ),
    );
    return Material(
      color: surface,
      shape: RoundedRectangleBorder(
        borderRadius: corner,
        side: const BorderSide(color: line),
      ),
      child: ListView(
        padding: const EdgeInsets.all(10),
        children: [
          if (s.mode != Mode.hardware && s.room.isNotEmpty)
            FilledButton.icon(
              onPressed: () => compose(s),
              icon: const Icon(Icons.edit_outlined),
              label: Text('New conversation'.tr),
            )
          else if (s.mode == Mode.lan) ...[
            TextButton(
              onPressed: () =>
                  ref.read(pageProvider.notifier).open(PageId.network),
              child: Text('Join a network to start chatting'.tr),
            ),
            OutlinedButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => ComposeDialog(s.mode),
              ),
              child: Text('Queue test message'.tr),
            ),
          ],
          TextFormField(
            initialValue: query,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: 'Search conversations'.tr,
            ),
            onChanged: (v) => setState(() => query = v.toLowerCase()),
          ),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            initiallyExpanded: queue,
            onExpansionChanged: (v) => queue = v,
            title: Text(
              '${'Outbox'.tr} · ${'{n} pending'.fill({'n': pending})}',
            ),
            children: [
              if (!widget.messages.any(
                (m) => m.state.pending || m.state == Delivery.failed,
              ))
                Text('No pending or failed messages'.tr),
              for (final m in widget.messages.where(
                (m) => m.state.pending || m.state == Delivery.failed,
              ))
                ListTile(
                  title: Text(
                    '${'To'.tr} ${m.destinationId} · ${m.displayText}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: status(m, s),
                  onTap: () => setState(() => current = m.threadKey),
                ),
            ],
          ),
          if (matches.isEmpty)
            Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                query.isEmpty
                    ? 'No messages yet'
                    : 'No matching conversations'.tr,
              ),
            ),
          for (final list in matches) preview(list),
        ],
      ),
    );
  }

  Widget preview(List<EmergencyMessage> list) {
    final m = list.first;
    final count = list.where((v) => v.unread).length;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 6),
      selected: current == m.threadKey,
      selectedTileColor: surfaceSunken,
      onTap: () => setState(() => current = m.threadKey),
      title: Row(
        children: [
          Icon(
            [
              Icons.person_outline,
              Icons.groups_outlined,
              Icons.campaign_outlined,
            ][m.channel.kind.index],
            size: 19,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              _name(m),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          if (count > 0)
            Badge(
              label: Text('{n} unread'.fill({'n': count})),
              backgroundColor: blue,
            ),
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(m.displayText, maxLines: 1, overflow: TextOverflow.ellipsis),
          Text(_time(m), style: const TextStyle(fontSize: 12, color: muted)),
          if (!m.incoming && m.channel.kind == ChatKind.direct)
            MessageStatus(m.state),
        ],
      ),
    );
  }

  Widget status(EmergencyMessage m, Session s) => Wrap(
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 6,
    children: [
      MessageStatus(m.state),
      if (!m.redacted &&
          m.state == Delivery.failed &&
          m.conversationId == s.room &&
          s.me == m.senderId)
        TextButton(
          onPressed: () async {
            try {
              await ref.read(engineProvider).retry(m);
            } catch (_) {
              notice('Cannot retry this message'.tr);
            }
          },
          child: Text('Retry'.tr),
        ),
    ],
  );
  Widget thread(Session s, List<EmergencyMessage> history) {
    final m = history.first;
    final channel = m.channel;
    final active =
        s.room == m.conversationId &&
        s.me == m.localId &&
        s.mode != Mode.hardware;
    final readonly = channel.kind == ChatKind.announcement && m.incoming;
    final groups = <String, List<EmergencyMessage>>{};
    for (final item in history) {
      (groups[item.incoming ? item.id : item.channel.batch] ??= []).add(item);
    }
    final rows = groups.values.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Conversations'.tr,
              onPressed: () => setState(() => current = null),
              icon: const Icon(Icons.arrow_back),
            ),
            Expanded(
              child: Text(
                _name(m),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Participants'.tr,
              onPressed: () => showDialog<void>(
                context: context,
                builder: (context) => AlertDialog(
                  title: Text(channel.kind.name),
                  content: SingleChildScrollView(
                    child: Text(channel.members.join('\n')),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text('Close'.tr),
                    ),
                  ],
                ),
              ),
              icon: const Icon(Icons.people_outline),
            ),
          ],
        ),
        Text(
          '${channel.kind.name} · ${channel.members.join(', ')}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        if (active &&
            s.mode == Mode.lan &&
            channel.members.any((id) => !s.peers.contains(id)))
          Text(
            'Offline recipients will stay queued.'.tr,
            style: const TextStyle(color: amber),
          ),
        Expanded(
          child: ListView.builder(
            key: ValueKey(current),
            reverse: true,
            itemCount: rows.length,
            itemBuilder: (_, i) => bubble(s, rows[i]),
          ),
        ),
        if (active && !readonly)
          FilledButton.icon(
            onPressed: () => compose(s, channel),
            icon: const Icon(Icons.edit_outlined),
            label: Text('Write message'.tr),
          )
        else
          Text(
            readonly
                ? 'Only the author can post announcements.'.tr
                : 'History only · rejoin the original session to reply.'.tr,
          ),
      ],
    );
  }

  Widget bubble(Session s, List<EmergencyMessage> copies) {
    final m = copies.first;
    final point = m.chat?.point;
    return Align(
      alignment: m.incoming ? Alignment.centerLeft : Alignment.centerRight,
      child: FractionallySizedBox(
        widthFactor: .88,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: m.incoming ? surface : const Color(0xffe3e9f0),
            border: Border.all(color: line),
            borderRadius: corner,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${m.senderId} · ${_time(m)}',
                style: const TextStyle(
                  color: muted,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (m.priority == Priority.emergency)
                Text(
                  'Emergency priority'.tr,
                  style: const TextStyle(color: danger),
                ),
              if (m.sos != null) ...[
                Text(
                  'Test SOS · ${m.sos!.summary}',
                  style: const TextStyle(color: danger),
                ),
                if (m.sos!.location.isNotEmpty) Text(m.sos!.location),
                Text('App receipt does not confirm dispatch.'.tr),
              ],
              SelectableText(
                m.displayText,
                style: const TextStyle(fontSize: 16),
              ),
              if (point != null)
                SelectableText(
                  '${'Manually entered location'.tr} · ${point.latitude}, ${point.longitude}',
                ),
              if (point != null || m.sos?.location.isNotEmpty == true)
                ForgetLocation(m),
              if (m.redacted)
                Text('Location removed locally · no further retries'.tr),
              if (m.conversationId == 'prototype' ||
                  m.conversationId == 'exercise.local')
                Text('Local exercise only · never transmitted'.tr),
              if (m.incoming)
                Text(
                  'Received on this device'.tr,
                  style: const TextStyle(color: blue),
                )
              else
                for (final item in copies)
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    children: [Text(item.destinationId), status(item, s)],
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
