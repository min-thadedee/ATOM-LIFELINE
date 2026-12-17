import 'hardware_controls.dart';
import 'legal.dart';
import '../localization/strings.dart';

import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../domain/models.dart';
import '../localization/labels.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/state.dart';
import '../presentation/components.dart';
import 'lan_controls.dart';

class PreferencesPage extends ConsumerWidget {
  const PreferencesPage(this.settings, {required this.network, super.key});
  final Preferences settings;
  final bool network;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Future<void> save(Preferences next) async {
      final saved = await ref.read(preferencesProvider.notifier).save(next);
      if (!saved && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not save preferences. Changes apply to this session only.'
                  .tr,
            ),
          ),
        );
      }
    }

    final heading = Theme.of(context).textTheme.titleLarge;
    if (network) {
      return Panel(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Communication mode'.tr, style: heading),
            gap,
            ConnectionStatus(settings.mode),
            gap,
            Text(
              'Changing modes disconnects the LAN client and stops any local host.'
                  .tr,
            ),
            gap,
            RadioGroup<Mode>(
              groupValue: settings.mode,
              onChanged: (mode) {
                if (mode != null) save(settings.copy(mode: mode));
              },
              child: Column(
                children: [
                  for (final mode in Mode.values)
                    RadioListTile<Mode>(
                      value: mode,
                      title: Text(mode.label.tr),
                      subtitle: Text(switch (mode) {
                        Mode.lan => 'Private LAN • Development only'.tr,
                        Mode.simulation =>
                          'Virtual nodes • No radio transmission'.tr,
                        Mode.hardware =>
                          'Meshtastic · Hardware Integration Unverified'.tr,
                      }),
                    ),
                ],
              ),
            ),
            if (settings.mode == Mode.lan) const LanControls(),
            if (settings.mode == Mode.hardware) const HardwareControls(),
            if (settings.mode == Mode.simulation)
              FilledButton(
                onPressed: () =>
                    ref.read(pageProvider.notifier).open(PageId.home),
                child: Text(
                  settings.role == Role.operator
                      ? 'Open operations center'.tr
                      : 'Open simulation dashboard'.tr,
                ),
              ),
          ],
        ),
      );
    }
    return Panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Demonstration role'.tr, style: heading),
          gap,
          Text(
            'Operator mode opens the local operations center. Requires a provisioned operator code for 15 minutes. Use only synthetic records.'
                .tr,
          ),
          RadioGroup<Role>(
            groupValue: settings.role,
            onChanged: (role) async {
              if (role == null || role == settings.role) return;
              final access = ref.read(accessProvider);
              if (role == Role.operator && !access.allowed) {
                String input = '';
                final submit = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: Text('Operator access'.tr),
                    content: TextField(
                      autofocus: true,
                      obscureText: true,
                      autocorrect: false,
                      enableSuggestions: false,
                      maxLength: 44,
                      onChanged: (v) => input = v,
                      decoration: InputDecoration(
                        labelText: 'Provisioned code'.tr,
                      ),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: Text('Cancel'.tr),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: Text('Unlock'.tr),
                      ),
                    ],
                  ),
                );
                if (submit != true || !context.mounted) return;
                final ok = await access.unlock(input);
                input = '';
                if (!context.mounted) {
                  access.revoke();
                  return;
                }
                if (!ok) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Locked. Check provisioning and code, then wait three seconds.'
                            .tr,
                      ),
                    ),
                  );
                  return;
                }
              }
              await save(settings.copy(role: role));
            },
            child: Column(
              children: [
                for (final role in Role.values)
                  RadioListTile<Role>(
                    value: role,
                    title: Text(role.label.tr),
                    subtitle: Text(
                      role == Role.citizen
                          ? 'Messages first'.tr
                          : 'Operations center'.tr,
                    ),
                  ),
              ],
            ),
          ),
          const Divider(),
          SwitchListTile(
            title: Text('Larger text'.tr),
            subtitle: Text('Increase text size by 20%'.tr),
            value: settings.large,
            onChanged: (v) => save(settings.copy(large: v)),
          ),
          ListTile(
            title: Text('Language'.tr),
            subtitle: Text(
              'Interface language. Records and IDs are not translated.'.tr,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<Language>(
              key: const Key('language'),
              showSelectedIcon: false,
              segments: [
                for (final l in Language.values)
                  ButtonSegment(
                    value: l,
                    label: Text(
                      l.label,
                      locale: Locale(l.code),
                      style: l == Language.my
                          ? const TextStyle(fontFamily: myanmarFont)
                          : null,
                    ),
                  ),
              ],
              selected: {settings.language},
              onSelectionChanged: (v) =>
                  save(settings.copy(language: v.single)),
            ),
          ),
          const SizedBox(height: 8),
          ListTile(
            title: Text('Communication mode'.tr),
            subtitle: Text(settings.mode.label.tr),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => ref.read(pageProvider.notifier).open(PageId.network),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.gavel_outlined),
            title: Text('Terms of use'.tr),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => LegalPage.open(context, LegalDocument.terms),
          ),
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: Text('Privacy notice'.tr),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => LegalPage.open(context, LegalDocument.privacy),
          ),
          const Divider(),
          TextButton.icon(
            icon: const Icon(Icons.restore),
            label: Text('Reset preferences'.tr),
            onPressed: () async {
              if (await confirm(
                    context,
                    'Reset preferences?'.tr,
                    'Restore Citizen, Local Network and standard text size.'.tr,
                    'Reset'.tr,
                  ) &&
                  context.mounted) {
                await save(Preferences(language: settings.language));
              }
            },
          ),
        ],
      ),
    );
  }
}
