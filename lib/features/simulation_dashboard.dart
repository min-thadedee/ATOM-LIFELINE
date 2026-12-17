import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../localization/strings.dart';

import 'package:material_ui/material_ui.dart';

import '../communication/adapter.dart' as link;
import '../communication/simulation_adapter.dart';
import '../communication/simulation_graph.dart';
import '../core/theme.dart';
import '../domain/models.dart';
import '../presentation/components.dart';
import '../services/state.dart';

class SimulationDashboard extends ConsumerStatefulWidget {
  const SimulationDashboard({super.key});
  @override
  ConsumerState<SimulationDashboard> createState() => _SimulationState();
}

class _SimulationState extends ConsumerState<SimulationDashboard> {
  int? selectedSeed;
  bool busy = false;
  Future<void> run(Future<void> Function() action) async {
    if (busy) {
      return;
    }
    setState(() => busy = true);
    try {
      await action();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Simulation action failed. Check the event log and local storage.'
                  .tr,
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Future<void> reset(SimulationAdapter sim, Scenario scenario, int seed) async {
    if (sim.graph.outcomes.isNotEmpty || sim.graph.tick > 0) {
      if (!await confirm(
            context,
            'Reset simulation?'.tr,
            'End pending simulated messages and close simulated incidents. History is retained.'
                .tr,
            'Reset'.tr,
          ) ||
          !mounted) {
        return;
      }
    }
    await sim.reset(scenario, seed);
    if (mounted) {
      setState(() => selectedSeed = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sim = ref.watch(simulationProvider);
    if (ref.watch(engineReadyProvider).isLoading) {
      return const LoadingState();
    }
    final title = Theme.of(context).textTheme.titleLarge;
    return StreamBuilder<void>(
      stream: sim.changes,
      builder: (context, _) {
        final graph = sim.graph;
        final seed = selectedSeed ?? graph.seed;
        final enabled = !busy && sim.status == link.ConnectionStatus.connected;
        final active = graph.route('citizen', 'eoc') != null;
        final events = graph.events.reversed.take(40);
        final controls = Panel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Virtual LoRa network'.tr, style: title),
              Text(
                'Synthetic exercise only. No radio transmission, coverage estimate or measured performance.'
                    .tr,
                style: const TextStyle(color: muted),
              ),
              gap,
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final scenario in Scenario.values)
                    ChoiceChip(
                      label: Text(scenario.label.tr),
                      selected: scenario == graph.scenario,
                      onSelected: enabled
                          ? (v) {
                              if (v) {
                                run(() => reset(sim, scenario, graph.seed));
                              }
                            }
                          : null,
                    ),
                ],
              ),
              gap,
              Text(
                graph.scenario.request,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: !enabled
                    ? null
                    : () => run(() async {
                        await ref
                            .read(engineProvider)
                            .submit(
                              sender: 'citizen',
                              destination: 'eoc',
                              conversation: graph.scenario.conversation,
                              type: MessageType.sos,
                              priority: Priority.emergency,
                              content: '[Simulation] ${graph.scenario.request}',
                              ttl: const Duration(hours: 24),
                            );
                      }),
                icon: const Icon(Icons.crisis_alert),
                label: Text('Submit simulated emergency'.tr),
              ),
              gap,
              Wrap(
                spacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Tick ${graph.tick}  •  ${graph.pending} ${'queued'.tr}',
                  ),
                  TextButton.icon(
                    onPressed: enabled ? () => sim.play(!sim.playing) : null,
                    icon: Icon(sim.playing ? Icons.pause : Icons.play_arrow),
                    label: Text(sim.playing ? 'Pause' : 'Play'.tr),
                  ),
                  TextButton(
                    onPressed: enabled
                        ? () => run(() async {
                            sim.play(false);
                            await sim.step();
                          })
                        : null,
                    child: Text('Step'.tr),
                  ),
                  TextButton(
                    onPressed: enabled
                        ? () =>
                              run(() => reset(sim, graph.scenario, graph.seed))
                        : null,
                    child: Text('Reset run'.tr),
                  ),
                ],
              ),
              if (sim.error != null)
                Text(sim.error!, style: const TextStyle(color: danger)),
            ],
          ),
        );
        final topology = Panel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Network topology'.tr, style: title),
              Text(
                active
                    ? 'Virtual path available'.tr
                    : 'Partitioned • Queues retained'.tr,
                style: TextStyle(
                  color: active ? blue : amber,
                  fontWeight: FontWeight.bold,
                ),
              ),
              gap,
              LayoutBuilder(
                builder: (context, box) {
                  final wide =
                      box.maxWidth > 700 &&
                      MediaQuery.textScalerOf(context).scale(14) < 19;
                  final parts = <Widget>[];
                  for (final node in graph.nodes.values) {
                    if (parts.isNotEmpty) {
                      final edge = graph.links[(parts.length - 1) ~/ 2];
                      final connected =
                          edge.enabled &&
                          graph.nodes[edge.a]!.available &&
                          graph.nodes[edge.b]!.available;
                      parts.add(
                        Padding(
                          padding: const EdgeInsets.all(6),
                          child: Icon(
                            !connected
                                ? Icons.link_off
                                : wide
                                ? Icons.sync_alt
                                : Icons.swap_vert,
                            color: connected ? blue : amber,
                            semanticLabel: connected
                                ? 'Connected virtual link'.tr
                                : 'Unavailable virtual link'.tr,
                          ),
                        ),
                      );
                    }
                    final card = Material(
                      color: node.available ? surface : cautionFill,
                      shape: RoundedRectangleBorder(
                        borderRadius: corner,
                        side: BorderSide(
                          color: node.available ? line : cautionFill,
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(switch (node.role) {
                              NodeRole.citizen => Icons.phone_android,
                              NodeRole.relay => Icons.cell_tower,
                              NodeRole.operations => Icons.business,
                            }, color: navy),
                            Text(
                              node.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              '${node.id}  •  ${node.battery}% ${'battery'.tr}',
                            ),
                            Text('${node.queued} ${'queued'.tr}'),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                node.battery == 0
                                    ? 'Battery empty'.tr
                                    : node.online
                                    ? 'Online'.tr
                                    : 'Offline'.tr,
                              ),
                              value: node.online,
                              onChanged: enabled
                                  ? (v) {
                                      graph.setOnline(node.id, v);
                                      sim.changed();
                                    }
                                  : null,
                            ),
                          ],
                        ),
                      ),
                    );
                    parts.add(wide ? Expanded(child: card) : card);
                  }
                  return wide
                      ? Row(children: parts)
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: parts,
                        );
                },
              ),
              gap,
              OutlinedButton(
                onPressed: enabled
                    ? () {
                        final online = graph.nodes['relay']!.online;
                        graph.setOnline(
                          'relay',
                          !online,
                          restoreAfter: online ? 8 : null,
                        );
                        sim.changed();
                      }
                    : null,
                child: Text(
                  graph.nodes['relay']!.online
                      ? 'Disconnect relay for 8 ticks'.tr
                      : 'Restore relay now'.tr,
                ),
              ),
              if (graph.restoreAt != null)
                Text('Relay reconnects at tick ${graph.restoreAt}.'),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text('Configure simulation'.tr),
                subtitle: Text(
                  'Seed ${graph.seed} • Lifetime ${sim.lifetime} ticks',
                ),
                children: [
                  _slider(
                    'Lifetime for new messages'.tr,
                    sim.lifetime,
                    1,
                    120,
                    (v) {
                      sim.lifetime = v;
                      sim.changed();
                    },
                  ),
                  _slider(
                    'Seed for next run'.tr,
                    seed,
                    1,
                    100,
                    (v) => setState(() => selectedSeed = v),
                  ),
                  TextButton(
                    onPressed: enabled
                        ? () => run(() => reset(sim, graph.scenario, seed))
                        : null,
                    child: Text('Restart with seed $seed'),
                  ),
                  for (final node in graph.nodes.values)
                    _slider('${node.name} battery (%)', node.battery, 0, 100, (
                      v,
                    ) {
                      node.battery = v;
                      sim.changed();
                    }),
                  for (final edge in graph.links) ...[
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('${edge.a} ↔ ${edge.b}'),
                      value: edge.enabled,
                      onChanged: (v) {
                        edge.enabled = v;
                        sim.changed();
                      },
                    ),
                    _slider('Delay in ticks'.tr, edge.delay, 1, 10, (v) {
                      edge.delay = v;
                      sim.changed();
                    }),
                    _slider('Packet loss (%)'.tr, edge.loss, 0, 100, (v) {
                      edge.loss = v;
                      sim.changed();
                    }),
                    _slider('Duplicates (%)'.tr, edge.duplicates, 0, 100, (v) {
                      edge.duplicates = v;
                      sim.changed();
                    }),
                  ],
                ],
              ),
            ],
          ),
        );
        final outcomes = Panel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Delivery outcomes'.tr, style: title),
              gap,
              if (graph.outcomes.isEmpty)
                Text('Submit a simulated emergency to begin.'.tr),
              for (final entry in graph.outcomes.entries.toList().reversed.take(
                10,
              ))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    '${entry.key.substring(0, 8)}  •  ${entry.value}',
                  ),
                ),
              TextButton(
                onPressed: () =>
                    ref.read(pageProvider.notifier).open(PageId.messages),
                child: Text('Simulation history'.tr),
              ),
            ],
          ),
        );
        final log = Panel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Simulation event log'.tr, style: title),
              gap,
              if (events.isEmpty) Text('No events in this run.'.tr),
              for (final e in events)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    'T+${e.tick}   ${e.message?.id.substring(0, 8) ?? e.node}  •  ${e.text}',
                  ),
                ),
            ],
          ),
        );
        return LayoutBuilder(
          builder: (context, box) => Column(
            children: [
              EmergencyButton(
                () => ref.read(pageProvider.notifier).open(PageId.sos),
              ),
              TextButton(
                onPressed: () =>
                    ref.read(pageProvider.notifier).open(PageId.incidents),
                child: Text(
                  'Incidents · ${ref.watch(activityProvider(Mode.simulation)).asData?.value.active.length ?? "…"} active',
                ),
              ),
              controls,
              gap,
              topology,
              gap,
              if (box.maxWidth >= 760)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: outcomes),
                    const SizedBox(width: 16),
                    Expanded(child: log),
                  ],
                )
              else ...[
                outcomes,
                gap,
                log,
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _slider(
    String label,
    int value,
    int min,
    int max,
    ValueChanged<int> update,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('$label  •  $value'),
      Slider(
        value: value.toDouble(),
        min: min.toDouble(),
        max: max.toDouble(),
        divisions: max - min,
        label: '$value',
        onChanged: (v) => update(v.round()),
      ),
    ],
  );
}
