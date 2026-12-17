import '../services/location_service.dart';
import '../localization/strings.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../domain/models.dart';
import '../localization/labels.dart';
import '../presentation/components.dart';
import '../services/state.dart';

const prototypeNotice =
    'Exercise only. LifeLine is not a verified emergency dispatch service. No emergency services are contacted. An app acknowledgement does not confirm rescue or dispatch.';

class SosPage extends ConsumerStatefulWidget {
  const SosPage(this.mode, {super.key});
  final Mode mode;
  @override
  ConsumerState<SosPage> createState() => _SosState();
}

class _SosState extends ConsumerState<SosPage> {
  EmergencyCategory? category;
  Urgency urgency = Urgency.urgent;
  String description = '',
      people = '',
      place = '',
      lat = '',
      lon = '',
      recipient = '',
      error = '';
  bool consent = false, busy = false, locating = false;
  LocationFix? fix;
  int generation = 0;
  Future<void> acquire(bool cached) async {
    final token = ++generation;
    setState(() {
      locating = true;
      consent = false;
      error = '';
      fix = null;
      lat = '';
      lon = '';
    });
    try {
      final reading = await ref.read(locationProvider).read(cached: cached);
      if (mounted && generation == token) {
        setState(() => fix = reading);
      }
    } on FormatException catch (e) {
      if (mounted && generation == token) {
        setState(() => error = e.message);
      }
    } finally {
      if (mounted && generation == token) {
        setState(() => locating = false);
      }
    }
  }

  void clearPosition() => setState(() {
    generation++;
    fix = null;
    lat = '';
    lon = '';
    consent = false;
    locating = false;
    error = '';
  });

