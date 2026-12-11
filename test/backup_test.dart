import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haitatsu_navi/app_settings.dart';
import 'package:haitatsu_navi/data/db.dart';
import 'package:haitatsu_navi/data/models.dart';
import 'package:haitatsu_navi/features/drive_backup_page.dart';
import 'package:haitatsu_navi/l10n/app_localizations.dart';
import 'package:haitatsu_navi/services/backup_service.dart';
import 'package:haitatsu_navi/services/drive_backup.dart';
import 'package:haitatsu_navi/services/map_service.dart';
import 'package:haitatsu_navi/theme.dart';
import 'package:latlong2/latlong.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  late Directory dir;
  final db = AppDb.instance;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('hn_bak_');
    await db.open(dir: dir.path, factory: databaseFactoryFfi);
  });
  tearDown(() async {
    await db.close();
    await dir.delete(recursive: true);
  });

  test(
    'branding: tema merek diterapkan sekali, lalu pilihan pengguna tetap',
    () async {
      await db.setSetting('palette', 'sakura'); // pilihan lama sebelum branding
      await loadLook();
      expect(appLook.value.palette, AppPalette.haitatsu);
      await setPalette(AppPalette.matcha); // pengguna memilih lagi
      await loadLook();
      expect(appLook.value.palette, AppPalette.matcha);
    },
  );

  test('nama file backup bertanggal', () {
    expect(
      BackupService.fileName(DateTime(2026, 12, 4, 5, 7)),
      'haitatsu-navi-2026-12-04_0507.zip',
    );
  });

  test(
    'backup → ubah data → pulihkan: data, foto & pengaturan kembali',
    () async {
      // Data + pengaturan + foto.
      final cId = await db.saveCompany(
        Company(name: 'Yomiuri Chuo', office: const LatLng(35.01, 139.02)),
      );
      final aId = await db.saveArea(Area(companyId: cId, name: 'A'));
      await db.saveStop(
        Stop(
          areaId: aId,
          seq: 1,
          pos: const LatLng(35, 139),
          photos: [
            StopPhoto(
              path: 'photos/a.jpg',
              thumb: 'photos/a.jpg',
              bytes: 4,
              luma: 0.07,
              light: 2.6, // kecerahan yang diatur pengguna
            ),
          ],
        ),
      );
      // Input tambahan perusahaan + isian rumah & kamar gedung.
      final fId = await db.saveCustomField(
        CustomField(
          companyId: cId,
          name: 'Cara lipat',
          options: const [
            CustomOption(name: 'Lipat 3'),
            CustomOption(name: 'Digulung'),
          ],
        ),
      );
      final opts = (await db.customFields(cId)).single.options;
      await db.saveStop(
        Stop(
          areaId: aId,
          seq: 2,
          pos: const LatLng(35.001, 139),
          isBuilding: true,
          units: [
            Unit(
              room: '101',
              extras: Extras.empty.withChoices(fId, {opts[1].id!: 1}),
            ),
          ],
          extras: Extras.empty.withChoices(fId, {opts[0].id!: 1}),
        ),
      );
      final house = (await db.stops(aId)).first;
      await db.saveStop(
        Stop(
          id: house.id,
          areaId: aId,
          seq: 1,
          pos: house.pos,
          photos: house.photos,
          extras: Extras.empty.withChoices(fId, {opts[0].id!: 1}),
        ),
      );
      await setPhotoAutoLight(false);
      await db.setSetting('deliver_split', '0.55');
      await db.setSetting('snap_track', '1');
      await db.setSetting('auto_advance', '1');
      await setLocale('ja');
      await setThemeMode(ThemeMode.dark);
      final photos = Directory(db.abs('photos'))..createSync(recursive: true);
      File('${photos.path}/a.jpg').writeAsBytesSync([1, 2, 3, 4]);
      // Peta offline milik HP ini (tidak ikut backup, tapi tetap dipakai).
      final maps = Directory(db.abs('maps'))..createSync(recursive: true);
      File('${maps.path}/m.pmtiles').writeAsBytesSync([9]);
      await db.setSetting('map_file', 'maps/m.pmtiles');

      final out = Directory('${dir.path}/out')..createSync();
      final zip = await BackupService.buildZip(dir: out);
      expect(zip.existsSync(), isTrue);

      // Setelah backup, data & pengaturan berubah.
      await db.saveCompany(Company(name: 'Asahi'));
      await db.deleteCustomField(fId);
      final st = (await db.stops(aId)).first;
      await db.setPhotoLight(st.photos.single.id!, null);
      await setPhotoAutoLight(true);
      await db.setSetting('deliver_split', '0.3');
      await db.setSetting('snap_track', '0');
      await db.setSetting('auto_advance', '0');
      await setLocale('en');
      await setThemeMode(ThemeMode.light);
      File('${photos.path}/a.jpg').deleteSync();
      File('${photos.path}/b.jpg').writeAsBytesSync([5]);

      final v = MapService.instance.version.value;
      await BackupService.restoreZip(zip);

      expect((await db.companies()).map((c) => c.name), ['Yomiuri Chuo']);
      expect(
        (await db.companies()).single.office,
        const LatLng(35.01, 139.02),
        reason: 'lokasi kantor ikut backup',
      );
      expect(await db.getSetting('auto_advance'), '1');
      // Input tambahan & isiannya kembali.
      final restored = (await db.customFields(cId)).single;
      expect(restored.name, 'Cara lipat');
      expect(restored.options.map((o) => o.name), ['Lipat 3', 'Digulung']);
      final rs = await db.stops(aId);
      expect(rs.first.extras.choicesFor(restored), {opts[0].id!: 1});
      expect(rs.last.units.single.extras.choicesFor(restored), {
        opts[1].id!: 1,
      });
      // Kecerahan foto & pengaturan tampilan antar ikut kembali.
      final ph = (await db.stops(aId)).first.photos.single;
      expect(ph.light, 2.6);
      expect(ph.luma, closeTo(0.07, 1e-9));
      expect(photoAutoLight.value, isFalse, reason: 'langsung berlaku');
      expect(await db.getSetting('deliver_split'), '0.55');
      expect(await db.getSetting('snap_track'), '1');
      expect(appLocale.value, const Locale('ja'), reason: 'langsung berlaku');
      expect(appLook.value.mode, ThemeMode.dark);
      expect(File('${photos.path}/a.jpg').readAsBytesSync(), [1, 2, 3, 4]);
      expect(File('${photos.path}/b.jpg').existsSync(), isFalse);
      expect(await db.getSetting('map_file'), 'maps/m.pmtiles');
      expect(MapService.instance.version.value, greaterThan(v));
    },
  );

  test('file bukan backup ditolak', () async {
    final bad = File('${dir.path}/bad.zip');
    // ZIP kosong yang valid.
    bad.writeAsBytesSync([
      0x50, 0x4b, 0x05, 0x06, 0, 0, 0, 0, 0, 0, 0, 0, //
      0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    ]);
    await expectLater(BackupService.restoreZip(bad), throwsA(isA<AppError>()));
  });

  testWidgets(
    'halaman Drive: tombol masuk (atau penjelasan bila belum diatur)',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('id'),
          theme: buildTheme(AppPalette.ai, Brightness.light),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: const DriveBackupPage(),
        ),
      );
      await tester.pump();
      expect(find.text('Backup Google Drive'), findsOneWidget);
      final ready = DriveBackup.instance.configured;
      expect(
        find.text('Login Google belum disiapkan'),
        ready ? findsNothing : findsOneWidget,
      );
      expect(
        find.text('Masuk dengan Google'),
        ready ? findsOneWidget : findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
