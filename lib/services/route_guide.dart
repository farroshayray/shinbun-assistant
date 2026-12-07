import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

import 'geo.dart';

/// Arah belokan berikutnya untuk tampilan navigasi.
enum TurnDir {
  straight,
  slightLeft,
  left,
  sharpLeft,
  slightRight,
  right,
  sharpRight,
  uTurn,

  /// Tidak ada belokan lagi: tujuan ada di depan.
  arrive,
}

class TurnHint {
  const TurnHint(this.dir, this.distanceM, this.totalM);
  final TurnDir dir;

  /// Jarak ke titik belok (atau ke tujuan bila [TurnDir.arrive]).
  final double distanceM;

  /// Sisa jarak total sepanjang garis rute.
  final double totalM;
}

/// Titik pada jarak [meters] dari [from] ke arah [bearing] (derajat).
LatLng destinationPoint(LatLng from, double bearing, double meters) {
  const r = 6371000.0;
  final d = meters / r;
  final b = bearing * math.pi / 180;
  final lat1 = from.latitude * math.pi / 180;
  final lng1 = from.longitude * math.pi / 180;
  final lat2 = math.asin(
    math.sin(lat1) * math.cos(d) + math.cos(lat1) * math.sin(d) * math.cos(b),
  );
  final lng2 =
      lng1 +
      math.atan2(
        math.sin(b) * math.sin(d) * math.cos(lat1),
        math.cos(d) - math.sin(lat1) * math.sin(lat2),
      );
  return LatLng(lat2 * 180 / math.pi, lng2 * 180 / math.pi);
}

/// Garis panduan dari [from] ke [to] mengikuti jejak jalan yang direkam
/// ([track]). Bila jejak tidak ada atau terlalu jauh: garis lurus.
///
/// Jejak bisa bolak-balik di jalan yang sama, jadi dari beberapa titik jejak
/// yang dekat dengan posisi sekarang dipilih yang urutannya paling dekat
/// dengan tujuan (potongan jejak terpendek).
List<LatLng> guidePath(
  LatLng from,
  LatLng to,
  List<LatLng> track, {
  double snapM = 35,
}) {
  final slice = trackSlice(from, to, track, snapM: snapM);
  return slice == null ? [from, to] : [from, ...slice, to];
}

/// Potongan [track] (titik-titik jejak asli saja) dari dekat [from] ke dekat
/// [to], searah perjalanan. Null bila salah satu titik jauh dari jejak.
List<LatLng>? trackSlice(
  LatLng from,
  LatLng to,
  List<LatLng> track, {
  double snapM = 35,
}) {
  if (track.length < 2) return null;

  var it = 0;
  var best = double.infinity;
  for (var i = 0; i < track.length; i++) {
    final d = distanceM(track[i], to);
    if (d < best) {
      best = d;
      it = i;
    }
  }
  if (best > snapM) return null;

  // Jejak yang lewat dekat [from] beberapa kali = beberapa "lintasan"
  // (deret titik berurutan dalam radius). Tiap lintasan diwakili titik
  // terdekatnya; dipilih lintasan yang urutannya paling dekat dengan tujuan.
  int? im;
  var bestGap = 1 << 30;
  int? runBest;
  var runD = double.infinity;
  void closeRun() {
    final r = runBest;
    if (r == null) return;
    final gap = (r - it).abs();
    if (gap < bestGap) {
      bestGap = gap;
      im = r;
    }
    runBest = null;
    runD = double.infinity;
  }

  for (var i = 0; i < track.length; i++) {
    final d = distanceM(track[i], from);
    if (d > snapM) {
      closeRun();
      continue;
    }
    if (d < runD) {
      runD = d;
      runBest = i;
    }
  }
  closeRun();
  final m = im;
  if (m == null) return null;
  return m <= it
      ? track.sublist(m, it + 1)
      : track.sublist(it, m + 1).reversed.toList();
}

/// Titik-titik tiap [spacingM] meter di sepanjang [path] (mulai setengah
/// jarak dari awal) beserta arahnya (derajat), untuk panah penunjuk arah.
List<(LatLng, double)> pointsAlong(List<LatLng> path, double spacingM) {
  final out = <(LatLng, double)>[];
  if (path.length < 2 || spacingM <= 0) return out;
  var next = spacingM / 2;
  var acc = 0.0;
  for (var i = 1; i < path.length; i++) {
    final a = path[i - 1], b = path[i];
    final d = distanceM(a, b);
    if (d <= 0) continue;
    final brg = bearingDeg(a, b);
    while (next <= acc + d) {
      final t = (next - acc) / d;
      out.add((
        LatLng(
          a.latitude + (b.latitude - a.latitude) * t,
          a.longitude + (b.longitude - a.longitude) * t,
        ),
        brg,
      ));
      next += spacingM;
    }
    acc += d;
  }
  return out;
}

