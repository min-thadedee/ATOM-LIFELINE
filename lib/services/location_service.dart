import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../domain/models.dart';

final locationProvider = Provider((ref) => LocationService(PlatformLocation()));

class PlatformLocation {
  Future<bool> enabled() => Geolocator.isLocationServiceEnabled();
  Future<LocationPermission> check() => Geolocator.checkPermission();
  Future<LocationPermission> request() => Geolocator.requestPermission();
  Future<Position?> position(bool cached) => cached
      ? Geolocator.getLastKnownPosition()
      : Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 20),
          ),
        );
}

class LocationService {
  LocationService(this.platform);
  final PlatformLocation platform;
  static LocationFix convert(
    Position p, {
    required bool cached,
    required bool windows,
    required DateTime now,
  }) {
    // geolocator_windows 0.3.1 emits Unix seconds to the millisecond codec.
    var at = p.timestamp.toUtc();
    if (windows && at.year == 1970) {
      at = DateTime.fromMillisecondsSinceEpoch(
        at.millisecondsSinceEpoch * 1000,
        isUtc: true,
      );
    }
    if (!(p.latitude.abs() <= 90 && p.longitude.abs() <= 180)) {
      throw const FormatException(
        'Invalid device position. Enter coordinates manually.',
      );
    }
    final stale =
        cached ||
        at.isAfter(now) ||
        now.difference(at) > const Duration(minutes: 2);
    final source = p.isMocked
        ? FixSource.synthetic
        : stale
        ? FixSource.lastKnown
        : FixSource.device;
    return (
      point: (latitude: p.latitude, longitude: p.longitude),
      info: p.isMocked
          ? const FixInfo(FixSource.synthetic)
          : FixInfo(
              source,
              measured: at,
              accuracy: p.accuracy.isFinite && p.accuracy > 0
                  ? p.accuracy
                  : null,
            ),
    );
  }

  Future<LocationFix> read({required bool cached}) async {
    try {
      if (!cached && !await platform.enabled()) {
        throw const FormatException(
          'Location services are off. Use manual entry or try last-known.',
        );
      }
      var permission = await platform.check();
      if (permission == LocationPermission.denied) {
        permission = await platform.request();
      }
      if (permission != LocationPermission.always &&
          permission != LocationPermission.whileInUse) {
        throw FormatException(
          permission == LocationPermission.deniedForever
              ? 'Location blocked. Check system permissions or use manual entry.'
              : 'Location permission denied. Manual entry remains available.',
        );
      }
      final p = await platform
          .position(cached)
          .timeout(const Duration(seconds: 22));
      if (p == null) {
        throw const FormatException('No last-known location available.');
      }
      return convert(
        p,
        cached: cached,
        windows: Platform.isWindows,
        now: DateTime.now().toUtc(),
      );
    } on FormatException {
      rethrow;
    } on TimeoutException {
      throw const FormatException(
        'No fix within the time limit. Try again or enter manually.',
      );
    } catch (_) {
      throw const FormatException(
        'Location unavailable. Check device services and permissions or enter manually.',
      );
    }
  }
}
