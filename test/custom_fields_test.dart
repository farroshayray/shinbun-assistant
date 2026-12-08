import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haitatsu_navi/data/db.dart';
import 'package:haitatsu_navi/data/models.dart';
import 'package:haitatsu_navi/features/custom_field_page.dart';
import 'package:haitatsu_navi/l10n/app_localizations.dart';
import 'package:haitatsu_navi/theme.dart';
import 'package:haitatsu_navi/widgets/extras_editor.dart';
import 'package:haitatsu_navi/widgets/units_editor.dart';
import 'package:latlong2/latlong.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

CustomField _field(int id, FieldKind kind, {bool show = true}) => CustomField(
  id: id,
  companyId: 1,
  name: 'F$id',
  kind: kind,
  showDeliver: show,
  options: [
    CustomOption(id: id * 10 + 1, name: 'A$id', color: 0xFF1E5AA8),
    CustomOption(id: id * 10 + 2, name: 'B$id', color: 0xFFD32F2F),
  ],
);

Widget _app(Widget child) => MaterialApp(
  locale: const Locale('id'),
  theme: buildTheme(AppPalette.ai, Brightness.light),
  localizationsDelegates: L10n.localizationsDelegates,
  supportedLocales: L10n.supportedLocales,
  home: Scaffold(body: ListView(children: [child])),
);

