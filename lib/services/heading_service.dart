import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:latlong2/latlong.dart';

/// Penghalus arah sirkular (0–360°): rata-rata eksponensial yang memahami
/// bahwa 359° dan 1° itu berdekatan. [alpha] 0..1, makin kecil makin halus.
double smoothHeading(double? prev, double next, {double alpha = 0.25}) {
  if (prev == null) return _norm(next);
  final diff = ((next - prev + 540) % 360) - 180; // selisih terpendek
  return _norm(prev + diff * alpha);
}

/// Selisih sudut terpendek (selalu positif, 0..180).
double headingDelta(double a, double b) => (((a - b + 540) % 360) - 180).abs();

double _norm(double d) => (d % 360 + 360) % 360;

/// Deklinasi magnetik di Jepang (derajat, positif = utara magnet ada di
/// barat utara sejati). Rumus pendekatan GSI (国土地理院) epoch 2020,
/// cukup untuk penunjuk arah. Di luar Jepang dikembalikan 0.
double magneticDeclinationJapan(double lat, double lng) {
  if (lat < 20 || lat > 46.5 || lng < 122 || lng > 154.5) return 0;
  final dp = lat - 37, dl = lng - 138;
  final minutes =
      460.585 +
      18.462 * dp -
      7.024 * dl -
      0.640 * dp * dp +
      0.209 * dp * dl +
      0.250 * dl * dl;
  return minutes / 60;
}

/// Arah hadap HP terhadap utara sejati (derajat), dari satu event kompas.
///
/// Catatan: di Android `headingForCameraMode` selalu 0.0 (tidak diisi plugin),
/// jadi JANGAN dipakai. `heading` sendiri sudah menangani HP yang dipegang
/// datar maupun tegak. Kompas menunjuk utara magnet, sedangkan peta memakai
/// utara sejati; di Jepang utara magnet ±7–9° ke barat, jadi
/// arah sejati = arah magnet − deklinasi.
double? trueHeadingOf(CompassEvent e, LatLng? position) {
  final raw = e.heading;
  if (raw == null) return null;
  if (position == null) return _norm(raw);
  return _norm(
    raw - magneticDeclinationJapan(position.latitude, position.longitude),
  );
}

/// Arah hadap HP dari sensor kompas. Hanya memberi tahu pendengar bila
/// arah berubah ≥ [minChange] derajat, supaya layar tidak terus digambar ulang.
class HeadingService {
  HeadingService({this.minChange = 2});

  final double minChange;

  /// Arah hadap HP (derajat dari utara, searah jarum jam), null = belum ada.
  final heading = ValueNotifier<double?>(null);

  /// true bila sensor melaporkan akurasi buruk (perlu gerakan angka 8).
  final needsCalibration = ValueNotifier<bool>(false);

  /// false bila HP tidak punya sensor kompas.
  bool get available => FlutterCompass.events != null;

  /// Nilai mentah terakhir (sudah dihaluskan) — untuk deteksi KIRI/KANAN.
  double? get latest => _smooth;

  StreamSubscription<CompassEvent>? _sub;
  double? _smooth;

  /// Posisi terakhir; dipakai untuk koreksi utara magnet → utara sejati.
  LatLng? position;

  void start() {
    _sub ??= FlutterCompass.events?.listen((e) {
      final trueHeading = trueHeadingOf(e, position);
      if (trueHeading == null) return;
      _smooth = smoothHeading(_smooth, trueHeading);
      final shown = heading.value;
      if (shown == null || headingDelta(shown, _smooth!) >= minChange) {
        heading.value = _smooth;
      }
      // Android: 15 = tinggi, 30 = sedang, 45 = rendah.
      final acc = e.accuracy;
      needsCalibration.value = acc != null && acc >= 45;
    });
  }

  void stop() {
    _sub?.cancel();
    _sub = null;
  }

  void dispose() {
    stop();
    heading.dispose();
    needsCalibration.dispose();
  }
}
