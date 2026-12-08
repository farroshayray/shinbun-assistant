import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:haitatsu_navi/data/db.dart';
import 'package:haitatsu_navi/data/models.dart';
import 'package:haitatsu_navi/services/route_planner.dart';
import 'package:latlong2/latlong.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  group('saveStop(insertAt:) menyisipkan & menggeser urutan', () {
    sqfliteFfiInit();
    late Directory dir;
    final db = AppDb.instance;
    late int areaId, otherArea, paper;

    Stop stop(int area, int seq, String name, {Map<int, int>? papers}) => Stop(
      areaId: area,
      seq: seq,
      pos: LatLng(35 + seq / 1000, 139),
      namePlate: name,
      papers: papers,
    );

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('hn_ins_');
      await db.open(dir: dir.path, factory: databaseFactoryFfi);
      final c = await db.saveCompany(Company(name: 'X'));
      paper = await db.savePaper(NewspaperType(companyId: c, name: '読売'));
      areaId = await db.saveArea(Area(companyId: c, name: 'A'));
      otherArea = await db.saveArea(Area(companyId: c, name: 'B'));
      for (var i = 1; i <= 3; i++) {
        await db.saveStop(stop(areaId, i, 'a$i'));
        await db.saveStop(stop(otherArea, i, 'b$i'));
      }
    });
    tearDown(() async {
      await db.close();
      await dir.delete(recursive: true);
    });

    Future<List<String>> names(int area) async =>
        (await db.stops(area)).map((s) => '${s.seq}:${s.namePlate}').toList();

    test('di tengah', () async {
      final id = await db.saveStop(
        stop(areaId, 2, 'baru', papers: {paper: 2}),
        insertAt: 2,
      );
      expect(await names(areaId), ['1:a1', '2:baru', '3:a2', '4:a3']);
      final s = (await db.stops(areaId)).firstWhere((s) => s.id == id);
      expect(s.papers, {paper: 2});
      expect(await names(otherArea), ['1:b1', '2:b2', '3:b3']);
    });

    test('di awal', () async {
      await db.saveStop(stop(areaId, 1, 'baru'), insertAt: 1);
      expect(await names(areaId), ['1:baru', '2:a1', '3:a2', '4:a3']);
    });

    test('di akhir (tidak ada yang bergeser)', () async {
      await db.saveStop(stop(areaId, 4, 'baru'), insertAt: 4);
      expect(await names(areaId), ['1:a1', '2:a2', '3:a3', '4:baru']);
    });

    test('edit titik lama mengabaikan insertAt', () async {
      final s = (await db.stops(areaId))[1];
      await db.saveStop(
        Stop(
          id: s.id,
          areaId: s.areaId,
          seq: s.seq,
          pos: s.pos,
          namePlate: 'ubah',
        ),
        insertAt: 1,
      );
      expect(await names(areaId), ['1:a1', '2:ubah', '3:a3']);
    });
  });

  group('insertionFor', () {
    final area = Area(id: 1, companyId: 1, name: 'A');
    final area2 = Area(id: 2, companyId: 1, name: 'B');
    List<Stop> mk(int a, int n) => [
      for (var i = 1; i <= n; i++)
        Stop(id: a * 100 + i, areaId: a, seq: i, pos: const LatLng(35, 139)),
    ];

    // Rute: wilayah A maju (seq 1..3), lalu B mundur (seq 3..1).
    final segs = [
      Segment(area, mk(1, 3)),
      Segment(area2, mk(2, 3), reversed: true),
    ];
    final stops = [for (final s in segs) ...s.stops];
    final segOf = [
      for (var i = 0; i < segs.length; i++)
        for (final _ in segs[i].stops) i,
    ];

    test('wilayah maju: seq = seq tujuan', () {
      final r = insertionFor(segs, stops, segOf, 1, atStart: true);
      expect((r.seg, r.seq, r.at, r.before?.id), (0, 2, 1, 102));
    });

    test('wilayah mundur: seq = seq tujuan + 1', () {
      // indeks 4 = B seq 2 (urutan antar 3,2,1).
      final r = insertionFor(segs, stops, segOf, 4, atStart: true);
      expect((r.seg, r.seq, r.at, r.before?.id), (1, 3, 4, 202));
    });

    test('masih menuju start: sebelum rumah pertama', () {
      final r = insertionFor(segs, stops, segOf, 2, atStart: false);
      expect((r.seg, r.seq, r.at, r.before?.id), (0, 1, 0, 101));
    });

    test('semua selesai: di akhir rute', () {
      final r = insertionFor(segs, stops, segOf, stops.length, atStart: true);
      // Wilayah terakhir mundur: akhir antar = sebelum seq 1 → seq 1.
      expect((r.seg, r.seq, r.at, r.before), (1, 1, 6, null));
    });

    test('rute kosong', () {
      final r = insertionFor(const [], const [], const [], 0, atStart: true);
      expect((r.seg, r.seq, r.at), (0, 1, 0));
    });
  });
}
