import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;

import '../app_settings.dart';
import '../data/db.dart';
import 'map_service.dart';

/// Backup semua data (database + foto) ke satu file ZIP.
/// File peta (.pmtiles) tidak ikut karena besar — impor ulang bila perlu.
class BackupService {
  static Future<bool> export() async {
    final db = AppDb.instance;
    await db.close();
    final archive = Archive();
    try {
      final dbFile = File(db.abs(AppDb.dbFileName));
      final dbBytes = await dbFile.readAsBytes();
      archive.addFile(ArchiveFile(AppDb.dbFileName, dbBytes.length, dbBytes));
      final photos = Directory(db.abs('photos'));
      if (await photos.exists()) {
        await for (final f in photos.list()) {
          if (f is File) {
            final b = await f.readAsBytes();
            archive.addFile(
              ArchiveFile('photos/${p.basename(f.path)}', b.length, b),
            );
          }
        }
      }
    } finally {
      await db.open();
    }
    // Foto JPEG sudah terkompres; simpan tanpa kompresi ulang agar cepat.
    final zip = ZipEncoder().encode(archive, level: Deflate.NO_COMPRESSION)!;
    final stamp = DateTime.now().toIso8601String().substring(0, 10);
    final uri = await FilePicker.saveFile(
      fileName: 'haitatsu-navi-backup-$stamp.zip',
      bytes: Uint8List.fromList(zip),
      mimeType: 'application/zip',
    );
    return uri != null;
  }

  static Future<bool> import() async {
    final files = await FilePicker.pickFiles(type: FileType.any);
    if (files.isEmpty || files.first.path == null) return false;
    final bytes = await File(files.first.path!).readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes);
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
      await db.open();
    }
    // Pertahankan peta offline yang sudah ada di HP ini.
    final mapExists = mapRel != null && await File(db.abs(mapRel)).exists();
    await db.setSetting('map_file', mapExists ? mapRel : null);
    MapService.instance.reset();
    try {
      await FilePicker.clearTemporaryFiles();
    } catch (_) {}
    return true;
  }
}
