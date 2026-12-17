import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../localization/strings.dart';

import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../services/state.dart';
import '../presentation/components.dart';

class ForgetLocation extends ConsumerWidget {
  const ForgetLocation(this.message, {super.key});
  final EmergencyMessage message;
  @override
  Widget build(BuildContext context, WidgetRef ref) => TextButton.icon(
    icon: const Icon(Icons.location_off_outlined),
    label: Text('Delete local location'.tr),
    onPressed: () async {
      if (!await confirm(
            context,
            'Remove stored location?'.tr,
            'This clears coordinates and structured directions from this local message and its recipient copies. It stops pending local sends of this message. It cannot recall transmitted data or remove text in notes or descriptions.'
                .tr,
            'Delete location'.tr,
          ) ||
          !context.mounted) {
        return;
      }
      try {
        await ref.read(engineProvider).forgetLocation(message);
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Could not delete. Check role and storage.'.tr),
            ),
          );
        }
      }
    },
  );
}
