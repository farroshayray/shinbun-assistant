import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:latlong2/latlong.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart';

import 'map_service.dart';
import 'route_guide.dart';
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

  /// Batas tile untuk merapikan rute.
  static const maxTrackTiles = 200;

  /// Ruas rute yang dirapikan mengikuti jalan di peta offline (lihat
  /// [buildLegs]). Null bila peta offline tidak ada / tidak mencakup.
  Future<List<List<LatLng>>?> legs(
    List<LatLng> points,
    List<List<LatLng>> tracks,
    List<int> legTrack,
  ) async {
    if (points.length < 2) return null;
    final provider = await MapService.instance.provider();
    if (provider == null) return null;
    final z = math.min(zoom, provider.maximumZoom);
    final tiles = tilesForTrack([...points, for (final t in tracks) ...t], z);
    if (tiles.isEmpty || tiles.length > maxTrackTiles) return null;
    final data = <(int, int, Uint8List)>[];
    for (final t in tiles) {
      try {
        data.add((t.x, t.y, await provider.provide(TileIdentity(z, t.x, t.y))));
      } catch (_) {}
    }
    if (data.isEmpty) return null;
    return Isolate.run(() => legsFromTiles(data, z, points, tracks, legTrack));
  }
}

/// Tile yang mencakup seluruh [track] + ±100 m.
List<TileXYZ> tilesForTrack(List<LatLng> track, int z) {
  var minLat = 90.0, maxLat = -90.0, minLng = 180.0, maxLng = -180.0;
  for (final p in track) {
    minLat = math.min(minLat, p.latitude);
    maxLat = math.max(maxLat, p.latitude);
    minLng = math.min(minLng, p.longitude);
    maxLng = math.max(maxLng, p.longitude);
  }
  const mLat = 0.0009, mLng = 0.0011;
  final x0 = lonToTileX(minLng - mLng, z), x1 = lonToTileX(maxLng + mLng, z);
  final y0 = latToTileY(maxLat + mLat, z), y1 = latToTileY(minLat - mLat, z);
  return [
    for (var x = x0; x <= x1; x++)
      for (var y = y0; y <= y1; y++) (z: z, x: x, y: y),
  ];
}

/// Dijalankan di isolate: baca tile → graf → ruas (lihat [buildLegs]).
List<List<LatLng>> legsFromTiles(
  List<(int, int, Uint8List)> tiles,
  int z,
  List<LatLng> points,
  List<List<LatLng>> tracks,
  List<int> legTrack,
) {
  final g = points.isEmpty
      ? null
      : RoadGraph.build(roadLinesFromTiles(tiles), z, points.first.latitude);
  return buildLegs(g, points, tracks, legTrack);
}

// ---------------------------------------------------------------------------
// Merapikan rute: ruas antar rumah.

typedef _P = (double, double);

double _d(_P a, _P b) =>
    math.sqrt(math.pow(a.$1 - b.$1, 2) + math.pow(a.$2 - b.$2, 2));

/// Buang "taji": jejak yang keluar sebentar lalu kembali ke titik yang sama
/// (naik-turun sepeda, jalan ke pintu rumah lalu balik, GPS mundur-maju).
/// [closePx]: jarak kembali; [minOutPx]: minimal keluar lebih jauh dari
/// titik kembalinya; [maxOutPx]: batas seberapa jauh keluar;
/// [maxPathPx]: panjang maksimal taji.
List<_P> _removeSpurs(
  List<_P> p, {
  required double closePx,
  required double minOutPx,
  required double maxOutPx,
  required double maxPathPx,
}) {
  final out = <_P>[];
  var i = 0;
  while (i < p.length) {
    out.add(p[i]);
    var best = -1;
    var len = 0.0, maxEx = 0.0;
    for (var j = i + 1; j < p.length; j++) {
      len += _d(p[j - 1], p[j]);
      if (len > maxPathPx) break;
      final dij = _d(p[i], p[j]);
      if (dij > maxEx) maxEx = dij;
      if (maxEx > maxOutPx) break;
      // Benar-benar keluar lalu kembali (bukan sekadar maju lurus).
      if (dij <= closePx && maxEx - dij >= minOutPx) best = j;
    }
    i = best > 0 ? best : i + 1;
  }
  return out;
}

