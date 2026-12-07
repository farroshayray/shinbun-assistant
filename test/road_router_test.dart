import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:haitatsu_navi/services/geo.dart';
import 'package:haitatsu_navi/services/road_router.dart';
import 'package:haitatsu_navi/services/route_guide.dart';
import 'package:latlong2/latlong.dart';

// ---- Encoder MVT mini (hanya untuk tes) ----
List<int> _varint(int v) {
  final out = <int>[];
  while (v >= 0x80) {
    out.add((v & 0x7f) | 0x80);
    v >>= 7;
  }
  return out..add(v);
}

List<int> _field(int f, int wire, List<int> payload) => [
  ..._varint((f << 3) | wire),
  if (wire == 2) ..._varint(payload.length),
  ...payload,
];

List<int> _str(String s) => s.codeUnits;
int _zz(int n) => (n << 1) ^ (n >> 63);

typedef _L = ({List<(int, int)> pts, String kind, bool bridge});

Uint8List _tile(List<_L> lines) {
  final keys = ['kind', 'is_bridge'];
  final values = <String>[];
  int vIdx(String v) {
    final i = values.indexOf(v);
    if (i >= 0) return i;
    values.add(v);
    return values.length - 1;
  }

  final feats = <int>[];
  for (final l in lines) {
    final tags = [
      0,
      vIdx(l.kind),
      if (l.bridge) ...[1, vIdx('true')],
    ];
    final geom = <int>[];
    var cx = 0, cy = 0;
    for (var i = 0; i < l.pts.length; i++) {
      if (i == 0) geom.add(1 | (1 << 3));
      if (i == 1) geom.add(2 | ((l.pts.length - 1) << 3));
      final (x, y) = l.pts[i];
      geom
        ..add(_zz(x - cx))
        ..add(_zz(y - cy));
      cx = x;
      cy = y;
    }
    final packedTags = [for (final t in tags) ..._varint(t)];
    final packedGeom = [for (final g in geom) ..._varint(g)];
    feats.addAll(
      _field(2, 2, [
        ..._field(2, 2, packedTags),
        ..._field(3, 0, _varint(2)),
        ..._field(4, 2, packedGeom),
      ]),
    );
  }
  final layer = [
    ..._field(1, 2, _str('roads')),
    ...feats,
    for (final k in keys) ..._field(3, 2, _str(k)),
    for (final v in values) ..._field(4, 2, _field(1, 2, _str(v))),
    ..._field(5, 0, _varint(4096)),
    ..._field(15, 0, _varint(2)),
  ];
  return Uint8List.fromList(_field(3, 2, layer));
}

// Tile z15 di Tokyo.
const _z = 15, _tx = 29105, _ty = 12903;

LatLng _ll(double px, double py) {
  final n = 4096.0 * (1 << _z);
  final gx = _tx * 4096 + px, gy = _ty * 4096 + py;
  final t = math.pi * (1 - 2 * gy / n);
  return LatLng(
    math.atan((math.exp(t) - math.exp(-t)) / 2) * 180 / math.pi,
    gx / n * 360 - 180,
  );
}

double _minDistTo(List<LatLng> path, LatLng p) =>
    path.map((q) => distanceM(q, p)).reduce(math.min);

