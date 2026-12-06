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
      await db.saveCompany(Company(name: 'Yomiuri Chuo'));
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
      await db.setSetting('auto_advance', '0');
      await setLocale('en');
      await setThemeMode(ThemeMode.light);
      File('${photos.path}/a.jpg').deleteSync();
      File('${photos.path}/b.jpg').writeAsBytesSync([5]);

      final v = MapService.instance.version.value;
      await BackupService.restoreZip(zip);

      expect((await db.companies()).map((c) => c.name), ['Yomiuri Chuo']);
      expect(await db.getSetting('auto_advance'), '1');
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
