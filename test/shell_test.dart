import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haitatsu_navi/data/db.dart';
import 'package:haitatsu_navi/data/models.dart';
import 'package:haitatsu_navi/features/shell_page.dart';
import 'package:haitatsu_navi/l10n/app_localizations.dart';
import 'package:haitatsu_navi/theme.dart';
import 'package:latlong2/latlong.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Widget _app(Locale locale) => MaterialApp(
  locale: locale,
  theme: buildTheme(AppPalette.ai, Brightness.light),
  localizationsDelegates: L10n.localizationsDelegates,
  supportedLocales: L10n.supportedLocales,
  home: const ShellPage(),
);

/// Biarkan query database (isolate asli) selesai, lalu render ulang.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pump();
  }
}

void main() {
  sqfliteFfiInit();
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('hn_shell_');
    await AppDb.instance.open(dir: dir.path, factory: databaseFactoryFfi);
  });
  tearDown(() async {
    await AppDb.instance.close();
    await dir.delete(recursive: true);
  });

  for (final (code, labels, start2) in [
    (
      'id',
      ['Beranda', 'Perusahaan', 'Peta', 'Riwayat', 'Pengaturan'],
      'Mulai antar (2 wilayah)',
    ),
    (
      'en',
      ['Home', 'Companies', 'Map', 'History', 'Settings'],
      'Start delivery (2 areas)',
    ),
    ('ja', ['ホーム', '販売店', '地図', '履歴', '設定'], '配達開始（2区域）'),
  ]) {
    testWidgets('bottom bar 5 menu & pilih 2 wilayah ($code)', (tester) async {
      await tester.runAsync(() async {
        final db = AppDb.instance;
        final c = await db.saveCompany(Company(name: 'Yomiuri Chuo'));
        final paper = await db.savePaper(
          NewspaperType(companyId: c, name: '読売', color: 0xFF1E5AA8),
        );
        for (final (i, name) in [(0, 'Chuo 1'), (1, 'Chuo 2')]) {
          final a = await db.saveArea(Area(companyId: c, name: name));
          for (var k = 0; k < 3; k++) {
            await db.saveStop(
              Stop(
                areaId: a,
                seq: k + 1,
                pos: LatLng(35 + i * 0.01, 139 + k * 0.0005),
                papers: {paper: 1},
              ),
            );
          }
        }
      });

      await tester.pumpWidget(_app(Locale(code)));
      await _settle(tester);

      final bar = find.byType(NavigationBar);
      expect(bar, findsOneWidget);
      for (final t in labels) {
        expect(
          find.descendant(of: bar, matching: find.text(t)),
          findsOneWidget,
        );
      }

      // Beranda: perusahaan + dua wilayah dengan checkbox.
      expect(find.text('Yomiuri Chuo'), findsOneWidget);
      await tester.tap(find.text('Chuo 1'));
      await tester.tap(find.text('Chuo 2'));
      await tester.pump();
      expect(find.text(start2), findsOneWidget);
      // Muatan gabungan: 6 rumah × 1 読売.
      expect(find.textContaining('読売'), findsWidgets);

      // Tab Perusahaan menampilkan perusahaan.
      await tester.tap(
        find.descendant(of: bar, matching: find.text(labels[1])),
      );
      await _settle(tester);
      expect(find.text('Yomiuri Chuo'), findsWidgets);

      // Tab Riwayat kosong.
      await tester.tap(
        find.descendant(of: bar, matching: find.text(labels[3])),
      );
      await _settle(tester);
      expect(find.byIcon(Icons.history), findsWidgets);
    });
  }

  testWidgets('tanpa perusahaan: Beranda mengarahkan ke tab Perusahaan', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const Locale('en')));
    await _settle(tester);
    expect(find.text('Welcome to Haitatsu Navi'), findsOneWidget);
    await tester.tap(find.text('Go to Companies'));
    await _settle(tester);
    expect(find.text('No companies yet'), findsOneWidget);
  });
}
