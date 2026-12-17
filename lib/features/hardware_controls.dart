import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../localization/strings.dart';

import 'package:material_ui/material_ui.dart';

import '../communication/adapter.dart' as link;
import '../communication/mesh/link.dart';
import '../domain/models.dart';
import '../presentation/components.dart';
import '../services/state.dart';

class HardwareControls extends ConsumerStatefulWidget {
  const HardwareControls({super.key});
  @override
  ConsumerState<HardwareControls> createState() => _Controls();
}

class _Controls extends ConsumerState<HardwareControls> {
  List<RadioDevice> devices = [];
  String? notice;
  bool busy = false;
  Future<void> run(Future<void> Function() work) async {
    setState(() {
      busy = true;
      notice = null;
    });
    try {
      await work();
    } catch (e) {
      notice = switch (e) {
        LinkFault.permission =>
          'Bluetooth permission denied. Check system settings.'.tr,
        LinkFault.disabled => 'Enable Bluetooth and try again.'.tr,
        LinkFault.unsupported =>
          'Required BLE service or characteristics unavailable.'.tr,
        _ =>
          'Device check failed. Verify the selected interface, pairing, drivers and client API availability.'
              .tr,
      };
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final adapter = ref.watch(meshProvider);
    final serial = adapter.link?.kind == LinkKind.windowsSerial;
    return StreamBuilder<link.ConnectionStatus>(
      stream: adapter.statusChanges,
      builder: (_, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Hardware Integration Unverified'.tr,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          Text(
            serial
                ? 'USB serial · Only select a known Meshtastic COM port. Other serial devices can appear here.'
                      .tr
                : 'Bluetooth LE · Nearby device access required. Older Android versions may require location permission for scanning.'
                      .tr,
          ),
          Text(
            'Connection check only. Requests device configuration. No app messages or SOS will be sent over radio.'
                .tr,
          ),
          if (adapter.fault == LinkFault.disconnected)
            Text('Device disconnected. Check the link and reconnect.'.tr),
          if (notice != null) Text(notice!),
          if (busy)
            const LinearProgressIndicator()
          else if (adapter.status == link.ConnectionStatus.connected)
            OutlinedButton(
              onPressed: () => run(adapter.disconnect),
              child: Text('Disconnect device'.tr),
            )
          else if (adapter.link != null) ...[
            OutlinedButton(
              onPressed: () => run(() async {
                devices = [];
                devices = await adapter.discover();
                if (devices.isEmpty) notice = 'No candidate devices found.'.tr;
              }),
              child: Text(
                serial ? 'List serial ports' : 'Scan for Meshtastic devices'.tr,
              ),
            ),
            for (final device in devices)
              ListTile(
                title: Text(device.label.tr),
                trailing: Icon(serial ? Icons.usb : Icons.bluetooth),
                onTap: () async {
                  final approved = await confirm(
                    context,
                    'Check ${device.label.tr}?',
                    'Only continue with a Meshtastic device you control. This opens the interface and requests the configuration. Close other clients first.'
                        .tr,
                    'Check device'.tr,
                  );
                  if (approved &&
                      mounted &&
                      ref.read(preferencesProvider).requireValue.mode ==
                          Mode.hardware) {
                    await run(() => adapter.attach(device));
                  }
                },
              ),
          ] else
            Text('No platform interface available.'.tr),
        ],
      ),
    );
  }
}
