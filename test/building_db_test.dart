import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:haitatsu_navi/data/db.dart';
import 'package:haitatsu_navi/data/models.dart';
import 'package:latlong2/latlong.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  late Directory dir;
  final db = AppDb.instance;
  late int areaId, yomiuri, asahi;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('hn_bld_');
    await db.open(dir: dir.path, factory: databaseFactoryFfi);
    final c = await db.saveCompany(Company(name: 'X'));
    yomiuri = await db.savePaper(NewspaperType(companyId: c, name: '読売'));
    asahi = await db.savePaper(NewspaperType(companyId: c, name: '朝日'));
    areaId = await db.saveArea(Area(companyId: c, name: 'A'));
  });
  tearDown(() async {
    await db.close();
    await dir.delete(recursive: true);
  });

  test('gedung: kamar & koran tersimpan, total koran = kamar aktif', () async {
    final id = await db.saveStop(
      Stop(
        areaId: areaId,
        seq: 1,
        pos: const LatLng(35, 139),
        namePlate: 'メゾン桜',
        isBuilding: true,
        dropMode: DropMode.door,
        units: [
          Unit(room: '101', papers: {yomiuri: 1}),
          Unit(room: '102', papers: {yomiuri: 1, asahi: 2}),
          Unit(room: '103', papers: {asahi: 1}, active: false),
        ],
      ),
    );

    final s = (await db.stops(areaId)).single;
    expect(s.id, id);
    expect(s.isBuilding, isTrue);
    expect(s.dropMode, DropMode.door);
    expect(s.units.map((u) => u.room), ['101', '102', '103']);
    expect(s.units[1].papers, {yomiuri: 1, asahi: 2});
    // Kamar 103 berhenti langganan → tidak dihitung.
    expect(s.papers, {yomiuri: 2, asahi: 2});
    expect(s.households, 2);
    expect(cargoOf([s]), {yomiuri: 2, asahi: 2});

    // Hapus satu kamar & ubah urutan → tersimpan, koran kamar ikut hilang.
    final edited = Stop(
      id: s.id,
      areaId: areaId,
      seq: 1,
      pos: s.pos,
      isBuilding: true,
      units: [s.units[1], s.units[0]],
    );
    await db.saveStop(edited);
    final s2 = (await db.stops(areaId)).single;
    expect(s2.units.map((u) => u.room), ['102', '101']);
    expect(s2.units.first.id, s.units[1].id); // id kamar dipertahankan
    final orphan = await db.db.rawQuery(
      'SELECT COUNT(*) AS n FROM unit_papers WHERE unit_id NOT IN (SELECT id FROM units)',
    );
    expect(orphan.first['n'], 0);

    // Hapus gedung → kamar ikut terhapus.
    await db.deleteStop(s2);
    expect((await db.db.query('units')).length, 0);
    expect((await db.db.query('unit_papers')).length, 0);
  });

  test('rumah biasa tidak berubah', () async {
    await db.saveStop(
      Stop(
        areaId: areaId,
        seq: 1,
        pos: const LatLng(35, 139),
        houseNo: '1-2',
        papers: {yomiuri: 1},
      ),
    );
    final s = (await db.stops(areaId)).single;
    expect(s.isBuilding, isFalse);
    expect(s.papers, {yomiuri: 1});
    expect(s.households, 1);
  });
}
