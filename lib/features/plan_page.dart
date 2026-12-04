import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../data/db.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';
import '../services/geo.dart';
import '../services/location_service.dart';
import '../services/route_planner.dart';
import '../widgets/common.dart';
import '../widgets/route_map.dart';
import 'deliver_page.dart';

/// Warna marker/aksen per wilayah = warna perusahaannya.
Future<Map<int, Color>> areaColors(Iterable<Area> areas) async {
  final companies = {
    for (final c in await AppDb.instance.companies()) c.id!: Color(c.color),
  };
  return {
    for (final a in areas)
      a.id!: companies[a.companyId] ?? const Color(0xFF3F51B5),
  };
}

/// Mulai antar untuk [areaIds].
///  - 1 wilayah: langsung Mode Antar sesuai urutan rekaman.
///  - 2+ wilayah: hitung rute gabungan terpendek → layar pratinjau.
Future<void> launchDelivery(BuildContext context, List<int> areaIds) async {
  final db = AppDb.instance;
  final nav = Navigator.of(context);
  final l = L10n.of(context);

  final all = {for (final a in await db.areas()) a.id!: a};
  final input = <(Area, List<Stop>)>[
    for (final id in areaIds)
      if (all[id] != null)
        (
          all[id]!,
          (await db.stops(
            id,
            onlyActive: true,
          )).where((s) => s.households > 0).toList(),
        ),
  ];
  input.removeWhere((e) => e.$2.isEmpty);
  if (input.isEmpty) return;

  // Ada progres belum selesai untuk wilayah yang sama persis? Tawarkan lanjut.
  final ids = {for (final e in input) e.$1.id!};
  final pending = [
    for (final r in await db.deliveries(limit: 300))
      if (r.unfinished &&
          r.state != null &&
          r.areaIds.length == ids.length &&
          r.areaIds.every(ids.contains))
        r,
  ];
  if (pending.isNotEmpty && context.mounted) {
    final r = pending.first;
    final go = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.restore, size: 36),
        title: Text(l.unfinishedTitle),
        content: Text(l.resumeAsk(r.done, r.total, whenText(c, r.finishedAt))),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(l.resumeStartNew),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(c, true),
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(l.resume),
          ),
        ],
      ),
    );
    if (go == null) return;
    if (go && context.mounted) {
      await resumeDelivery(context, r);
      return;
    }
  }
  final colors = await areaColors(input.map((e) => e.$1));

  if (input.length == 1) {
    final (a, s) = input.single;
    await nav.push(
      MaterialPageRoute(
        builder: (_) => DeliverPage(
          plan: DeliveryPlan([Segment(a, s)]),
          areaColors: colors,
        ),
      ),
    );
    return;
  }

  if (!context.mounted) return;
  // Posisi sekarang dipakai sebagai awal rute (bila ada).
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(width: 20),
            Expanded(child: Text(l.calculating)),
          ],
        ),
      ),
    ),
  );
  final me = await LocationService.quick();
  final plan = planDelivery(input, from: me);
  nav.pop(); // tutup dialog
  await nav.push(
    MaterialPageRoute(
      builder: (_) => PlanPage(plan: plan, areaColors: colors),
    ),
  );
}

/// "14:05, Sen 3 Des" — waktu singkat untuk catatan.
String whenText(BuildContext context, DateTime t) {
  final ml = MaterialLocalizations.of(context);
  final time = ml.formatTimeOfDay(TimeOfDay.fromDateTime(t));
  return DateUtils.isSameDay(t, DateTime.now())
      ? time
      : '$time, ${ml.formatShortMonthDay(t)}';
}

/// Lanjutkan progres belum selesai: rute disusun ulang dari wilayah & arah
/// yang tersimpan, memakai data rumah terbaru.
Future<void> resumeDelivery(BuildContext context, DeliveryRecord r) async {
  final st = r.state;
  if (st == null) return;
  final db = AppDb.instance;
  final nav = Navigator.of(context);
  final l = L10n.of(context);
  final all = {for (final a in await db.areas()) a.id!: a};
  final segs = <Segment>[];
  for (final g in st.segments) {
    final a = all[g.areaId];
    if (a == null) continue;
    final stops = (await db.stops(
      a.id!,
      onlyActive: true,
    )).where((s) => s.households > 0).toList();
    if (stops.isNotEmpty) segs.add(Segment(a, stops, reversed: g.reversed));
  }
  if (segs.isEmpty) {
    if (context.mounted) toast(context, l.resumeGone);
    return;
  }
  final colors = await areaColors(segs.map((s) => s.area));
  await nav.push(
    MaterialPageRoute(
      builder: (_) =>
          DeliverPage(plan: DeliveryPlan(segs), areaColors: colors, resume: r),
    ),
  );
}

