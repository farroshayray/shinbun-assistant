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

  DatabaseFactory? _factory;

  /// Buka lagi database yang sama (setelah [close], mis. saat backup).
  Future<void> reopen() => open(dir: docsDir, factory: _factory);

  /// [dir] & [factory] hanya diisi saat tes.
  Future<void> open({String? dir, DatabaseFactory? factory}) async {
    _factory = factory;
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
        if (from < 4) await migrateV3ToV4(db);
        if (from < 5) await migrateV4ToV5(db);
        if (from < 6) await migrateV5ToV6(db);
        if (from < 7) await migrateV6ToV7(db);
        if (from < 8) await migrateV7ToV8(db);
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

  // ---------- input tambahan (custom fields) ----------
  /// Input tambahan milik [companyIds] (beserta pilihannya), urut seq.
  Future<List<CustomField>> customFieldsFor(Iterable<int> companyIds) async {
    final ids = companyIds.toSet().toList();
    if (ids.isEmpty) return const [];
    final inList = List.filled(ids.length, '?').join(',');
    final rows = await db.query(
      'custom_fields',
      where: 'company_id IN ($inList)',
      whereArgs: ids,
      orderBy: 'company_id, seq, id',
    );
    if (rows.isEmpty) return const [];
    final fids = rows.map((r) => r['id'] as int).toList();
    final optRows = await db.query(
      'custom_options',
      where: 'field_id IN (${List.filled(fids.length, '?').join(',')})',
      whereArgs: fids,
      orderBy: 'seq, id',
    );
    final opts = <int, List<CustomOption>>{};
    for (final r in optRows) {
      (opts[r['field_id'] as int] ??= []).add(CustomOption.fromMap(r));
    }
    return [
      for (final r in rows)
        CustomField.fromMap(r, options: opts[r['id']] ?? const []),
    ];
  }

  Future<List<CustomField>> customFields(int companyId) =>
      customFieldsFor([companyId]);

  /// Input tambahan untuk wilayah [areaId] (milik perusahaannya).
  Future<List<CustomField>> customFieldsOfArea(int areaId) async {
    final r = await db.query(
      'areas',
      columns: ['company_id'],
      where: 'id=?',
      whereArgs: [areaId],
    );
    if (r.isEmpty) return const [];
    return customFields(r.first['company_id'] as int);
  }

  /// Simpan input beserta pilihannya (urutan pilihan = urutan daftar).
  /// Pilihan yang tidak ada lagi di daftar dihapus. Input baru ditaruh
  /// paling bawah.
  Future<int> saveCustomField(CustomField f) async {
    final id = await db.transaction((txn) async {
      int id;
      if (f.id == null) {
        final r = await txn.rawQuery(
          'SELECT COALESCE(MAX(seq),0)+1 AS n FROM custom_fields '
          'WHERE company_id=?',
          [f.companyId],
        );
        final m = f.toMap()
          ..remove('id')
          ..['seq'] = r.first['n'] as int;
        id = await txn.insert('custom_fields', m);
      } else {
        id = f.id!;
        await txn.update(
          'custom_fields',
          f.toMap(),
          where: 'id=?',
          whereArgs: [id],
        );
      }
      final keep = f.options.where((o) => o.id != null).map((o) => o.id);
      final old = await txn.query(
        'custom_options',
        columns: ['id'],
        where: 'field_id=?',
        whereArgs: [id],
      );
      for (final o in old) {
        if (!keep.contains(o['id'])) {
          await txn.delete(
            'custom_options',
            where: 'id=?',
            whereArgs: [o['id']],
          );
        }
      }
      for (var i = 0; i < f.options.length; i++) {
        final o = f.options[i];
        final m = {
          'field_id': id,
          'seq': i + 1,
          'name': o.name,
          'color': o.color,
        };
        if (o.id == null) {
          await txn.insert('custom_options', m);
        } else {
          await txn.update(
            'custom_options',
            m,
            where: 'id=?',
            whereArgs: [o.id],
          );
        }
      }
      return id;
    });
    return _touch(id);
  }

  Future<void> deleteCustomField(int id) async {
    await db.delete('custom_fields', where: 'id=?', whereArgs: [id]);
    _touch(null);
  }

  /// Urutkan input sesuai [ids].
  Future<void> reorderCustomFields(List<int> ids) async {
    await db.transaction((txn) async {
      for (var i = 0; i < ids.length; i++) {
        await txn.update(
          'custom_fields',
          {'seq': i + 1},
          where: 'id=?',
          whereArgs: [ids[i]],
        );
      }
    });
    _touch(null);
  }

  /// Jumlah rumah & kamar yang sudah mengisi input [f].
  Future<int> customFieldUse(CustomField f) async {
    if (f.id == null) return 0;
    final rows = [
      ...await db.rawQuery(
        'SELECT s.extras FROM stops s JOIN areas a ON a.id = s.area_id '
        'WHERE a.company_id = ? AND s.extras IS NOT NULL',
        [f.companyId],
      ),
      ...await db.rawQuery(
        'SELECT u.extras FROM units u JOIN stops s ON s.id = u.stop_id '
        'JOIN areas a ON a.id = s.area_id '
        'WHERE a.company_id = ? AND u.extras IS NOT NULL',
        [f.companyId],
      ),
    ];
    return rows
        .where(
          (r) => Extras.decode(r['extras'] as String?).fieldIds.contains(f.id),
        )
        .length;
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
    final units = await _unitsOf(ids, inList);
    return [
      for (final m in rows)
        Stop.fromMap(
          m,
          papers: papers[m['id']] ?? const {},
          photos: photos[m['id']] ?? const [],
          units: units[m['id']] ?? const [],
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
  /// Kamar (beserta korannya) untuk titik-titik [stopIds].
  Future<Map<int, List<Unit>>> _unitsOf(
    List<int> stopIds,
    String inList,
  ) async {
    final rows = await db.query(
      'units',
      where: 'stop_id IN ($inList)',
      whereArgs: stopIds,
      orderBy: 'stop_id, seq, id',
    );
    if (rows.isEmpty) return const {};
    final unitIds = rows.map((r) => r['id'] as int).toList();
    final paperRows = await db.query(
      'unit_papers',
      where: 'unit_id IN (${List.filled(unitIds.length, '?').join(',')})',
      whereArgs: unitIds,
    );
    final papers = <int, Map<int, int>>{};
    for (final r in paperRows) {
      (papers[r['unit_id'] as int] ??= {})[r['paper_id'] as int] =
          r['qty'] as int;
    }
    final out = <int, List<Unit>>{};
    for (final r in rows) {
      (out[r['stop_id'] as int] ??= []).add(
        Unit.fromMap(r, papers: papers[r['id']] ?? const {}),
      );
    }
    return out;
  }

  /// Simpan titik. Titik baru dengan [insertAt]: disisipkan di nomor urut
  /// itu; titik di wilayah yang sama dengan nomor ≥ [insertAt] bergeser +1.
  Future<int> saveStop(Stop s, {int? insertAt}) async {
    final id = await db.transaction((txn) async {
      int id;
      if (s.id == null) {
        final m = s.toMap()..remove('id');
        if (insertAt != null) {
          await txn.rawUpdate(
            'UPDATE stops SET seq = seq + 1 WHERE area_id = ? AND seq >= ?',
            [s.areaId, insertAt],
          );
          m['seq'] = insertAt;
        }
        id = await txn.insert('stops', m);
      } else {
        id = s.id!;
        await txn.update('stops', s.toMap(), where: 'id=?', whereArgs: [id]);
      }
      await txn.delete('stop_papers', where: 'stop_id=?', whereArgs: [id]);
      // Kamar: ganti seluruhnya (id kamar lama dipertahankan).
      final oldUnits = await txn.query(
        'units',
        columns: ['id'],
        where: 'stop_id=?',
        whereArgs: [id],
      );
      for (final u in oldUnits) {
        await txn.delete(
          'unit_papers',
          where: 'unit_id=?',
          whereArgs: [u['id']],
        );
      }
      await txn.delete('units', where: 'stop_id=?', whereArgs: [id]);
      if (s.isBuilding) {
        for (var i = 0; i < s.units.length; i++) {
          final u = s.units[i];
          final m = u.copyWith(seq: i + 1).toMap(id);
          if (u.id == null) m.remove('id');
          final uid = await txn.insert('units', m);
          for (final e in u.papers.entries) {
            if (e.value > 0) {
              await txn.insert('unit_papers', {
                'unit_id': uid,
                'paper_id': e.key,
                'qty': e.value,
              });
            }
          }
        }
      }
      // Koran gedung = jumlah kamar (dihitung saat dimuat), jadi tidak
      // disimpan di stop_papers.
      for (final e in (s.isBuilding ? const <int, int>{} : s.papers).entries) {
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
      for (final ph in s.photos) {
        if (ph.id == null) {
          await txn.insert('photos', {
            'stop_id': id,
            'path': ph.path,
            'thumb': ph.thumb,
            'bytes': ph.bytes,
            'luma': ph.luma,
            'light': ph.light,
          });
        } else {
          await txn.update(
            'photos',
            {'light': ph.light, if (ph.luma != null) 'luma': ph.luma},
            where: 'id=?',
            whereArgs: [ph.id],
          );
        }
      }
      return id;
    });
    return _touch(id);
  }

  /// Simpan tingkat terang foto lama yang baru diukur. Tanpa memberi tahu
  /// pendengar [changes] (hanya data bantu tampilan).
  Future<void> setPhotoLuma(String path, double luma) =>
      db.update('photos', {'luma': luma}, where: 'path=?', whereArgs: [path]);

  /// Simpan kecerahan pilihan pengguna untuk satu foto (null = otomatis),
  /// mis. langsung dari mode antar.
  Future<void> setPhotoLight(int id, double? light) async {
    await db.update('photos', {'light': light}, where: 'id=?', whereArgs: [id]);
    _touch(null);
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
  /// Batas progres belum selesai yang disimpan per wilayah.
  static const maxUnfinishedPerArea = 5;

  /// Simpan atau perbarui catatan. Untuk yang belum selesai, progres lama
  /// di wilayah yang sama dipangkas menjadi [maxUnfinishedPerArea].
  Future<int> saveDelivery(DeliveryRecord r) async {
    int id;
    if (r.id == null) {
      id = await db.insert('deliveries', r.toMap()..remove('id'));
    } else {
      id = r.id!;
      await db.update('deliveries', r.toMap(), where: 'id=?', whereArgs: [id]);
    }
    if (r.unfinished) await _pruneUnfinished(r.areaIds, keepId: id);
    return _touch(id);
  }

  /// Simpan paling banyak [maxUnfinishedPerArea] progres belum selesai
  /// (terbaru) per wilayah; [keepId] (yang sedang berjalan) selalu disimpan.
  Future<void> _pruneUnfinished(List<int> areaIds, {int? keepId}) async {
    final rows = await db.query(
      'deliveries',
      where: "status='unfinished'",
      orderBy: 'COALESCE(updated_at, finished_at) DESC, id DESC',
    );
    final records = rows.map(DeliveryRecord.fromMap).toList();
    final remove = <int>{};
    for (final area in areaIds) {
      final inArea = records
          .where((r) => r.areaIds.contains(area) && !remove.contains(r.id))
          .toList();
      var kept = inArea.any((r) => r.id == keepId) ? 1 : 0;
      for (final r in inArea) {
        if (r.id == keepId) continue;
        if (kept < maxUnfinishedPerArea) {
          kept++;
        } else {
          remove.add(r.id!);
        }
      }
    }
    for (final id in remove) {
      await db.delete('deliveries', where: 'id=?', whereArgs: [id]);
    }
  }

  Future<List<DeliveryRecord>> deliveries({int limit = 200}) async =>
      (await db.query(
        'deliveries',
        orderBy: 'COALESCE(updated_at, finished_at) DESC, id DESC',
        limit: limit,
      )).map(DeliveryRecord.fromMap).toList();

  /// Catatan yang melibatkan wilayah [areaId] (terbaru dulu).
  Future<List<DeliveryRecord>> deliveriesOfArea(
    int areaId, {
    bool onlyUnfinished = false,
  }) async => [
    for (final r in await deliveries(limit: 1000))
      if (r.areaIds.contains(areaId) && (!onlyUnfinished || r.unfinished)) r,
  ];

  Future<DeliveryRecord?> delivery(int id) async {
    final r = await db.query('deliveries', where: 'id=?', whereArgs: [id]);
    return r.isEmpty ? null : DeliveryRecord.fromMap(r.first);
  }

  Future<void> deleteDelivery(int id) async {
    await db.delete('deliveries', where: 'id=?', whereArgs: [id]);
    _touch(null);
  }
}
