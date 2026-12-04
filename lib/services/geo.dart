import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

/// Sisi rumah relatif terhadap arah jalan.
enum Side { left, right }

extension SideX on Side {
  String get label => this == Side.left ? 'KIRI' : 'KANAN';
  String get code => this == Side.left ? 'L' : 'R';
  static Side? fromCode(String? c) =>
      c == 'L' ? Side.left : (c == 'R' ? Side.right : null);
}

const double _earthRadius = 6371000.0;

double _rad(double d) => d * math.pi / 180.0;
double _deg(double r) => r * 180.0 / math.pi;

/// Jarak dua titik dalam meter (haversine).
double distanceM(LatLng a, LatLng b) {
  final dLat = _rad(b.latitude - a.latitude);
  final dLng = _rad(b.longitude - a.longitude);
  final h =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(_rad(a.latitude)) *
          math.cos(_rad(b.latitude)) *
          math.pow(math.sin(dLng / 2), 2);
  return 2 * _earthRadius * math.asin(math.sqrt(h.toDouble()));
}

/// Arah (0..360, 0 = utara, searah jarum jam) dari a ke b.
double bearingDeg(LatLng a, LatLng b) {
  final la1 = _rad(a.latitude), la2 = _rad(b.latitude);
  final dLng = _rad(b.longitude - a.longitude);
  final y = math.sin(dLng) * math.cos(la2);
  final x =
      math.cos(la1) * math.sin(la2) -
      math.sin(la1) * math.cos(la2) * math.cos(dLng);
  return (_deg(math.atan2(y, x)) + 360) % 360;
}

/// Selisih sudut target - heading, dinormalisasi ke (-180, 180].
/// Positif = target di kanan, negatif = di kiri.
double angleDiff(double heading, double target) {
  var d = (target - heading) % 360;
  if (d > 180) d -= 360;
  if (d <= -180) d += 360;
  return d;
}

/// Sisi berdasarkan arah jalan dan arah HP (kamera) saat memotret rumah.
/// Mengembalikan null bila arah hampir lurus ke depan/belakang (ambigu).
Side? sideFromHeadings(
  double travelHeading,
  double facingHeading, {
  double minAngle = 20,
}) {
  final d = angleDiff(travelHeading, facingHeading);
  if (d.abs() < minAngle || d.abs() > 180 - minAngle) return null;
  return d > 0 ? Side.right : Side.left;
}

/// Sisi sebuah titik relatif terhadap posisi & arah jalan.
Side? sideOfPoint(
  LatLng from,
  double travelHeading,
  LatLng target, {
  double minAngle = 20,
}) {
  if (distanceM(from, target) < 1) return null;
  return sideFromHeadings(
    travelHeading,
    bearingDeg(from, target),
    minAngle: minAngle,
  );
}

/// Arah jalan dari jejak GPS: bearing dari titik yang berjarak
/// >= [lookBackM] di belakang ke titik terakhir. Null bila belum cukup jauh.
double? travelHeadingFromTrack(List<LatLng> track, {double lookBackM = 8}) {
  if (track.length < 2) return null;
  final last = track.last;
  for (var i = track.length - 2; i >= 0; i--) {
    if (distanceM(track[i], last) >= lookBackM) {
      return bearingDeg(track[i], last);
    }
  }
  return null;
}

String formatDistance(double m) =>
    m < 1000 ? '${m.round()} m' : '${(m / 1000).toStringAsFixed(1)} km';