  bool get location =>
      fix != null || [place, lat, lon].any((v) => v.trim().isNotEmpty);
  bool get virtual => widget.mode == Mode.simulation;
  Future<void> submit() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = '';
    });
    try {
      final lan = ref.read(lanProvider);
      final sim = ref.read(simulationProvider);
      final local = !virtual && lan.room.isEmpty;
      final sender = virtual
          ? 'citizen'
          : local
          ? 'demo-citizen'
          : lan.identity;
      final destination = virtual
          ? 'eoc'
          : local
          ? 'local-record'
          : recipient.trim();
      final room = virtual
          ? sim.graph.scenario.conversation
          : local
          ? 'exercise.local'
          : lan.room;
      if (!RegExp(r'^[a-zA-Z0-9_-]{1,32}$').hasMatch(destination) ||
          destination == sender) {
        throw FormatException('Enter a different test participant ID.'.tr);
      }
      if (category == null || description.trim().isEmpty) {
        throw FormatException(
          'Select a category and add a short description.'.tr,
        );
      }
      final request = Sos(
        category!,
        urgency,
        people: people.trim().isEmpty ? null : int.tryParse(people.trim()) ?? 0,
        place: place.trim(),
        locationConsent: consent,
        info: fix?.info,
        point:
            fix?.point ??
            (lat.trim().isEmpty && lon.trim().isEmpty
                ? null
                : (
                    latitude: double.tryParse(lat) ?? double.nan,
                    longitude: double.tryParse(lon) ?? double.nan,
                  )),
      );
      final action = local ? 'Save locally' : 'Submit test SOS'.tr;
      if (!await confirm(
            context,
            'Confirm test SOS'.tr,
            '${request.summary}\n$sender → $destination\n${local
                ? "Local only. This will never transmit."
                : virtual
                ? "Simulation only."
                : "Development LAN · TLS to host. Offline delivery may be delayed."}\n${location ? request.location : "No location included."}\nNo emergency services will be contacted.',
            action,
          ) ||
          !mounted) {
        return;
      }
      if ((virtual
              ? sim.graph.scenario.conversation != room
              : local
              ? lan.room.isNotEmpty
              : lan.room != room || lan.identity != sender) ||
          ref.read(preferencesProvider).requireValue.mode != widget.mode) {
        throw FormatException('Session changed. Review your request again.'.tr);
      }
      await ref
          .read(engineProvider)
          .submitSos(
            mode: widget.mode,
            sender: sender,
            destination: destination,
            room: room,
            description: description.trim(),
            request: request,
          );
      if (mounted) ref.read(pageProvider.notifier).open(PageId.incidents);
    } on FormatException catch (e) {
      error = e.message;
    } catch (_) {
      error =
          'Could not confirm local storage. Check Incidents before retrying.'
              .tr;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget field(
    String name,
    ValueChanged<String> change, {
    int? max,
    bool geographic = false,
  }) => TextField(
    key: ValueKey(name),
    decoration: InputDecoration(labelText: name),
    maxLength: max,
    onChanged: (value) => setState(() {
      change(value);
      if (geographic) consent = false;
    }),
  );
  @override
  Widget build(BuildContext context) {
    final lan = ref.watch(lanProvider);
    if (widget.mode == Mode.hardware) {
      return Panel(
        Text(
          'Hardware Integration Unverified. Choose Simulation or Local Network for a test SOS.'
              .tr,
        ),
      );
    }
    return StreamBuilder(
      stream: lan.statusChanges,
      builder: (context, _) {
        final local = !virtual && lan.room.isEmpty;
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 650),
            child: Panel(
              AbsorbPointer(
                absorbing: busy,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      prototypeNotice.tr,
                      style: const TextStyle(
                        color: danger,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    gap,
                    ConnectionStatus(widget.mode),
                    Text(
                      virtual
                          ? 'Simulation · citizen → eoc'.tr
                          : local
                          ? 'Local exercise · demo-citizen. Saved only on this device. Join a host in Network before composing to transmit.'
                                .tr
                          : '${widget.mode.label.tr} · ${lan.identity} · TLS to host',
                    ),
                    Text(
                      'Use synthetic details for testing. GPS is optional.'.tr,
                    ),
                    if (!local && !virtual) ...[
                      field(
                        'Recipient test ID'.tr,
                        (v) => recipient = v,
                        max: 32,
                        geographic: true,
                      ),
                      Text(
                        '${'Online'.tr}: ${lan.peers.where((id) => id != lan.identity).join(", ")}',
                      ),
                    ],
                    gap,
                    DropdownButtonFormField<EmergencyCategory>(
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'Emergency category'.tr,
                      ),
                      items: [
                        for (final c in EmergencyCategory.values)
                          DropdownMenuItem(value: c, child: Text(c.label.tr)),
                      ],
                      onChanged: (v) => setState(() => category = v),
                    ),
                    field(
                      'Short description'.tr,
                      (v) => description = v,
                      max: 400,
                    ),
                    field('People affected (optional)'.tr, (v) => people = v),
                    DropdownButtonFormField<Urgency>(
                      initialValue: urgency,
                      decoration: InputDecoration(labelText: 'Urgency'.tr),
                      items: [
                        for (final u in Urgency.values)
                          DropdownMenuItem(value: u, child: Text(u.label.tr)),
                      ],
                      onChanged: (v) => setState(() => urgency = v!),
                    ),
                    gap,
                    Text(
                      'Optional location'.tr,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    field(
                      'Landmark or directions'.tr,
                      (v) => place = v,
                      max: 180,
                      geographic: true,
                    ),
                    Text(
                      'One device reading only. The system may use GPS, Wi-Fi or another source. Review before sharing. Use a synthetic point for tests.'
                          .tr,
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        if (!virtual) ...[
                          OutlinedButton(
                            onPressed: locating ? null : () => acquire(false),
                            child: Text('Current device location'.tr),
                          ),
                          OutlinedButton(
                            onPressed: locating ? null : () => acquire(true),
                            child: Text('Last-known location'.tr),
                          ),
                        ],
                        OutlinedButton(
                          onPressed: locating
                              ? null
                              : () => setState(() {
                                  fix = (
                                    point: (
                                      latitude: 12.345,
                                      longitude: 45.678,
                                    ),
                                    info: const FixInfo(FixSource.synthetic),
                                  );
                                  consent = false;
                                  lat = '';
                                  lon = '';
                                  error = '';
                                }),
                          child: Text('Synthetic demo point'.tr),
                        ),
                        if (fix != null ||
                            locating ||
                            lat.isNotEmpty ||
                            lon.isNotEmpty)
                          TextButton(
                            onPressed: clearPosition,
                            child: Text(
                              locating
                                  ? 'Cancel lookup'
                                  : 'Clear coordinates'.tr,
                            ),
                          ),
                      ],
                    ),
                    if (locating)
                      const LinearProgressIndicator()
                    else if (fix case final LocationFix value)
                      Text(
                        '${value.info.describe(DateTime.now().toUtc())}\n${value.point.latitude}, ${value.point.longitude}',
                      )
                    else ...[
                      Text('Manually entered location'.tr),
                      Row(
                        children: [
                          Expanded(
                            child: field(
                              'Latitude'.tr,
                              (v) => lat = v,
                              geographic: true,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: field(
                              'Longitude'.tr,
                              (v) => lon = v,
                              geographic: true,
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (location)
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          local
                              ? 'Save this location on this device only.'.tr
                              : 'Save this location and include it for ${virtual ? "virtual eoc" : recipient.trim()} in this request, including retries.',
                        ),
                        subtitle: Text(
                          'Stored without encryption. Clear all location fields to omit it.'
                              .tr,
                        ),
                        value: consent,
                        onChanged: (v) => setState(() => consent = v!),
                      ),
                    gap,
                    if (error.isNotEmpty)
                      Text(error, style: const TextStyle(color: danger)),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: danger),
                      onPressed: busy || locating || location && !consent
                          ? null
                          : submit,
                      icon: const Icon(Icons.crisis_alert),
                      label: Text(busy ? 'Please wait' : 'Review test SOS'.tr),
                    ),
                    TextButton(
                      onPressed: () =>
                          ref.read(pageProvider.notifier).open(PageId.home),
                      child: Text('Return home'.tr),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
