import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import 'models.dart';
import 'schema.dart';

/// Nama perusahaan default saat data lama (v1) dimigrasi.
String defaultCompanyNameFor(String localeName) {
  final lang = localeName.split(RegExp('[_-]')).first.toLowerCase();
  return switch (lang) {
    'id' => 'Perusahaan saya',
    'ja' => 'マイ販売店',
    _ => 'My company',
  };
}

/// Akses database SQLite lokal (offline).
class AppDb {
  AppDb._();
  static final AppDb instance = AppDb._();

  // Nama file lama dipertahankan agar backup lama tetap bisa dipulihkan.
  static const dbFileName = 'shinbun.db';
  Database? _db;
  late String docsDir;

  /// Naik setiap kali data berubah; halaman di tab lain memuat ulang.
  final changes = ValueNotifier<int>(0);
  T _touch<T>(T v) {
    changes.value++;
    return v;
  }

  /// [dir] & [factory] hanya diisi saat tes.
  Future<void> open({String? dir, DatabaseFactory? factory}) async {
    docsDir = dir ?? (await getApplicationDocumentsDirectory()).path;
    final path = p.join(docsDir, dbFileName);
    final options = OpenDatabaseOptions(
      version: schemaVersion,
      // Foreign key baru dinyalakan setelah migrasi (onOpen), karena migrasi
      // menghapus & mengganti tabel; bila menyala, data anak ikut terhapus.
      onCreate: (db, v) => createSchema(db),
      onUpgrade: (db, from, to) async {
        if (from < 2) {
          await migrateV1ToV2(
            db,
            defaultCompanyName: defaultCompanyNameFor(
              await _savedLocale(db) ?? Platform.localeName,
            ),
          );
        }
        if (from < 3) await migrateV2ToV3(db);
      },
      onOpen: (db) => db.execute('PRAGMA foreign_keys = ON'),
    );
    _db = await (factory ?? databaseFactory).openDatabase(
      path,
      options: options,
    );
    _touch(null);
  }

