part of 'models.dart';

enum EmergencyCategory {
  flood('Flood emergency'),
  earthquake('Earthquake-related emergency'),
  storm('Severe storm'),
  medical('Medical assistance'),
  trapped('Trapped person'),
  missing('Missing person'),
  evacuation('Evacuation assistance'),
  supplies('Essential supplies'),
  other('Other emergency');

  const EmergencyCategory(this.label);
  final String label;
}

enum Urgency {
  standard('Standard'),
  urgent('Urgent'),
  critical('Critical');

  const Urgency(this.label);
  final String label;
}

enum IncidentStage {
  submitted('Submitted'),
  received('Received'),
  review('Under review'),
  accepted('Accepted for coordination'),
  planned('Assistance planned'),
  resolved('Resolved'),
  closed('Closed');

  const IncidentStage(this.label);
  final String label;
  IncidentStage? get next => this == closed ? null : values[index + 1];
}

typedef StageChange = ({IncidentStage stage, DateTime at});

/// Description, identities and creation time belong to the enclosing message.
class Sos {
  Sos(
    this.category,
    this.urgency, {
    this.people,
    this.place = '',
    this.point,
    this.info,
    bool locationConsent = false,
  }) {
    if (info != null) {
      if (point == null) {
        throw const FormatException('Missing coordinates');
      }
      FixInfo.decode(info!.json);
    }
    if ((place.isNotEmpty || point != null) && !locationConsent) {
      throw const FormatException('Confirm location sharing first.');
    }
    if (people != null && (people! < 1 || people! > 999999)) {
      throw const FormatException('Enter 1–999999 people or leave blank.');
    }
    if (place.length > 180 ||
        point != null &&
            !(point!.latitude.abs() <= 90 && point!.longitude.abs() <= 180)) {
      throw const FormatException('Check the location and coordinate ranges.');
    }
  }
  final EmergencyCategory category;
  final Urgency urgency;
  final int? people;
  final String place;
  final Coordinates? point;
  final FixInfo? info;
  String get summary =>
      '${category.label} · ${urgency.label} · People: ${people ?? "unknown"}';
  String get location => [
    if (place.isNotEmpty) 'Manual directions · $place',
    if (point != null)
      (info ?? const FixInfo(FixSource.manual)).describe(
        DateTime.now().toUtc(),
      ),
    if (point != null) '${point!.latitude}, ${point!.longitude}',
  ].join(' · ');
  Map<String, Object?> get json => {
    'category': category.name,
    'urgency': urgency.name,
    'people': people,
    'place': place,
    if (info != null) 'fix': info!.json,
    'latitude': point?.latitude,
    'longitude': point?.longitude,
  };
  static Sos decode(Object? data) {
    if (data case {
      'category': String category,
      'urgency': String urgency,
      'people': final people,
      'place': String place,
      'latitude': final lat,
      'longitude': final lon,
    }) {
      if ((data as Map).length == (data.containsKey('fix') ? 7 : 6) &&
          people is int? &&
          (lat == null && lon == null || lat is num && lon is num)) {
        return Sos(
          EmergencyCategory.values.byName(category),
          Urgency.values.byName(urgency),
          people: people,
          info: data.containsKey('fix') ? FixInfo.decode(data['fix']) : null,
          place: place,
          point: lat == null
              ? null
              : (
                  latitude: (lat as num).toDouble(),
                  longitude: (lon as num).toDouble(),
                ),
          locationConsent: true,
        );
      }
    }
    throw const FormatException('Invalid SOS');
  }
}