void main() {
  group('Extras', () {
    final single = _field(1, FieldKind.single);
    final qty = _field(2, FieldKind.qty);
    final text = CustomField(
      id: 3,
      companyId: 1,
      name: 'Kode',
      kind: FieldKind.text,
    );

    test('JSON bolak-balik & nilai kosong dibuang', () {
      final e = Extras.empty
          .withChoices(1, {11: 1, 12: 0})
          .withChoices(2, {21: 2, 22: 1})
          .withText(3, 'A-12')
          .withText(4, '   ');
      expect(e.fieldIds.toSet(), {1, 2, 3});
      final back = Extras.decode(e.encode());
      expect(back, e);
      expect(back.choices(1), {11: 1});
      expect(back.choices(2), {21: 2, 22: 1});
      expect(back.text(3), 'A-12');
      expect(Extras.empty.encode(), isNull);
      expect(Extras.decode('bukan json'), Extras.empty);
    });

    test('ikut jenis input saat ini & buang yang sudah dihapus', () {
      final e = Extras.empty
          .withChoices(1, {12: 1, 11: 1, 99: 1})
          .withChoices(2, {21: 3})
          .withText(3, 'x')
          .withText(7, 'input terhapus');
      // Pilih satu: pilihan pertama menurut urutan, pilihan terhapus dibuang.
      expect(e.choicesFor(single), {11: 1});
      expect(e.choicesFor(single.copyWith(kind: FieldKind.multi)), {
        11: 1,
        12: 1,
      });
      // Jumlah → tanpa jumlah jadi 1.
      expect(e.choicesFor(qty), {21: 3});
      expect(e.choicesFor(qty.copyWith(kind: FieldKind.multi)), {21: 1});
      expect(e.textFor(text), 'x');
      final p = e.prune([single, qty, text]);
      expect(p.fieldIds.toSet(), {1, 2, 3});
      expect(p.choices(1), {11: 1});
    });

    test('gabungan kamar gedung', () {
      final a = Extras.empty.withChoices(1, {11: 1}).withText(3, 'x');
      final b = Extras.empty.withChoices(1, {11: 1}).withChoices(2, {21: 2});
      final c = Extras.empty.withChoices(1, {12: 1}).withText(3, 'y');
      final sum = Extras.sum([a, b, c], [single, qty, text]);
      expect(sum.choices(1), {11: 2, 12: 1});
      expect(sum.choices(2), {21: 2});
      expect(sum.text(3), 'x / y');
    });
  });

  group('database', () {
    sqfliteFfiInit();
    late Directory dir;
    final db = AppDb.instance;
    late int cId, aId;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('hn_cf_');
      await db.open(dir: dir.path, factory: databaseFactoryFfi);
      cId = await db.saveCompany(Company(name: 'X'));
      aId = await db.saveArea(Area(companyId: cId, name: 'A'));
    });
    tearDown(() async {
      await db.close();
      await dir.delete(recursive: true);
    });

    test('simpan, urutkan, hapus pilihan & hapus input', () async {
      final f1 = await db.saveCustomField(
        CustomField(
          companyId: cId,
          name: 'Lipat',
          options: const [
            CustomOption(name: 'L2'),
            CustomOption(name: 'L3'),
            CustomOption(name: 'Gulung'),
          ],
        ),
      );
      final f2 = await db.saveCustomField(
        CustomField(companyId: cId, name: 'Kode', kind: FieldKind.text),
      );
      var fs = await db.customFields(cId);
      expect(fs.map((f) => f.id), [f1, f2]);
      expect(fs.first.options.map((o) => o.name), ['L2', 'L3', 'Gulung']);
      expect(fs.last.kind, FieldKind.text);
      expect(await db.customFieldsOfArea(aId), hasLength(2));

      // Ubah: hapus L2, urutkan ulang, ganti nama, sembunyikan saat antar.
      final o = fs.first.options;
      await db.saveCustomField(
        fs.first.copyWith(
          name: 'Cara lipat',
          showDeliver: false,
          options: [
            o[2],
            o[1].copyWith(name: 'Lipat 3'),
          ],
        ),
      );
      await db.reorderCustomFields([f2, f1]);
      fs = await db.customFields(cId);
      expect(fs.map((f) => f.id), [f2, f1]);
      final lipat = fs.last;
      expect(lipat.name, 'Cara lipat');
      expect(lipat.showDeliver, isFalse);
      expect(lipat.options.map((o) => o.name), ['Gulung', 'Lipat 3']);
      expect(lipat.options.map((o) => o.id), [o[2].id, o[1].id]);

      await db.deleteCustomField(f2);
      expect((await db.customFields(cId)).map((f) => f.id), [f1]);
    });

    test('isian rumah & kamar tersimpan; jumlah pemakaian', () async {
      final fId = await db.saveCustomField(
        CustomField(
          companyId: cId,
          name: 'Masuk',
          kind: FieldKind.qty,
          options: const [CustomOption(name: 'Pos')],
        ),
      );
      final f = (await db.customFields(cId)).single;
      final pos = f.options.single.id!;
      await db.saveStop(
        Stop(
          areaId: aId,
          seq: 1,
          pos: const LatLng(35, 139),
          extras: Extras.empty.withChoices(fId, {pos: 2}),
        ),
      );
      await db.saveStop(
        Stop(
          areaId: aId,
          seq: 1,
          pos: const LatLng(35, 139),
          isBuilding: true,
          units: [
            Unit(room: '101', extras: Extras.empty.withChoices(fId, {pos: 1})),
            Unit(room: '102'),
          ],
        ),
        insertAt: 1,
      );
      final st = await db.stops(aId);
      expect(st.first.isBuilding, isTrue);
      expect(st.first.units.first.extras.choicesFor(f), {pos: 1});
      expect(st.first.units.last.extras.isEmpty, isTrue);
      expect(st.last.extras.choicesFor(f), {pos: 2});
      expect(await db.customFieldUse(f), 2);
      expect(extrasOfStop(st.first, [f]).choices(fId), {pos: 1});

      // Hapus perusahaan → input ikut terhapus.
      await db.deleteCompany(cId);
      expect(await db.customFields(cId), isEmpty);
    });
  });

  group('tampilan', () {
    final fields = [
      _field(1, FieldKind.single),
      _field(2, FieldKind.multi),
      _field(3, FieldKind.qty, show: false),
      const CustomField(
        id: 4,
        companyId: 1,
        name: 'Kode',
        kind: FieldKind.text,
      ),
    ];

    testWidgets('ExtrasEditor: keempat jenis mengubah isian', (tester) async {
      var value = Extras.empty;
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (context, set) => ExtrasEditor(
              fields: fields,
              value: value,
              onChanged: (e) => set(() => value = e),
            ),
          ),
        ),
      );
      // Pilih satu: pilih A1 lalu B1 → hanya B1; ketuk lagi → kosong.
      await tester.tap(find.byKey(const ValueKey('extra-1-11')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('extra-1-12')));
      await tester.pump();
      expect(value.choices(1), {12: 1});
      await tester.tap(find.byKey(const ValueKey('extra-1-12')));
      await tester.pump();
      expect(value.choices(1), isEmpty);

      // Pilih beberapa.
      await tester.tap(find.byKey(const ValueKey('extra-2-21')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('extra-2-22')));
      await tester.pump();
      expect(value.choices(2), {21: 1, 22: 1});

      // Pilih + jumlah: ketuk dua kali = ×2.
      await tester.tap(find.byKey(const ValueKey('extra-3-31')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('extra-3-31')));
      await tester.pump();
      expect(value.choices(3), {31: 2});

      // Teks bebas.
      await tester.enterText(
        find.byKey(const ValueKey('extra-text-4')),
        '1234',
      );
      await tester.pump();
      expect(value.text(4), '1234');
    });

    testWidgets('ExtrasChips: hanya yang tampil saat antar', (tester) async {
      final e = Extras.empty
          .withChoices(1, {11: 1})
          .withChoices(3, {31: 2})
          .withText(4, '1234');
      await tester.pumpWidget(
        _app(ExtrasChips(extras: e, fields: fields, onlyDeliver: true)),
      );
      expect(find.text('A1'), findsOneWidget);
      expect(find.text('A3 ×2'), findsNothing, reason: 'input disembunyikan');
      expect(find.text('Kode: 1234'), findsOneWidget);

      await tester.pumpWidget(_app(ExtrasChips(extras: e, fields: fields)));
      expect(find.text('A3 ×2'), findsOneWidget);
      expect(
        ExtrasChips.hasAny(Extras.empty, fields, onlyDeliver: true),
        isFalse,
      );
    });

    testWidgets(
      'kamar baru menyalin pilihan (bukan teks) dari kamar terakhir',
      (tester) async {
        var units = [
          Unit(
            room: '101',
            extras: Extras.empty.withChoices(1, {12: 1}).withText(4, 'kode'),
          ),
        ];
        await tester.pumpWidget(
          _app(
            StatefulBuilder(
              builder: (context, set) => UnitsEditor(
                units: units,
                types: const [],
                fields: fields,
                onChanged: (u) => set(() => units = u),
              ),
            ),
          ),
        );
        await tester.tap(find.byKey(const ValueKey('quick-add')));
        await tester.pump();
        expect(units.map((u) => u.room), ['101', '102']);
        expect(units[1].extras.choices(1), {12: 1});
        expect(units[1].extras.text(4), '');
      },
    );

    testWidgets('halaman input: template, tambah pilihan, ganti jenis', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.6;
      addTearDown(tester.view.reset);
      late L10n l;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('id'),
          theme: buildTheme(AppPalette.ai, Brightness.light),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: Builder(
            builder: (c) {
              l = L10n.of(c);
              return CustomFieldPage(field: fieldTemplate(l, 1, 1));
            },
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Lipat 2 vertikal'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('option-new')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Digulung'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('option-new')),
        'Lipat 4',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(find.text('Lipat 4'), findsOneWidget);
      expect(find.text('${l.fieldOptions} · 5'), findsOneWidget);

      // Teks bebas: daftar pilihan disembunyikan.
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('kind-text')),
        -300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const ValueKey('kind-text')));
      await tester.pump();
      expect(find.byKey(const ValueKey('option-new')), findsNothing);
    });
  });
}
