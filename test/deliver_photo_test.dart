import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haitatsu_navi/data/db.dart';
import 'package:haitatsu_navi/data/models.dart';
import 'package:haitatsu_navi/features/deliver_photo.dart';
import 'package:haitatsu_navi/l10n/app_localizations.dart';

void main() {
  // Foto tidak ada di disk: yang diuji tata letak & sentuhan saja.
  AppDb.instance.docsDir = 'tidak-ada';
  Future<void> pump(
    WidgetTester tester, {
    required double height,
    required List<StopPhoto> photos,
    VoidCallback? onEdit,
    ValueChanged<int>? onOpen,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: L10n.localizationsDelegates,
        supportedLocales: L10n.supportedLocales,
        home: Scaffold(
          body: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: 340,
              height: height,
              child: DeliverPhotoHero(
                photos: photos,
                badge: const Text('12'),
                title: '3-5-10',
                subtitle: '山田',
                note: 'Kotak surat di samping pagar, jangan dilipat',
                pills: const [
                  HeroPill(
                    icon: Icons.where_to_vote,
                    text: 'Sudah sampai',
                    color: Colors.green,
                  ),
                ],
                arrived: true,
                side: Container(
                  width: 160,
                  height: 64,
                  color: Colors.teal,
                ),
                distance: const Text('23 m'),
                bottom: Container(width: 300, height: 56, color: Colors.blue),
                onEdit: onEdit ?? () {},
                onOpenPhoto: onOpen ?? (_) {},
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('info di atas foto muat tanpa overflow (besar & ringkas)', (
    tester,
  ) async {
    for (final h in [460.0, 250.0]) {
      await pump(tester, height: h, photos: const []);
      expect(tester.takeException(), isNull, reason: 'tinggi $h');
      expect(find.text('3-5-10'), findsOneWidget);
      expect(find.text('23 m'), findsOneWidget);
      // Mode ringkas menyembunyikan nama & catatan.
      expect(find.text('山田'), h < 300 ? findsNothing : findsOneWidget);
    }
  });

  testWidgets('ketuk foto = layar penuh, tombol edit berfungsi', (
    tester,
  ) async {
    int? opened;
    var edited = false;
    await pump(
      tester,
      height: 420,
      photos: [
        StopPhoto(path: 'a.jpg', thumb: 'a_t.jpg', bytes: 1, luma: 0.5),
        StopPhoto(path: 'b.jpg', thumb: 'b_t.jpg', bytes: 1, luma: 0.5),
      ],
      onEdit: () => edited = true,
      onOpen: (i) => opened = i,
    );
    await tester.tap(find.byKey(const ValueKey('deliver-edit')));
    expect(edited, isTrue);
    await tester.tapAt(tester.getCenter(find.byType(PageView)));
    expect(opened, 0);
    // Geser ke foto kedua.
    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(find.byType(PageView)));
    expect(opened, 1);
  });
}
