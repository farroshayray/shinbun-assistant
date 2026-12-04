import 'package:flutter/material.dart';

import '../data/db.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'deliver_page.dart';
import 'route_page.dart';
import 'settings_page.dart';

class _RouteInfo {
  _RouteInfo(this.route, this.stops);
  final DeliveryRoute route;
  final List<Stop> stops;

  int get active => stops.where((s) => s.active).length;
  Map<int, int> get cargo {
    final t = <int, int>{};
    for (final s in stops.where((s) => s.active)) {
      s.papers.forEach((k, v) => t[k] = (t[k] ?? 0) + v);
    }
    return t;
  }
}

/// Beranda: daftar Area dan Rute di dalamnya.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final db = AppDb.instance;
  List<(Area, List<_RouteInfo>)> _data = [];
  List<NewspaperType> _types = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final areas = await db.areas();
    final data = <(Area, List<_RouteInfo>)>[];
    for (final a in areas) {
      final routes = <_RouteInfo>[];
      for (final r in await db.routes(a.id!)) {
        routes.add(_RouteInfo(r, await db.stops(r.id!)));
      }
      data.add((a, routes));
    }
    final types = await db.papers();
    if (!mounted) return;
    setState(() {
      _data = data;
      _types = types;
      _loading = false;
    });
  }

  Future<void> _addArea() async {
    final l = L10n.of(context);
    final name = await promptText(context, l.areaNew, hint: l.areaHint);
    if (name == null || name.isEmpty) return;
    await db.saveArea(Area(name: name));
    _load();
  }

  Future<void> _addRoute(Area a) async {
    final l = L10n.of(context);
    final name =
        await promptText(context, l.routeNewIn(a.name), hint: l.routeHint);
    if (name == null || name.isEmpty) return;
    final id = await db.saveRoute(DeliveryRoute(areaId: a.id!, name: name));
    if (!mounted) return;
    await _open(RoutePage(routeId: id));
  }

  Future<void> _areaMenu(Area a, String action) async {
    final l = L10n.of(context);
    if (action == 'rename') {
      final name = await promptText(context, l.areaRename, initial: a.name);
      if (name == null || name.isEmpty) return;
      await db.saveArea(Area(id: a.id, name: name, edition: a.edition));
    } else if (action == 'delete') {
      if (!await confirm(context, l.areaDeleteConfirm(a.name))) return;
      await db.deleteArea(a.id!);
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
    return Scaffold(
      appBar: AppBar(
        title: Row(children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
                color: cs.primary, borderRadius: BorderRadius.circular(10)),
            child: Icon(Icons.newspaper, color: cs.onPrimary, size: 20),
          ),
          const SizedBox(width: 10),
          Text(l.appTitle),
        ]),
        actions: [
          IconButton(
            tooltip: l.settings,
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => _open(const SettingsPage()),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addArea,
        icon: const Icon(Icons.add_location_alt_outlined),
        label: Text(l.area),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                children: [
                  _header(),
                  const SizedBox(height: 16),
                  if (_data.isEmpty)
                    EmptyState(
                        icon: Icons.map_outlined,
                        title: l.homeEmptyTitle,
                        body: l.homeEmptyBody)
                  else
                    for (final (area, routes) in _data) ...[
                      _areaCard(area, routes),
                      const SizedBox(height: 16),
                    ],
                ],
              ),
            ),
    );
  }

  /// Kartu sapaan + ringkasan semua rute.
  Widget _header() {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    final hour = DateTime.now().hour;
    final greeting = hour >= 4 && hour < 11
        ? l.greetingMorning
        : hour >= 11 && hour < 17
            ? l.greetingDay
            : l.greetingEvening;
    final routes = _data.fold<int>(0, (n, a) => n + a.$2.length);
    final houses = _data.fold<int>(
        0, (n, a) => n + a.$2.fold<int>(0, (m, r) => m + r.active));
    final papers = _data.fold<int>(
        0,
        (n, a) =>
            n +
            a.$2.fold<int>(
                0, (m, r) => m + r.cargo.values.fold<int>(0, (x, y) => x + y)));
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
      child: Row(children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(greeting,
                  style: TextStyle(
                      color: fg, fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(l.homeSummary(routes, houses),
                  style: TextStyle(color: fg.withValues(alpha: 0.9))),
              if (papers > 0)
                Text(l.papersTotal(papers),
                    style: TextStyle(color: fg.withValues(alpha: 0.9))),
            ],
          ),
        ),
        Icon(
            hour >= 4 && hour < 17
                ? Icons.wb_sunny_outlined
                : Icons.nights_stay_outlined,
            size: 44,
            color: fg.withValues(alpha: 0.85)),
      ]),
    );
  }

  Widget _areaCard(Area area, List<_RouteInfo> routes) {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final houses = routes.fold<int>(0, (n, r) => n + r.active);
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 4, 4),
            child: Row(children: [
              Icon(Icons.place_outlined, color: cs.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(area.name,
                        style: tt.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700)),
                    Text(l.housesCount(houses),
                        style: tt.bodySmall
                            ?.copyWith(color: cs.onSurfaceVariant)),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (v) => _areaMenu(area, v),
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'rename', child: Text(l.rename)),
                  PopupMenuItem(value: 'delete', child: Text(l.delete)),
                ],
              ),
            ]),
          ),
          for (final info in routes) _routeTile(info),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _addRoute(area),
                icon: const Icon(Icons.add),
                label: Text(l.addRoute),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _routeTile(_RouteInfo info) {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: Material(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _open(RoutePage(routeId: info.route.id!)),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              CircleAvatar(
                backgroundColor: cs.primaryContainer,
                foregroundColor: cs.onPrimaryContainer,
                child: const Icon(Icons.route),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(info.route.name,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(l.housesCount(info.active),
                        style: TextStyle(
                            fontSize: 13, color: cs.onSurfaceVariant)),
                    if (info.cargo.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      PaperChips(papers: info.cargo, types: _types),
                    ],
                  ],
                ),
              ),
              IconButton.filledTonal(
                tooltip: l.startDelivery,
                onPressed: info.active == 0
                    ? null
                    : () => _open(DeliverPage(routeId: info.route.id!)),
                icon: const Icon(Icons.navigation_rounded),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
