import 'package:flutter/material.dart';

import '../data/db.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';
import '../widgets/common.dart';
import '../widgets/route_map.dart';
import 'deliver_page.dart';
import 'record_page.dart';
import 'stop_edit_page.dart';

/// Detail rute: peta, ringkasan muatan, daftar rumah (bisa diurutkan ulang).
class RoutePage extends StatefulWidget {
  const RoutePage({super.key, required this.routeId});
  final int routeId;

  @override
  State<RoutePage> createState() => _RoutePageState();
}

class _RoutePageState extends State<RoutePage> {
  final db = AppDb.instance;
  DeliveryRoute? _route;
  List<Stop> _stops = [];
  List<NewspaperType> _types = [];
  int _mapVersion = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await db.route(widget.routeId);
    final s = await db.stops(widget.routeId);
    final t = await db.papers();
    if (!mounted) return;
    setState(() {
      _route = r;
      _stops = s;
      _types = t;
      _mapVersion++;
    });
  }

  /// Total koran per jenis (hanya rumah aktif) untuk menyiapkan muatan.
  Map<int, int> get _cargo {
    final total = <int, int>{};
    for (final s in _stops.where((s) => s.active)) {
      s.papers.forEach((k, v) => total[k] = (total[k] ?? 0) + v);
    }
    return total;
  }

  Future<void> _menu(String v) async {
    final l = L10n.of(context);
    final r = _route!;
    if (v == 'rename') {
      final name = await promptText(context, l.routeRename, initial: r.name);
      if (name == null || name.isEmpty) return;
      await db.saveRoute(r.copyWith(name: name));
    } else if (v == 'clear_track') {
      if (!await confirm(context, l.routeClearTrackConfirm)) return;
      await db.saveRoute(DeliveryRoute(
          id: r.id, areaId: r.areaId, name: r.name, start: r.start));
    } else if (v == 'delete') {
      if (!await confirm(context, l.routeDeleteConfirm(r.name))) return;
      await db.deleteRoute(r.id!);
      if (mounted) Navigator.pop(context);
      return;
    }
    _load();
  }

  Future<void> _open(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    final r = _route;
    if (r == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final active = _stops.where((s) => s.active).length;
    return Scaffold(
      appBar: AppBar(
        title: Text(r.name),
        actions: [
          PopupMenuButton<String>(
            onSelected: _menu,
            itemBuilder: (_) => [
              PopupMenuItem(value: 'rename', child: Text(l.rename)),
              PopupMenuItem(value: 'clear_track', child: Text(l.routeClearTrack)),
              PopupMenuItem(value: 'delete', child: Text(l.routeDelete)),
            ],
          ),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SizedBox(
                  height: 220,
                  child: RouteMap(
                    key: ValueKey(_mapVersion),
                    stops: _stops,
                    track: r.track,
                    start: r.start,
                    onStopTap: (i) =>
                        _open(StopEditPage(routeId: r.id!, stop: _stops[i])),
                  ),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _open(RecordPage(routeId: r.id!)),
                    icon: const Icon(Icons.fiber_manual_record,
                        color: Colors.red, size: 18),
                    label: Text(_stops.isEmpty ? l.recordRoute : l.recordMore),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: active == 0
                        ? null
                        : () => _open(DeliverPage(routeId: r.id!)),
                    icon: const Icon(Icons.navigation_rounded),
                    label: Text(l.startDelivery),
                  ),
                ),
              ]),
            ),
          ),
          if (_stops.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Icon(Icons.inventory_2_outlined,
                              size: 18, color: cs.primary),
                          const SizedBox(width: 6),
                          Text(l.cargo,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700)),
                          const Spacer(),
                          Text(l.housesCount(active),
                              style: TextStyle(color: cs.onSurfaceVariant)),
                        ]),
                        const SizedBox(height: 8),
                        PaperChips(papers: _cargo, types: _types),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          if (_stops.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyState(
                  icon: Icons.add_home_outlined,
                  title: l.routeEmptyTitle,
                  body: l.routeEmptyBody),
            )
          else ...[
            SliverToBoxAdapter(
              child: HintText(l.reorderHint,
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 4)),
            ),
            SliverReorderableList(
              itemCount: _stops.length,
              onReorderItem: (from, to) async {
                final list = [..._stops];
                list.insert(to, list.removeAt(from));
                setState(() => _stops = list);
                await db.reorderStops(list);
                _load();
              },
              itemBuilder: (_, i) => ReorderableDelayedDragStartListener(
                key: ValueKey(_stops[i].id),
                index: i,
                child: _stopTile(_stops[i], r),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 32)),
          ],
        ],
      ),
    );
  }

  Widget _stopTile(Stop s, DeliveryRoute r) {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Material(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _open(StopEditPage(routeId: r.id!, stop: s)),
          child: Opacity(
            opacity: s.active ? 1 : 0.5,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Row(children: [
                Stack(children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: s.photos.isEmpty
                        ? const HousePlaceholder(width: 64, height: 64)
                        : LocalImage(s.photos.first.thumb,
                            width: 64, height: 64),
                  ),
                  Positioned(
                    left: 0,
                    top: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(
                        color: cs.primary,
                        borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(10),
                            bottomRight: Radius.circular(8)),
                      ),
                      child: Text('${s.seq}',
                          style: TextStyle(
                              color: cs.onPrimary,
                              fontWeight: FontWeight.bold,
                              fontSize: 12)),
                    ),
                  ),
                ]),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Expanded(
                          child: Text(stopTitle(l, s),
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15,
                                  decoration: s.active
                                      ? null
                                      : TextDecoration.lineThrough)),
                        ),
                        SideBadge(s.side),
                      ]),
                      const SizedBox(height: 6),
                      PaperChips(papers: s.papers, types: _types),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
