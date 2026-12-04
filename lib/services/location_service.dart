import 'dart:io';

import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

enum LocationIssue { serviceOff, denied }

/// Pembungkus GPS. GPS bekerja tanpa internet.
class LocationService {
  /// null = siap; selain itu alasan GPS tidak bisa dipakai.
  static Future<LocationIssue?> ensurePermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return LocationIssue.serviceOff;
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied ||
        perm == LocationPermission.deniedForever) {
      return LocationIssue.denied;
    }
    return null;
  }

  static Stream<Position> stream({int distanceFilter = 2}) =>
      Geolocator.getPositionStream(
        locationSettings: Platform.isAndroid
            ? AndroidSettings(
                accuracy: LocationAccuracy.bestForNavigation,
                distanceFilter: distanceFilter,
                intervalDuration: const Duration(seconds: 1),
              )
            : AppleSettings(
                accuracy: LocationAccuracy.bestForNavigation,
                distanceFilter: distanceFilter,
                activityType: ActivityType.otherNavigation,
              ),
      );

  /// Posisi cepat untuk perencanaan rute: posisi baru (maks. [timeout]),
  /// atau posisi terakhir yang diketahui. null bila GPS tidak tersedia.
  static Future<LatLng?> quick({
    Duration timeout = const Duration(seconds: 6),
  }) async {
    if (await ensurePermission() != null) return null;
    try {
      final p = await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: timeout,
        ),
      );
      return p.latLng;
    } catch (_) {
      try {
        return (await Geolocator.getLastKnownPosition())?.latLng;
      } catch (_) {
        return null;
      }
    }
  }

  static Future<LatLng?> current() async {
    try {
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.best,
        ),
      );
      return LatLng(p.latitude, p.longitude);
    } catch (_) {
      return null;
    }
  }
}

extension PositionX on Position {
  LatLng get latLng => LatLng(latitude, longitude);
}
