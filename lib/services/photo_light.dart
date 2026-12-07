import 'dart:io';
import 'dart:ui' as ui;

import 'dart:typed_data';

import '../data/db.dart';
import '../data/models.dart';

/// Menerangkan foto gelap (mis. diambil dini hari) **hanya saat
/// ditampilkan**: file JPEG asli tidak diubah. Yang disimpan hanya tingkat
/// terang foto ([StopPhoto.luma]) dan pilihan pengguna ([StopPhoto.light]).
class PhotoLight {
  PhotoLight._();

  /// Target tingkat terang setelah diterangkan.
  static const target = 0.45;
  static const maxAuto = 3.5;

  /// Batas slider manual.
  static const minManual = 0.6, maxManual = 4.0;

  /// Pengali kecerahan otomatis untuk foto dengan tingkat terang [luma].
  /// Foto yang sudah cukup terang tidak diubah (1).
  static double autoGain(double luma) =>
      (target / (luma < 0.01 ? 0.01 : luma)).clamp(1.0, maxAuto);

  /// Pengali yang dipakai untuk [ph]: pilihan pengguna, atau otomatis bila
  /// [auto] nyala, atau 1.
  static double gainFor(StopPhoto ph, {required bool auto, double? luma}) {
    if (ph.light != null) return ph.light!;
    final l = luma ?? ph.luma ?? _cache[ph.path];
    if (!auto || l == null) return 1;
    return autoGain(l);
  }

  /// Matriks warna: kanal RGB dikali [gain] + sedikit angkat bayangan.
  static List<double> matrix(double gain) {
    final lift = ((gain - 1) * 8).clamp(-10.0, 24.0);
    return [
      gain, 0, 0, 0, lift, //
      0, gain, 0, 0, lift, //
      0, 0, gain, 0, lift, //
      0, 0, 0, 1, 0, //
    ];
  }

  /// Tingkat terang yang sudah diukur (foto lama yang belum tersimpan).
  static final _cache = <String, double>{};
  static final _pending = <String, Future<double?>>{};

  static double? cached(String path) => _cache[path];

  /// Ukur tingkat terang foto lama sekali saja, lalu simpan ke DB.
  static Future<double?> ensureLuma(StopPhoto ph) {
    final hit = ph.luma ?? _cache[ph.path];
    if (hit != null) return Future.value(hit);
    return _pending[ph.path] ??= () async {
      try {
        final l = await measureLumaFile(
          File(AppDb.instance.abs(ph.thumb.isEmpty ? ph.path : ph.thumb)),
        );
        if (l != null) {
          _cache[ph.path] = l;
          try {
            await AppDb.instance.setPhotoLuma(ph.path, l);
          } catch (_) {}
        }
        return l;
      } finally {
        _pending.remove(ph.path);
      }
    }();
  }

  /// Rata-rata tingkat terang (0..1) dari file gambar.
  static Future<double?> measureLumaFile(File f) async {
    if (!await f.exists()) return null;
    return measureLuma(await f.readAsBytes());
  }

  /// Rata-rata tingkat terang (0..1) dari isi file gambar (JPEG/PNG).
  /// Diperkecil dulu ke ±64 px supaya cepat.
  static Future<double?> measureLuma(List<int> bytes) async {
    try {
      final codec = await ui.instantiateImageCodec(
        bytes is Uint8List ? bytes : Uint8List.fromList(bytes),
        targetWidth: 64,
      );
      final frame = await codec.getNextFrame();
      final img = frame.image;
      final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
      img.dispose();
      codec.dispose();
      if (data == null) return null;
      final px = data.buffer.asUint8List();
      var sum = 0.0;
      final n = px.length ~/ 4;
      if (n == 0) return null;
      for (var i = 0; i < px.length; i += 4) {
        sum += 0.2126 * px[i] + 0.7152 * px[i + 1] + 0.0722 * px[i + 2];
      }
      return sum / n / 255;
    } catch (_) {
      return null;
    }
  }
}
