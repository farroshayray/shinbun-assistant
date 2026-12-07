import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:latlong2/latlong.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart';

import 'map_service.dart';
import 'tile_math.dart';

/// Rute mengikuti jalan, dihitung **offline** dari data jalan di peta yang
/// sudah diunduh (lapisan "roads" pada tile vektor). Tidak ada data yang
/// dikirim ke luar HP.
///
/// Cara kerja: tile di sekitar titik awal & tujuan dibaca, garis jalan
/// dijadikan graf (persimpangan = titik bersama / garis yang berpotongan),
/// lalu dicari jalur terpendek (A*). Dihitung di isolate terpisah supaya
/// layar tidak tersendat.
class RoadRouter {
  RoadRouter._();
  static final RoadRouter instance = RoadRouter._();

  /// Zoom tile yang dibaca (peta offline berisi detail jalan sampai z15).
  static const zoom = 15;

  /// Batas jumlah tile per perhitungan (±1 km per tile di Jepang).
  static const maxTiles = 64;

  /// Rute dari [from] ke [to] mengikuti jalan, atau null bila peta offline
  /// tidak ada / tidak mencakup area / tidak ditemukan jalan.
  Future<List<LatLng>?> route(LatLng from, LatLng to) async {
    final provider = await MapService.instance.provider();
    if (provider == null) return null;
    final z = math.min(zoom, provider.maximumZoom);
    final tiles = tilesForRoute(from, to, z);
    if (tiles.isEmpty || tiles.length > maxTiles) return null;
    final data = <(int, int, Uint8List)>[];
    for (final t in tiles) {
      try {
        data.add((t.x, t.y, await provider.provide(TileIdentity(z, t.x, t.y))));
      } catch (_) {
        // Tile belum diunduh / laut: lewati.
      }
    }
    if (data.isEmpty) return null;
    return Isolate.run(() => routeFromTiles(data, z, from, to));
  }
}

/// Tile yang mencakup kotak dari [a] ke [b], diperluas supaya jalan memutar
/// di sekitarnya ikut terbaca.
List<TileXYZ> tilesForRoute(LatLng a, LatLng b, int z) {
  final dLat = (a.latitude - b.latitude).abs();
  final dLng = (a.longitude - b.longitude).abs();
  // Margin: 25% jarak + ±250 m.
  final mLat = dLat * 0.25 + 0.0023;
  final mLng = dLng * 0.25 + 0.0028;
  final minLat = math.min(a.latitude, b.latitude) - mLat;
  final maxLat = math.max(a.latitude, b.latitude) + mLat;
  final minLng = math.min(a.longitude, b.longitude) - mLng;
  final maxLng = math.max(a.longitude, b.longitude) + mLng;
  final x0 = lonToTileX(minLng, z), x1 = lonToTileX(maxLng, z);
  final y0 = latToTileY(maxLat, z), y1 = latToTileY(minLat, z);
  return [
    for (var x = x0; x <= x1; x++)
      for (var y = y0; y <= y1; y++) (z: z, x: x, y: y),
  ];
}

// ---------------------------------------------------------------------------
// Pembaca tile vektor (Mapbox Vector Tile / protobuf) minimal.

/// Satu garis dari tile: titik dalam koordinat tile (0..extent).
class MvtLine {
  MvtLine(this.points, this.props, this.extent);
  final List<(int, int)> points;
  final Map<String, Object?> props;
  final int extent;
}

class _Pb {
  _Pb(this.b, [this.pos = 0, int? end]) : end = end ?? b.length;
  final Uint8List b;
  int pos;
  final int end;

  bool get more => pos < end;

  int varint() {
    var result = 0, shift = 0;
    while (true) {
      final byte = b[pos++];
      result |= (byte & 0x7f) << shift;
      if (byte & 0x80 == 0) return result;
      shift += 7;
    }
  }

  (int, int) key() {
    final k = varint();
    return (k >> 3, k & 7);
  }

  _Pb sub() {
    final len = varint();
    final s = _Pb(b, pos, pos + len);
    pos += len;
    return s;
  }

  String str() {
    final len = varint();
    final s = String.fromCharCodes(b, pos, pos + len);
    pos += len;
    return s;
  }

  List<int> packed() {
    final s = sub();
    return [for (; s.more;) s.varint()];
  }