/// Pratinjau rute gabungan: urutan & arah wilayah, bisa diubah manual.
class PlanPage extends StatefulWidget {
  const PlanPage({super.key, required this.plan, required this.areaColors});
  final DeliveryPlan plan;
  final Map<int, Color> areaColors;

  @override
  State<PlanPage> createState() => _PlanPageState();
}

class _PlanPageState extends State<PlanPage> {
  late DeliveryPlan _plan = widget.plan;
  int _mapVersion = 0;

  void _update(DeliveryPlan p) => setState(() {
    _plan = p;
    _mapVersion++;
  });

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    final stops = _plan.stops;
    final seg = _plan.segmentOfStop;
    return Scaffold(
      appBar: AppBar(title: Text(l.planTitle)),
      body: Column(
        children: [
          SizedBox(
            height: 240,
            child: RouteMap(
              key: ValueKey(_mapVersion),
              stops: stops,
              extraTracks: [for (final s in _plan.segments) s.area.track],
              me: _plan.from,
              fitAll: true,
              labels: [for (var i = 0; i < stops.length; i++) '${i + 1}'],
              markerColor: (i) =>
                  widget.areaColors[_plan.segments[seg[i]].area.id] ??
                  cs.primary,
            ),
          ),
          HintText(
            l.planHint,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          ),
          Expanded(
            child: ReorderableListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
              buildDefaultDragHandles: false,
              itemCount: _plan.segments.length,
              onReorderItem: (from, to) => _update(_plan.reorder(from, to)),
              itemBuilder: (_, i) => _segmentTile(i),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l.totalConnect(formatDistance(_plan.connectMeters)),
                style: TextStyle(color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 54)),
                  onPressed: () => Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                      builder: (_) => DeliverPage(
                        plan: _plan,
                        areaColors: widget.areaColors,
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.navigation_rounded),
                  label: Text(
                    l.startDelivery,
                    style: const TextStyle(fontSize: 18),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _segmentTile(int i) {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    final s = _plan.segments[i];
    final color = widget.areaColors[s.area.id] ?? cs.primary;
    final leg = _plan.connectLegs[i];
    final first = _plan.segments
        .take(i)
        .fold<int>(0, (n, seg) => n + seg.stops.length);
    return Padding(
      key: ValueKey(s.area.id),
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Material(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 6, color: color),
              ReorderableDragStartListener(
                index: i,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Icon(Icons.drag_indicator, color: cs.outline),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: color,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${i + 1}',
                              style: TextStyle(
                                color: onColor(color),
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              s.area.name,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${l.housesCount(s.stops.length)} · '
                        '#${first + 1}–${first + s.stops.length}',
                        style: TextStyle(color: cs.onSurfaceVariant),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            s.reversed
                                ? Icons.swap_horiz_rounded
                                : Icons.arrow_forward_rounded,
                            size: 16,
                            color: s.reversed ? cs.tertiary : cs.primary,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              s.reversed ? l.reversedSide : l.forward,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: s.reversed ? cs.tertiary : cs.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (_plan.from != null || i > 0)
                        Text(
                          l.legToArea(formatDistance(leg)),
                          style: TextStyle(
                            fontSize: 12,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              IconButton(
                tooltip: l.reverse,
                onPressed: () => _update(_plan.flip(i)),
                icon: const Icon(Icons.swap_vert_rounded),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Titik awal sebelum rumah pertama: titik start wilayah bila dijalani
/// maju & ada, selain itu null (langsung ke rumah pertama).
LatLng? planStartPoint(DeliveryPlan plan) {
  if (plan.segments.isEmpty) return null;
  final s = plan.segments.first;
  return s.reversed ? null : s.area.start;
}
