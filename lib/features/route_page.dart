import 'package:flutter/material.dart';

import '../data/db.dart';
import '../data/models.dart';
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
    final r = _route!;
    if (v == 'rename') {
      final name = await promptText(context, 'Ganti nama rute', initial: r.name);
      if (name == null || name.isEmpty) return;
      await db.saveRoute(r.copyWith(name: name));
    } else if (v == 'clear_track') {
      if (!await confirm(context,
          'Hapus jejak GPS rute ini? (rumah tidak terhapus)')) {
        return;
      }
      await db.saveRoute(DeliveryRoute(
          id: r.id, areaId: r.areaId, name: r.name, start: r.start));
    } else if (v == 'delete') {
      if (!await confirm(
          context, 'Hapus rute "${r.name}" beserta semua rumah & fotonya?')) {
        return;
      }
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
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'rename', child: Text('Ganti nama')),
              PopupMenuItem(value: 'clear_track', child: Text('Hapus jejak GPS')),
              PopupMenuItem(value: 'delete', child: Text('Hapus rute')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 240,
            child: RouteMap(
              key: ValueKey(_mapVersion),
              stops: _stops,
              track: r.track,
              start: r.start,
              onStopTap: (i) => _open(StopEditPage(
                  routeId: r.id!, stop: _stops[i])),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Row(children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: () => _open(RecordPage(routeId: r.id!)),
                  icon: const Icon(Icons.fiber_manual_record, color: Colors.red),
                  label: Text(_stops.isEmpty ? 'Rekam rute' : 'Rekam / tambah'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: active == 0
                      ? null
                      : () => _open(DeliverPage(routeId: r.id!)),
                  icon: const Icon(Icons.navigation),
                  label: const Text('Mulai antar'),
                ),
              ),
            ]),
          ),
          if (_stops.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Muatan ($active rumah): ',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  Expanded(child: PaperChips(papers: _cargo, types: _types)),
                ],
              ),
            ),
          const Divider(height: 1),
          Expanded(
            child: _stops.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Belum ada rumah. Tekan "Rekam rute", jalan dari titik '
                        'start, dan tekan "+ Rumah" di depan tiap rumah.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : ReorderableListView.builder(
                    itemCount: _stops.length,
                    onReorderItem: (from, to) async {
                      final list = [..._stops];
                      list.insert(to, list.removeAt(from));
                      setState(() => _stops = list);
                      await db.reorderStops(list);
                      _load();
                    },
                    itemBuilder: (_, i) {
                      final s = _stops[i];
                      return ListTile(
                        key: ValueKey(s.id),
                        leading: SizedBox(
                          width: 56,
                          height: 56,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: s.photos.isEmpty
                                ? Container(
                                    color: Colors.grey.shade300,
                                    child: const Icon(Icons.home))
                                : LocalImage(s.photos.first.thumb),
                          ),
                        ),
                        title: Row(children: [
                          Text('${s.seq}. ',
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold)),
                          Expanded(
                            child: Text(s.title,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    decoration: s.active
                                        ? null
                                        : TextDecoration.lineThrough)),
                          ),
                          SideBadge(s.side),
                        ]),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: PaperChips(papers: s.papers, types: _types),
                        ),
                        onTap: () =>
                            _open(StopEditPage(routeId: r.id!, stop: s)),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
