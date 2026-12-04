import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:latlong2/latlong.dart';
import 'package:path/path.dart' as p;
import 'package:pmtiles/pmtiles.dart';
import 'package:sqflite/sqflite.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart';

import '../app_settings.dart';
import '../data/db.dart';
import 'map_service.dart';
import 'tile_math.dart';

/// Penyimpanan tile peta yang diunduh langsung dari HP (di sekitar GPS).
/// Unduhan berulang di tempat lain akan menambah area, bukan mengganti.
class OfflineTileStore {
  OfflineTileStore._();
  static final OfflineTileStore instance = OfflineTileStore._();

  static const maxZoom = 15; // build Protomaps sampai z15
  static const _buildsUrl = 'https://build-metadata.protomaps.dev/builds.json';
  static const _buildBase = 'https://build.protomaps.com/';

  Database? _db;

  String get _path => AppDb.instance.abs(p.join('maps', 'offline_tiles.db'));

  Future<Database> _open() async {
    if (_db != null) return _db!;
    await Directory(p.dirname(_path)).create(recursive: true);
    _db = await openDatabase(
      _path,
      version: 1,
      onCreate: (db, v) async {
        await db.execute('''CREATE TABLE tiles(
        z INTEGER, x INTEGER, y INTEGER, gz INTEGER, data BLOB,
        PRIMARY KEY(z, x, y))''');
      },
    );
    return _db!;
  }

  Future<({int count, int bytes})> stats() async {
    if (!File(_path).existsSync()) return (count: 0, bytes: 0);
    final db = await _open();
    final r = await db.rawQuery(
      'SELECT COUNT(*) AS c, COALESCE(SUM(LENGTH(data)),0) AS b FROM tiles',
    );
    return (count: r.first['c'] as int, bytes: r.first['b'] as int);
  }

  Future<bool> hasTiles() async => (await stats()).count > 0;

  Future<void> clear() async {
    await _db?.close();
    _db = null;
    final f = File(_path);
    if (await f.exists()) await f.delete();
    MapService.instance.changed();
  }

  Future<Uint8List?> read(int z, int x, int y) async {
    final db = await _open();
    final r = await db.query(
      'tiles',
      columns: ['gz', 'data'],
      where: 'z=? AND x=? AND y=?',
      whereArgs: [z, x, y],
    );
    if (r.isEmpty) return null;
    final data = r.first['data'] as Uint8List;
    return r.first['gz'] == 1 ? Uint8List.fromList(gzip.decode(data)) : data;
  }

  /// URL build peta dunia Protomaps terbaru.
  static Future<String> latestBuildUrl() async {
    final client = HttpClient();
    try {
      final req = await client.getUrl(Uri.parse(_buildsUrl));
      final res = await req.close();
      if (res.statusCode != 200) {
        throw const AppError(AppErrorCode.mapList);
      }
      final list = jsonDecode(await res.transform(utf8.decoder).join()) as List;
      final keys = list.map((e) => (e as Map)['key'] as String).toList()
        ..sort();
      return _buildBase + keys.last;
    } finally {
      client.close();
    }
  }

  /// Unduh semua tile di sekitar [center]. [onProgress] dipanggil dengan
  /// (selesai, total). Set [cancel] ke true untuk berhenti.
  Future<int> downloadAround(
    LatLng center,
    double radiusKm, {
    void Function(int done, int total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    final wanted = tilesAround(center, radiusKm, maxZoom: maxZoom);
    final db = await _open();

    // Lewati tile yang sudah ada.
    final todo = <TileXYZ>[];
    for (final t in wanted) {
      final r = await db.query(
        'tiles',
        columns: ['z'],
        where: 'z=? AND x=? AND y=?',
        whereArgs: [t.z, t.x, t.y],
      );
      if (r.isEmpty) todo.add(t);
    }
    onProgress?.call(0, todo.length);
    if (todo.isEmpty) return 0;

    final archive = await PmTilesArchive.from(await latestBuildUrl());
    var done = 0;
    var bytes = 0;
    try {
      // Unduh per kelompok supaya bisa menampilkan progres & dibatalkan.
      const batch = 24;
      for (var i = 0; i < todo.length; i += batch) {
        if (isCancelled?.call() ?? false) break;
        final chunk = todo.sublist(i, (i + batch).clamp(0, todo.length));
        final idToXyz = {
          for (final t in chunk) ZXY(t.z, t.x, t.y).toTileId(): t,
        };
        final rows = <Map<String, Object?>>[];
        await for (final tile in archive.tiles(idToXyz.keys.toList())) {
          final t = idToXyz[tile.id]!;
          try {
            final gz = tile.compression == Compression.gzip;
            final data = gz ? tile.compressedBytes() : tile.bytes();
            rows.add({
              'z': t.z,
              'x': t.x,
              'y': t.y,
              'gz': gz ? 1 : 0,
              'data': Uint8List.fromList(data),
            });
            bytes += data.length;
          } on TileNotFoundException {
            // Laut / area kosong: tidak ada tile, abaikan.
          }
        }
        await db.transaction((txn) async {
          for (final r in rows) {
            await txn.insert(
              'tiles',
              r,
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
        });
        done += chunk.length;
        onProgress?.call(done, todo.length);
      }
    } finally {
      await archive.close();
      // Peta yang sedang tampil langsung memakai tile yang baru diunduh.
      if (done > 0) MapService.instance.changed();
    }
    return bytes;
  }
}

/// Sumber tile untuk peta dari [OfflineTileStore].
class OfflineTileProvider extends VectorTileProvider {
  @override
  int get maximumZoom => OfflineTileStore.maxZoom;

  @override
  int get minimumZoom => 0;

  @override
  TileProviderType get type => TileProviderType.vector;

  @override
  TileOffset get tileOffset => TileOffset.DEFAULT;

  @override
  Future<Uint8List> provide(TileIdentity tile) async {
    final data = await OfflineTileStore.instance.read(tile.z, tile.x, tile.y);
    if (data == null) {
      throw ProviderException(
        message: 'Tile belum diunduh: $tile',
        retryable: Retryable.none,
        statusCode: 404,
      );
    }
    return data;
  }
}