/// Douglas–Peucker dalam piksel.
List<_P> _simplify(List<_P> p, double tol) {
  if (p.length < 3) return p;
  final keep = List.filled(p.length, false)
    ..[0] = true
    ..[p.length - 1] = true;
  final stack = [(0, p.length - 1)];
  while (stack.isNotEmpty) {
    final (a, b) = stack.removeLast();
    if (b - a < 2) continue;
    var far = -1.0, idx = -1;
    for (var i = a + 1; i < b; i++) {
      final (_, _, d, _) = _project(p[i], p[a].$1, p[a].$2, p[b].$1, p[b].$2);
      if (d > far) {
        far = d;
        idx = i;
      }
    }
    if (far > tol) {
      keep[idx] = true;
      stack
        ..add((a, idx))
        ..add((idx, b));
    }
  }
  return [
    for (var i = 0; i < p.length; i++)
      if (keep[i]) p[i],
  ];
}

/// Ruas-ruas rute yang dirapikan, dari titik ke titik berurutan
/// ([points]: start lalu rumah-rumah). Ruas k menghubungkan points[k] ke
/// points[k+1] dan **selalu diawali & diakhiri tepat di kedua titik itu**,
/// jadi rangkaian ruas tidak pernah putus.
///
/// Bentuk tiap ruas:
/// - **ikut jalan di peta** (A) bila jalur di jalan memang pendek (rumah
///   bersebelahan, tidak perlu memutar), atau bila jejak rekaman memang
///   menyusuri jalan itu;
/// - **jejak asli** (B, taji/bolak-balik dibuang & dihaluskan) bila jejak
///   lewat tempat yang tidak ada di peta (jalan tembus, gang);
/// - garis lurus bila tidak ada keduanya.
/// Penghubung rumah → jalan terdekat sama untuk ruas masuk & keluar, jadi
/// keluar dari pintu (mis. apartemen) mengikuti garis masuknya.
///
/// [tracks]: jejak tiap wilayah; [legTrack] k: indeks jejak untuk ruas k
/// (-1 = tidak ada jejak, mis. pindah wilayah).
List<List<LatLng>> buildLegs(
  RoadGraph? g,
  List<LatLng> points,
  List<List<LatLng>> tracks,
  List<int> legTrack,
) {
  final legs = <List<LatLng>>[];
  for (var k = 0; k + 1 < points.length; k++) {
    final ti = k < legTrack.length ? legTrack[k] : -1;
    legs.add(
      _buildLeg(
        g,
        points[k],
        points[k + 1],
        ti >= 0 && ti < tracks.length ? tracks[ti] : const [],
      ),
    );
  }
  return legs;
}

/// Jarak [p] ke garis [path] (piksel).
double _distToPath(_P p, List<_P> path) {
  var best = double.infinity;
  for (var i = 0; i + 1 < path.length; i++) {
    final (_, _, d, _) = _project(
      p,
      path[i].$1,
      path[i].$2,
      path[i + 1].$1,
      path[i + 1].$2,
    );
    if (d < best) best = d;
  }
  return path.length == 1 ? _d(p, path.first) : best;
}

double _len(List<_P> p) {
  var s = 0.0;
  for (var i = 1; i < p.length; i++) {
    s += _d(p[i - 1], p[i]);
  }
  return s;
}