void main() {
  test('pembaca MVT: garis & properti terbaca', () {
    final bytes = _tile([
      (
        pts: [(0, 10), (100, 10), (100, 200)],
        kind: 'minor_road',
        bridge: false,
      ),
    ]);
    final lines = decodeMvtLines(bytes);
    expect(lines, hasLength(1));
    expect(lines.single.points, [(0, 10), (100, 10), (100, 200)]);
    expect(lines.single.props['kind'], 'minor_road');
    expect(decodeMvtLines(bytes, layerName: 'water'), isEmpty);
  });

  test(
    'perempatan tanpa titik bersama tetap tersambung (rute berbentuk L)',
    () {
      final bytes = _tile([
        (pts: [(0, 1000), (4000, 1000)], kind: 'minor_road', bridge: false),
        (pts: [(2000, 0), (2000, 4000)], kind: 'minor_road', bridge: false),
      ]);
      final from = _ll(500, 1010), to = _ll(2010, 3500);
      final r = routeFromTiles([(_tx, _ty, bytes)], _z, from, to)!;
      // Lewat persimpangan (2000, 1000).
      expect(_minDistTo(r, _ll(2000, 1000)), lessThan(2));
      final straight = distanceM(from, to);
      expect(pathLength(r), greaterThan(straight * 1.2));
    },
  );

  test('pertigaan "T": ujung jalan menempel di tengah jalan lain', () {
    final bytes = _tile([
      (pts: [(0, 1000), (4000, 1000)], kind: 'minor_road', bridge: false),
      // Mulai 1 piksel (±0.2 m) di bawah jalan utama, tanpa titik bersama.
      (pts: [(2000, 1001), (2000, 3000)], kind: 'path', bridge: false),
    ]);
    final r = routeFromTiles(
      [(_tx, _ty, bytes)],
      _z,
      _ll(300, 1000),
      _ll(2000, 2900),
    );
    expect(r, isNotNull);
    expect(_minDistTo(r!, _ll(2000, 1000)), lessThan(2));
  });

  test('jembatan yang hanya melintas tidak dianggap persimpangan', () {
    final bytes = _tile([
      (pts: [(0, 1000), (4000, 1000)], kind: 'minor_road', bridge: false),
      (pts: [(2000, 0), (2000, 4000)], kind: 'minor_road', bridge: true),
    ]);
    final r = routeFromTiles(
      [(_tx, _ty, bytes)],
      _z,
      _ll(500, 1000),
      _ll(2000, 3500),
    );
    expect(r, isNull);
  });

  test('jalan tol dihindari: pilih jalan biasa walau memutar', () {
    final bytes = _tile([
      // Jalan tol lurus A → B.
      (pts: [(0, 2000), (4000, 2000)], kind: 'highway', bridge: false),
      // Jalan biasa memutar lewat atas.
      (
        pts: [(500, 2050), (500, 1000), (3500, 1000), (3500, 2050)],
        kind: 'minor_road',
        bridge: false,
      ),
    ]);
    final r = routeFromTiles(
      [(_tx, _ty, bytes)],
      _z,
      _ll(500, 2050),
      _ll(3500, 2050),
    )!;
    // Lewat kedua sudut jalan yang memutar, bukan jalan tol.
    expect(_minDistTo(r, _ll(500, 1000)), lessThan(2));
    expect(_minDistTo(r, _ll(3500, 1000)), lessThan(2));
  });

  test('tujuan jauh dari jalan mana pun: null', () {
    final bytes = _tile([
      (pts: [(0, 100), (4000, 100)], kind: 'minor_road', bridge: false),
    ]);
    expect(
      routeFromTiles([(_tx, _ty, bytes)], _z, _ll(10, 100), _ll(2000, 3000)),
      isNull,
    );
  });

  test('tile yang dibutuhkan mencakup kedua titik + margin', () {
    final a = _ll(100, 100), b = _ll(3900, 3900);
    final tiles = tilesForRoute(a, b, _z);
    expect(tiles.any((t) => t.x == _tx && t.y == _ty), isTrue);
    expect(tiles.length, inInclusiveRange(4, 25));
  });

  group('ruas antar rumah', () {
    // Jalan lurus barat→timur di y=1000 lalu belok ke selatan di x=3000.
    final bytes = _tile([
      (
        pts: [(0, 1000), (3000, 1000), (3000, 4000)],
        kind: 'minor_road',
        bridge: false,
      ),
    ]);
    double offRoad(LatLng p) {
      final (x, y) = _px(p);
      final d1 = x <= 3000 ? (y - 1000).abs() : double.infinity;
      final d2 = y >= 1000 ? (x - 3000).abs() : double.infinity;
      return math.min(d1, d2) * 0.245; // meter
    }

    List<List<LatLng>> legs(List<LatLng> points, List<LatLng> track) =>
        legsFromTiles(
          [(_tx, _ty, bytes)],
          _z,
          points,
          [track],
          List.filled(points.length - 1, 0),
        );

    test('rumah bersebelahan: ikut jalan, jejak melingkar diabaikan', () {
      final a = _ll(1000, 1010), b = _ll(1100, 1010); // ±25 m
      // Jejak: dari a melingkar jauh ke utara lalu ke b.
      final track = [
        for (var t = 0; t <= 20; t++)
          _ll(1000 + 100 * t / 20, 1010 - 300 * math.sin(math.pi * t / 20)),
      ];
      final r = legs([a, b], track).single;
      expect(r.first, a);
      expect(r.last, b);
      expect(pathLength(r), lessThan(distanceM(a, b) * 1.3 + 15));
    });

    test('jalan tembus jauh dari jalan: jejak asli dipakai', () {
      final a = _ll(500, 1000), b = _ll(3000, 3500);
      final track = <LatLng>[
        for (var t = 0; t <= 20; t++)
          _ll(500 + 2500 * t / 20, 1000 + 2500 * t / 20),
      ];
      final r = legs([a, b], track).single;
      expect(remainingAlong(r, _ll(1750, 2250), maxOffM: 1), isNotNull);
    });

    test('jejak menyusuri jalan yang berbelok: ikut jalan', () {
      final a = _ll(1500, 1000), b = _ll(3000, 2500);
      final rnd = math.Random(3);
      final track = <LatLng>[
        for (var x = 1500.0; x <= 3000; x += 20)
          _ll(x, 1000 + (rnd.nextDouble() - 0.5) * 60),
        for (var y = 1020.0; y <= 2500; y += 20)
          _ll(3000 + (rnd.nextDouble() - 0.5) * 60, y),
      ];
      final r = legs([a, b], track).single;
      for (final p in r) {
        expect(offRoad(p), lessThan(1.0), reason: '$p');
      }
    });

    test('pintu jauh dari jalan: masuk & keluar lewat penghubung yang sama', () {
      final h1 = _ll(1000, 1000), door = _ll(1500, 920), h3 = _ll(2000, 1000);
      final r = legs([h1, door, h3], const []);
      expect(r, hasLength(2));
      // Titik sebelum pintu di ruas masuk = titik setelah pintu di ruas keluar.
      expect(r[0].last, door);
      expect(r[1].first, door);
      expect(r[0][r[0].length - 2], r[1][1]);
      expect(offRoad(r[1][1]), lessThan(1.0));
    });

    test('rangkaian ruas selalu tersambung di setiap rumah', () {
      final pts = [
        _ll(200, 1000),
        _ll(900, 1010),
        _ll(1600, 990),
        _ll(3010, 1600),
        _ll(3700, 3700), // jauh dari jalan & jejak → garis lurus
      ];
      final track = [
        for (var x = 200.0; x <= 3000; x += 25) _ll(x, 1000),
        for (var y = 1000.0; y <= 1600; y += 25) _ll(3000, y),
      ];
      final r = legs(pts, track);
      expect(r, hasLength(pts.length - 1));
      for (var k = 0; k < r.length; k++) {
        expect(r[k].first, pts[k]);
        expect(r[k].last, pts[k + 1]);
      }
    });
  });
}

(double, double) _px(LatLng p) {
  final n = 4096.0 * (1 << _z);
  final x = (p.longitude + 180) / 360 * n - _tx * 4096;
  final lat = p.latitude * math.pi / 180;
  final y =
      (1 - math.log(math.tan(lat) + 1 / math.cos(lat)) / math.pi) / 2 * n -
      _ty * 4096;
  return (x, y);
}
