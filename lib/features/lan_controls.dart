import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../localization/strings.dart';

import 'package:material_ui/material_ui.dart';

import '../communication/adapter.dart';
import '../communication/lan_host.dart';
import '../communication/lan_wire.dart';
import '../services/state.dart';
import '../presentation/components.dart' show gap;
import '../core/theme.dart';

class LanControls extends ConsumerStatefulWidget {
  const LanControls({super.key});
  @override
  ConsumerState<LanControls> createState() => _LanControlsState();
}

class _LanControlsState extends ConsumerState<LanControls> {
  final ip = TextEditingController(),
      port = TextEditingController(text: '8750'),
      name = TextEditingController(),
      code = TextEditingController(),
      listenPort = TextEditingController(text: '8750');
  List<String> addresses = [];
  String? selected, problem;
  bool reveal = false;
  bool busy = false;
  @override
  void initState() {
    super.initState();
    final lan = ref.read(lanProvider);
    name.text = lan.identity;
    ip.text = lan.hostAddress;
    if (lan.hostPort != 0) {
      port.text = lan.hostPort.toString();
    }
  }

  @override
  void dispose() {
    for (final c in [ip, port, name, code, listenPort]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> action(Future<void> Function() run) async {
    if (busy) {
      return;
    }
    setState(() {
      busy = true;
      problem = null;
    });
    try {
      await run();
    } on FormatException catch (e) {
      problem = e.message;
    } catch (_) {
      problem = 'Network operation failed. Check the interface, port, invite and private firewall rules.'
          .tr;
    }
    if (mounted) {
      setState(() {
        busy = false;
      });
    }
  }

  int number(TextEditingController c) {
    final value = int.tryParse(c.text.trim()) ?? 0;
    checkPort(value);
    return value;
  }

  Widget field(
    TextEditingController c,
    String label, {
    bool obscure = false,
    bool enabled = true,
  }) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: TextField(
      controller: c,
      enabled: enabled && !busy,
      obscureText: obscure,
      autocorrect: false,
      enableSuggestions: false,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final lan = ref.watch(lanProvider);
    final host = ref.watch(hostProvider);
    final desktop = Theme.of(context).platform == TargetPlatform.windows;
    final heading = Theme.of(context).textTheme.titleMedium;
    return StreamBuilder<void>(
      stream: host.changes,
      builder: (context, _) => StreamBuilder<ConnectionStatus>(
        stream: lan.statusChanges,
        builder: (context, _) {
          final joined =
              lan.status != ConnectionStatus.disconnected || lan.retrying;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Divider(height: 32),
              Text(
                'DEVELOPMENT ONLY • TLS LAN · trusted host required'.tr,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: amber,
                ),
              ),
              Text(
                'Use fictional data on a trusted, isolated private network. Anyone with the invite can join. IDs bind on first use. Verify people separately. Never forward this port.'
                    .tr,
              ),
              if (problem != null)
                Text(problem!, style: const TextStyle(color: danger)),
              if (desktop && !ref.watch(accessProvider).allowed)
                Text('Unlock operator mode to start a Windows host.'.tr),
              if (desktop) ...[
                gap,
                Text('Windows host'.tr, style: heading),
                if (!host.running) ...[
                  OutlinedButton.icon(
                    onPressed: busy
                        ? null
                        : () => action(() async {
                            addresses = await LanHost.addresses();
                            selected = null;
                          }),
                    icon: const Icon(Icons.refresh),
                    label: Text('List local addresses'.tr),
                  ),
                  if (addresses.isNotEmpty)
                    RadioGroup<String>(
                      groupValue: selected,
                      onChanged: (v) => setState(() => selected = v),
                      child: Column(
                        children: [
                          for (final address in addresses)
                            RadioListTile<String>(
                              value: address,
                              title: Text(address),
                              subtitle: address == '127.0.0.1'
                                  ? Text('This computer only'.tr)
                                  : null,
                            ),
                        ],
                      ),
                    ),
                  field(listenPort, 'Listen port'.tr),
                  gap,
                  FilledButton(
                    onPressed:
                        busy ||
                            selected == null ||
                            !ref.read(accessProvider).allowed
                        ? null
                        : () => action(() async {
                            if (!ref.read(accessProvider).allowed) return;
                            reveal = false;
                            await host.start(selected!, number(listenPort));
                            if (mounted && !joined) {
                              ip.text = host.address;
                              port.text = host.port.toString();
                              code.text = host.invite;
                            }
                          }),
                    child: Text('Start host'.tr),
                  ),
                ] else ...[
                  SelectableText('Host: ${host.address}   Port: ${host.port}'),
                  TextButton(
                    onPressed: () => setState(() => reveal = !reveal),
                    child: Text(
                      reveal ? 'Hide invite' : 'Reveal participant invite'.tr,
                    ),
                  ),
                  if (reveal) SelectableText(host.invite),
                  if (host.events.isNotEmpty)
                    Text(
                      'Latest security event · ${host.events.last.time} · ${host.events.last.action}',
                    ),
                  Text(
                    'Share privately. Stopping the host ends this session.'.tr,
                  ),
                  Text(
                    'Connected clients (${host.clients.length}): ${host.clients.isEmpty ? 'None' : host.clients.join(', ')}',
                  ),
                  if (host.error != null)
                    Text(host.error!, style: const TextStyle(color: amber)),
                  OutlinedButton(
                    onPressed: busy
                        ? null
                        : () => action(() async {
                            if (lan.room == host.room) {
                              await lan.disconnect();
                            }
                            await host.stop();
                            if (mounted) {
                              code.clear();
                            }
                          }),
                    child: Text('Stop host'.tr),
                  ),
                  if (!joined)
                    TextButton(
                      onPressed: () => setState(() {
                        ip.text = host.address;
                        port.text = host.port.toString();
                        code.text = host.invite;
                      }),
                      child: Text('Use this host below'.tr),
                    ),
                ],
              ],
              gap,
              Text('Join as a participant'.tr, style: heading),
              Text(
                'Each participant needs a unique test ID. The host can also join as a client.'
                    .tr,
              ),
              field(ip, 'Private host IPv4'.tr, enabled: !joined),
              field(port, 'Host port'.tr, enabled: !joined),
              field(name, 'Your test ID'.tr, enabled: !joined),
              field(code, 'Host invite'.tr, enabled: !joined, obscure: true),
              gap,
              if (lan.status == ConnectionStatus.connected)
                Text('${'Online IDs'.tr}: ${lan.peers.join(', ')}'),
              if (lan.error != null)
                Text(lan.error!, style: const TextStyle(color: amber)),
              if (joined)
                OutlinedButton(
                  onPressed: () => action(lan.disconnect),
                  child: Text('Disconnect'.tr),
                )
              else
                FilledButton(
                  onPressed: busy
                      ? null
                      : () => action(() async {
                          await ref.read(engineReadyProvider.future);
                          if (mounted) {
                            await lan.join(
                              ip.text.trim(),
                              number(port),
                              name.text.trim(),
                              host.running &&
                                      ref.read(accessProvider).allowed &&
                                      code.text.trim() == host.invite &&
                                      ip.text.trim() == host.address &&
                                      number(port) == host.port
                                  ? host.operatorInvite
                                  : code.text.trim(),
                            );
                          }
                        }),
                  child: Text('Connect'.tr),
                ),
            ],
          );
        },
      ),
    );
  }
}