List<LatLng> _buildLeg(
  RoadGraph? g,
  LatLng from,
  LatLng to,
  List<LatLng> track,
) {
  final straight = [from, to];
  final z = g?.z ?? 15;
  final m = g == null ? 4.0 : 1 / g.mpp; // piksel per meter
  final pf = _toPx(from, z), pt = _toPx(to, z);
  final straightPx = _d(pf, pt);
  if (straightPx < 0.5 * m) return straight;

  // Jejak asli antara kedua titik (taji dibuang).
  final slice = trackSlice(from, to, track);
  List<_P>? raw;
  if (slice != null && slice.length > 1) {
    raw = _removeSpurs(
      [for (final p in slice) _toPx(p, z)],
      closePx: 7 * m,
      minOutPx: 6 * m,
      maxOutPx: 35 * m,
      maxPathPx: 120 * m,
    );
  }
  final rawLen = raw == null
      ? null
      : _d(pf, raw.first) + _len(raw) + _d(raw.last, pt);

  // A: lewat jalan.
  List<_P>? road;
  if (g != null) {
    final sf = g.snapNear(pf, 25 * m), st = g.snapNear(pt, 25 * m);
    if (sf != null && st != null) {
      final limit = math.max(
        straightPx * 3 + 60 * m,
        (rawLen ?? 0) * 1.5 + 40 * m,
      );
      final path = g.pathBetween(sf, st, maxPx: limit);
      if (path != null) road = [pf, ...path, pt];
    }
  }
  final roadLen = road == null ? null : _len(road);

  List<LatLng> out(List<_P> pts) => [
    from,
    for (var i = 1; i < pts.length - 1; i++) _toLatLng(pts[i], z),
    to,
  ];

  if (road != null) {
    // Jalur di jalan sudah pendek: tidak perlu memutar.
    if (roadLen! <= straightPx * 1.3 + 15 * m) {
      return out(_simplify(road, 0.5 * m));
    }
    if (raw != null) {
      // Jejak memang menyusuri jalan itu.
      final near = raw.where((p) => _distToPath(p, road!) <= 15 * m).length;
      if (near >= raw.length * 0.85 && roadLen <= rawLen! * 1.3 + 20 * m) {
        return out(_simplify(road, 0.5 * m));
      }
    } else if (roadLen <= straightPx * 2 + 30 * m) {
      return out(_simplify(road, 0.5 * m));
    }
  }
  if (raw != null) {
    return out(_simplify([pf, ...raw, pt], 2.5 * m));
  }
  return straight;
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
  final g = RoadGraph.build(roads, z, from.latitude);
  if (g == null) return null;
  final pf = _toPx(from, z), pt = _toPx(to, z);
  final sf = g.snapAll(pf), st = g.snapAll(pt);
  if (sf == null || st == null) return null;
  if (sf.d * g.mpp > snapM || st.d * g.mpp > snapM) return null;
  final path = g.pathBetween(sf, st);
  if (path == null) return null;
  return [from, for (final p in path) _toLatLng(p, z), to];
}

/// Titik di jalan hasil "tempel": edge (u, v), posisi (x, y), jarak ke titik
/// asal (piksel).
typedef RoadSnap = ({int u, int v, double x, double y, double d});

/// Graf jaringan jalan dalam piksel global (zoom [z], extent 4096).
class RoadGraph {
  RoadGraph._(this.z, this.mpp);
  final int z;

  /// Meter per piksel global.
  final double mpp;
  final xs = <double>[], ys = <double>[];
  final adj = <List<(int, double)>>[];
  final edges = <(int, int)>[];

  /// Indeks ruang untuk edge (sel [_cell] piksel).
  static const _cell = 64.0;
  final _grid = <int, List<int>>{};
  static int _ck(int cx, int cy) => cx * 1000003 + cy;

