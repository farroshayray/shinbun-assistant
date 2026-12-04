import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:haitatsu_navi/data/models.dart';
import 'package:haitatsu_navi/services/geo.dart';
import 'package:haitatsu_navi/services/route_planner.dart';
import 'package:latlong2/latlong.dart';

/// Wilayah lurus dari [a] ke [b] dengan [n] rumah, sisi berselang-seling.
(Area, List<Stop>) line(int id, LatLng a, LatLng b, {int n = 5}) {
  final area = Area(id: id, companyId: 1, name: 'W$id');
  final stops = [
    for (var i = 0; i < n; i++)
      Stop(
        id: id * 100 + i,
        areaId: id,
        seq: i + 1,
        pos: LatLng(
          a.latitude + (b.latitude - a.latitude) * i / (n - 1),
          a.longitude + (b.longitude - a.longitude) * i / (n - 1),
        ),
        side: i.isEven ? Side.left : Side.right,
      ),
  ];
  return (area, stops);
}

void main() {
  test('effectiveSide membalik kiri/kanan hanya bila mundur', () {
    expect(effectiveSide(Side.left, false), Side.left);
    expect(effectiveSide(Side.left, true), Side.right);
    expect(effectiveSide(Side.right, true), Side.left);
    expect(effectiveSide(null, true), isNull);
  });

  test('dua wilayah: wilayah B dibalik agar sambungan terpendek', () {
    // A direkam barat→timur (139.000 → 139.004).
    // B direkam timur→barat (139.010 → 139.005). Setelah A, ujung terdekat
    // B adalah rumah terakhirnya (139.005) → B harus dijalani mundur.
    final a = line(1, const LatLng(35, 139.000), const LatLng(35, 139.004));
    final b = line(2, const LatLng(35, 139.010), const LatLng(35, 139.005));
    final plan = planDelivery([b, a], from: const LatLng(35, 138.999));

    expect(plan.segments.map((s) => s.area.id), [1, 2]);
    expect(plan.segments[0].reversed, isFalse);
    expect(plan.segments[1].reversed, isTrue);
    // Urutan rumah B dibalik & sisinya tertukar.
    final bStops = plan.segments[1].stops;
    expect(bStops.first.id, 204);
    expect(bStops.first.side, Side.right); // asli Side.left (i=4 genap)
    expect(plan.segments[1].original.first.id, 200); // rekaman tetap utuh
    // Sambungan: posisi→A ±91 m, A→B ±91 m.
    expect(plan.connectMeters, lessThan(200));
    expect(plan.stops.length, 10);
  });

  test('satu wilayah tidak diubah (bila mulai dari awalnya)', () {
    final a = line(1, const LatLng(35, 139), const LatLng(35.002, 139));
    final plan = planDelivery([a], from: const LatLng(34.9999, 139));
    expect(plan.segments.single.reversed, isFalse);
    expect(plan.stops.map((s) => s.id), a.$2.map((s) => s.id));
  });

  test('tanpa posisi awal tetap menghasilkan rute valid', () {
    final a = line(1, const LatLng(35, 139), const LatLng(35, 139.002));
    final b = line(2, const LatLng(35, 139.003), const LatLng(35, 139.005));
    final plan = planDelivery([a, b]);
    expect(plan.segments.length, 2);
    // Sambungan antar-wilayah minimal (±91 m: ujung .002 ke .003).
    expect(plan.connectMeters, closeTo(91, 5));
  });

  test('wilayah kosong diabaikan', () {
    final a = line(1, const LatLng(35, 139), const LatLng(35, 139.002));
    final plan = planDelivery([a, (Area(id: 9, companyId: 1, name: 'x'), [])]);
    expect(plan.segments.map((s) => s.area.id), [1]);
  });

  test('8 wilayah (jalur greedy + 2-opt) mendekati optimal pada garis', () {
    // 8 ruas berurutan di satu garis, tiap ruas direkam arah acak & diacak urutannya.
    final rnd = math.Random(7);
    final input = <(Area, List<Stop>)>[];
    for (var k = 0; k < 8; k++) {
      final x0 = 139 + k * 0.003, x1 = x0 + 0.002;
      input.add(
        rnd.nextBool()
            ? line(k + 1, LatLng(35, x0), LatLng(35, x1))
            : line(k + 1, LatLng(35, x1), LatLng(35, x0)),
      );
    }
    input.shuffle(rnd);
    final plan = planDelivery(input, from: const LatLng(35, 138.999));
    // Optimal: urut 1..8 maju; sambungan = 91 m (awal) + 7 × 91 m.
    expect(plan.segments.map((s) => s.area.id), [1, 2, 3, 4, 5, 6, 7, 8]);
    expect(plan.connectMeters, closeTo(8 * 91, 20));
    // Semua rumah berjalan barat → timur.
    final xs = plan.stops.map((s) => s.pos.longitude).toList();
    for (var i = 1; i < xs.length; i++) {
      expect(xs[i] >= xs[i - 1], isTrue);
    }
  });

  test('pratinjau: ubah urutan & balik arah manual', () {
    final a = line(1, const LatLng(35, 139), const LatLng(35, 139.002));
    final b = line(2, const LatLng(35, 139.003), const LatLng(35, 139.005));
    final plan = planDelivery([a, b], from: const LatLng(35, 138.999));
    final swapped = plan.reorder(1, 0);
    expect(swapped.segments.map((s) => s.area.id), [2, 1]);
    expect(swapped.connectMeters, greaterThan(plan.connectMeters));
    final flipped = plan.flip(0);
    expect(flipped.segments[0].reversed, isTrue);
    expect(flipped.segments[0].stops.first.id, 104);
    expect(
      distanceM(flipped.segments[0].entry, const LatLng(35, 139.002)),
      lessThan(1),
    );
  });
}
