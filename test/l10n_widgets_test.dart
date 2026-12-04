import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haitatsu_navi/data/models.dart';
import 'package:haitatsu_navi/l10n/app_localizations.dart';
import 'package:haitatsu_navi/services/geo.dart';
import 'package:haitatsu_navi/theme.dart';
import 'package:haitatsu_navi/widgets/color_picker.dart';
import 'package:haitatsu_navi/widgets/common.dart';

Widget _app(Locale locale, Widget child) => MaterialApp(
  locale: locale,
  theme: buildTheme(AppPalette.ai, Brightness.light),
  localizationsDelegates: L10n.localizationsDelegates,
  supportedLocales: L10n.supportedLocales,
  home: Scaffold(body: child),
);

void main() {
  for (final (code, left, right) in [
    ('id', 'KIRI', 'KANAN'),
    ('en', 'LEFT', 'RIGHT'),
    ('ja', '左', '右'),
  ]) {
    testWidgets('SideBadge diterjemahkan ($code)', (tester) async {
      await tester.pumpWidget(
        _app(
          Locale(code),
          const Column(
            children: [SideBadge(Side.left, big: true), SideBadge(Side.right)],
          ),
        ),
      );
      expect(find.text(left), findsOneWidget);
      expect(find.text(right), findsOneWidget);
    });
  }

  testWidgets('PaperChips & teks kosong', (tester) async {
    final types = [
      NewspaperType(id: 1, name: '読売', color: 0xFF1E5AA8),
      NewspaperType(id: 2, name: 'スポニチ', color: 0xFFFBC02D),
    ];
    await tester.pumpWidget(
      _app(
        const Locale('en'),
        Column(
          children: [
            PaperChips(papers: const {1: 2, 2: 1}, types: types),
            PaperChips(papers: const {}, types: types),
          ],
        ),
      ),
    );
    expect(find.textContaining('読売'), findsOneWidget);
    expect(find.text('No newspapers yet'), findsOneWidget);
  });

  test('onColor: teks gelap di warna terang, putih di warna gelap', () {
    expect(onColor(const Color(0xFFFBC02D)), Colors.black87); // kuning
    expect(onColor(const Color(0xFF1E5AA8)), Colors.white); // biru tua
  });

  testWidgets('Pemilih warna mengembalikan warna dari palet', (tester) async {
    int? result;
    await tester.pumpWidget(
      _app(
        const Locale('ja'),
        Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await showColorPicker(
              context,
              initial: 0xFF1E5AA8,
              label: '読売',
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('色'), findsOneWidget); // judul dialog (ja)
    // Ketuk swatch pertama di palet (merah tua), lalu simpan.
    final swatches = find.byWidgetPredicate(
      (w) =>
          w is AnimatedContainer &&
          (w.decoration as BoxDecoration?)?.color == Color(colorPalette.first),
    );
    await tester.tap(swatches);
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(result, colorPalette.first);
  });
}
