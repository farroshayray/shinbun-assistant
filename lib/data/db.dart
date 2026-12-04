import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import 'models.dart';

/// Akses database SQLite lokal (offline).
class AppDb {
  AppDb._();
  static final AppDb instance = AppDb._();

  static const dbFileName = 'shinbun.db';
  Database? _db;
  late String docsDir;

  Future<void> open() async {
    docsDir = (await getApplicationDocumentsDirectory()).path;
    _db = await openDatabase(
      p.join(docsDir, dbFileName),
      version: 1,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, v) async {
        await db.execute('''CREATE TABLE areas(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL, edition TEXT)''');
        await db.execute('''CREATE TABLE routes(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          area_id INTEGER NOT NULL REFERENCES areas(id) ON DELETE CASCADE,
          name TEXT NOT NULL, start_lat REAL, start_lng REAL, track TEXT)''');
        await db.execute('''CREATE TABLE stops(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          route_id INTEGER NOT NULL REFERENCES routes(id) ON DELETE CASCADE,
          seq INTEGER NOT NULL, lat REAL NOT NULL, lng REAL NOT NULL,
          house_no TEXT, name_plate TEXT, side TEXT, note TEXT,
          active INTEGER NOT NULL DEFAULT 1)''');
        await db.execute('''CREATE TABLE photos(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          stop_id INTEGER NOT NULL REFERENCES stops(id) ON DELETE CASCADE,
          path TEXT NOT NULL, thumb TEXT NOT NULL, bytes INTEGER NOT NULL)''');
        await db.execute('''CREATE TABLE papers(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL, color INTEGER NOT NULL)''');
        await db.execute('''CREATE TABLE stop_papers(
          stop_id INTEGER NOT NULL REFERENCES stops(id) ON DELETE CASCADE,
          paper_id INTEGER NOT NULL REFERENCES papers(id) ON DELETE CASCADE,
          qty INTEGER NOT NULL, PRIMARY KEY(stop_id, paper_id))''');
        await db.execute(
            'CREATE TABLE settings(key TEXT PRIMARY KEY, value TEXT)');
        // Contoh jenis koran awal (bisa diubah di Pengaturan).
        const defaults = {
          '読売': 0xFF1565C0,
          '朝日': 0xFFC62828,
          '毎日': 0xFF2E7D32,
          '日経': 0xFFEF6C00,
          '産経': 0xFF6A1B9A,
        };
        for (final e in defaults.entries) {
          await db.insert('papers', {'name': e.key, 'color': e.value});
        }
      },
    );
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }

  Database get db => _db!;

  String abs(String rel) => p.join(docsDir, rel);

  // ---------- settings ----------
  Future<String?> getSetting(String key) async {
    final r = await db.query('settings', where: 'key=?', whereArgs: [key]);
    return r.isEmpty ? null : r.first['value'] as String?;
  }

  Future<void> setSetting(String key, String? value) => db.insert(
      'settings', {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace);

  // ---------- areas ----------
  Future<List<Area>> areas() async =>
      (await db.query('areas', orderBy: 'name')).map(Area.fromMap).toList();

  Future<int> saveArea(Area a) async {
    if (a.id == null) return db.insert('areas', a.toMap()..remove('id'));
    await db.update('areas', a.toMap(), where: 'id=?', whereArgs: [a.id]);
    return a.id!;
  }

  Future<void> deleteArea(int id) async {
    for (final r in await routes(id)) {
      await deleteRoute(r.id!);
    }
    await db.delete('areas', where: 'id=?', whereArgs: [id]);
  }

  // ---------- routes ----------
  Future<List<DeliveryRoute>> routes(int areaId) async => (await db.query(
          'routes',
          where: 'area_id=?',
          whereArgs: [areaId],
          orderBy: 'name'))
      .map(DeliveryRoute.fromMap)
      .toList();

  Future<DeliveryRoute> route(int id) async => DeliveryRoute.fromMap(
      (await db.query('routes', where: 'id=?', whereArgs: [id])).first);

  Future<int> saveRoute(DeliveryRoute r) async {
    if (r.id == null) return db.insert('routes', r.toMap()..remove('id'));
    await db.update('routes', r.toMap(), where: 'id=?', whereArgs: [r.id]);
    return r.id!;
  }

  Future<void> deleteRoute(int id) async {
    for (final s in await stops(id)) {
      await deleteStop(s);
    }
    await db.delete('routes', where: 'id=?', whereArgs: [id]);
  }

  // ---------- papers ----------
  Future<List<NewspaperType>> papers() async =>
      (await db.query('papers', orderBy: 'id'))
          .map(NewspaperType.fromMap)
          .toList();

  Future<int> savePaper(NewspaperType t) async {
    if (t.id == null) return db.insert('papers', t.toMap()..remove('id'));
    await db.update('papers', t.toMap(), where: 'id=?', whereArgs: [t.id]);
    return t.id!;
  }

  Future<void> deletePaper(int id) =>
      db.delete('papers', where: 'id=?', whereArgs: [id]);

  // ---------- stops ----------
  Future<List<Stop>> stops(int routeId, {bool onlyActive = false}) async {
    final rows = await db.query('stops',
        where: onlyActive ? 'route_id=? AND active=1' : 'route_id=?',
        whereArgs: [routeId],
        orderBy: 'seq');
    final result = <Stop>[];
    for (final m in rows) {
      result.add(await _hydrate(m));
    }
    return result;
  }

  Future<Stop> _hydrate(Map<String, Object?> m) async {
    final id = m['id'] as int;
    final paperRows =
        await db.query('stop_papers', where: 'stop_id=?', whereArgs: [id]);
    final photoRows = await db.query('photos',
        where: 'stop_id=?', whereArgs: [id], orderBy: 'id');
    return Stop.fromMap(m,
        papers: {
          for (final r in paperRows) r['paper_id'] as int: r['qty'] as int
        },
        photos: photoRows.map(StopPhoto.fromMap).toList());
  }

  Future<int> nextSeq(int routeId) async {
    final r = await db.rawQuery(
        'SELECT COALESCE(MAX(seq),0)+1 AS n FROM stops WHERE route_id=?',
        [routeId]);
    return r.first['n'] as int;
  }

  /// Simpan rumah beserta koran & foto. Foto yang dihapus dari daftar
  /// juga dihapus file-nya.
  Future<int> saveStop(Stop s) async {
    return db.transaction((txn) async {
      int id;
      if (s.id == null) {
        id = await txn.insert('stops', s.toMap()..remove('id'));
      } else {
        id = s.id!;
        await txn.update('stops', s.toMap(), where: 'id=?', whereArgs: [id]);
      }
      await txn.delete('stop_papers', where: 'stop_id=?', whereArgs: [id]);
      for (final e in s.papers.entries) {
        if (e.value > 0) {
          await txn.insert('stop_papers',
              {'stop_id': id, 'paper_id': e.key, 'qty': e.value});
        }
      }
      final old = await txn.query('photos', where: 'stop_id=?', whereArgs: [id]);
      final keep = s.photos.where((ph) => ph.id != null).map((ph) => ph.id);
      for (final o in old) {
        if (!keep.contains(o['id'])) {
          await _deleteFiles([o['path'] as String, o['thumb'] as String]);
          await txn.delete('photos', where: 'id=?', whereArgs: [o['id']]);
        }
      }
      for (final ph in s.photos.where((ph) => ph.id == null)) {
        await txn.insert('photos', {
          'stop_id': id,
          'path': ph.path,
          'thumb': ph.thumb,
          'bytes': ph.bytes,
        });
      }
      return id;
    });
  }

  Future<void> deleteStop(Stop s) async {
    for (final ph in s.photos) {
      await _deleteFiles([ph.path, ph.thumb]);
    }
    await db.delete('stops', where: 'id=?', whereArgs: [s.id]);
  }

  Future<void> reorderStops(List<Stop> ordered) async {
    await db.transaction((txn) async {
      for (var i = 0; i < ordered.length; i++) {
        await txn.update('stops', {'seq': i + 1},
            where: 'id=?', whereArgs: [ordered[i].id]);
      }
    });
  }

  Future<void> _deleteFiles(List<String> rels) async {
    for (final r in rels) {
      final f = File(abs(r));
      if (await f.exists()) await f.delete();
    }
  }

  Future<int> totalPhotoBytes() async {
    final r = await db.rawQuery('SELECT COALESCE(SUM(bytes),0) AS b FROM photos');
    return r.first['b'] as int;
  }

  Future<List<StopPhoto>> allPhotos() async =>
      (await db.query('photos')).map(StopPhoto.fromMap).toList();

  Future<void> updatePhoto(StopPhoto ph) => db.update('photos', ph.toMap(),
      where: 'id=?', whereArgs: [ph.id]);
}
