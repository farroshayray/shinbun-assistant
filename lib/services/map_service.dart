import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:vector_map_tiles/vector_map_tiles.dart';
import 'package:vector_map_tiles_pmtiles/vector_map_tiles_pmtiles.dart';

import '../app_settings.dart';
import '../data/db.dart';
import 'offline_tiles.dart';

/// Mengelola file peta offline (.pmtiles) yang disimpan di HP.
class MapService {
  MapService._();
  static final MapService instance = MapService._();

  static const _key = 'map_file';

  /// Naik setiap sumber peta berubah (unduh, impor, hapus, pulihkan backup).
  /// Semua peta yang sedang tampil mendengarkan ini dan langsung memakai
  /// sumber terbaru tanpa perlu dibuka ulang.
  final ValueNotifier<int> version = ValueNotifier(0);

  /// Beri tahu bahwa sumber peta berubah.
  void changed() {
    reset();
    version.value++;
  }

  Future<PmTilesVectorTileProvider?>? _provider;
  String? _loadedRel;

  Future<String?> currentRel() => AppDb.instance.getSetting(_key);

  /// Sumber peta offline yang dipakai:
  ///  1. file .pmtiles hasil impor (bila ada), atau
  ///  2. tile yang diunduh dari HP di sekitar GPS (bila ada),
  ///  3. null -> peta online sebagai cadangan.
  Future<VectorTileProvider?> provider() async {
    final pm = await _pmtilesProvider();
    if (pm != null) return pm;
    if (await OfflineTileStore.instance.hasTiles()) {
      return OfflineTileProvider();
    }
    return null;
  }

  Future<PmTilesVectorTileProvider?> _pmtilesProvider() async {
    final rel = await currentRel();
    if (rel == null) return null;
    if (_provider == null || _loadedRel != rel) {
      _loadedRel = rel;
      final abs = AppDb.instance.abs(rel);
      _provider = File(abs).existsSync()
          ? PmTilesVectorTileProvider.fromSource(abs)
          : Future.value(null);
    }
    return _provider;
  }

  /// Pilih file .pmtiles dari penyimpanan HP lalu salin ke folder aplikasi.
  /// Mengembalikan ukuran file (byte) atau null bila dibatalkan.
  Future<int?> importFromPicker() async {
    final files = await FilePicker.pickFiles(type: FileType.any);
    if (files.isEmpty || files.first.path == null) return null;
    final src = File(files.first.path!);
    if (!src.path.toLowerCase().endsWith('.pmtiles')) {
      throw const AppError(AppErrorCode.notPmtiles);
    }
    final db = AppDb.instance;
    final dir = Directory(db.abs('maps'));
    if (!await dir.exists()) await dir.create(recursive: true);
    final rel = p.join(
      'maps',
      'map_${DateTime.now().millisecondsSinceEpoch}.pmtiles',
    );
    await src.copy(db.abs(rel));
    // Android menyalin file pilihan ke cache; bersihkan agar tidak dobel.
    try {
      await FilePicker.clearTemporaryFiles();
    } catch (_) {}

    // Hapus peta lama.
    final old = await currentRel();
    if (old != null) {
      final f = File(db.abs(old));
      if (await f.exists()) await f.delete();
    }
    await db.setSetting(_key, rel);
    changed();
    return File(db.abs(rel)).length();
  }

  Future<void> removeMap() async {
    final db = AppDb.instance;
    final old = await currentRel();
    if (old != null) {
      final f = File(db.abs(old));
      if (await f.exists()) await f.delete();
    }
    await db.setSetting(_key, null);
    changed();
  }

  void reset() {
    _provider = null;
    _loadedRel = null;
  }
}
