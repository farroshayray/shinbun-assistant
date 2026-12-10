import 'package:flutter/material.dart';

import '../data/db.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'companies_page.dart';
import 'delivery_cards.dart';
import 'history_page.dart';
import 'plan_page.dart';

class _AreaInfo {
  _AreaInfo(this.area, this.stops);
  final Area area;
  final List<Stop> stops;
  int get active => householdsOf(stops);
}

/// Beranda (Antar hari ini): pilih wilayah → muatan gabungan → mulai antar.
class TodayPage extends StatefulWidget {
  const TodayPage({super.key, this.onGoCompanies});
  final VoidCallback? onGoCompanies;

  @override
  State<TodayPage> createState() => _TodayPageState();
}

class _TodayPageState extends State<TodayPage> {
  final db = AppDb.instance;
  List<(Company, List<_AreaInfo>)> _data = [];
  List<NewspaperType> _types = [];
  List<DeliveryRecord> _recent = [];

  /// Progres belum selesai (terbaru dulu) + rincian per wilayahnya.
  List<DeliveryRecord> _unfinished = [];
  Map<int, List<ZoneProgress>> _zones = {};
  static const _unfinishedPreview = 3;
  final Set<int> _selected = {};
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
    super.dispose();
  }

  Future<void> _load() async {
    final companies = await db.companies();
    final areas = await db.areas();
    final stops = await db.allStops();
    final byArea = <int, List<Stop>>{};
    for (final s in stops) {
      (byArea[s.areaId] ??= []).add(s);
    }
    final data = [
      for (final c in companies)
        (
          c,
          [
            for (final a in areas.where((a) => a.companyId == c.id))
              _AreaInfo(a, byArea[a.id] ?? const []),
          ],
        ),
    ];
    final types = await db.papers();
    final recent = await db.deliveries(limit: 20);
    final unfinished = [
      for (final r in await db.deliveries(limit: 500))
        if (r.unfinished) r,
    ];
    final zones = await loadZoneProgress(unfinished.take(_unfinishedPreview));
    if (!mounted) return;
    setState(() {
      _unfinished = unfinished;
      _zones = zones;
      _data = data;
      _types = types;
      // Pintasan "terakhir": kombinasi wilayah unik yang masih ada.
      final seen = <String>{};
      _recent = [
        for (final r in recent)
          if (r.areaIds.every((id) => areas.any((a) => a.id == id)) &&
              seen.add((r.areaIds.toList()..sort()).join(',')))
            r,
      ].take(3).toList();
      final valid = areas.map((a) => a.id).toSet();
      _selected.removeWhere((id) => !valid.contains(id));
      _loading = false;
    });
  }

  Iterable<_AreaInfo> get _allAreas => _data.expand((d) => d.$2);

  Map<int, int> get _cargo => cargoOf(
    _allAreas
        .where((a) => _selected.contains(a.area.id))
        .expand((a) => a.stops),
  );

  int get _selectedHouses => _allAreas
      .where((a) => _selected.contains(a.area.id))
      .fold(0, (n, a) => n + a.active);

  Future<void> _start() async {
    // Urutan pilihan mengikuti tampilan; planner yang menentukan urutan akhir.
    final ids = [
      for (final a in _allAreas)
        if (_selected.contains(a.area.id)) a.area.id!,
    ];
    await launchDelivery(context, ids);
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final hasAreas = _allAreas.isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const AppLogo(size: 34),
            const SizedBox(width: 10),
            Text(l.appTitle),
          ],
        ),
      ),
      bottomNavigationBar: !hasAreas
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 54)),
                  onPressed: _selectedHouses == 0 ? null : _start,
                  icon: const Icon(Icons.navigation_rounded),
                  label: Text(
                    l.startDeliveryN(_selected.length),
                    style: const TextStyle(fontSize: 17),
                  ),
                ),
              ),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                _header(),
                const SizedBox(height: 8),
                if (_data.isEmpty)
                  _emptyCall(l.homeNoCompaniesTitle, l.homeNoCompaniesBody)
                else if (!hasAreas)
                  _emptyCall(l.areasEmpty, l.homeNoAreasBody)
                else ...[
                  if (_unfinished.isNotEmpty) _unfinishedSection(),
                  if (_recent.isNotEmpty) ...[
                    SectionHeader(
                      l.recent,
                      icon: Icons.history,
                      padding: const EdgeInsets.fromLTRB(4, 16, 4, 6),
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final r in _recent)
                          ActionChip(
                            avatar: const Icon(Icons.replay, size: 18),
                            label: Text(r.areaNames.join(' + ')),
                            onPressed: () => setState(
                              () => _selected
                                ..clear()
                                ..addAll(r.areaIds),
                            ),
                          ),
                      ],
                    ),
                  ],
                  SectionHeader(
                    l.pickAreas,
                    icon: Icons.checklist_rounded,
                    padding: const EdgeInsets.fromLTRB(4, 16, 4, 6),
                  ),
                  for (final (c, areas) in _data)
                    if (areas.isNotEmpty) _companyGroup(c, areas),
                  if (_selected.isNotEmpty) _cargoCard(),
                ],
              ],
            ),
    );
  }

  /// Progres belum selesai: bisa langsung dilanjutkan dari Beranda, lengkap
  /// dengan wilayah mana saja yang dulu dipilih (urutan rute) & progresnya.
  Widget _unfinishedSection() {
    final l = L10n.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: SectionHeader(
                l.unfinishedTitle,
                icon: Icons.pending_actions_outlined,
                padding: const EdgeInsets.fromLTRB(4, 16, 4, 6),
              ),
            ),
            if (_unfinished.length > _unfinishedPreview)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: TextButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => HistoryPage(
                        title: l.unfinishedTitle,
                        onlyUnfinished: true,
                      ),
                    ),
                  ),
                  child: Text(l.seeAll(_unfinished.length)),
                ),
              ),
          ],
        ),
        for (final r in _unfinished.take(_unfinishedPreview))
          UnfinishedCard(record: r, zones: _zones[r.id]),
      ],
    );
  }

  Widget _emptyCall(String title, String body) => Column(
    children: [
      // Sambutan pertama kali: tampilkan logo aplikasi.
      if (_data.isEmpty) ...[
        const SizedBox(height: 24),
        const AppLogo(size: 112),
        const SizedBox(height: 4),
      ],
      _data.isEmpty
          ? Padding(
              padding: const EdgeInsets.fromLTRB(32, 12, 32, 24),
              child: Column(
                children: [
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    body,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            )
          : EmptyState(
              icon: Icons.storefront_outlined,
              title: title,
              body: body,
            ),
      if (widget.onGoCompanies != null)
        FilledButton.tonalIcon(
          onPressed: widget.onGoCompanies,
          icon: const Icon(Icons.arrow_forward),
          label: Text(L10n.of(context).goCompanies),
        ),
    ],
  );

  /// Kartu sapaan + ringkasan semua wilayah.
  Widget _header() {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    final hour = DateTime.now().hour;
    final greeting = hour >= 4 && hour < 11
        ? l.greetingMorning
        : hour >= 11 && hour < 17
        ? l.greetingDay
        : l.greetingEvening;
    final areas = _allAreas.length;
    final houses = _allAreas.fold<int>(0, (n, a) => n + a.active);
    final papers = cargoOf(
      _allAreas.expand((a) => a.stops),
    ).values.fold<int>(0, (n, v) => n + v);
    final (hStart, hEnd, fg) = headerColors(cs);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [hStart, hEnd],
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  greeting,
                  style: TextStyle(
                    color: fg,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  l.homeSummary(areas, houses),
                  style: TextStyle(color: fg.withValues(alpha: 0.9)),
                ),
                if (papers > 0)
                  Text(
                    l.papersTotal(papers),
                    style: TextStyle(color: fg.withValues(alpha: 0.9)),
                  ),
              ],
            ),
          ),
          Icon(
            hour >= 4 && hour < 17
                ? Icons.wb_sunny_outlined
                : Icons.nights_stay_outlined,
            size: 44,
            // Aksen kedua tema (emas pada warna merek).
            color: Color.lerp(cs.tertiary, Colors.white, 0.25),
          ),
        ],
      ),
    );
  }

  Widget _companyGroup(Company c, List<_AreaInfo> areas) {
    final cs = Theme.of(context).colorScheme;
    final l = L10n.of(context);
    final allOn = areas
        .where((a) => a.active > 0)
        .every((a) => _selected.contains(a.area.id));
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          InkWell(
            // Ketuk judul perusahaan = pilih/lepas semua wilayahnya.
            onTap: () => setState(() {
              for (final a in areas.where((a) => a.active > 0)) {
                allOn ? _selected.remove(a.area.id) : _selected.add(a.area.id!);
              }
            }),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
              child: Row(
                children: [
                  CompanyBadge(c, size: 26),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      c.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Icon(
                    allOn ? Icons.deselect : Icons.select_all,
                    size: 20,
                    color: cs.outline,
                  ),
                ],
              ),
            ),
          ),
          for (final a in areas)
            CheckboxListTile(
              dense: true,
              value: _selected.contains(a.area.id),
              onChanged: a.active == 0
                  ? null
                  : (v) => setState(
                      () => v!
                          ? _selected.add(a.area.id!)
                          : _selected.remove(a.area.id),
                    ),
              title: Text(
                a.area.name,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(l.housesCount(a.active)),
              activeColor: Color(c.color),
              checkColor: onColor(Color(c.color)),
            ),
        ],
      ),
    );
  }

  Widget _cargoCard() {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    return Card(
      color: cs.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.inventory_2_outlined,
                  size: 18,
                  color: cs.onSecondaryContainer,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l.selectedCargo,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: cs.onSecondaryContainer,
                    ),
                  ),
                ),
                Text(
                  l.housesCount(_selectedHouses),
                  style: TextStyle(color: cs.onSecondaryContainer),
                ),
              ],
            ),
            const SizedBox(height: 8),
            PaperChips(
              papers: _cargo,
              types: _types,
              big: true,
              highlight: false,
            ),
          ],
        ),
      ),
    );
  }
}
