import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haitatsu_navi/data/db.dart';
import 'package:haitatsu_navi/data/models.dart';
import 'package:haitatsu_navi/l10n/app_localizations.dart';
import 'package:haitatsu_navi/services/photo_light.dart';
import 'package:haitatsu_navi/widgets/photo_viewer.dart';
import 'package:latlong2/latlong.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<List<int>> _png(Color c) async {
  final rec = ui.PictureRecorder();
  Canvas(rec).drawRect(const Rect.fromLTWH(0, 0, 32, 32), Paint()..color = c);
  final img = await rec.endRecording().toImage(32, 32);
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

void main() {
  test('kecerahan otomatis: gelap diterangkan, terang tidak diubah', () {
    expect(PhotoLight.autoGain(0.08), closeTo(3.5, 1e-9));
    expect(PhotoLight.autoGain(0.2), closeTo(2.25, 1e-9));
    expect(PhotoLight.autoGain(0.5), 1);
    expect(PhotoLight.autoGain(0), PhotoLight.maxAuto);
  });

  test('pilihan pengguna menimpa otomatis; sakelar mati = asli', () {
    final dark = StopPhoto(path: 'a', thumb: 'a_t', bytes: 1, luma: 0.1);
    expect(PhotoLight.gainFor(dark, auto: true), closeTo(3.5, 1e-9));
    expect(PhotoLight.gainFor(dark, auto: false), 1);
    expect(PhotoLight.gainFor(dark.copyWith(light: 1.8), auto: true), 1.8);
    expect(dark.copyWith(light: 2).copyWith(light: null).light, isNull);
    expect(dark.copyWith(light: 2).copyWith().light, 2);
  });

  testWidgets('ukur tingkat terang gambar', (tester) async {
    await tester.runAsync(() async {
      final black = await PhotoLight.measureLuma(await _png(Colors.black));
      final white = await PhotoLight.measureLuma(await _png(Colors.white));
      final grey = await PhotoLight.measureLuma(
        await _png(const Color(0xFF808080)),
      );
      expect(black, closeTo(0, 0.01));
      expect(white, closeTo(1, 0.01));
      expect(grey, closeTo(0.5, 0.02));
    });
  });

  group('DB', () {
    sqfliteFfiInit();
    late Directory dir;
    final db = AppDb.instance;
    setUp(() async {
      dir = await Directory.systemTemp.createTemp('hn_light_');
      await db.open(dir: dir.path, factory: databaseFactoryFfi);
    });
    tearDown(() async {
      await db.close();
      await dir.delete(recursive: true);
    });

    test('luma & kecerahan foto tersimpan dan bisa diubah', () async {
      final c = await db.saveCompany(Company(name: 'X'));
      final a = await db.saveArea(Area(companyId: c, name: 'A'));
      final ph = StopPhoto(
        path: 'p/1.jpg',
        thumb: 'p/1_t.jpg',
        bytes: 9,
        luma: 0.12,
      );
      await db.saveStop(
        Stop(areaId: a, seq: 1, pos: const LatLng(35, 139), photos: [ph]),
      );
      var s = (await db.stops(a)).single;
      expect(s.photos.single.luma, closeTo(0.12, 1e-9));
      expect(s.photos.single.light, isNull);

      await db.saveStop(
        Stop(
          id: s.id,
          areaId: a,
          seq: 1,
          pos: s.pos,
          photos: [s.photos.single.copyWith(light: 2.5)],
        ),
      );
      s = (await db.stops(a)).single;
      expect(s.photos.single.light, 2.5);

      // Langsung dari mode antar (tanpa tombol Simpan).
      await db.setPhotoLight(s.photos.single.id!, null);
      s = (await db.stops(a)).single;
      expect(s.photos.single.light, isNull);

      await db.setPhotoLuma('p/1.jpg', 0.3);
      s = (await db.stops(a)).single;
      expect(s.photos.single.luma, closeTo(0.3, 1e-9));
    });
  });

  testWidgets('layar penuh: slider & Otomatis mengirim kecerahan', (
    tester,
  ) async {
    final got = <double?>[];
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: L10n.localizationsDelegates,
        supportedLocales: L10n.supportedLocales,
        locale: const Locale('id'),
        home: PhotoViewerPage(
          photos: [
            StopPhoto(path: 'x.jpg', thumb: 'x_t.jpg', bytes: 1, luma: 0.5),
          ],
          onLightChanged: (i, l) => got.add(l),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('photo-light')));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byKey(const ValueKey('photo-light-slider')),
      const Offset(120, 0),
    );
    await tester.pumpAndSettle();
    expect(got, isNotEmpty);
    expect(got.last, greaterThan(1));
    await tester.tap(find.byKey(const ValueKey('photo-light-auto')));
    await tester.pumpAndSettle();
    expect(got.last, isNull);
  });
}
