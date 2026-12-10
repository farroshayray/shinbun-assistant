import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haitatsu_navi/data/models.dart';
import 'package:haitatsu_navi/services/route_planner.dart';
import 'package:haitatsu_navi/widgets/common.dart';
import 'package:latlong2/latlong.dart';

void main() {
  test('rumah berdekatan: ≤ 15 m, hanya urutan langsung sesudahnya', () {
    // 1° lintang ≈ 111 km → 0.00001° ≈ 1.1 m.
    Stop at(int seq, double dNorthM) =>
        Stop(areaId: 1, seq: seq, pos: LatLng(35 + dNorthM / 111195, 139));
    final stops = [
      at(1, 0), // rumah pertama dari tiga yang berdekatan
      at(2, 8), // sebelah
      at(3, -8), // seberang
      at(4, 19), // terlalu jauh (perlu naik sepeda)
      at(5, 2), // dekat, tapi urutannya terputus oleh rumah ke-4
    ];
    // Rantai berhenti di rumah ke-4 → rumah ke-5 tidak dihitung.
    expect(nearbyStops(stops, 0), [1, 2]);
    // Rumah kedua: rumah pertama tidak dihitung lagi; rumah ke-3 (16 m)
    // sudah jauh → rantai langsung putus.
    expect(nearbyStops(stops, 1), isEmpty);
    expect(nearbyStops(stops, 2), isEmpty, reason: 'ke-4 berjarak 27 m');
    expect(nearbyStops(stops, 3), isEmpty, reason: 'ke-5 berjarak 17 m');
    expect(nearbyStops(stops, 4), isEmpty, reason: 'rumah terakhir');
    expect(nearbyStops(stops, 9), isEmpty);
  });

  testWidgets('jumlah koran > 1 disorot, kecuali total muatan', (tester) async {
    final types = [
      NewspaperType(id: 1, name: '読売'),
      NewspaperType(id: 2, name: '朝日'),
    ];
    Future<void> pump(bool highlight) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PaperChips(
            papers: const {1: 2, 2: 1},
            types: types,
            highlight: highlight,
          ),
        ),
      ),
    );
    await pump(true);
    expect(find.byType(QtyBadge), findsOneWidget);
    expect(find.text('×2'), findsOneWidget);
    expect(find.text(' ×1'), findsOneWidget);
    await pump(false);
    expect(find.byType(QtyBadge), findsNothing);
    expect(find.text(' ×2'), findsOneWidget);
  });
}
