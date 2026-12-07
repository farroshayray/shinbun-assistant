import 'dart:io';

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;

import '../app_settings.dart';
import '../data/db.dart';
import '../data/models.dart';
import 'photo_light.dart';

/// Ambil foto dari kamera lalu kompres supaya hemat memori.
///  - foto utama: sisi terpanjang ~1280 px, JPEG kualitas 70, EXIF dibuang
///  - thumbnail : ~320 px, JPEG kualitas 60
/// File sementara kamera langsung dihapus.
class PhotoService {
  static const int mainSize = 1280;
  static const int mainQuality = 70;
  static const int thumbSize = 320;
  static const int thumbQuality = 60;

  static final _picker = ImagePicker();

  static Future<StopPhoto?> captureAndCompress() async {
    final shot = await _picker.pickImage(
      source: ImageSource.camera,
      maxWidth: mainSize.toDouble(),
      maxHeight: mainSize.toDouble(),
      imageQuality: 80,
    );
    if (shot == null) return null;
    try {
      return await compressFile(shot.path);
    } finally {
      final tmp = File(shot.path);
      if (await tmp.exists()) await tmp.delete();
    }
  }

  /// Kompres file gambar apa pun menjadi foto utama + thumbnail di folder
  /// aplikasi. Mengembalikan StopPhoto (path relatif).
  static Future<StopPhoto> compressFile(String srcPath) async {
    final db = AppDb.instance;
    final dir = Directory(db.abs('photos'));
    if (!await dir.exists()) await dir.create(recursive: true);
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final mainRel = p.join('photos', 'h_$stamp.jpg');
    final thumbRel = p.join('photos', 'h_${stamp}_t.jpg');

    final main = await _compress(
      srcPath,
      db.abs(mainRel),
      mainSize,
      mainQuality,
    );
    final thumb = await _compress(
      main.path,
      db.abs(thumbRel),
      thumbSize,
      thumbQuality,
    );

    final bytes = await main.length() + await thumb.length();
    return StopPhoto(
      path: mainRel,
      thumb: thumbRel,
      bytes: bytes,
      luma: await PhotoLight.measureLumaFile(thumb),
    );
  }

  /// Kompres ulang foto yang sudah ada (mis. dari Pengaturan).
  static Future<StopPhoto> recompress(
    StopPhoto ph, {
    int size = 1024,
    int quality = 60,
  }) async {
    final db = AppDb.instance;
    final src = db.abs(ph.path);
    final tmpOut = '$src.tmp.jpg';
    final out = await _compress(src, tmpOut, size, quality);
    final newLen = await out.length();
    final oldLen = await File(src).length();
    if (newLen < oldLen) {
      await out.copy(src);
    }
    await out.delete();
    final total =
        await File(src).length() + await File(db.abs(ph.thumb)).length();
    return ph.copyWith(bytes: total);
  }

  static Future<File> _compress(
    String src,
    String target,
    int size,
    int quality,
  ) async {
    final result = await FlutterImageCompress.compressAndGetFile(
      src,
      target,
      minWidth: size,
      minHeight: size,
      quality: quality,
      format: CompressFormat.jpeg,
      keepExif: false,
    );
    if (result == null) {
      throw const AppError(AppErrorCode.compress);
    }
    return File(result.path);
  }
}

String formatBytes(int b) {
  if (b < 1024) return '$b B';
  if (b < 1024 * 1024) return '${(b / 1024).toStringAsFixed(0)} KB';
  return '${(b / 1024 / 1024).toStringAsFixed(1)} MB';
}
