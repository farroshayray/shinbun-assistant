import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haitatsu_navi/services/geo.dart';
import 'package:haitatsu_navi/services/route_guide.dart';
import 'package:latlong2/latlong.dart';

const _o = LatLng(35.0, 139.0);

/// Titik [east] m ke timur & [north] m ke utara dari [_o].
LatLng _p(double east, double north) =>
    destinationPoint(destinationPoint(_o, 90, east), 0, north);

/// Jejak berupa garis dengan titik tiap 5 m.
List<LatLng> _line(List<(double, double)> corners) {
  final out = <LatLng>[];
  for (var i = 0; i < corners.length - 1; i++) {
    final (x0, y0) = corners[i];
    final (x1, y1) = corners[i + 1];
    final len = ((x1 - x0).abs() + (y1 - y0).abs());
    final n = (len / 5).round();
    for (var k = 0; k < n; k++) {
      out.add(_p(x0 + (x1 - x0) * k / n, y0 + (y1 - y0) * k / n));
    }
  }
  final (lx, ly) = corners.last;
  return out..add(_p(lx, ly));
}

void main() {
  test('destinationPoint: 100 m ke timur', () {
    final d = destinationPoint(_o, 90, 100);
    expect(distanceM(_o, d), closeTo(100, 0.5));
    expect(bearingDeg(_o, d), closeTo(90, 0.5));
  });

  test('jalan lurus ke utara lalu belok kanan (timur) di 60 m', () {
    final track = _line([(0, 0), (0, 60), (80, 60)]);
    final path = guidePath(_p(0, 2), _p(70, 64), track);
    final t = nextTurn(path)!;
    expect(t.dir, TurnDir.right);
    expect(t.distanceM, closeTo(58, 6));
    expect(t.totalM, closeTo(128, 10));
  });

  test('belok kiri (barat)', () {
    final track = _line([(0, 0), (0, 40), (-50, 40)]);
    final t = nextTurn(guidePath(_p(0, 0), _p(-45, 37), track))!;
    expect(t.dir, TurnDir.left);
    expect(t.distanceM, closeTo(40, 6));
  });

  test('tanpa belokan: "sampai" dengan sisa jarak', () {
    final track = _line([(0, 0), (0, 100)]);
    // Rumah 6 m di kanan jalan: masuk ke depan rumah bukan belokan.
    final t = nextTurn(guidePath(_p(0, 10), _p(6, 80), track))!;
    expect(t.dir, TurnDir.arrive);
    expect(t.distanceM, closeTo(70, 6));
  });

  test('getaran GPS kecil tidak dianggap belokan', () {
    final track = [
      for (var i = 0; i <= 20; i++) _p(i.isEven ? 0 : 2.5, i * 5.0),
    ];
    final t = nextTurn(guidePath(_p(0, 0), _p(0, 100), track))!;
    expect(t.dir, TurnDir.arrive);
  });

  test('jejak bolak-balik: pilih potongan terpendek ke tujuan', () {
    // Jalan ke utara 100 m, lalu kembali ke selatan di jalan yang sama.
    final track = _line([(0, 0), (0, 100), (3, 100), (3, 0)]);
    // Sekarang di (0,50) menuju rumah di (3,90): mestinya lewat jejak
    // ke utara saja, bukan memutar.
    final path = guidePath(_p(0, 50), _p(4, 90), track);
    expect(pathLength(path), lessThan(60));
  });

  test('jauh dari jejak: garis lurus', () {
    final track = _line([(0, 0), (0, 100)]);
    final path = guidePath(_p(300, 0), _p(0, 50), track);
    expect(path, hasLength(2));
  });

  test('rotasi peta -heading: arah jalan menghadap ke atas layar', () {
    // Berjalan ke timur (heading 90): titik di timur harus di atas pusat.
    final cam = MapCamera(
      crs: const Epsg3857(),
      center: _o,
      zoom: 18,
      rotation: -90,
      nonRotatedSize: const Size(400, 800),
    );
    final east = cam.latLngToScreenOffset(destinationPoint(_o, 90, 30));
    final c = cam.latLngToScreenOffset(_o);
    expect(east.dy, lessThan(c.dy - 50));
    expect((east.dx - c.dx).abs(), lessThan(5));
    // Titik di utara (kiri dari arah jalan) tampil di kiri layar.
    final north = cam.latLngToScreenOffset(destinationPoint(_o, 0, 30));
    expect(north.dx, lessThan(c.dx - 50));
  });

  test('sisa rute dari posisi sekarang; keluar rute → null', () {
    final road = [_p(0, 0), _p(0, 50), _p(60, 50)];
    // Di tengah ruas pertama: sisa = saya → (0,50) → (60,50).
    final rest = remainingAlong(road, _p(1, 25))!;
    expect(rest, hasLength(3));
    expect(distanceM(rest[1], _p(0, 50)), lessThan(0.5));
    // Sudah di ruas kedua.
    expect(remainingAlong(road, _p(30, 52)), hasLength(2));
    // 80 m dari rute.
    expect(remainingAlong(road, _p(-80, 25)), isNull);
  });

  test('trackSlice: hanya titik jejak, searah perjalanan', () {
    final track = [
      for (var i = 0; i <= 10; i++) LatLng(35.0, 139.0 + i * 0.0001),
    ];
    // Rumah sedikit di samping jejak (±5 m), dari timur ke barat.
    final s = trackSlice(
      const LatLng(35.00005, 139.0008),
      const LatLng(35.00005, 139.0002),
      track,
    )!;
    expect(s.first, track[8]);
    expect(s.last, track[2]);
    expect(s, hasLength(7));
    expect(
      trackSlice(const LatLng(35.01, 139.0), track.last, track),
      isNull,
    );
  });

  test('pointsAlong: jarak & arah panah', () {
    final path = [const LatLng(35.0, 139.0), const LatLng(35.0, 139.0011)];
    final len = pathLength(path); // ±100 m ke timur
    final pts = pointsAlong(path, 20);
    expect(pts.length, (len / 20).round());
    expect(distanceM(path.first, pts.first.$1), closeTo(10, 0.5));
    for (final (_, b) in pts) {
      expect(b, closeTo(90, 1));
    }
  });
}
