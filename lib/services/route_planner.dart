import 'package:latlong2/latlong.dart';

import '../data/models.dart';
import 'geo.dart';

/// Sisi rumah bila wilayah dijalani mundur: kiri ⇄ kanan.
Side? effectiveSide(Side? s, bool reversed) {
  if (!reversed || s == null) return s;
  return s == Side.left ? Side.right : Side.left;
}

/// Satu wilayah di dalam rute gabungan.
class Segment {
  Segment._(this.area, this.original, this.reversed)
    : stops = reversed
          ? original.reversed
                .map((s) => s.withSide(effectiveSide(s.side, true)))
                .toList()
          : List.unmodifiable(original);

  factory Segment(
    Area area,
    List<Stop> recordedOrder, {
    bool reversed = false,
  }) => Segment._(area, List.unmodifiable(recordedOrder), reversed);

  final Area area;

  /// Rumah dalam urutan rekaman asli (tidak pernah diubah).
  final List<Stop> original;

  /// true = dijalani dari rumah terakhir ke rumah pertama.
  final bool reversed;

  /// Rumah dalam urutan jalan, sisi sudah disesuaikan arah.
  final List<Stop> stops;

  LatLng get entry => stops.first.pos;
  LatLng get exit => stops.last.pos;

  Segment flipped() => Segment._(area, original, !reversed);
}

class DeliveryPlan {
  DeliveryPlan(this.segments, {this.from}) {
    var total = 0.0;
    final legs = <double>[];
    LatLng? prev = from;
    for (final s in segments) {
      final d = prev == null ? 0.0 : distanceM(prev, s.entry);
      legs.add(d);
      total += d;
      prev = s.exit;
    }
    connectLegs = List.unmodifiable(legs);
    connectMeters = total;
  }

  final List<Segment> segments;
  final LatLng? from;

  /// Jarak garis lurus menuju awal tiap segmen (dari posisi / segmen sebelumnya).
  late final List<double> connectLegs;
  late final double connectMeters;

  /// Semua rumah berurutan sesuai rute gabungan.
  List<Stop> get stops => [for (final s in segments) ...s.stops];

  /// Indeks segmen untuk setiap rumah di [stops].
  List<int> get segmentOfStop => [
    for (var i = 0; i < segments.length; i++)
      ...List.filled(segments[i].stops.length, i),
  ];

  DeliveryPlan reorder(int from_, int to) {
    final list = [...segments];
    list.insert(to, list.removeAt(from_));
    return DeliveryPlan(list, from: from);
  }

  DeliveryPlan flip(int i) {
    final list = [...segments];
    list[i] = list[i].flipped();
    return DeliveryPlan(list, from: from);
  }
}

/// Batas wilayah untuk pencarian menyeluruh (permutasi × arah).
const exhaustiveLimit = 6;

/// Susun rute gabungan paling pendek.
/// Urutan rumah di dalam tiap wilayah tetap; yang dipilih hanya urutan
/// wilayah dan arahnya (maju/mundur). Wilayah tanpa rumah diabaikan.
DeliveryPlan planDelivery(List<(Area, List<Stop>)> input, {LatLng? from}) {
  final items = [
    for (final (a, s) in input)
      if (s.isNotEmpty) (area: a, stops: s),
  ];
  final n = items.length;
  if (n == 0) return DeliveryPlan(const [], from: from);

  // Ujung-ujung tiap wilayah: [0] = rumah pertama rekaman, [1] = terakhir.
  final ends = [
    for (final it in items) [it.stops.first.pos, it.stops.last.pos],
  ];
  LatLng entryOf(int i, bool rev) => rev ? ends[i][1] : ends[i][0];
  LatLng exitOf(int i, bool rev) => rev ? ends[i][0] : ends[i][1];

  double cost(List<int> order, List<bool> rev) {
    var c = 0.0;
    LatLng? prev = from;
    for (var k = 0; k < order.length; k++) {
      final i = order[k];
      if (prev != null) c += distanceM(prev, entryOf(i, rev[k]));
      prev = exitOf(i, rev[k]);
    }
    return c;
  }

  List<int> bestOrder;
  List<bool> bestRev;

  if (n <= exhaustiveLimit) {
    var best = double.infinity;
    bestOrder = [];
    bestRev = [];
    final used = List.filled(n, false);
    final order = <int>[];
    final rev = <bool>[];
    void search(double acc, LatLng? prev) {
      if (acc >= best) return; // pangkas
      if (order.length == n) {
        best = acc;
        bestOrder = [...order];
        bestRev = [...rev];
        return;
      }
      for (var i = 0; i < n; i++) {
        if (used[i]) continue;
        // Bila panjang wilayah 1 rumah, arah tidak berpengaruh: coba maju saja.
        final dirs = items[i].stops.length == 1
            ? const [false]
            : const [false, true];
        for (final r in dirs) {
          used[i] = true;
          order.add(i);
          rev.add(r);
          final step = prev == null ? 0.0 : distanceM(prev, entryOf(i, r));
          search(acc + step, exitOf(i, r));
          order.removeLast();
          rev.removeLast();
          used[i] = false;
        }
      }
    }

    search(0, from);
  } else {
    // Greedy: dari posisi sekarang ambil ujung wilayah terdekat.
    final used = List.filled(n, false);
    bestOrder = [];
    bestRev = [];
    LatLng? prev = from ?? ends[0][0];
    for (var k = 0; k < n; k++) {
      var bi = -1;
      var br = false;
      var bd = double.infinity;
      for (var i = 0; i < n; i++) {
        if (used[i]) continue;
        for (final r in const [false, true]) {
          final d = distanceM(prev!, entryOf(i, r));
          if (d < bd) {
            bd = d;
            bi = i;
            br = r;
          }
        }
      }
      used[bi] = true;
      bestOrder.add(bi);
      bestRev.add(br);
      prev = exitOf(bi, br);
    }
    // 2-opt: balik sub-urutan (beserta arah tiap wilayahnya) bila lebih pendek.
    var improved = true;
    var bestCost = cost(bestOrder, bestRev);
    while (improved) {
      improved = false;
      for (var i = 0; i < n - 1; i++) {
        for (var j = i + 1; j < n; j++) {
          final o = [
            ...bestOrder.sublist(0, i),
            ...bestOrder.sublist(i, j + 1).reversed,
            ...bestOrder.sublist(j + 1),
          ];
          final r = [
            ...bestRev.sublist(0, i),
            ...bestRev.sublist(i, j + 1).reversed.map((x) => !x),
            ...bestRev.sublist(j + 1),
          ];
          final c = cost(o, r);
          if (c + 0.01 < bestCost) {
            bestOrder = o;
            bestRev = r;
            bestCost = c;
            improved = true;
          }
        }
      }
      // Coba juga membalik arah satu wilayah saja.
      for (var k = 0; k < n; k++) {
        final r = [...bestRev]..[k] = !bestRev[k];
        final c = cost(bestOrder, r);
        if (c + 0.01 < bestCost) {
          bestRev = r;
          bestCost = c;
          improved = true;
        }
      }
    }
  }

  return DeliveryPlan([
    for (var k = 0; k < bestOrder.length; k++)
      Segment(
        items[bestOrder[k]].area,
        items[bestOrder[k]].stops,
        reversed: bestRev[k],
      ),
  ], from: from);
}

