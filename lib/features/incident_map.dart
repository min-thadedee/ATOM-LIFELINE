import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../localization/strings.dart';

import '../services/offline_layer.dart';

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../domain/models.dart';

/// Offline equirectangular plot of consented coordinates. No tile requests.
class IncidentMap extends ConsumerWidget {
  const IncidentMap(this.points, this.selected, this.pick, {super.key});
  final List<EmergencyMessage> points;
  final String? selected;
  final ValueChanged<String> pick;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loaded = ref.watch(layerProvider);
    final layer = loaded.asData?.value;
    final all = [
      for (final m in points) m.sos!.point!,
      if (layer != null) ...layer.lines.expand((v) => v),
      if (layer != null) ...layer.communities.values,
    ];
    final info = loaded.isLoading
        ? 'Checking local data…'.tr
        : loaded.hasError
        ? 'Layer unavailable · using coordinates'.tr
        : layer?.attribution ?? 'No offline maps installed'.tr;
    if (all.isEmpty) {
      return Column(
        children: [
          Text(info),
          Text('No shared coordinates in these results.'.tr),
        ],
      );
    }
    final lats = all.map((v) => v.latitude), lons = all.map((v) => v.longitude);
    final west = lons.reduce(math.min),
        east = lons.reduce(math.max),
        north = lats.reduce(math.max),
        south = lats.reduce(math.min);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(info),
        Text('Offline coordinate map · North up · No routing data'.tr),
        if (layer != null && layer.communities.isNotEmpty)
          Text('Configured communities · ${layer.communities.keys.join(", ")}'),
        Text('North ${north.toStringAsFixed(4)}°'),
        SizedBox(
          height: 230,
          child: LayoutBuilder(
            builder: (_, box) {
              final scale = math.min(
                (box.maxWidth - 48) / math.max(.01, east - west),
                182 / math.max(.01, north - south),
              );
              Offset project(Coordinates p) => Offset(
                box.maxWidth / 2 + (p.longitude - (east + west) / 2) * scale,
                115 + ((north + south) / 2 - p.latitude) * scale,
              );
              return ColoredBox(
                color: surfaceSunken,
                child: Stack(
                  children: [
                    for (int j = 1; j < 8; j++) ...[
                      Positioned(
                        left: box.maxWidth * j / 8,
                        top: 0,
                        bottom: 0,
                        child: const VerticalDivider(width: 1, color: muted),
                      ),
                      Positioned(
                        top: 230 * j / 8,
                        left: 0,
                        right: 0,
                        child: const Divider(height: 1, color: line),
                      ),
                    ],
                    if (layer != null) ...[
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _Lines(layer.lines, project),
                        ),
                      ),
                      for (final c in layer.communities.entries)
                        Positioned(
                          left: project(c.value).dx - 10,
                          top: project(c.value).dy - 10,
                          child: Tooltip(
                            message: c.key,
                            child: const Icon(
                              Icons.home_work,
                              size: 20,
                              color: muted,
                            ),
                          ),
                        ),
                    ],
                    for (final m in [
                      ...points.where((m) => m.id != selected),
                      ...points.where((m) => m.id == selected),
                    ])
                      Positioned(
                        left: project(m.sos!.point!).dx - 24,
                        top: project(m.sos!.point!).dy - 24,
                        child: IconButton(
                          tooltip:
                              '${m.sos!.category.label.tr} · ${m.id.substring(0, 8)}',
                          onPressed: () => pick(m.id),
                          icon: Icon(
                            Icons.gps_fixed,
                            size: 28,
                            color: m.id == selected ? danger : blue,
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
        Text(
          'South ${south.toStringAsFixed(4)}° · West ${west.toStringAsFixed(4)}° · East ${east.toStringAsFixed(4)}°',
        ),
        Text(
          'Markers may overlap. Select an incident below to highlight it.'.tr,
        ),
      ],
    );
  }
}

class _Lines extends CustomPainter {
  _Lines(this.lines, this.project);
  final List<List<Coordinates>> lines;
  final Offset Function(Coordinates) project;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = muted
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    for (final line in lines) {
      canvas.drawPath(
        Path()..addPolygon(line.map(project).toList(), false),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_Lines oldDelegate) => true;
}
