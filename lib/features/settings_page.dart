import 'dart:io';

import 'package:flutter/material.dart';

import '../data/db.dart';
import '../data/models.dart';
import '../services/backup_service.dart';
import '../services/map_service.dart';
import '../services/offline_tiles.dart';
import '../services/photo_service.dart';
import '../widgets/common.dart';
import '../widgets/map_download.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final db = AppDb.instance;
  List<NewspaperType> _types = [];
  int _photoBytes = 0;
  int _photoCount = 0;
  int? _mapBytes;
  ({int count, int bytes}) _tiles = (count: 0, bytes: 0);
  bool _busy = false;
  String? _busyMsg;

  static const _palette = [
    0xFF1565C0, 0xFFC62828, 0xFF2E7D32, 0xFFEF6C00, 0xFF6A1B9A,
    0xFF00838F, 0xFF4E342E, 0xFF37474F, 0xFFAD1457, 0xFF9E9D24,
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    _types = await db.papers();
    _photoBytes = await db.totalPhotoBytes();
    _photoCount = (await db.allPhotos()).length;
    final rel = await MapService.instance.currentRel();
    _mapBytes = rel != null && File(db.abs(rel)).existsSync()
        ? File(db.abs(rel)).lengthSync()
        : null;
    _tiles = await OfflineTileStore.instance.stats();
    if (mounted) setState(() {});
  }

  /// Jalankan pekerjaan dengan overlay loading; pesan hasil ditampilkan.
  Future<void> _run(String msg, Future<String?> Function() job) async {
    setState(() {
      _busy = true;
      _busyMsg = msg;
    });
    try {
      final result = await job();
      if (result != null && mounted) toast(context, result);
    } catch (e) {
      if (mounted) toast(context, 'Gagal: $e');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        _load();
      }
    }
  }

  Future<void> _editPaper([NewspaperType? t]) async {
    final name = await promptText(context, t == null ? 'Koran baru' : 'Ubah koran',
        initial: t?.name ?? '', hint: 'mis. 読売 / 朝日 / スポーツ報知');
    if (name == null || name.isEmpty) return;
    final color = t?.color ?? _palette[_types.length % _palette.length];
    await db.savePaper(NewspaperType(id: t?.id, name: name, color: color));
    _load();
  }

  Future<void> _cycleColor(NewspaperType t) async {
    final i = _palette.indexOf(t.color);
    await db.savePaper(NewspaperType(
        id: t.id, name: t.name, color: _palette[(i + 1) % _palette.length]));
    _load();
  }

  Future<void> _recompressAll() async {
    if (!await confirm(context,
        'Kompres ulang semua foto ke ukuran lebih kecil (1024 px)? '
        'Kualitas sedikit turun.')) {
      return;
    }
    await _run('Mengompres foto…', () async {
      final before = await db.totalPhotoBytes();
      for (final ph in await db.allPhotos()) {
        await db.updatePhoto(await PhotoService.recompress(ph));
      }
      final after = await db.totalPhotoBytes();
      return 'Hemat ${formatBytes(before - after)} '
          '(${formatBytes(after)} sekarang)';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: Stack(children: [
        ListView(
          children: [
            // ---------- Peta ----------
            const _Header('Peta offline'),
            ListTile(
              leading: const Icon(Icons.my_location),
              title: Text(_tiles.count == 0
                  ? 'Belum ada peta yang diunduh'
                  : 'Peta terunduh: ${_tiles.count} tile · '
                      '${formatBytes(_tiles.bytes)}'),
              subtitle: const Text(
                  'Berdiri di area kerjamu, lalu tekan Download. '
                  'Bisa diulang di tempat lain untuk menambah area.'),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                FilledButton.icon(
                  onPressed: () async {
                    await downloadMapAroundMe(context);
                    _load();
                  },
                  icon: const Icon(Icons.download),
                  label: const Text('Download peta sekitar saya'),
                ),
                const SizedBox(width: 8),
                if (_tiles.count > 0)
                  TextButton(
                    onPressed: () async {
                      if (await confirm(
                          context, 'Hapus semua peta yang diunduh?')) {
                        await OfflineTileStore.instance.clear();
                        _load();
                      }
                    },
                    child: const Text('Hapus'),
                  ),
              ]),
            ),
            ExpansionTile(
              title: const Text('Cara lain: impor file .pmtiles dari PC',
                  style: TextStyle(fontSize: 14)),
              children: [
                ListTile(
                  leading: const Icon(Icons.map),
                  title: Text(_mapBytes == null
                      ? 'Belum ada file .pmtiles'
                      : 'File peta terpasang (${formatBytes(_mapBytes!)})'),
                  subtitle: const Text(
                      'Bila ada, file ini dipakai menggantikan peta unduhan.'),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(children: [
                    OutlinedButton.icon(
                      onPressed: () => _run('Menyalin peta…', () async {
                        final size =
                            await MapService.instance.importFromPicker();
                        return size == null
                            ? null
                            : 'Peta diimpor (${formatBytes(size)})';
                      }),
                      icon: const Icon(Icons.file_open),
                      label: const Text('Impor .pmtiles'),
                    ),
                    const SizedBox(width: 8),
                    if (_mapBytes != null)
                      TextButton(
                        onPressed: () async {
                          if (await confirm(context, 'Hapus file peta?')) {
                            await MapService.instance.removeMap();
                            _load();
                          }
                        },
                        child: const Text('Hapus'),
                      ),
                  ]),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Text(
                    'Buat file di PC dengan tools/make_map.ps1, salin ke HP, '
                    'lalu impor.',
                    style: TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                ),
              ],
            ),
            // ---------- Koran ----------
            const _Header('Jenis koran'),
            for (final t in _types)
              ListTile(
                leading: GestureDetector(
                  onTap: () => _cycleColor(t),
                  child: CircleAvatar(backgroundColor: Color(t.color)),
                ),
                title: Text(t.name),
                onTap: () => _editPaper(t),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    if (await confirm(context,
                        'Hapus "${t.name}"? Koran ini juga hilang dari semua rumah.')) {
                      await db.deletePaper(t.id!);
                      _load();
                    }
                  },
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => _editPaper(),
                  icon: const Icon(Icons.add),
                  label: const Text('Tambah koran'),
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text('Ketuk lingkaran warna untuk ganti warna.',
                  style: TextStyle(fontSize: 12, color: Colors.black54)),
            ),
            // ---------- Penyimpanan ----------
            const _Header('Penyimpanan foto'),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: Text('$_photoCount foto · ${formatBytes(_photoBytes)}'),
              subtitle: const Text(
                  'Foto otomatis dikompres (±1280 px, JPEG 70%) + thumbnail'),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: _photoCount == 0 ? null : _recompressAll,
                  icon: const Icon(Icons.compress),
                  label: const Text('Kompres ulang semua foto'),
                ),
              ),
            ),
            // ---------- Backup ----------
            const _Header('Backup'),
            ListTile(
              leading: const Icon(Icons.upload_file),
              title: const Text('Ekspor backup (.zip)'),
              subtitle: const Text('Data + foto. Simpan di Drive / PC.'),
              onTap: () => _run('Membuat backup…', () async {
                final ok = await BackupService.export();
                return ok ? 'Backup tersimpan' : null;
              }),
            ),
            ListTile(
              leading: const Icon(Icons.download),
              title: const Text('Pulihkan dari backup'),
              subtitle: const Text('Mengganti SEMUA data di HP ini'),
              onTap: () async {
                if (!await confirm(context,
                    'Semua data sekarang akan diganti isi backup. Lanjut?')) {
                  return;
                }
                await _run('Memulihkan…', () async {
                  final ok = await BackupService.import();
                  return ok ? 'Data dipulihkan' : null;
                });
              },
            ),
            const SizedBox(height: 32),
          ],
        ),
        if (_busy)
          Container(
            color: Colors.black45,
            alignment: Alignment.center,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const CircularProgressIndicator(),
                  const SizedBox(width: 16),
                  Text(_busyMsg ?? ''),
                ]),
              ),
            ),
          ),
      ]),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
        child: Text(text,
            style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.bold)),
      );
}
