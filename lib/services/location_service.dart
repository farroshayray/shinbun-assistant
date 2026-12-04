import 'dart:io';

import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

/// Pembungkus GPS. GPS bekerja tanpa internet.
class LocationService {
  static Future<String?> ensurePermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return 'GPS mati. Nyalakan lokasi di HP.';
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied ||
        perm == LocationPermission.deniedForever) {
      return 'Izin lokasi ditolak.';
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

  static Future<LatLng?> current() async {
    try {
      final p = await Geolocator.getCurrentPosition(
        locationSettings:
            const LocationSettings(accuracy: LocationAccuracy.best),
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