  void skip(int wire) {
    switch (wire) {
      case 0:
        varint();
      case 1:
        pos += 8;
      case 2:
        pos += varint();
      case 5:
        pos += 4;
      default:
        throw const FormatException('wire type');
    }
  }
}

Object? _value(_Pb p) {
  Object? v;
  while (p.more) {
    final (f, w) = p.key();
    switch (f) {
      case 1 when w == 2:
        v = p.str();
      case 4 || 5 || 6 when w == 0:
        v = p.varint();
      case 7 when w == 0:
        v = p.varint() != 0;
      default:
        p.skip(w);
    }
  }
  return v;
}

int _zigzag(int n) => (n >> 1) ^ -(n & 1);

List<List<(int, int)>> _lines(List<int> geom) {
  final out = <List<(int, int)>>[];
  var x = 0, y = 0, i = 0;
  List<(int, int)>? cur;
  while (i < geom.length) {
    final cmd = geom[i] & 7, count = geom[i] >> 3;
    i++;
    if (cmd == 7) continue; // ClosePath
    for (var c = 0; c < count && i + 1 < geom.length; c++) {
      x += _zigzag(geom[i++]);
      y += _zigzag(geom[i++]);
      if (cmd == 1) {
        if (cur != null && cur.length > 1) out.add(cur);
        cur = [(x, y)];
      } else {
        (cur ??= []).add((x, y));
      }
    }
  }
  if (cur != null && cur.length > 1) out.add(cur);
  return out;
}

/// Semua garis (LineString) di lapisan [layerName] dari satu tile MVT.
List<MvtLine> decodeMvtLines(Uint8List bytes, {String layerName = 'roads'}) {
  final out = <MvtLine>[];
  final tile = _Pb(bytes);
  while (tile.more) {
    final (f, w) = tile.key();
    if (f != 3 || w != 2) {
      tile.skip(w);
      continue;
    }
    final layer = tile.sub();
    String? name;
    var extent = 4096;
    final keys = <String>[];
    final values = <Object?>[];
    final feats = <_Pb>[];
    while (layer.more) {
      final (lf, lw) = layer.key();
      switch (lf) {
        case 1:
          name = layer.str();
        case 2:
          feats.add(layer.sub());
        case 3:
          keys.add(layer.str());
        case 4:
          values.add(_value(layer.sub()));
        case 5:
          extent = layer.varint();
        default:
          layer.skip(lw);
      }
    }
    if (name != layerName) continue;
    for (final fe in feats) {
      var type = 0;
      var tags = const <int>[];
      var geom = const <int>[];
      while (fe.more) {
        final (ff, fw) = fe.key();
        switch (ff) {
          case 2:
            tags = fe.packed();
          case 3:
            type = fe.varint();
          case 4:
            geom = fe.packed();
          default:
            fe.skip(fw);
        }
      }
      if (type != 2) continue; // hanya garis
      final props = <String, Object?>{
        for (var t = 0; t + 1 < tags.length; t += 2)
          if (tags[t] < keys.length && tags[t + 1] < values.length)
            keys[tags[t]]: values[tags[t + 1]],
      };
      for (final l in _lines(geom)) {
        out.add(MvtLine(l, props, extent));
      }
    }
  }
  return out;
}

// ---------------------------------------------------------------------------
// Graf jalan & pencarian jalur.

/// Jenis jalan yang tidak bisa dilewati pengantar (jalan tol, kapal, dll.).
const _blockedKinds = {'highway', 'ferry', 'aerialway', 'rail'};

/// Garis jalan dalam koordinat piksel global (zoom [z], extent 4096).
typedef RoadLine = ({List<(double, double)> pts, bool layered});