/// Sederhanakan garis (Douglas–Peucker) dengan toleransi [tolM] meter,
/// supaya getaran GPS di jejak tidak terbaca sebagai belokan.
List<LatLng> simplifyPath(List<LatLng> pts, {double tolM = 4}) {
  if (pts.length < 3) return pts;
  final lat0 = pts.first.latitude * math.pi / 180;
  final kx = 111320 * math.cos(lat0), ky = 110540.0;
  final xy = [
    for (final p in pts) (p.longitude * kx, p.latitude * ky), // meter, lokal
  ];
  final keep = List.filled(pts.length, false)
    ..[0] = true
    ..[pts.length - 1] = true;

  void rec(int a, int b) {
    if (b - a < 2) return;
    final (ax, ay) = xy[a];
    final (bx, by) = xy[b];
    final dx = bx - ax, dy = by - ay;
    final len = math.sqrt(dx * dx + dy * dy);
    var far = -1.0;
    var idx = -1;
    for (var i = a + 1; i < b; i++) {
      final (px, py) = xy[i];
      final d = len < 1e-9
          ? math.sqrt((px - ax) * (px - ax) + (py - ay) * (py - ay))
          : ((dy * px - dx * py + bx * ay - by * ax).abs() / len);
      if (d > far) {
        far = d;
        idx = i;
      }
    }
    if (far > tolM) {
      keep[idx] = true;
      rec(a, idx);
      rec(idx, b);
    }
  }

  rec(0, pts.length - 1);
  return [
    for (var i = 0; i < pts.length; i++)
      if (keep[i]) pts[i],
  ];
}

/// Panjang garis (meter).
double pathLength(List<LatLng> pts) {
  var d = 0.0;
  for (var i = 1; i < pts.length; i++) {
    d += distanceM(pts[i - 1], pts[i]);
  }
  return d;
}

TurnDir _classify(double a) {
  final x = a.abs();
  if (x >= 160) return TurnDir.uTurn;
  if (a < 0) {
    return x >= 125
        ? TurnDir.sharpLeft
        : x >= 55
        ? TurnDir.left
        : TurnDir.slightLeft;
  }
  return x >= 125
      ? TurnDir.sharpRight
      : x >= 55
      ? TurnDir.right
      : TurnDir.slightRight;
}

/// Belokan berikutnya di sepanjang [path] (dari posisi sekarang ke tujuan).
/// Belokan kecil (< [minAngle]°) diabaikan. Tikungan terakhir yang dekat
/// dengan tujuan (masuk ke depan rumah) dianggap "sampai", bukan belokan.
TurnHint? nextTurn(
  List<LatLng> path, {
  double minAngle = 30,
  double arriveLegM = 20,
}) {
  if (path.length < 2) return null;
  final p = simplifyPath(path);
  final total = pathLength(p);
  if (p.length < 3) return TurnHint(TurnDir.arrive, total, total);
  var acc = 0.0;
  for (var k = 1; k < p.length - 1; k++) {
    acc += distanceM(p[k - 1], p[k]);
    final lastLeg = k == p.length - 2;
    if (lastLeg && distanceM(p[k], p.last) <= arriveLegM) break;
    final a = angleDiff(bearingDeg(p[k - 1], p[k]), bearingDeg(p[k], p[k + 1]));
    if (a.abs() >= minAngle) return TurnHint(_classify(a), acc, total);
  }
  return TurnHint(TurnDir.arrive, total, total);
}

/// Sisa [path] dari posisi [me]: [me] lalu titik-titik setelah segmen
/// terdekat. Null bila [me] sudah lebih dari [maxOffM] dari garis
/// (keluar rute → perlu dihitung ulang).
List<LatLng>? remainingAlong(
  List<LatLng> path,
  LatLng me, {
  double maxOffM = 30,
}) {
  if (path.length < 2) return null;
  final lat0 = me.latitude * math.pi / 180;
  final kx = 111320 * math.cos(lat0), ky = 110540.0;
  (double, double) xy(LatLng p) =>
      ((p.longitude - me.longitude) * kx, (p.latitude - me.latitude) * ky);
  var best = double.infinity;
  var seg = 0;
  for (var i = 0; i + 1 < path.length; i++) {
    final (ax, ay) = xy(path[i]);
    final (bx, by) = xy(path[i + 1]);
    final dx = bx - ax, dy = by - ay;
    final l2 = dx * dx + dy * dy;
    var t = l2 == 0 ? 0.0 : (-ax * dx - ay * dy) / l2;
    t = t.clamp(0.0, 1.0);
    final px = ax + dx * t, py = ay + dy * t;
    final d = math.sqrt(px * px + py * py);
    if (d < best) {
      best = d;
      seg = i;
    }
  }
  if (best > maxOffM) return null;
  return [me, ...path.sublist(seg + 1)];
}
