part of 'models.dart';

enum FixSource { device, lastKnown, manual, synthetic }

class FixInfo {
  const FixInfo(this.source, {this.measured, this.accuracy});
  final FixSource source;
  final DateTime? measured;
  final double? accuracy;
  bool fresh(DateTime now) =>
      measured != null &&
      !measured!.isAfter(now) &&
      now.difference(measured!) <= const Duration(minutes: 2);
  String label(DateTime now) => switch (source) {
    FixSource.device =>
      fresh(now)
          ? 'Current device reading at capture · GPS unverified'
          : 'Last-known device location',
    FixSource.lastKnown => 'Last-known location',
    FixSource.manual => 'Manually entered location',
    FixSource.synthetic => 'Synthetic demonstration location',
  };
  String describe(DateTime now) => [
    label(now),
    if (measured != null) measured!.toLocal().toString().split('.').first,
    if (accuracy != null)
      'Accuracy ±${accuracy!.ceil()} m'
    else if (measured != null)
      'Accuracy unknown',
  ].join(' · ');
  Map<String, Object?> get json => {
    'source': source.name,
    'measured': measured?.toUtc().toIso8601String(),
    'accuracy': accuracy,
  };
  static FixInfo decode(Object? raw) {
    if (raw case {
      'source': String name,
      'measured': final t,
      'accuracy': final a,
    }) {
      final source = FixSource.values.byName(name);
      final at = t is String ? DateTime.tryParse(t) : null;
      final device =
          source == FixSource.device || source == FixSource.lastKnown;
      if ((raw as Map).length == 3 &&
          (device ? at != null && at.isUtc : t == null && a == null) &&
          (a == null || a is num && a.isFinite && a > 0)) {
        return FixInfo(source, measured: at, accuracy: (a as num?)?.toDouble());
      }
    }
    throw const FormatException('Invalid location source');
  }
}

typedef LocationFix = ({Coordinates point, FixInfo info});