List<RoadLine> roadLinesFromTiles(List<(int, int, Uint8List)> tiles) {
  final out = <RoadLine>[];
  for (final (tx, ty, bytes) in tiles) {
    List<MvtLine> lines;
    try {
      lines = decodeMvtLines(bytes);
      if (lines.isEmpty) {
        // Skema OpenMapTiles memakai nama lapisan lain.
        lines = decodeMvtLines(bytes, layerName: 'transportation');
      }
    } catch (_) {
      continue;
    }
    for (final l in lines) {
      final kind = '${l.props['kind'] ?? l.props['class'] ?? ''}';
      if (_blockedKinds.contains(kind) ||
          l.props['kind_detail'] == 'motorway') {
        continue;
      }
      final s = 4096 / l.extent;
      bool truthy(Object? v) => v == true || v == 1 || v == 'true';
      out.add((
        pts: [
          for (final (x, y) in l.points) (tx * 4096 + x * s, ty * 4096 + y * s),
        ],
        // Jembatan/terowongan tidak tersambung ke jalan yang hanya
        // berpotongan dengannya (beda ketinggian).
        layered:
            truthy(l.props['is_bridge']) ||
            truthy(l.props['is_tunnel']) ||
            truthy(l.props['brunnel']),
      ));
    }
  }
  return out;
}

(double, double) _toPx(LatLng p, int z) {
  final n = 4096.0 * (1 << z);
  final x = (p.longitude + 180) / 360 * n;
  final lat = p.latitude * math.pi / 180;
  final y = (1 - math.log(math.tan(lat) + 1 / math.cos(lat)) / math.pi) / 2 * n;
  return (x, y);
}

LatLng _toLatLng((double, double) p, int z) {
  final n = 4096.0 * (1 << z);
  final lng = p.$1 / n * 360 - 180;
  final t = math.pi * (1 - 2 * p.$2 / n);
  final lat = math.atan((math.exp(t) - math.exp(-t)) / 2) * 180 / math.pi;
  return LatLng(lat, lng);
}

/// Dijalankan di isolate: baca tile → graf → jalur.
List<LatLng>? routeFromTiles(
  List<(int, int, Uint8List)> tiles,
  int z,
  LatLng from,
  LatLng to,
) => routeOnRoads(roadLinesFromTiles(tiles), z, from, to);

class _Seg {
  _Seg(this.ax, this.ay, this.bx, this.by, this.line, this.layered);
  final double ax, ay, bx, by;
  final int line;
  final bool layered;
  final List<double> cuts = [];
}

