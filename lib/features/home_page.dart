import 'package:flutter/material.dart';

import '../data/db.dart';
import '../data/models.dart';
import '../widgets/common.dart';
import 'route_page.dart';
import 'settings_page.dart';

/// Beranda: daftar Area dan Rute di dalamnya.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final db = AppDb.instance;
  List<(Area, List<DeliveryRoute>)> _data = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final areas = await db.areas();
    final data = <(Area, List<DeliveryRoute>)>[];
    for (final a in areas) {
      data.add((a, await db.routes(a.id!)));
    }
    if (!mounted) return;
    setState(() {
      _data = data;
      _loading = false;
    });
  }

  Future<void> _addArea() async {
    final name = await promptText(context, 'Area baru',
        hint: 'mis. 区域 3 / Chuo 2-chome');
    if (name == null || name.isEmpty) return;
    await db.saveArea(Area(name: name));
    _load();
  }

  Future<void> _addRoute(Area a) async {
    final name =
        await promptText(context, 'Rute baru di ${a.name}', hint: 'mis. Pagi');
    if (name == null || name.isEmpty) return;
    final id = await db.saveRoute(DeliveryRoute(areaId: a.id!, name: name));
    if (!mounted) return;
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => RoutePage(routeId: id)));
    _load();
  }

  Future<void> _areaMenu(Area a, String action) async {
    if (action == 'rename') {
      final name = await promptText(context, 'Ganti nama area', initial: a.name);
      if (name == null || name.isEmpty) return;
      await db.saveArea(Area(id: a.id, name: name, edition: a.edition));
    } else if (action == 'delete') {
      if (!await confirm(context,
          'Hapus area "${a.name}" beserta semua rute, rumah & fotonya?')) {
        return;
      }
      await db.deleteArea(a.id!);
    }
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Shinbun Loc 📰'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () async {
              await Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const SettingsPage()));
              _load();
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addArea,
        icon: const Icon(Icons.add),
        label: const Text('Area'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _data.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: Text(
                      'Belum ada area.\nTekan "+ Area" untuk mulai, lalu buat rute '
                      'dan rekam rumah-rumah yang diantar.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.only(bottom: 96),
                  children: [
                    for (final (area, routes) in _data)
                      Card(
                        margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ListTile(
                              leading: const Icon(Icons.map_outlined),
                              title: Text(area.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold)),
                              trailing: PopupMenuButton<String>(
                                onSelected: (v) => _areaMenu(area, v),
                                itemBuilder: (_) => const [
                                  PopupMenuItem(
                                      value: 'rename', child: Text('Ganti nama')),
                                  PopupMenuItem(
                                      value: 'delete', child: Text('Hapus')),
                                ],
                              ),
                            ),
                            for (final r in routes)
                              ListTile(
                                contentPadding:
                                    const EdgeInsets.only(left: 56, right: 16),
                                leading: const Icon(Icons.route),
                                title: Text(r.name),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () async {
                                  await Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                          builder: (_) =>
                                              RoutePage(routeId: r.id!)));
                                  _load();
                                },
                              ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                onPressed: () => _addRoute(area),
                                icon: const Icon(Icons.add),
                                label: const Text('Rute'),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
    );
  }
}
