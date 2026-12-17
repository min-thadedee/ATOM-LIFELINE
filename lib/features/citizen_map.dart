import 'package:material_ui/material_ui.dart';

import '../localization/strings.dart';

import '../domain/models.dart';
import '../presentation/components.dart';
import 'incident_map.dart';
import 'forget_location.dart';

class CitizenMap extends StatefulWidget {
  const CitizenMap(this.activity, {super.key});
  final Activity activity;
  @override
  State<CitizenMap> createState() => _CitizenMap();
}

class _CitizenMap extends State<CitizenMap> {
  String? selected;
  EmergencyCategory? category;
  IncidentStage? stage;
  @override
  Widget build(BuildContext context) {
    final data = widget.activity;
    final cases = {
      for (final i in [...data.active, ...data.archived]) i.id: i,
    };
    final visible = data.messages
        .where(
          (m) =>
              !m.incoming &&
              m.sos?.location.isNotEmpty == true &&
              cases.containsKey(m.id) &&
              (category == null || category == m.sos?.category) &&
              (stage == null || stage == cases[m.id]?.stage),
        )
        .toList();
    return Panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Your shared and locally saved SOS locations'.tr),
          DropdownButton<EmergencyCategory>(
            value: category,
            isExpanded: true,
            hint: Text('All categories'.tr),
            items: [
              DropdownMenuItem(child: Text('All categories'.tr)),
              for (final c in EmergencyCategory.values)
                DropdownMenuItem(value: c, child: Text(c.label.tr)),
            ],
            onChanged: (v) => setState(() => category = v),
          ),
          DropdownButton<IncidentStage>(
            value: stage,
            isExpanded: true,
            hint: Text('All statuses'.tr),
            items: [
              DropdownMenuItem(child: Text('All statuses'.tr)),
              for (final c in IncidentStage.values)
                DropdownMenuItem(value: c, child: Text(c.label.tr)),
            ],
            onChanged: (v) => setState(() => stage = v),
          ),
          IncidentMap(
            visible.where((m) => m.sos!.point != null).toList(),
            selected,
            (id) => setState(() => selected = id),
          ),
          for (final m in visible)
            ListTile(
              contentPadding: EdgeInsets.zero,
              selected: selected == m.id,
              title: Text(
                '${m.sos!.category.label.tr} · ${cases[m.id]?.stage?.label.tr}',
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(m.createdAt.toLocal().toString()),
                  if (m.id == selected) ...[
                    Text(m.sos!.location),
                    ForgetLocation(m),
                  ],
                ],
              ),
              onTap: () => setState(() => selected = m.id),
            ),
        ],
      ),
    );
  }
}
