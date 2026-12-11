import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:haitatsu_navi/data/db.dart';
import 'package:haitatsu_navi/services/geo.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Skema v1 persis seperti versi lama aplikasi.
Future<void> _createV1(Database db) async {
  await db.execute(
    'CREATE TABLE areas(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, edition TEXT)',
  );
  await db.execute('''CREATE TABLE routes(id INTEGER PRIMARY KEY AUTOINCREMENT,
    area_id INTEGER NOT NULL REFERENCES areas(id) ON DELETE CASCADE,
    name TEXT NOT NULL, start_lat REAL, start_lng REAL, track TEXT)''');
  await db.execute('''CREATE TABLE stops(id INTEGER PRIMARY KEY AUTOINCREMENT,
    route_id INTEGER NOT NULL REFERENCES routes(id) ON DELETE CASCADE,
    seq INTEGER NOT NULL, lat REAL NOT NULL, lng REAL NOT NULL,
    house_no TEXT, name_plate TEXT, side TEXT, note TEXT,
    active INTEGER NOT NULL DEFAULT 1)''');
  await db.execute('''CREATE TABLE photos(id INTEGER PRIMARY KEY AUTOINCREMENT,
    stop_id INTEGER NOT NULL REFERENCES stops(id) ON DELETE CASCADE,
    path TEXT NOT NULL, thumb TEXT NOT NULL, bytes INTEGER NOT NULL)''');
  await db.execute(
    'CREATE TABLE papers(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, color INTEGER NOT NULL)',
  );
  await db.execute('''CREATE TABLE stop_papers(
    stop_id INTEGER NOT NULL REFERENCES stops(id) ON DELETE CASCADE,
    paper_id INTEGER NOT NULL REFERENCES papers(id) ON DELETE CASCADE,
    qty INTEGER NOT NULL, PRIMARY KEY(stop_id, paper_id))''');
  await db.execute('CREATE TABLE settings(key TEXT PRIMARY KEY, value TEXT)');
}

void main() {
  sqfliteFfiInit();
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('hn_mig_');
  });
  tearDown(() async {
    await AppDb.instance.close();
    await dir.delete(recursive: true);
  });

  test('migrasi v1 → v2 mempertahankan semua data', () async {
    final path = p.join(dir.path, AppDb.dbFileName);
    final v1 = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) => _createV1(db),
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      ),
    );
    // Area "Chuo" dengan 2 rute, area "Kita" dengan 1 rute.
    await v1.insert('areas', {'id': 1, 'name': 'Chuo'});
    await v1.insert('areas', {'id': 2, 'name': 'Kita'});
    await v1.insert('routes', {
      'id': 10,
      'area_id': 1,
      'name': 'Pagi',
      'start_lat': 35.0,
      'start_lng': 139.0,
      'track': '[[35.0,139.0],[35.001,139.0]]',
    });
    await v1.insert('routes', {'id': 11, 'area_id': 1, 'name': 'Sore'});
    await v1.insert('routes', {'id': 12, 'area_id': 2, 'name': 'Pagi'});
    await v1.insert('papers', {'id': 1, 'name': '読売', 'color': 1});
    await v1.insert('papers', {'id': 2, 'name': '朝日', 'color': 2});
    await v1.insert('settings', {'key': 'locale', 'value': 'id'});
    for (var i = 0; i < 3; i++) {
      await v1.insert('stops', {
        'id': 100 + i,
        'route_id': 10,
        'seq': i + 1,
        'lat': 35.0,
        'lng': 139.0,
        'house_no': '1-$i',
        'side': i.isEven ? 'L' : 'R',
        'active': 1,
      });
      await v1.insert('stop_papers', {
        'stop_id': 100 + i,
        'paper_id': 1,
        'qty': i + 1,
      });
      await v1.insert('photos', {
        'stop_id': 100 + i,
        'path': 'p$i',
        'thumb': 't$i',
        'bytes': 10,
      });
    }
    await v1.insert('stops', {
      'id': 200,
      'route_id': 12,
      'seq': 1,
      'lat': 35.1,
      'lng': 139.1,
      'active': 0,
    });
    await v1.close();

    // Buka dengan aplikasi baru → migrasi otomatis.
    await AppDb.instance.open(dir: dir.path, factory: databaseFactoryFfi);
    final db = AppDb.instance;

    final companies = await db.companies();
    expect(companies.map((c) => c.name), [
      'Perusahaan saya',
    ]); // dari locale 'id'
    final cid = companies.single.id!;

    final papers = await db.papers(companyId: cid);
    expect(papers.map((p) => p.name), ['読売', '朝日']);
    // v3: romaji terisi otomatis dari daftar koran Jepang.
    expect(papers.map((p) => p.romaji), ['Yomiuri', 'Asahi']);

    final areas = await db.areas(companyId: cid);
    expect(areas.map((a) => a.name).toSet(), {
      'Chuo – Pagi',
      'Chuo – Sore',
      'Kita',
    });
    final pagi = areas.firstWhere((a) => a.name == 'Chuo – Pagi');
    expect(pagi.id, 10);
    expect(pagi.start, isNotNull);
    expect(pagi.track.length, 2);

    final stops = await db.stops(10);
    expect(stops.length, 3);
    expect(stops.map((s) => s.houseNo), ['1-0', '1-1', '1-2']);
    expect(stops.map((s) => s.side), [Side.left, Side.right, Side.left]);
    expect(stops.map((s) => s.papers[1]), [1, 2, 3]);
    expect(stops.every((s) => s.photos.length == 1), isTrue);
    // v6: foto lama belum diukur & ikut kecerahan otomatis.
    expect(
      stops.every(
        (s) => s.photos.single.luma == null && s.photos.single.light == null,
      ),
      isTrue,
    );
    // v4: rumah lama tetap rumah biasa, tanpa kamar.
    expect(stops.every((s) => !s.isBuilding && s.units.isEmpty), isTrue);
    // v7: belum ada input tambahan; isian rumah lama kosong.
    expect(await db.customFields(cid), isEmpty);
    // v8: kantor belum diatur.
    expect((await db.companies()).every((c) => c.office == null), isTrue);
    expect(stops.every((s) => s.extras.isEmpty), isTrue);
    expect(stops.first.households, 1);

    final kita = await db.stops(12);
    expect(kita.single.active, isFalse);

    // Foreign key aktif setelah migrasi: hapus wilayah → rumah ikut hilang.
    await db.deleteArea(10);
    expect(await db.stops(10), isEmpty);
    expect((await db.allPhotos()).length, 0);

    // Tabel riwayat tersedia.
    expect(await db.deliveries(), isEmpty);
  });

  test('instalasi baru langsung skema v2', () async {
    await AppDb.instance.open(dir: dir.path, factory: databaseFactoryFfi);
    expect(await AppDb.instance.companies(), isEmpty);
    expect(await AppDb.instance.deliveries(), isEmpty);
  });
}