  static Future<String?> _savedLocale(DatabaseExecutor db) async {
    try {
      final r = await db.query(
        'settings',
        where: 'key=?',
        whereArgs: ['locale'],
      );
      final v = r.isEmpty ? null : r.first['value'] as String?;
      return (v == null || v.isEmpty) ? null : v;
    } catch (_) {
      return null;
    }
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

  Future<void> setSetting(String key, String? value) => db.insert('settings', {
    'key': key,
    'value': value,
  }, conflictAlgorithm: ConflictAlgorithm.replace);

  // ---------- companies ----------
  Future<List<Company>> companies() async => (await db.query(
    'companies',
    orderBy: 'name COLLATE NOCASE',
  )).map(Company.fromMap).toList();

  Future<Company> company(int id) async => Company.fromMap(
    (await db.query('companies', where: 'id=?', whereArgs: [id])).first,
  );

  Future<int> saveCompany(Company c) async {
    if (c.id == null) {
      return _touch(await db.insert('companies', c.toMap()..remove('id')));
    }
    await db.update('companies', c.toMap(), where: 'id=?', whereArgs: [c.id]);
    return _touch(c.id!);
  }

  Future<void> deleteCompany(int id) async {
    for (final a in await areas(companyId: id)) {
      await deleteArea(a.id!);
    }
    await db.delete('companies', where: 'id=?', whereArgs: [id]);
    _touch(null);
  }

  // ---------- areas ----------
  Future<List<Area>> areas({int? companyId}) async => (await db.query(
    'areas',
    where: companyId == null ? null : 'company_id=?',
    whereArgs: companyId == null ? null : [companyId],
    orderBy: 'name COLLATE NOCASE',
  )).map(Area.fromMap).toList();

  Future<Area> area(int id) async => Area.fromMap(
    (await db.query('areas', where: 'id=?', whereArgs: [id])).first,
  );

  Future<int> saveArea(Area a) async {
    if (a.id == null) {
      return _touch(await db.insert('areas', a.toMap()..remove('id')));
    }
    await db.update('areas', a.toMap(), where: 'id=?', whereArgs: [a.id]);
    return _touch(a.id!);
  }

  /// Hapus wilayah beserta rumah & file fotonya.
  Future<void> deleteArea(int id) async {
    for (final s in await stops(id)) {
      await deleteStop(s);
    }
    await db.delete('areas', where: 'id=?', whereArgs: [id]);
    _touch(null);
  }

  // ---------- papers ----------
  /// Jenis koran milik [companyId], atau semua bila null.
  Future<List<NewspaperType>> papers({int? companyId}) async => (await db.query(
    'papers',
    where: companyId == null ? null : 'company_id=?',
    whereArgs: companyId == null ? null : [companyId],
    orderBy: 'id',
  )).map(NewspaperType.fromMap).toList();

  Future<int> savePaper(NewspaperType t) async {
    if (t.id == null) {
      return _touch(await db.insert('papers', t.toMap()..remove('id')));
    }
    await db.update('papers', t.toMap(), where: 'id=?', whereArgs: [t.id]);
    return _touch(t.id!);
  }

  Future<void> deletePaper(int id) async {
    await db.delete('papers', where: 'id=?', whereArgs: [id]);
    _touch(null);
  }

  // ---------- stops ----------
  Future<List<Stop>> stops(int areaId, {bool onlyActive = false}) async {
    final rows = await db.query(
      'stops',
      where: onlyActive ? 'area_id=? AND active=1' : 'area_id=?',
      whereArgs: [areaId],
      orderBy: 'seq',
    );
    return _hydrateAll(rows);
  }

  /// Semua rumah dari semua wilayah (untuk Peta & Cari).
  Future<List<Stop>> allStops() async =>
      _hydrateAll(await db.query('stops', orderBy: 'area_id, seq'));

  Future<List<Stop>> _hydrateAll(List<Map<String, Object?>> rows) async {
    if (rows.isEmpty) return [];
    final ids = rows.map((r) => r['id'] as int).toList();
    final inList = List.filled(ids.length, '?').join(',');
    final paperRows = await db.query(
      'stop_papers',
      where: 'stop_id IN ($inList)',
      whereArgs: ids,
    );
    final photoRows = await db.query(
      'photos',
      where: 'stop_id IN ($inList)',
      whereArgs: ids,
      orderBy: 'id',
    );
    final papers = <int, Map<int, int>>{};
    for (final r in paperRows) {
      (papers[r['stop_id'] as int] ??= {})[r['paper_id'] as int] =
          r['qty'] as int;
    }
    final photos = <int, List<StopPhoto>>{};
    for (final r in photoRows) {
      (photos[r['stop_id'] as int] ??= []).add(StopPhoto.fromMap(r));
    }
    return [
      for (final m in rows)
        Stop.fromMap(
          m,
          papers: papers[m['id']] ?? const {},
          photos: photos[m['id']] ?? const [],
        ),
    ];
  }

  Future<int> nextSeq(int areaId) async {
    final r = await db.rawQuery(
      'SELECT COALESCE(MAX(seq),0)+1 AS n FROM stops WHERE area_id=?',
      [areaId],
    );
    return r.first['n'] as int;
  }

  /// Simpan rumah beserta koran & foto. Foto yang dihapus dari daftar
  /// juga dihapus file-nya.
  Future<int> saveStop(Stop s) async {
    final id = await db.transaction((txn) async {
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
          await txn.insert('stop_papers', {
            'stop_id': id,
            'paper_id': e.key,
            'qty': e.value,
          });
        }
      }
      final old = await txn.query(
        'photos',
        where: 'stop_id=?',
        whereArgs: [id],
      );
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
    return _touch(id);
  }

  Future<void> deleteStop(Stop s) async {
    for (final ph in s.photos) {
      await _deleteFiles([ph.path, ph.thumb]);
    }
    await db.delete('stops', where: 'id=?', whereArgs: [s.id]);
    _touch(null);
  }

  Future<void> reorderStops(List<Stop> ordered) async {
    await db.transaction((txn) async {
      for (var i = 0; i < ordered.length; i++) {
        await txn.update(
          'stops',
          {'seq': i + 1},
          where: 'id=?',
          whereArgs: [ordered[i].id],
        );
      }
    });
    _touch(null);
  }

  Future<void> _deleteFiles(List<String> rels) async {
    for (final r in rels) {
      final f = File(abs(r));
      if (await f.exists()) await f.delete();
    }
  }

  // ---------- photos ----------
  Future<int> totalPhotoBytes() async {
    final r = await db.rawQuery(
      'SELECT COALESCE(SUM(bytes),0) AS b FROM photos',
    );
    return r.first['b'] as int;
  }

  Future<List<StopPhoto>> allPhotos() async =>
      (await db.query('photos')).map(StopPhoto.fromMap).toList();

  Future<void> updatePhoto(StopPhoto ph) =>
      db.update('photos', ph.toMap(), where: 'id=?', whereArgs: [ph.id]);

  // ---------- deliveries (riwayat) ----------
  Future<int> saveDelivery(DeliveryRecord r) async =>
      _touch(await db.insert('deliveries', r.toMap()..remove('id')));

  Future<List<DeliveryRecord>> deliveries({int limit = 200}) async =>
      (await db.query(
        'deliveries',
        orderBy: 'started_at DESC',
        limit: limit,
      )).map(DeliveryRecord.fromMap).toList();

  Future<void> deleteDelivery(int id) async {
    await db.delete('deliveries', where: 'id=?', whereArgs: [id]);
    _touch(null);
  }
}