/// Tempat titik baru saat mengantar: [seg] = segmen (wilayah), [seq] = nomor
/// urut rekaman di DB (titik ≥ [seq] di wilayah itu bergeser +1), [at] =
/// posisi di daftar antar, [before] = titik yang didahului (null = di akhir).
typedef StopInsertion = ({int seg, int seq, int at, Stop? before});

/// Titik baru disisipkan **tepat sebelum tujuan** dalam urutan antar.
/// [idx] = tujuan sekarang; [atStart] false = masih menuju titik start (titik
/// baru jadi rumah pertama). Bila semua sudah lewat: di akhir rute.
/// Wilayah yang dijalani mundur: "sebelum" dalam urutan antar = "sesudah"
/// dalam urutan rekaman.
StopInsertion insertionFor(
  List<Segment> segments,
  List<Stop> stops,
  List<int> segOf,
  int idx, {
  required bool atStart,
}) {
  if (stops.isEmpty) return (seg: 0, seq: 1, at: 0, before: null);
  final t = atStart ? idx : 0;
  if (t >= stops.length) {
    final ref = stops.last;
    final seg = segOf.last;
    final rev = segments[seg].reversed;
    return (
      seg: seg,
      seq: rev ? ref.seq : ref.seq + 1,
      at: stops.length,
      before: null,
    );
  }
  final ref = stops[t < 0 ? 0 : t];
  final seg = segOf[t < 0 ? 0 : t];
  final rev = segments[seg].reversed;
  return (
    seg: seg,
    seq: rev ? ref.seq + 1 : ref.seq,
    at: t < 0 ? 0 : t,
    before: ref,
  );
}

/// Jarak "berdekatan": rumah bersebelahan atau berseberangan jalan (±15 m),
/// cukup jalan kaki tanpa naik sepeda lagi.
const nearbyRadiusM = 15.0;

/// Titik-titik **berurutan langsung sesudah** [i] (i+1, i+2, …) yang
/// berjarak ≤ [radiusM] dari titik [i]; berhenti di titik pertama yang
/// jauh. Titik sebelumnya, dan titik dekat yang baru diantar jauh kemudian
/// (mis. #6 dekat #45), tidak dihitung karena koran diantar sesuai urutan.
List<int> nearbyStops(
  List<Stop> stops,
  int i, {
  double radiusM = nearbyRadiusM,
}) {
  if (i < 0 || i >= stops.length) return const [];
  final p = stops[i].pos;
  final out = <int>[];
  for (var j = i + 1; j < stops.length; j++) {
    if (distanceM(p, stops[j].pos) > radiusM) break;
    out.add(j);
  }
  return out;
}

/// Wilayah yang baru selesai saat tujuan pindah dari titik [from] ke [to]
/// ([segOf] = wilayah tiap titik; [to] = panjang rute bila sudah habis).
/// Null bila masih di wilayah yang sama.
int? finishedSegment(List<int> segOf, int from, int to) {
  if (from < 0 || from >= segOf.length) return null;
  final seg = segOf[from];
  return to >= segOf.length || segOf[to] != seg ? seg : null;
}
