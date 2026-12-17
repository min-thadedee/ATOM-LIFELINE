import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import '../domain/models.dart';

final layerProvider = FutureProvider.autoDispose<OfflineLayer?>((ref) async {
  final root = await getApplicationSupportDirectory();
  final file = File(path.join(root.path, 'offline.geojson'));
  if (!await file.exists()) return null;
  if (await file.length() > 1048576) {
    throw const FormatException('Layer too large');
  }
  return OfflineLayer.parse(await file.readAsString());
}, retry: (_, _) => null);

/// Restricted local GeoJSON profile. No network resources or external links.
class OfflineLayer {
  OfflineLayer(this.attribution, this.lines, this.communities);
  final String attribution;
  final List<List<Coordinates>> lines;
  final Map<String, Coordinates> communities;
  static OfflineLayer parse(String text) {
    const invalid = FormatException('Invalid offline layer');
    final data = jsonDecode(text);
    if (data is! Map ||
        data['type'] != 'FeatureCollection' ||
        data['features'] is! List ||
        data['attribution'] is! String) {
      throw invalid;
    }
    final credit = (data['attribution'] as String).trim();
    if (credit.isEmpty || credit.length > 500) {
      throw invalid;
    }
    final result = OfflineLayer(credit, [], {});
    int count = 0;
    Coordinates point(Object? pair) {
      if (pair case [num x, num y]) {
        if (++count <= 12000 && x.abs() <= 180 && y.abs() <= 90) {
          return (longitude: x.toDouble(), latitude: y.toDouble());
        }
      }
      throw invalid;
    }

    for (final feature in data['features']) {
      if (feature is! Map ||
          feature['type'] != 'Feature' ||
          feature['geometry'] is! Map) {
        throw invalid;
      }
      final geo = feature['geometry'] as Map;
      final coords = geo['coordinates'];
      if (geo['type'] == 'Point' && feature['properties'] is Map) {
        final name = feature['properties']['name'];
        if (name is! String ||
            name.trim().isEmpty ||
            name.length > 60 ||
            result.communities.length >= 100 ||
            result.communities.containsKey(name)) {
          throw invalid;
        }
        result.communities[name] = point(coords);
      } else if (geo['type'] == 'LineString' &&
          coords is List &&
          coords.length >= 2) {
        result.lines.add(coords.map(point).toList());
      } else {
        throw invalid;
      }
    }
    if (count == 0) {
      throw invalid;
    }
    return result;
  }
}
