import 'package:flutter/material.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:latlong2/latlong.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haitatsu_navi/services/heading_service.dart';
import 'package:haitatsu_navi/widgets/route_map.dart';

void main() {
  test('penghalus arah melewati 0° dengan benar', () {
    // Dari 350° menuju 10°: lewat utara (0°), bukan berputar lewat 180°.
    var h = smoothHeading(null, 350);
    for (var i = 0; i < 40; i++) {
      h = smoothHeading(h, 10);
    }
    expect(headingDelta(h, 10), lessThan(0.5));
    // Satu langkah dari 350 ke 10 bergerak ke arah 0, bukan ke 180.
    final step = smoothHeading(350, 10, alpha: 0.5);
    expect(headingDelta(step, 0), lessThan(0.5));
  });

  test('memakai heading, BUKAN headingForCameraMode (selalu 0 di Android)', () {
    // Bentuk data persis dari plugin Android: [heading, 0.0, akurasi].
    final e = CompassEvent.fromList([123.0, 0.0, 15.0]);
    expect(trueHeadingOf(e, null), closeTo(123, 1e-9));
    // Nilai negatif dari Android (-180..180) dinormalkan ke 0..360.
    expect(
      trueHeadingOf(CompassEvent.fromList([-90.0, 0.0, 15.0]), null),
      closeTo(270, 1e-9),
    );
  });

  test('koreksi deklinasi magnetik Jepang', () {
    final tokyo = magneticDeclinationJapan(35.68, 139.77);
    final sapporo = magneticDeclinationJapan(43.06, 141.35);
    final naha = magneticDeclinationJapan(26.21, 127.68);
    expect(tokyo, inInclusiveRange(6.5, 8));
    expect(sapporo, inInclusiveRange(8, 10));
    expect(naha, inInclusiveRange(4, 6));
    expect(magneticDeclinationJapan(-6.2, 106.8), 0); // Jakarta: tanpa koreksi
    // HP menghadap utara magnet (0°) di Tokyo = ±7° barat dari utara sejati.
    final e = CompassEvent.fromList([0.0, 0.0, 15.0]);
    expect(
      trueHeadingOf(e, const LatLng(35.68, 139.77)),
      closeTo(360 - tokyo, 1e-9),
    );
  });

  test('selisih sudut terpendek', () {
    expect(headingDelta(359, 1), closeTo(2, 1e-9));
    expect(headingDelta(90, 270), closeTo(180, 1e-9));
    expect(headingDelta(10, 15), closeTo(5, 1e-9));
  });

  testWidgets(
    'marker: tanpa arah = titik saja, dengan arah = kerucut berputar',
    (tester) async {
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Center(child: MeMarker()),
        ),
      );
      expect(find.byKey(const ValueKey('heading-beam')), findsNothing);

      final heading = ValueNotifier<double?>(90);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: ValueListenableBuilder<double?>(
              valueListenable: heading,
              builder: (_, h, _) => MeMarker(heading: h),
            ),
          ),
        ),
      );
      Transform beam() =>
          tester.widget<Transform>(find.byKey(const ValueKey('heading-beam')));
      // 90° = menghadap timur: matriks rotasi ~ (cos 90, sin 90) = (0, 1).
      expect(beam().transform.storage[1], closeTo(1, 1e-6));
      heading.value = 180;
      await tester.pump();
      expect(beam().transform.storage[0], closeTo(-1, 1e-6));
    },
  );
}
