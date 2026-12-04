import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haitatsu_navi/features/history_page.dart';
import 'package:haitatsu_navi/features/shell_page.dart';
import 'package:haitatsu_navi/l10n/app_localizations.dart';
import 'package:haitatsu_navi/theme.dart';
import 'package:latlong2/latlong.dart';
import 'package:haitatsu_navi/data/db.dart';
import 'package:haitatsu_navi/data/models.dart';
import 'package:haitatsu_navi/data/schema.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

DeliveryRecord _rec(
  List<int> areas, {
  int done = 1,
  DateTime? at,
  DeliveryStatus status = DeliveryStatus.unfinished,
}) {
  final t = at ?? DateTime(2026, 12, 1, 5);
  return DeliveryRecord(
    startedAt: t,
    finishedAt: t,
    areaIds: areas,
    areaNames: [for (final a in areas) 'A$a'],
    done: done,
    skipped: 10 - done,
    distanceM: 0,
    status: status,
    state: DeliveryState(
      segments: [for (final a in areas) (areaId: a, reversed: false)],
    ),
  );
}

void main() {
  sqfliteFfiInit();

  test('DeliveryState: JSON bolak-balik utuh', () {
    const st = DeliveryState(
      segments: [(areaId: 3, reversed: true), (areaId: 7, reversed: false)],
      doneStops: {11, 12, 15},
      unitsDone: {
        20: {0, 1, 3},
      },
      unitsSkipped: {
        20: {2},
      },
      currentStopId: 20,
      atStart: true,
      walked: 812.5,
    );
    final back = DeliveryState.decode(st.encode())!;
    expect(back.segments, st.segments);
    expect(back.doneStops, st.doneStops);
    expect(back.unitsDone, st.unitsDone);
    expect(back.unitsSkipped, st.unitsSkipped);
    expect(back.currentStopId, 20);
    expect(back.atStart, isTrue);
    expect(back.walked, 812.5);
    expect(DeliveryState.decode('rusak{'), isNull);
    expect(DeliveryState.decode(null), isNull);
  });

  test('migrasi v4 → v5: catatan lama berstatus selesai', () async {
    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await db.execute('''CREATE TABLE deliveries(
      id INTEGER PRIMARY KEY AUTOINCREMENT, started_at INTEGER NOT NULL,
      finished_at INTEGER NOT NULL, area_ids TEXT NOT NULL,
      area_names TEXT NOT NULL, done INTEGER NOT NULL,
      skipped INTEGER NOT NULL, distance_m REAL NOT NULL)''');
    await db.insert('deliveries', {
      'started_at': 1,
      'finished_at': 2,
      'area_ids': '[1]',
      'area_names': '["Chuo"]',
      'done': 5,
      'skipped': 0,
      'distance_m': 100.0,
    });
    await migrateV4ToV5(db);
    final r = DeliveryRecord.fromMap((await db.query('deliveries')).single);
    expect(r.unfinished, isFalse);
    expect(r.state, isNull);
    expect(r.done, 5);
    await db.close();
  });

  group('DB', () {
    late Directory dir;
    final db = AppDb.instance;
    setUp(() async {
      dir = await Directory.systemTemp.createTemp('hn_unf_');
      await db.open(dir: dir.path, factory: databaseFactoryFfi);
    });
    tearDown(() async {
      await db.close();
      await dir.delete(recursive: true);
    });

    test('simpan lalu perbarui catatan yang sama (upsert)', () async {
      final id = await db.saveDelivery(_rec([1], done: 1));
      final id2 = await db.saveDelivery(
        _rec([1], done: 4, status: DeliveryStatus.done).withId(id),
      );
      expect(id2, id);
      final all = await db.deliveries();
      expect(all, hasLength(1));
      expect(all.single.done, 4);
      expect(all.single.unfinished, isFalse);
      expect(all.single.state, isNull, reason: 'selesai: state dibuang');
    });

    test('hanya 5 progres belum selesai per wilayah', () async {
      final base = DateTime(2026, 12, 1);
      // 7 progres di wilayah 1 (yang terbaru paling akhir).
      for (var i = 0; i < 7; i++) {
        await db.saveDelivery(
          _rec(
            [1],
            done: i + 1,
            at: base.add(Duration(hours: i)),
          ),
        );
      }
      // Wilayah 2 dan catatan selesai tidak ikut terhapus.
      await db.saveDelivery(_rec([2], at: base));
      for (var i = 0; i < 3; i++) {
        await db.saveDelivery(_rec([1], status: DeliveryStatus.done, at: base));
      }

      final a1 = await db.deliveriesOfArea(1, onlyUnfinished: true);
      expect(a1, hasLength(5));
      expect(a1.map((r) => r.done), [7, 6, 5, 4, 3], reason: 'terbaru');
      expect(await db.deliveriesOfArea(2, onlyUnfinished: true), hasLength(1));
      expect(
        (await db.deliveriesOfArea(1)).where((r) => !r.unfinished),
        hasLength(3),
      );

      // Rute gabungan 1+2 dihitung untuk kedua wilayah.
      await db.saveDelivery(
        _rec([1, 2], done: 9, at: base.add(const Duration(days: 1))),
      );
      final again = await db.deliveriesOfArea(1, onlyUnfinished: true);
      expect(again, hasLength(5));
      expect(again.first.done, 9);
      expect(await db.deliveriesOfArea(2, onlyUnfinished: true), hasLength(2));
    });

    testWidgets('Riwayat: selesai & belum selesai dalam satu daftar', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.runAsync(() async {
        await db.saveDelivery(_rec([1], done: 3));
        await db.saveDelivery(_rec([1], done: 10, status: DeliveryStatus.done));
      });
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('id'),
          theme: buildTheme(AppPalette.ai, Brightness.light),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: const HistoryPage(),
        ),
      );
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)),
        );
        await tester.pump();
      }
      // Satu daftar: tanpa bagian terpisah, kedua jenis catatan tampil.
      expect(find.text('Progres belum selesai'), findsNothing);
      expect(find.byIcon(Icons.replay), findsOneWidget); // catatan selesai
      expect(find.text('Belum selesai'), findsOneWidget);
      expect(find.text('Lanjutkan'), findsOneWidget);
      expect(find.text('3/10'), findsOneWidget);
      expect(find.text('Selesai'), findsOneWidget); // label catatan selesai
      expect(tester.takeException(), isNull);
    });

    testWidgets('Riwayat per wilayah: hanya catatan wilayah itu', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.runAsync(() async {
        await db.saveDelivery(_rec([1], done: 3)); // belum selesai, wilayah 1
        await db.saveDelivery(
          _rec([1], done: 10, status: DeliveryStatus.done),
        ); // selesai, wilayah 1
        await db.saveDelivery(_rec([1, 2], done: 6)); // gabungan
        await db.saveDelivery(_rec([2], done: 4)); // wilayah lain
      });
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('id'),
          theme: buildTheme(AppPalette.ai, Brightness.light),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: const HistoryPage(areaId: 1, title: 'Chuo 1'),
        ),
      );
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)),
        );
        await tester.pump();
      }
      expect(find.text('Chuo 1'), findsOneWidget);
      expect(find.text('Belum selesai'), findsNWidgets(2));
      expect(find.text('Selesai'), findsOneWidget);
      expect(find.text('3/10'), findsOneWidget);
      expect(find.text('6/10'), findsOneWidget);
      expect(find.text('4/10'), findsNothing, reason: 'wilayah 2 saja');
      // Nama wilayah hanya tampil untuk rute gabungan.
      // Rute gabungan: rincian per wilayah (wilayah tes tidak ada → dihapus).
      expect(find.text('A1'), findsOneWidget);
      expect(find.text('A2'), findsOneWidget);
      expect(find.text('dihapus'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'Beranda: progres belum selesai + rincian wilayah yang dipilih',
      (tester) async {
        tester.view.physicalSize = const Size(360, 1400);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        late int a1, a2;
        await tester.runAsync(() async {
          final c = await db.saveCompany(Company(name: 'Yomiuri'));
          final paper = await db.savePaper(
            NewspaperType(companyId: c, name: '読売'),
          );
          final ids = <int>[];
          for (final (i, name) in [(0, 'Chuo 1'), (1, 'Chuo 2')]) {
            final a = await db.saveArea(Area(companyId: c, name: name));
            i == 0 ? a1 = a : a2 = a;
            for (var k = 0; k < 3; k++) {
              ids.add(
                await db.saveStop(
                  Stop(
                    areaId: a,
                    seq: k + 1,
                    pos: LatLng(35 + i * 0.01, 139 + k * 0.0005),
                    papers: {paper: 1},
                  ),
                ),
              );
            }
          }
          // Rute gabungan Chuo 2 → Chuo 1: dua rumah Chuo 2 sudah diantar.
          await db.saveDelivery(
            DeliveryRecord(
              startedAt: DateTime.now(),
              finishedAt: DateTime.now(),
              areaIds: [a2, a1],
              areaNames: const ['Chuo 2', 'Chuo 1'],
              done: 2,
              skipped: 4,
              distanceM: 0,
              status: DeliveryStatus.unfinished,
              state: DeliveryState(
                segments: [
                  (areaId: a2, reversed: false),
                  (areaId: a1, reversed: true),
                ],
                doneStops: {ids[3], ids[4]},
                currentStopId: ids[5],
                atStart: true,
              ),
            ),
          );
        });
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('id'),
            theme: buildTheme(AppPalette.ai, Brightness.light),
            localizationsDelegates: L10n.localizationsDelegates,
            supportedLocales: L10n.supportedLocales,
            home: const ShellPage(),
          ),
        );
        for (var i = 0; i < 6; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 60)),
          );
          await tester.pump();
        }
        final card = find.byType(Card).first;
        expect(find.text('Progres belum selesai'), findsOneWidget);
        expect(find.text('2 wilayah dipilih · urutan rute'), findsOneWidget);
        expect(find.text('2/6'), findsOneWidget, reason: 'total');
        expect(find.text('2/3'), findsOneWidget, reason: 'Chuo 2');
        expect(find.text('0/3'), findsOneWidget, reason: 'Chuo 1');
        expect(find.text('Lanjutkan'), findsOneWidget);
        expect(card, findsOneWidget);
        // Urutan rute: Chuo 2 (nomor 1) di atas Chuo 1 (nomor 2).
        expect(
          tester.getTopLeft(find.text('Chuo 2').first).dy,
          lessThan(tester.getTopLeft(find.text('Chuo 1').first).dy),
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}
