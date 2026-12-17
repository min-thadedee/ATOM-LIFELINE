import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../localization/strings.dart';

import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../localization/labels.dart';
import '../services/state.dart';
import '../communication/lan_wire.dart';
import '../communication/adapter.dart';

class ComposeDialog extends ConsumerStatefulWidget {
  const ComposeDialog(this.mode, {super.key});
  final Mode mode;
  @override
  ConsumerState<ComposeDialog> createState() => _ComposeState();
}

class _ComposeState extends ConsumerState<ComposeDialog> {
  final sender = TextEditingController(),
      destination = TextEditingController(),
      body = TextEditingController();
  bool saving = false;
  String? error;
  late final String room;
  @override
  void initState() {
    super.initState();
    final lan = ref.read(lanProvider);
    room = widget.mode == Mode.lan ? lan.room : '';
    if (room.isNotEmpty) {
      sender.text = lan.identity;
    }
  }

  @override
  void dispose() {
    sender.dispose();
    destination.dispose();
    body.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (saving) {
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await ref.read(engineReadyProvider.future);
      if (!mounted) {
        return;
      }
      if (ref.read(preferencesProvider).requireValue.mode != widget.mode) {
        throw StateError('Mode changed'.tr);
      }
      if (room.isNotEmpty) {
        final lan = ref.read(lanProvider);
        if (lan.room != room || lan.identity != sender.text) {
          throw StateError('Session changed'.tr);
        }
        checkParticipant(destination.text.trim());
        if (destination.text.trim() == sender.text) {
          throw FormatException('Choose another participant.'.tr);
        }
      }
      await ref
          .read(engineProvider)
          .submit(
            sender: sender.text.trim(),
            destination: destination.text.trim(),
            conversation: room.isEmpty ? 'prototype' : room,
            content: body.text,
          );
      if (mounted) {
        Navigator.pop(context);
      }
    } on FormatException catch (e) {
      error = '${e.message} Enter a nonblank message up to 4096 UTF-8 bytes.';
    } catch (_) {
      error =
          'Could not confirm queue status. Check history before trying again.'
              .tr;
    }
    if (mounted) {
      setState(() {
        saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Queue test message'.tr),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (room.isEmpty)
            Text(
              '${widget.mode.label.tr} • Local test only. This entry will never transmit. Join a host in Network before composing a LAN message.',
            )
          else
            StreamBuilder<ConnectionStatus>(
              stream: ref.watch(lanProvider).statusChanges,
              builder: (context, _) {
                final lan = ref.read(lanProvider);
                final peers = lan.peers.where((id) => id != lan.identity);
                return Text(
                  'Development LAN · TLS to host. Use fictional data only. Messages wait for both participants in this session for up to 24 hours.\nOnline recipients: ${peers.isEmpty ? 'None' : peers.join(', ')}',
                );
              },
            ),
          TextField(
            controller: sender,
            readOnly: room.isNotEmpty,
            decoration: InputDecoration(labelText: 'Test sender ID'.tr),
          ),
          TextField(
            controller: destination,
            decoration: InputDecoration(labelText: 'Test recipient ID'.tr),
          ),
          TextField(
            controller: body,
            maxLines: 3,
            decoration: InputDecoration(labelText: 'Test message'.tr),
          ),
          if (error != null)
            Semantics(
              liveRegion: true,
              child: Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: saving ? null : () => Navigator.pop(context),
        child: Text('Cancel'.tr),
      ),
      FilledButton(
        onPressed: saving ? null : submit,
        child: Text(room.isEmpty ? 'Queue locally' : 'Queue for LAN'.tr),
      ),
    ],
  );
}
