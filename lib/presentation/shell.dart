import '../features/citizen_map.dart';
import '../localization/strings.dart';
import '../services/operations.dart';
import '../features/operations.dart';
import '../features/sos.dart';
import '../features/incidents.dart';

import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../domain/models.dart';
import '../localization/labels.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/state.dart';
import 'components.dart';

import '../features/dashboard.dart';
import '../features/messaging.dart';
import '../features/preferences.dart';
import '../features/simulation_dashboard.dart';

extension on PageId {
  IconData get icon => [
    Icons.dashboard_outlined,
    Icons.forum_outlined,
    Icons.crisis_alert,
    Icons.assignment_outlined,
    Icons.map_outlined,
    Icons.cell_tower,
    Icons.settings_outlined,
  ][index];
}

class Shell extends ConsumerWidget {
  const Shell(this.settings, {super.key});
  final Preferences settings;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = ref.watch(pageProvider);
    final operatorView = settings.role == Role.operator;
    String nav(PageId p) => operatorView
        ? switch (p) {
            PageId.messages => 'Announcements'.tr,
            PageId.map => 'Incident map'.tr,
            _ => p.label,
          }
        : p.label;
    final simulated = settings.mode == Mode.simulation;

    final open = ref.read(pageProvider.notifier).open;
    final desktop = Theme.of(context).platform == TargetPlatform.windows;
    final width = MediaQuery.sizeOf(context).width;
    final sidebar = desktop && width >= 540;
    final expanded =
        width >= 960 && MediaQuery.textScalerOf(context).scale(14) < 19;
    final title = operatorView && page != PageId.home
        ? nav(page)
        : !operatorView && simulated && page == PageId.home
        ? 'Simulation dashboard'.tr
        : page == PageId.home
        ? (settings.role == Role.citizen
              ? 'Home dashboard'.tr
              : 'Operations dashboard'.tr)
        : page.label;
    final content = switch (page) {
      PageId.home when simulated && !operatorView =>
        const SimulationDashboard(),
      PageId.map when operatorView =>
        ref
            .watch(activityProvider(settings.mode))
            .when(
              data: (a) => OperationsCenter(
                Operations(a),
                settings.mode,
                page,
                key: ValueKey((page, settings.mode)),
              ),
              loading: () => const LoadingState(),
              error: (_, _) => Text('Local records unavailable'.tr),
            ),
      PageId.home || PageId.messages || PageId.incidents =>
        ref
            .watch(activityProvider(settings.mode))
            .when(
              data: (raw) {
                if (operatorView) {
                  return OperationsCenter(
                    Operations(raw),
                    settings.mode,
                    page,
                    key: ValueKey((page, settings.mode)),
                  );
                }
                final activity = citizenView(raw);
                return switch (page) {
                  PageId.home => Dashboard(settings, activity, open),
                  PageId.messages => Messaging(
                    settings.mode,
                    activity.messages,
                    key: ValueKey(settings.mode),
                  ),
                  _ => IncidentBoard(activity),
                };
              },
              loading: () => const LoadingState(),
              error: (_, _) => ErrorNotice(
                'Local records could not be loaded. No data was reset.'.tr,
                () {
                  ref.invalidate(repositoryProvider);
                },
              ),
            ),
      PageId.map =>
        ref
            .watch(activityProvider(settings.mode))
            .when(
              data: (a) =>
                  CitizenMap(citizenView(a), key: ValueKey(settings.mode)),
              loading: () => const LoadingState(),
              error: (_, _) => Text('Local records unavailable'.tr),
            ),
      PageId.sos => SosPage(settings.mode, key: ValueKey(settings.mode)),
      PageId.settings || PageId.network => PreferencesPage(
        settings,
        network: page == PageId.network,
      ),
    };
    return PopScope(
      canPop: page == PageId.home,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) open(PageId.home);
      },
      child: Scaffold(
        bottomNavigationBar: sidebar ? null : _Bottom(page, open),
        body: SafeArea(
          child: Column(
            children: [
              if (simulated) const SimulationIndicator(),
              Expanded(
                child: Row(
                  children: [
                    if (sidebar)
                      Container(
                        width: expanded ? 238 : 80,
                        color: navy,
                        child: ListView(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 24,
                          ),
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.cell_tower,
                                  color: Colors.white,
                                  size: 30,
                                ),
                                if (expanded)
                                  const Flexible(
                                    child: Text(
                                      ' LifeLine',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 32),
                            for (final p in PageId.values)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Tooltip(
                                  message: nav(p),
                                  child: Material(
                                    color: p == PageId.sos
                                        ? danger
                                        : page == p
                                        ? navyRaised
                                        : navy,
                                    borderRadius: corner,
                                    child: ListTile(
                                      minTileHeight: 56,
                                      selected: page == p,
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                            horizontal: 14,
                                          ),
                                      textColor: Colors.white,
                                      iconColor: Colors.white,
                                      selectedColor: Colors.white,
                                      title: expanded
                                          ? Text(nav(p))
                                          : Center(
                                              child: Icon(
                                                p.icon,
                                                semanticLabel: nav(p),
                                              ),
                                            ),
                                      leading: expanded ? Icon(p.icon) : null,
                                      onTap: () => open(p),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    Expanded(
                      child: page == PageId.messages && !operatorView
                          ? content
                          : ListView(
                              key: ValueKey(page),
                              padding: EdgeInsets.all(width >= 800 ? 28 : 16),
                              children: [
                                Center(
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 1200,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        if (!sidebar)
                                          const Text(
                                            'LifeLine',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 1.5,
                                              fontSize: 13,
                                              color: muted,
                                            ),
                                          ),
                                        Wrap(
                                          alignment: WrapAlignment.spaceBetween,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          children: [
                                            Semantics(
                                              header: true,
                                              child: Text(
                                                title,
                                                style: const TextStyle(
                                                  fontSize: 26,
                                                  fontWeight: FontWeight.w700,
                                                  color: ink,
                                                ),
                                              ),
                                            ),
                                            TextButton.icon(
                                              onPressed: () =>
                                                  open(PageId.settings),
                                              icon: const Icon(
                                                Icons.person_outline,
                                              ),
                                              label: Text(
                                                '${'Demo'.tr} • ${settings.role.label}',
                                              ),
                                            ),
                                          ],
                                        ),
                                        gap,
                                        content,
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Bottom extends StatelessWidget {
  const _Bottom(this.page, this.open);
  final PageId page;
  final ValueChanged<PageId> open;
  @override
  Widget build(BuildContext context) {
    const direct = [PageId.home, PageId.messages, PageId.sos, PageId.incidents];
    void more() => showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (sheet) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final p in PageId.values.skip(4))
              ListTile(
                leading: Icon(p.icon),
                title: Text(p.label),
                selected: p == page,
                onTap: () {
                  Navigator.pop(sheet);
                  open(p);
                },
              ),
          ],
        ),
      ),
    );
    return Material(
      color: surface,
      shape: const Border(top: BorderSide(color: line)),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            for (final p in [...direct, null])
              Expanded(
                child: Semantics(
                  selected: p == page || (p == null && !direct.contains(page)),
                  child: IconButton(
                    tooltip: p?.label ?? 'More'.tr,
                    style: IconButton.styleFrom(
                      minimumSize: const Size(48, 64),
                      shape: RoundedRectangleBorder(borderRadius: corner),
                      foregroundColor: p == PageId.sos
                          ? surface
                          : p == page || p == null && !direct.contains(page)
                          ? blue
                          : muted,
                      backgroundColor: p == PageId.sos ? danger : null,
                    ),
                    onPressed: p == null ? more : () => open(p),
                    icon: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          p == PageId.sos
                              ? Icons.sos
                              : p?.icon ?? Icons.more_horiz,
                          size: 24,
                        ),
                        const SizedBox(height: 2),
                        ExcludeSemantics(
                          child: Text(
                            p == PageId.sos ? 'SOS' : p?.label ?? 'More'.tr,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: p == page
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
