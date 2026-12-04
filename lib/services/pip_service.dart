import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Picture-in-Picture (jendela mengambang) Android, lihat MainActivity.kt.
/// Di iOS / platform lain semua pemanggilan diabaikan.
class PipService {
  PipService._() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'changed') inPip.value = call.arguments == true;
    });
  }
  static final instance = PipService._();

  static const _channel = MethodChannel('haitatsu/pip');

  /// true saat aplikasi sedang tampil sebagai jendela kecil.
  final inPip = ValueNotifier<bool>(false);

  bool get _android => defaultTargetPlatform == TargetPlatform.android;

  /// Aktifkan/matikan PiP otomatis saat aplikasi di-minimize.
  /// Mengembalikan false bila HP tidak mendukung PiP.
  Future<bool> setAuto(bool on) async {
    if (!_android) return false;
    try {
      return await _channel.invokeMethod<bool>('setAuto', on) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Masuk PiP sekarang juga (tombol di layar Antar).
  Future<bool> enterNow() async {
    if (!_android) return false;
    try {
      return await _channel.invokeMethod<bool>('enterNow') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> isSupported() async {
    if (!_android) return false;
    try {
      return await _channel.invokeMethod<bool>('isSupported') ?? false;
    } catch (_) {
      return false;
    }
  }
}
