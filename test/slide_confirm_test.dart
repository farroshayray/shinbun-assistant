import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haitatsu_navi/widgets/slide_confirm.dart';

void main() {
  Future<(int Function(), int Function())> pump(WidgetTester tester) async {
    var done = 0, hints = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 300,
              child: SlideToConfirm(
                label: 'Selesai',
                onConfirmed: () => done++,
                onHint: () => hints++,
              ),
            ),
          ),
        ),
      ),
    );
    return (() => done, () => hints);
  }

  final thumb = find.byKey(const ValueKey('slide-thumb'));

  testWidgets('geser sampai ujung = selesai', (tester) async {
    final (done, _) = await pump(tester);
    await tester.drag(thumb, const Offset(260, 0));
    await tester.pumpAndSettle();
    expect(done(), 1);
  });

  testWidgets('geser setengah = kembali, tidak selesai', (tester) async {
    final (done, _) = await pump(tester);
    final start = tester.getTopLeft(thumb).dx;
    await tester.drag(thumb, const Offset(120, 0));
    await tester.pumpAndSettle();
    expect(done(), 0);
    // Jempol kembali ke kiri.
    expect(tester.getTopLeft(thumb).dx, closeTo(start, 0.5));
  });

  testWidgets('ketuk (mis. tetesan hujan) = hanya petunjuk', (tester) async {
    final (done, hints) = await pump(tester);
    await tester.tap(thumb);
    await tester.tap(find.text('Selesai'));
    await tester.pumpAndSettle();
    expect(done(), 0);
    expect(hints(), 2);
  });
}
