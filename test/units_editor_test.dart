import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haitatsu_navi/data/models.dart';
import 'package:haitatsu_navi/l10n/app_localizations.dart';
import 'package:haitatsu_navi/theme.dart';
import 'package:haitatsu_navi/widgets/units_editor.dart';

void main() {
  testWidgets('tambah cepat: nomor naik otomatis & koran tersalin', (
    tester,
  ) async {
    final types = [
      NewspaperType(id: 1, name: '読売', color: 0xFF1E5AA8),
      NewspaperType(id: 2, name: '朝日', color: 0xFFD32F2F),
    ];
    var units = <Unit>[];
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('id'),
        theme: buildTheme(AppPalette.ai, Brightness.light),
        localizationsDelegates: L10n.localizationsDelegates,
        supportedLocales: L10n.supportedLocales,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, set) => ListView(
              children: [
                UnitsEditor(
                  units: units,
                  types: types,
                  onChanged: (u) => set(() => units = u),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    // Kamar pertama: ketik 101, pilih 読売, Tambah.
    await tester.enterText(find.byKey(const ValueKey('quick-room')), '101');
    await tester.tap(find.text('読売'));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('quick-add')));
    await tester.pump();
    expect(units.map((u) => u.room), ['101']);
    expect(units.single.papers, {1: 1});

    // Nomor berikutnya sudah terisi 102; tekan Tambah lagi.
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('quick-room')))
          .controller!
          .text,
      '102',
    );
    await tester.tap(find.byKey(const ValueKey('quick-add')));
    await tester.pump();
    expect(units.map((u) => u.room), ['101', '102']);
    expect(units[1].papers, {1: 1}); // koran tersalin
    expect(unitsCargo(units), {1: 2});
  });
}
