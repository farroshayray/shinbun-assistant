import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:haitatsu_navi/data/db.dart';
import 'package:haitatsu_navi/data/models.dart';
import 'package:haitatsu_navi/services/route_planner.dart';
import 'package:latlong2/latlong.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test('wilayah selesai saat tujuan pindah wilayah / rute habis', () {
    const segOf = [0, 0, 0, 1, 1, 2];
    expect(finishedSegment(segOf, 0, 1), isNull, reason: 'masih wilayah 0');
    expect(finishedSegment(segOf, 2, 3), 0);
    // Rumah terakhir wilayah 0 dilewati karena sudah selesai: tetap wilayah 0.
    expect(finishedSegment(segOf, 1, 3), 0);
    expect(finishedSegment(segOf, 4, 5), 1);
    expect(finishedSegment(segOf, 5, 6), 2, reason: 'rute habis');
    expect(finishedSegment(segOf, 6, 7), isNull);
    expect(finishedSegment(const [], 0, 1), isNull);
  });

  test('progres "menuju kantor" tersimpan & terbaca', () {
    const st = DeliveryState(
      segments: [(areaId: 1, reversed: false)],
      currentStopId: 5,
      atStart: true,
      toOffice: true,
    );
    final back = DeliveryState.decode(st.encode())!;
    expect(back.toOffice, isTrue);
    expect(back.currentStopId, 5);
    // Progres lama (tanpa kolom kantor) tetap terbaca.
    expect(
      DeliveryState.decode('{"segments":[],"atStart":true}')!.toOffice,
      isFalse,
    );
  });

  group('database', () {
    sqfliteFfiInit();
    late Directory dir;
    final db = AppDb.instance;
    setUp(() async {
      dir = await Directory.systemTemp.createTemp('hn_office_');
      await db.open(dir: dir.path, factory: databaseFactoryFfi);
    });
    tearDown(() async {
      await db.close();
      await dir.delete(recursive: true);
    });

    test('lokasi kantor: simpan, ubah nama tetap, hapus', () async {
      final id = await db.saveCompany(Company(name: 'X'));
      expect((await db.companies()).single.office, isNull);
      var c = (await db.companies()).single;
      await db.saveCompany(c.copyWith(office: const LatLng(35.5, 139.5)));
      c = (await db.companies()).single;
      expect(c.office, const LatLng(35.5, 139.5));
      await db.saveCompany(c.copyWith(name: 'Y'));
      c = (await db.companies()).single;
      expect(c.office, const LatLng(35.5, 139.5), reason: 'tidak hilang');
      await db.saveCompany(c.copyWith(office: null));
      expect((await db.companies()).single.office, isNull);
      expect(c.id, id);
    });
  });
}
