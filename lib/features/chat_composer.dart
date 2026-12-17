import 'dart:convert';

import '../localization/strings.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../localization/labels.dart';
import '../services/state.dart';

typedef Session = ({Mode mode, String room, String me, Set<String> peers});

class ChatComposer extends ConsumerStatefulWidget {
  const ChatComposer(
    this.session, {
    this.reply,
    this.announcementOnly = false,
    super.key,
  });
  final Session session;
  final Chat? reply;
  final bool announcementOnly;
  @override
  ConsumerState<ChatComposer> createState() => _Composer();
}

class _Composer extends ConsumerState<ChatComposer> {
  late ChatKind kind = widget.announcementOnly
      ? ChatKind.announcement
      : ChatKind.direct;
  String manual = '', title = '', body = '', lat = '', lon = '', error = '';
  bool emergency = false, attach = false, consent = false, busy = false;
  int limit = 1024;
  final selected = <String>{};
  Session get session => widget.session;
  Set<String> get recipients =>
      widget.reply?.members.where((id) => id != session.me).toSet() ??
      {
        ...selected,
        ...manual.split(RegExp(r'[,\s]+')).where((id) => id.isNotEmpty),
      };
  Future<void> send() async {
    final s = session;
    setState(() {
      busy = true;
      error = '';
    });
    try {
      final sim = ref.read(simulationProvider);
      final lan = ref.read(lanProvider);
      if (s.mode == Mode.simulation
          ? sim.graph.scenario.conversation != s.room
          : lan.room != s.room || lan.identity != s.me) {
        throw StateError('Changed session'.tr);
      }
      if (recipients.isEmpty || recipients.contains(s.me)) {
        throw FormatException('Choose another participant'.tr);
      }
      final base =
          widget.reply ??
          Chat(kind, [
            s.me,
            ...recipients,
          ], title: kind == ChatKind.direct ? '' : title.trim());
      Coordinates? point;
      if (attach) {
        if (!consent) throw FormatException('Confirm location sharing'.tr);
        point = (
          latitude: double.tryParse(lat) ?? double.nan,
          longitude: double.tryParse(lon) ?? double.nan,
        );
      }
      await ref
          .read(engineProvider)
          .sendChat(
            mode: s.mode,
            sender: s.me,
            room: s.room,
            chat: base.next(point),
            text: body,
            limit: limit,
            priority: emergency ? Priority.emergency : Priority.normal,
          );
      if (mounted) Navigator.pop(context, base.key(s.room, s.me, s.me));
    } on FormatException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Could not queue. Check the session and local storage.'.tr;
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final bytes = utf8.encode(body).length;
    final s = session;
    return AlertDialog(
      insetPadding: const EdgeInsets.all(12),
      title: Text('${s.mode.label.tr} · ${s.me}'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: AbsorbPointer(
            absorbing: busy,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  s.mode == Mode.lan
                      ? 'Development LAN · TLS to host · synthetic data only'.tr
                      : 'Simulation Mode · virtual recipients only'.tr,
                ),
                if (widget.reply == null) ...[
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final k in ChatKind.values.where(
                        (k) =>
                            !widget.announcementOnly ||
                            k == ChatKind.announcement,
                      ))
                        ChoiceChip(
                          label: Text(
                            [
                              'Direct'.tr,
                              'Group'.tr,
                              'Community announcement'.tr,
                            ][k.index],
                          ),
                          selected: kind == k,
                          onSelected: (_) => setState(() {
                            if (kind == ChatKind.direct ||
                                k == ChatKind.direct) {
                              title = '';
                            }
                            kind = k;
                            selected.clear();
                            consent = false;
                          }),
                        ),
                    ],
                  ),
                  if (kind != ChatKind.direct) ...[
                    Text(
                      kind == ChatKind.group
                          ? 'Choose at least two recipients. All members see the roster and can reply.'
                                .tr
                          : 'One-way bulletin to selected members. Everyone sees the roster.'
                                .tr,
                    ),
                    TextField(
                      key: const ValueKey('title'),
                      decoration: InputDecoration(
                        labelText: 'Conversation title'.tr,
                      ),
                      maxLength: 64,
                      onChanged: (v) => title = v,
                    ),
                  ],
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final id in s.peers.where((v) => v != s.me))
                        FilterChip(
                          label: Text(id),
                          selected: selected.contains(id),
                          onSelected: (v) => setState(() {
                            consent = false;
                            if (kind == ChatKind.direct) selected.clear();
                            if (v) {
                              selected.add(id);
                            } else {
                              selected.remove(id);
                            }
                          }),
                        ),
                    ],
                  ),
                  if (s.mode == Mode.lan)
                    TextField(
                      decoration: InputDecoration(
                        labelText: 'Other IDs (comma-separated)'.tr,
                        helperText: 'Offline recipients stay queued'.tr,
                      ),
                      onChanged: (v) => setState(() {
                        manual = v;
                        consent = false;
                      }),
                    ),
                ],
                Text(
                  'To: ${recipients.join(', ')}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                TextField(
                  key: const ValueKey('body'),
                  minLines: 2,
                  maxLines: 4,
                  decoration: InputDecoration(
                    labelText: 'Message'.tr,
                    counterText: '$bytes / $limit bytes',
                  ),
                  onChanged: (v) => setState(() => body = v),
                ),
                DropdownButton<int>(
                  value: limit,
                  isExpanded: true,
                  items: [
                    for (final n in [256, 512, 1024, 2048, 4096])
                      DropdownMenuItem(
                        value: n,
                        child: Text('Limit · $n bytes'),
                      ),
                  ],
                  onChanged: (v) => setState(() => limit = v!),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Emergency priority'.tr),
                  subtitle: Text('Does not contact responders'.tr),
                  value: emergency,
                  onChanged: (v) => setState(() => emergency = v!),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Attach location'.tr),
                  value: attach,
                  onChanged: (v) => setState(() {
                    attach = v!;
                    lat = '';
                    lon = '';
                    consent = false;
                  }),
                ),
                if (attach) ...[
                  TextField(
                    decoration: InputDecoration(labelText: 'Test latitude'.tr),
                    onChanged: (v) => setState(() {
                      lat = v;
                      consent = false;
                    }),
                  ),
                  TextField(
                    decoration: InputDecoration(labelText: 'Test longitude'.tr),
                    onChanged: (v) => setState(() {
                      lon = v;
                      consent = false;
                    }),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Manual preview · $lat, $lon\nShare these coordinates with ${recipients.join(', ')} for this message',
                    ),
                    value: consent,
                    onChanged: (v) => setState(() => consent = v!),
                  ),
                ],
                if (error.isNotEmpty)
                  Text(
                    error,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        if (error.isNotEmpty)
          Text(
            error,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context),
          child: Text('Cancel'.tr),
        ),
        FilledButton(
          onPressed:
              busy || body.trim().isEmpty || bytes > limit || attach && !consent
              ? null
              : send,
          child: Text('Send'.tr),
        ),
      ],
    );
  }
}