/// Jalur terpendek di jaringan [roads] (piksel global zoom [z]).
/// [snapM]: jarak maksimal titik awal/tujuan ke jalan terdekat.
List<LatLng>? routeOnRoads(
  List<RoadLine> roads,
  int z,
  LatLng from,
  LatLng to, {
  double snapM = 80,
}) {
  if (roads.isEmpty) return null;
  // Meter per piksel global di lintang ini.
  final mpp =
      40075016.686 *
      math.cos(from.latitude * math.pi / 180) /
      (4096.0 * (1 << z));

  // 1) Segmen unik (tile bertetangga menyimpan potongan yang sama di tepi).
  final segs = <_Seg>[];
  final seen = <String>{};
  String k2(double x, double y) => '${(x * 4).round()},${(y * 4).round()}';
  for (var li = 0; li < roads.length; li++) {
    final p = roads[li].pts;
    for (var i = 0; i + 1 < p.length; i++) {
      final (ax, ay) = p[i];
      final (bx, by) = p[i + 1];
      if (ax == bx && ay == by) continue;
      final a = k2(ax, ay), b = k2(bx, by);
      final key = a.compareTo(b) < 0 ? '$a|$b' : '$b|$a';
      if (!seen.add(key)) continue;
      segs.add(_Seg(ax, ay, bx, by, li, roads[li].layered));
    }
  }
  if (segs.isEmpty) return null;

  // 2) Persimpangan tanpa titik bersama (titik hilang karena penyederhanaan
  //    tile, atau ujung jalan yang menempel di tengah jalan lain).
  const cell = 64.0; // ±15 m
  final grid = <int, List<int>>{};
  int ck(int cx, int cy) => cx * 1000003 + cy;
  for (var i = 0; i < segs.length; i++) {
    final s = segs[i];
    final cx0 = (math.min(s.ax, s.bx) / cell).floor();
    final cx1 = (math.max(s.ax, s.bx) / cell).floor();
    final cy0 = (math.min(s.ay, s.by) / cell).floor();
    final cy1 = (math.max(s.ay, s.by) / cell).floor();
    for (var cx = cx0; cx <= cx1; cx++) {
      for (var cy = cy0; cy <= cy1; cy++) {
        (grid[ck(cx, cy)] ??= []).add(i);
      }
    }
  }
  final tolPx = 1.5 / mpp; // ujung jalan ≤1.5 m dari jalan lain = tersambung
  final checked = <int>{};
  final links = <_Link>[];
  for (final list in grid.values) {
    for (var a = 0; a < list.length; a++) {
      for (var b = a + 1; b < list.length; b++) {
        final i = list[a], j = list[b];
        final pairKey = i < j ? i * segs.length + j : j * segs.length + i;
        if (!checked.add(pairKey)) continue;
        _intersect(segs[i], segs[j], tolPx, links);
      }
    }
  }

  // 3) Graf: node = titik (dibulatkan ¼ piksel), edge = potongan segmen.
  final ids = <String, int>{};
  final xs = <double>[], ys = <double>[];
  final adj = <List<(int, double)>>[];
  int node(double x, double y) => ids.putIfAbsent(k2(x, y), () {
    xs.add(x);
    ys.add(y);
    adj.add([]);
    return xs.length - 1;
  });
  void edge(int u, int v) {
    if (u == v) return;
    final d = math.sqrt(
      math.pow(xs[u] - xs[v], 2) + math.pow(ys[u] - ys[v], 2),
    );
    adj[u].add((v, d));
    adj[v].add((u, d));
  }

  final edges = <(int, int)>[];
  for (final s in segs) {
    final ts = [0.0, ...s.cuts, 1.0]..sort();
    var prev = node(s.ax, s.ay);
    for (final t in ts.skip(1)) {
      final cur = node(s.ax + (s.bx - s.ax) * t, s.ay + (s.by - s.ay) * t);
      if (cur != prev) {
        edge(prev, cur);
        edges.add((prev, cur));
      }
      prev = cur;
    }
  }

  for (final (x1, y1, x2, y2) in links) {
    edge(node(x1, y1), node(x2, y2));
  }

  // 4) Tempelkan titik awal & tujuan ke jalan terdekat.
  (int, int, double, double, double)? snap((double, double) p) {
    var best = double.infinity;
    (int, int, double, double, double)? res;
    for (final (u, v) in edges) {
      final (qx, qy, d, _) = _project(p, xs[u], ys[u], xs[v], ys[v]);
      if (d < best) {
        best = d;
        res = (u, v, qx, qy, d);
      }
    }
    return res;
  }

  final pf = _toPx(from, z), pt = _toPx(to, z);
  final sf = snap(pf), st = snap(pt);
  if (sf == null || st == null) return null;
  if (sf.$5 * mpp > snapM || st.$5 * mpp > snapM) return null;

  final start = xs.length;
  xs.add(sf.$3);
  ys.add(sf.$4);
  adj.add([]);
  final goal = xs.length;
  xs.add(st.$3);
  ys.add(st.$4);
  adj.add([]);
  edge(start, sf.$1);
  edge(start, sf.$2);
  edge(goal, st.$1);
  edge(goal, st.$2);
  final sameEdge = {sf.$1, sf.$2}.containsAll([st.$1, st.$2]) && sf.$1 != sf.$2;
  if (sameEdge) edge(start, goal);

  // 5) A*.
  final path = _astar(start, goal, xs, ys, adj);
  if (path == null) return null;
  final out = <LatLng>[from];
  for (final n in path) {
    out.add(_toLatLng((xs[n], ys[n]), z));
  }
  out.add(to);
  return out;
}

/// Titik terdekat pada segmen AB dari p: (x, y, jarak, t).
(double, double, double, double) _project(
  (double, double) p,
  double ax,
  double ay,
  double bx,
  double by,
) {
  final dx = bx - ax, dy = by - ay;
  final l2 = dx * dx + dy * dy;
  var t = l2 == 0 ? 0.0 : ((p.$1 - ax) * dx + (p.$2 - ay) * dy) / l2;
  t = t.clamp(0.0, 1.0);
  final qx = ax + dx * t, qy = ay + dy * t;
  return (
    qx,
    qy,
    math.sqrt(math.pow(p.$1 - qx, 2) + math.pow(p.$2 - qy, 2)),
    t,
  );
}

/// Sambungan tambahan antar dua titik (x1, y1, x2, y2).
typedef _Link = (double, double, double, double);

