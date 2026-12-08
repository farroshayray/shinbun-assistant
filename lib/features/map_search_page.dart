import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import '../data/db.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';
import '../widgets/common.dart';
import '../widgets/extras_editor.dart';
import '../widgets/route_map.dart';
import 'stop_edit_page.dart';

/// Tab Peta & Cari: semua rumah dari semua wilayah + pencarian.
class MapSearchPage extends StatefulWidget {
  const MapSearchPage({super.key});

  @override
  State<MapSearchPage> createState() => _MapSearchPageState();
}

class _MapSearchPageState extends State<MapSearchPage> {
  final db = AppDb.instance;
  final _map = MapController();
  final _query = TextEditingController();
  List<Company> _companies = [];
  Map<int, Area> _areas = {};
  List<Stop> _stops = [];
  List<NewspaperType> _types = [];
  List<CustomField> _fields = [];
  int? _company; // filter; null = semua
  int _mapVersion = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    db.changes.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    db.changes.removeListener(_load);
    _query.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final companies = await db.companies();
    final areas = {for (final a in await db.areas()) a.id!: a};
    final stops = await db.allStops();
    final types = await db.papers();
    final fields = await db.customFieldsFor(companies.map((c) => c.id!));
    if (!mounted) return;
    setState(() {
      if (stops.length != _stops.length) _mapVersion++;
      _companies = companies;
      _areas = areas;
      _stops = stops;
      _types = types;
      _fields = fields;
      if (_company != null && !companies.any((c) => c.id == _company)) {
        _company = null;
      }
      _loading = false;
    });
  }

  int? _companyOf(Stop s) => _areas[s.areaId]?.companyId;

  List<Stop> get _filtered => _company == null
      ? _stops
      : _stops.where((s) => _companyOf(s) == _company).toList();

  List<Stop> get _results {
    final q = _query.text.trim().toLowerCase();
    if (q.isEmpty) return const [];
    return _filtered
        .where(
          (s) =>
              s.houseNo.toLowerCase().contains(q) ||
              s.namePlate.toLowerCase().contains(q) ||
              s.note.toLowerCase().contains(q) ||
              s.units.any(
                (u) =>
                    u.room.toLowerCase().contains(q) ||
                    u.name.toLowerCase().contains(q),
              ) ||
              (_areas[s.areaId]?.name.toLowerCase().contains(q) ?? false),
        )
        .toList();
  }

  /// Nomor/nama kamar di gedung [s] yang cocok dengan kata pencarian.
  List<String> _matchedRooms(Stop s) {
    final q = _query.text.trim().toLowerCase();
    if (q.isEmpty) return const [];
    return [
      for (final u in s.units)
        if (u.room.toLowerCase().contains(q) ||
            u.name.toLowerCase().contains(q))
          u.titleOr('?'),
    ];
  }

  Color _colorOf(Stop s) {
    final cid = _companyOf(s);
    final c = _companies.where((c) => c.id == cid).firstOrNull;
    return c == null ? Theme.of(context).colorScheme.primary : Color(c.color);
  }

  Future<void> _openStop(Stop s) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => StopEditPage(areaId: s.areaId, stop: s),
    ),
  );

  void _showOnMap(Stop s) {
    FocusScope.of(context).unfocus();
    setState(() => _query.clear());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        _map.move(s.pos, 19);
      } catch (_) {}
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    final stops = _filtered;
    final results = _results;
    final searching = _query.text.trim().isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.tabMap),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(112),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                child: SearchBar(
                  controller: _query,
                  hintText: l.searchHint,
                  leading: const Icon(Icons.search),
                  elevation: const WidgetStatePropertyAll(0),
                  trailing: [
                    if (searching)
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() => _query.clear()),
                      ),
                  ],
                  onChanged: (_) => setState(() {}),
                ),
              ),
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    for (final c in [null, ..._companies])
                      Padding(
                        padding: const EdgeInsets.only(right: 6, bottom: 6),
                        child: ChoiceChip(
                          avatar: c == null
                              ? null
                              : CircleAvatar(backgroundColor: Color(c.color)),
                          label: Text(c?.name ?? l.allCompanies),
                          selected: _company == c?.id,
                          onSelected: (_) => setState(() {
                            _company = c?.id;
                            _mapVersion++;
                          }),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                RouteMap(
                  key: ValueKey(_mapVersion),
                  controller: _map,
                  stops: stops,
                  fitAll: true,
                  markerColor: (i) => _colorOf(stops[i]),
                  onStopTap: (i) => _openStop(stops[i]),
                ),
                if (searching)
                  Positioned.fill(
                    child: Material(
                      color: cs.surface,
                      child: results.isEmpty
                          ? EmptyState(
                              icon: Icons.search_off,
                              title: l.noResults,
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              itemCount: results.length,
                              separatorBuilder: (_, _) =>
                                  const Divider(height: 1, indent: 76),
                              itemBuilder: (_, i) => _resultTile(results[i]),
                            ),
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _resultTile(Stop s) {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    final area = _areas[s.areaId];
    return ListTile(
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: s.photos.isEmpty
            ? const HousePlaceholder(width: 48, height: 48)
            : PhotoImage(s.photos.first, thumb: true, width: 48, height: 48),
      ),
      title: Row(
        children: [
          Expanded(
            child: Text(
              stopTitle(l, s),
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                decoration: s.active ? null : TextDecoration.lineThrough,
              ),
            ),
          ),
          SideBadge(s.side),
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: _colorOf(s),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${area?.name ?? ''} · #${s.seq}',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: cs.onSurfaceVariant),
                ),
              ),
            ],
          ),
          // Gedung: tampilkan kamar yang cocok dengan pencarian.
          if (s.isBuilding && _matchedRooms(s).isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                children: [
                  Icon(
                    Icons.meeting_room_outlined,
                    size: 15,
                    color: cs.tertiary,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      _matchedRooms(s).join(', '),
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: cs.tertiary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (s.papers.isNotEmpty) ...[
            const SizedBox(height: 4),
            PaperChips(papers: s.papers, types: _types),
          ],
          if (ExtrasChips.hasAny(extrasOfStop(s, _fields), _fields)) ...[
            const SizedBox(height: 4),
            ExtrasChips(extras: extrasOfStop(s, _fields), fields: _fields),
          ],
          NoteLine(s.note, maxLines: 1),
        ],
      ),
      onTap: () => _openStop(s),
      trailing: IconButton(
        tooltip: l.tabMap,
        icon: const Icon(Icons.map_outlined),
        onPressed: () => _showOnMap(s),
      ),
    );
  }
}