  static RoadGraph? build(List<RoadLine> roads, int z, double lat) {
    if (roads.isEmpty) return null;
    final g = RoadGraph._(
      z,
      40075016.686 * math.cos(lat * math.pi / 180) / (4096.0 * (1 << z)),
    );
    final mpp = g.mpp;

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

    // 2) Persimpangan tanpa titik bersama (titik hilang karena
    //    penyederhanaan tile, atau ujung jalan yang menempel di tengah jalan
    //    lain).
    final grid = <int, List<int>>{};
    for (var i = 0; i < segs.length; i++) {
      final s = segs[i];
      for (final c in _cells(s.ax, s.ay, s.bx, s.by)) {
        (grid[c] ??= []).add(i);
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
    int node(double x, double y) => ids.putIfAbsent(k2(x, y), () {
      g.xs.add(x);
      g.ys.add(y);
      g.adj.add([]);
      return g.xs.length - 1;
    });
    for (final s in segs) {
      final ts = [0.0, ...s.cuts, 1.0]..sort();
      var prev = node(s.ax, s.ay);
      for (final t in ts.skip(1)) {
        final cur = node(s.ax + (s.bx - s.ax) * t, s.ay + (s.by - s.ay) * t);
        if (cur != prev) g._addEdge(prev, cur);
        prev = cur;
      }
    }
    for (final (x1, y1, x2, y2) in links) {
      g._addEdge(node(x1, y1), node(x2, y2));
    }
    return g;
  }

  static Iterable<int> _cells(
    double ax,
    double ay,
    double bx,
    double by,
  ) sync* {
    final cx0 = (math.min(ax, bx) / _cell).floor();
    final cx1 = (math.max(ax, bx) / _cell).floor();
    final cy0 = (math.min(ay, by) / _cell).floor();
    final cy1 = (math.max(ay, by) / _cell).floor();
    for (var cx = cx0; cx <= cx1; cx++) {
      for (var cy = cy0; cy <= cy1; cy++) {
        yield _ck(cx, cy);
      }
    }
  }

  double _dist(int u, int v) =>
      math.sqrt(math.pow(xs[u] - xs[v], 2) + math.pow(ys[u] - ys[v], 2));

  void _link(int u, int v) {
    final d = _dist(u, v);
    adj[u].add((v, d));
    adj[v].add((u, d));
  }

  void _addEdge(int u, int v) {
    if (u == v) return;
    _link(u, v);
    edges.add((u, v));
    for (final c in _cells(xs[u], ys[u], xs[v], ys[v])) {
      (_grid[c] ??= []).add(edges.length - 1);
    }
  }

  RoadSnap? _snapEdge(int e, (double, double) p) {
    final (u, v) = edges[e];
    final (qx, qy, d, _) = _project(p, xs[u], ys[u], xs[v], ys[v]);
    return (u: u, v: v, x: qx, y: qy, d: d);
  }

  /// Jalan terdekat dari [p] (piksel) dalam radius [maxPx] (cepat, pakai
  /// indeks ruang).
  RoadSnap? snapNear((double, double) p, double maxPx) {
    final r = (maxPx / _cell).ceil();
    final cx = (p.$1 / _cell).floor(), cy = (p.$2 / _cell).floor();
    RoadSnap? best;
    final seen = <int>{};
    for (var x = cx - r; x <= cx + r; x++) {
      for (var y = cy - r; y <= cy + r; y++) {
        for (final e in _grid[_ck(x, y)] ?? const <int>[]) {
          if (!seen.add(e)) continue;
          final s = _snapEdge(e, p)!;
          if (s.d <= maxPx && (best == null || s.d < best.d)) best = s;
        }
      }
    }
    return best;
  }

  /// Jalan terdekat dari [p] di seluruh graf.
  RoadSnap? snapAll((double, double) p) {
    RoadSnap? best;
    for (var e = 0; e < edges.length; e++) {
      final s = _snapEdge(e, p)!;
      if (best == null || s.d < best.d) best = s;
    }
    return best;
  }

  /// Jalur di jalan dari titik tempel [a] ke [b] (piksel), termasuk kedua
  /// ujungnya. [maxPx]: batas panjang (pencarian dihentikan lebih awal).
  List<(double, double)>? pathBetween(RoadSnap a, RoadSnap b, {double? maxPx}) {
    final start = xs.length, goal = start + 1;
    xs
      ..add(a.x)
      ..add(b.x);
    ys
      ..add(a.y)
      ..add(b.y);
    adj
      ..add([])
      ..add([]);
    final touched = {a.u, a.v, b.u, b.v};
    _link(start, a.u);
    _link(start, a.v);
    _link(goal, b.u);
    _link(goal, b.v);
    final sameEdge = {a.u, a.v}.containsAll([b.u, b.v]);
    if (sameEdge) _link(start, goal);
    try {
      final path = _astar(start, goal, xs, ys, adj, maxCost: maxPx);
      return path == null ? null : [for (final n in path) (xs[n], ys[n])];
    } finally {
      for (final n in touched) {
        adj[n].removeWhere((e) => e.$1 >= start);
      }
      xs.removeRange(start, xs.length);
      ys.removeRange(start, ys.length);
      adj.removeRange(start, adj.length);
    }
  }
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
  List<List<(int, double)>> adj, {
  double? maxCost,
}) {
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
    if (maxCost != null && g[cur]! + h(cur) > maxCost) return null;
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