void _intersect(_Seg s, _Seg o, double tolPx, List<_Link> links) {
  // Titik ujung yang sama sudah otomatis tersambung lewat node.
  bool same(double x1, double y1, double x2, double y2) =>
      (x1 - x2).abs() < 0.25 && (y1 - y2).abs() < 0.25;
  final shareEnd =
      same(s.ax, s.ay, o.ax, o.ay) ||
      same(s.ax, s.ay, o.bx, o.by) ||
      same(s.bx, s.by, o.ax, o.ay) ||
      same(s.bx, s.by, o.bx, o.by);
  if (shareEnd) return;

  final rx = s.bx - s.ax, ry = s.by - s.ay;
  final qx = o.bx - o.ax, qy = o.by - o.ay;
  final den = rx * qy - ry * qx;
  if (den.abs() > 1e-9 && !(s.layered || o.layered)) {
    final t = ((o.ax - s.ax) * qy - (o.ay - s.ay) * qx) / den;
    final u = ((o.ax - s.ax) * ry - (o.ay - s.ay) * rx) / den;
    if (t > 0 && t < 1 && u > 0 && u < 1) {
      s.cuts.add(t);
      o.cuts.add(u);
      // Kedua titik potong hampir sama; sambungkan agar pasti satu node.
      links.add((s.ax + rx * t, s.ay + ry * t, o.ax + qx * u, o.ay + qy * u));
      return;
    }
  }
  // Ujung jalan yang menempel di tengah jalan lain (pertigaan "T").
  void tee(_Seg end, _Seg body) {
    for (final (px, py) in [(end.ax, end.ay), (end.bx, end.by)]) {
      final (cx, cy, d, t) = _project(
        (px, py),
        body.ax,
        body.ay,
        body.bx,
        body.by,
      );
      if (d > tolPx || t <= 0.001 || t >= 0.999) continue;
      body.cuts.add(t);
      links.add((px, py, cx, cy)); // ujung jalan → titik di jalan lain
    }
  }

  if (!s.layered && !o.layered) {
    tee(s, o);
    tee(o, s);
  }
}

List<int>? _astar(
  int start,
  int goal,
  List<double> xs,
  List<double> ys,
  List<List<(int, double)>> adj,
) {
  double h(int n) =>
      math.sqrt(math.pow(xs[n] - xs[goal], 2) + math.pow(ys[n] - ys[goal], 2));
  final g = <int, double>{start: 0};
  final came = <int, int>{};
  final heap = _Heap()..push(h(start), start);
  final closed = <int>{};
  while (heap.isNotEmpty) {
    final cur = heap.pop();
    if (cur == goal) {
      final path = <int>[goal];
      var c = goal;
      while (came.containsKey(c)) {
        c = came[c]!;
        path.add(c);
      }
      return path.reversed.toList();
    }
    if (!closed.add(cur)) continue;
    for (final (nb, w) in adj[cur]) {
      final ng = g[cur]! + w;
      if (ng < (g[nb] ?? double.infinity)) {
        g[nb] = ng;
        came[nb] = cur;
        heap.push(ng + h(nb), nb);
      }
    }
  }
  return null;
}

/// Antrian prioritas (min-heap) sederhana.
class _Heap {
  final _k = <double>[];
  final _v = <int>[];
  bool get isNotEmpty => _k.isNotEmpty;

  void push(double k, int v) {
    _k.add(k);
    _v.add(v);
    var i = _k.length - 1;
    while (i > 0) {
      final p = (i - 1) >> 1;
      if (_k[p] <= _k[i]) break;
      _swap(i, p);
      i = p;
    }
  }

  int pop() {
    final top = _v.first;
    final lk = _k.removeLast(), lv = _v.removeLast();
    if (_k.isNotEmpty) {
      _k[0] = lk;
      _v[0] = lv;
      var i = 0;
      while (true) {
        final l = 2 * i + 1, r = l + 1;
        var m = i;
        if (l < _k.length && _k[l] < _k[m]) m = l;
        if (r < _k.length && _k[r] < _k[m]) m = r;
        if (m == i) break;
        _swap(i, m);
        i = m;
      }
    }
    return top;
  }

  void _swap(int a, int b) {
    final tk = _k[a];
    _k[a] = _k[b];
    _k[b] = tk;
    final tv = _v[a];
    _v[a] = _v[b];
    _v[b] = tv;
  }
}
