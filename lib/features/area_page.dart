import 'package:flutter/material.dart';

import '../data/db.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';
import '../widgets/common.dart';
import '../widgets/extras_editor.dart';
import '../widgets/route_map.dart';
import 'plan_page.dart';
import 'record_page.dart';
import 'stop_edit_page.dart';
import 'delivery_cards.dart';
import 'history_page.dart';

/// Detail wilayah: peta, ringkasan muatan, daftar rumah (bisa diurutkan ulang).
class AreaPage extends StatefulWidget {
  const AreaPage({super.key, required this.areaId});
  final int areaId;

  @override
  State<AreaPage> createState() => _AreaPageState();
}

class _AreaPageState extends State<AreaPage> {
  final db = AppDb.instance;
  Area? _route;
  List<Stop> _stops = [];
  List<NewspaperType> _types = [];
  List<CustomField> _fields = [];
  int _mapVersion = 0;

  /// Riwayat wilayah ini: selesai & belum selesai (terbaru dulu).
  List<DeliveryRecord> _history = [];
  Map<int, List<ZoneProgress>> _zones = {};

  /// Jumlah catatan yang ditampilkan langsung di halaman ini.
  static const _historyPreview = 3;

  @override
  void initState() {
    super.initState();
    db.changes.addListener(_loadHistory);
    _load();
    _loadHistory();
  }

  @override
  void dispose() {
    db.changes.removeListener(_loadHistory);
    super.dispose();
  }

  Future<void> _loadHistory() async {
    final h = await db.deliveriesOfArea(widget.areaId);
    final z = await loadZoneProgress(h.take(_historyPreview));
    if (mounted) {
      setState(() {
        _history = h;
        _zones = z;
      });
    }
  }

  Future<void> _load() async {
    final areas = await db.areas();
    final r = areas.where((a) => a.id == widget.areaId).firstOrNull;
    if (r == null) return; // sudah dihapus
    final s = await db.stops(widget.areaId);
    final t = await db.papers(companyId: r.companyId);
    final f = await db.customFields(r.companyId);
    if (!mounted) return;
    setState(() {
      _route = r;
      _stops = s;
      _types = t;
      _fields = f;
      _mapVersion++;
    });
  }

  /// Total koran per jenis (hanya rumah aktif) untuk menyiapkan muatan.
  Map<int, int> get _cargo => cargoOf(_stops);

  Future<void> _menu(String v) async {
    final l = L10n.of(context);
    final r = _route!;
    if (v == 'rename') {
      final name = await promptText(context, l.areaRename, initial: r.name);
      if (name == null || name.isEmpty) return;
      await db.saveArea(r.copyWith(name: name));
    } else if (v == 'clear_track') {
      if (!await confirm(context, l.routeClearTrackConfirm)) return;
      await db.saveArea(r.withoutTrack());
    } else if (v == 'delete') {
      if (!await confirm(context, l.areaDeleteConfirm(r.name))) return;
      await db.deleteArea(r.id!);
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
    final active = householdsOf(_stops);
    return Scaffold(
      appBar: AppBar(
        title: Text(r.name),
        actions: [
          PopupMenuButton<String>(
            onSelected: _menu,
            itemBuilder: (_) => [
              PopupMenuItem(value: 'rename', child: Text(l.rename)),
              PopupMenuItem(
                value: 'clear_track',
                child: Text(l.routeClearTrack),
              ),
              PopupMenuItem(value: 'delete', child: Text(l.areaDelete)),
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
                        _open(StopEditPage(areaId: r.id!, stop: _stops[i])),
                  ),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _open(RecordPage(areaId: r.id!)),
                      icon: const Icon(
                        Icons.fiber_manual_record,
                        color: Colors.red,
                        size: 18,
                      ),
                      label: Text(
                        _stops.isEmpty ? l.recordRoute : l.recordMore,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: active == 0
                          ? null
                          : () => launchDelivery(context, [r.id!]),
                      icon: const Icon(Icons.navigation_rounded),
                      label: Text(l.startDelivery),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_history.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: SectionHeader(
                            l.tabHistory,
                            icon: Icons.history,
                            padding: const EdgeInsets.fromLTRB(4, 0, 4, 0),
                          ),
                        ),
                        if (_history.length > _historyPreview)
                          TextButton(
                            onPressed: () =>
                                _open(HistoryPage(areaId: r.id, title: r.name)),
                            child: Text(l.seeAll(_history.length)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    for (final h in _history.take(_historyPreview))
                      DeliveryCard(
                        record: h,
                        showAreas: false,
                        showDate: true,
                        zones: _zones[h.id],
                      ),
                  ],
                ),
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
                        Row(
                          children: [
                            Icon(
                              Icons.inventory_2_outlined,
                              size: 18,
                              color: cs.primary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              l.cargo,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              l.housesCount(active),
                              style: TextStyle(color: cs.onSurfaceVariant),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        PaperChips(
                          papers: _cargo,
                          types: _types,
                          highlight: false,
                        ),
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
                body: l.routeEmptyBody,
              ),
            )
          else ...[
            SliverToBoxAdapter(
              child: HintText(
                l.reorderHint,
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
              ),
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

  Widget _stopTile(Stop s, Area r) {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Material(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _open(StopEditPage(areaId: r.id!, stop: s)),
          child: Opacity(
            opacity: s.active ? 1 : 0.5,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: s.photos.isEmpty
                            ? const HousePlaceholder(width: 64, height: 64)
                            : PhotoImage(
                                s.photos.first,
                                thumb: true,
                                width: 64,
                                height: 64,
                              ),
                      ),
                      Positioned(
                        left: 0,
                        top: 0,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: cs.primary,
                            borderRadius: const BorderRadius.only(
                              topLeft: Radius.circular(10),
                              bottomRight: Radius.circular(8),
                            ),
                          ),
                          child: Text(
                            '${s.seq}',
                            style: TextStyle(
                              color: cs.onPrimary,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                stopTitle(l, s),
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15,
                                  decoration: s.active
                                      ? null
                                      : TextDecoration.lineThrough,
                                ),
                              ),
                            ),
                            SideBadge(s.side),
                          ],
                        ),
                        if (s.isBuilding)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.apartment,
                                  size: 15,
                                  color: cs.tertiary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  l.roomsCount(s.activeUnits.length),
                                  style: TextStyle(
                                    color: cs.tertiary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Icon(
                                  s.dropMode == DropMode.door
                                      ? Icons.door_front_door_outlined
                                      : Icons.markunread_mailbox_outlined,
                                  size: 15,
                                  color: cs.onSurfaceVariant,
                                ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 6),
                        PaperChips(papers: s.papers, types: _types),
                        if (ExtrasChips.hasAny(
                          extrasOfStop(s, _fields),
                          _fields,
                        ))
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: ExtrasChips(
                              extras: extrasOfStop(s, _fields),
                              fields: _fields,
                            ),
                          ),
                        NoteLine(s.note),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
