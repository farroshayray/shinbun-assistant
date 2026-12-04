import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../app_settings.dart';
import '../data/db.dart';
import 'map_service.dart';

/// Backup semua data ke satu file ZIP: database (perusahaan, koran, wilayah,
/// rumah, kamar, riwayat, **semua pengaturan**) + semua foto.
/// File peta offline tidak ikut karena besar — unduh ulang bila perlu.
class BackupService {
  /// Penanda isi backup (versi format), disimpan di dalam ZIP.
  static const manifestName = 'haitatsu-backup.txt';

  /// Nama file backup bertanggal, mis. haitatsu-navi-2026-12-04_0530.zip.
  static String fileName([DateTime? at]) {
    final t = at ?? DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return 'haitatsu-navi-${t.year}-${two(t.month)}-${two(t.day)}'
        '_${two(t.hour)}${two(t.minute)}.zip';
  }

  /// Buat file ZIP backup di folder sementara. [dir] untuk tes.
  static Future<File> buildZip({Directory? dir}) async {
    final db = AppDb.instance;
    final tmp = dir ?? await getTemporaryDirectory();
    final out = File(p.join(tmp.path, fileName()));
    if (await out.exists()) await out.delete();

    await db.close(); // pastikan semua tulisan sudah masuk file
    final enc = ZipFileEncoder();
    try {
      enc.create(out.path);
      enc.addArchiveFile(
        ArchiveFile.string(
          manifestName,
          'format=1\ncreated=${DateTime.now().toIso8601String()}\n',
        ),
      );
      await enc.addFile(File(db.abs(AppDb.dbFileName)), AppDb.dbFileName);
      final photos = Directory(db.abs('photos'));
      if (await photos.exists()) {
        await for (final f in photos.list()) {
          // Foto JPEG sudah terkompres; simpan tanpa kompresi ulang.
          if (f is File) {
            await enc.addFile(
              f,
              'photos/${p.basename(f.path)}',
              ZipFileEncoder.STORE,
            );
          }
        }
      }
    } finally {
      await enc.close();
      await db.reopen();
    }
    return out;
  }

  /// Pulihkan dari file ZIP backup: data & pengaturan diganti isi backup.
  /// Peta offline yang sudah ada di HP ini tetap dipakai.
  static Future<void> restoreZip(File zip) async {
    final input = InputFileStream(zip.path);
    try {
      final archive = ZipDecoder().decodeBuffer(input);
      if (archive.findFile(AppDb.dbFileName) == null) {
        throw const AppError(AppErrorCode.notBackup);
      }
      final db = AppDb.instance;
      final mapRel = await MapService.instance.currentRel();
      await db.close();
      try {
        final photos = Directory(db.abs('photos'));
        if (await photos.exists()) await photos.delete(recursive: true);
        await photos.create(recursive: true);
        for (final f in archive.files) {
          if (!f.isFile) continue;
          final name = p.normalize(f.name);
          if (name.startsWith('..') || p.isAbsolute(name)) continue;
          if (name != AppDb.dbFileName && !name.startsWith('photos')) continue;
          final out = File(db.abs(name));
          await out.parent.create(recursive: true);
          await out.writeAsBytes(f.content as List<int>);
        }
      } finally {
        await db.reopen();
      }
      // Pertahankan peta offline milik HP ini (bukan milik backup).
      final mapExists = mapRel != null && await File(db.abs(mapRel)).exists();
      await db.setSetting('map_file', mapExists ? mapRel : null);
      MapService.instance.changed();
      // Pengaturan dari backup langsung berlaku.
      await loadLocale();
      await loadLook();
    } finally {
      await input.close();
    }
  }

  /// Simpan backup ke penyimpanan HP (pilih lokasi).
  static Future<bool> export() async {
    final zip = await buildZip();
    try {
      final uri = await FilePicker.saveFile(
        fileName: p.basename(zip.path),
        bytes: await zip.readAsBytes(),
        mimeType: 'application/zip',
      );
      return uri != null;
    } finally {
      if (await zip.exists()) await zip.delete();
    }
  }

  /// Pulihkan dari file ZIP yang dipilih dari penyimpanan HP.
  static Future<bool> import() async {
    final files = await FilePicker.pickFiles(type: FileType.any);
    if (files.isEmpty || files.first.path == null) return false;
    await restoreZip(File(files.first.path!));
    try {
      await FilePicker.clearTemporaryFiles();
    } catch (_) {}
    return true;
  }
}
