import 'dart:io';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../data/db.dart';
import '../data/models.dart';
import '../services/geo.dart';
import '../services/location_service.dart';
import '../services/photo_service.dart';
import '../widgets/common.dart';

/// Tambah / ubah data satu rumah.
class StopEditPage extends StatefulWidget {
  const StopEditPage({
    super.key,
    required this.routeId,
    this.stop,
    this.newPos,
    this.suggestedSide,
    this.openCamera = false,
  });

  final int routeId;
  final Stop? stop; // null = rumah baru
  final LatLng? newPos;
  final Side? suggestedSide;
  final bool openCamera;

  @override
  State<StopEditPage> createState() => _StopEditPageState();
}

class _StopEditPageState extends State<StopEditPage> {
  final db = AppDb.instance;
  late final _houseNo = TextEditingController(text: widget.stop?.houseNo);
  late final _namePlate = TextEditingController(text: widget.stop?.namePlate);
  late final _note = TextEditingController(text: widget.stop?.note);
  late LatLng? _pos = widget.stop?.pos ?? widget.newPos;
  late Side? _side = widget.stop?.side ?? widget.suggestedSide;
  late bool _active = widget.stop?.active ?? true;
  late final Map<int, int> _papers = {...?widget.stop?.papers};
  late final List<StopPhoto> _photos = [...?widget.stop?.photos];
  final List<StopPhoto> _newUnsaved = [];
  List<NewspaperType> _types = [];
  bool _busy = false;
  bool _saved = false;

  bool get _isNew => widget.stop == null;

  @override
  void initState() {
    super.initState();
    db.papers().then((t) => setState(() => _types = t));
    if (widget.openCamera) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _takePhoto());
    }
  }

  @override
  void dispose() {
    // Foto yang sudah dikompres tapi rumahnya batal disimpan -> hapus file.
    if (!_saved) {
      for (final ph in _newUnsaved) {
        _deleteFile(ph.path);
        _deleteFile(ph.thumb);
      }
    }
    _houseNo.dispose();
    _namePlate.dispose();
    _note.dispose();
    super.dispose();
  }

  void _deleteFile(String rel) {
    final f = File(db.abs(rel));
    if (f.existsSync()) f.deleteSync();
  }

  Future<void> _takePhoto() async {
    setState(() => _busy = true);
    try {
      final ph = await PhotoService.captureAndCompress();
      if (ph != null) {
        setState(() {
          _photos.add(ph);
          _newUnsaved.add(ph);
        });
        if (mounted) toast(context, 'Foto disimpan (${formatBytes(ph.bytes)})');
      }
    } catch (e) {
      if (mounted) toast(context, 'Gagal ambil foto: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _useMyPosition() async {
    final err = await LocationService.ensurePermission();
    if (err != null) {
      if (mounted) toast(context, err);
      return;
    }
    final p = await LocationService.current();
    if (p != null) setState(() => _pos = p);
  }

  Future<void> _save() async {
    if (_pos == null) {
      toast(context, 'Lokasi belum ada. Tekan "Pakai posisi saya".');
      return;
    }
    setState(() => _busy = true);
    final seq = widget.stop?.seq ?? await db.nextSeq(widget.routeId);
    await db.saveStop(Stop(
      id: widget.stop?.id,
      routeId: widget.routeId,
      seq: seq,
      pos: _pos!,
      houseNo: _houseNo.text.trim(),
      namePlate: _namePlate.text.trim(),
      side: _side,
      note: _note.text.trim(),
      active: _active,
      papers: _papers,
      photos: _photos,
    ));
    _saved = true;
    if (mounted) Navigator.pop(context, true);
  }

  Future<void> _delete() async {
    if (!await confirm(context, 'Hapus rumah ini beserta fotonya?')) return;
    await db.deleteStop(widget.stop!);
    _saved = true;
    if (mounted) Navigator.pop(context, true);
  }

  void _removePhoto(StopPhoto ph) {
    setState(() => _photos.remove(ph));
    if (_newUnsaved.remove(ph)) {
      _deleteFile(ph.path);
      _deleteFile(ph.thumb);
    }
    // Foto lama dihapus file-nya saat disimpan (lihat AppDb.saveStop).
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? 'Rumah baru' : 'Ubah rumah #${widget.stop!.seq}'),
        actions: [
          if (!_isNew)
            IconButton(
                icon: const Icon(Icons.delete_outline), onPressed: _delete),
        ],
      ),
      body: AbsorbPointer(
        absorbing: _busy,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // ---- Foto ----
            SizedBox(
              height: 140,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final ph in _photos)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Stack(children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LocalImage(ph.thumb, width: 140, height: 140),
                        ),
                        Positioned(
                          right: 0,
                          top: 0,
                          child: IconButton.filled(
                            iconSize: 18,
                            onPressed: () => _removePhoto(ph),
                            icon: const Icon(Icons.close),
                          ),
                        ),
                        Positioned(
                          left: 4,
                          bottom: 4,
                          child: Container(
                            color: Colors.black54,
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Text(formatBytes(ph.bytes),
                                style: const TextStyle(
                                    color: Colors.white, fontSize: 11)),
                          ),
                        ),
                      ]),
                    ),
                  InkWell(
                    onTap: _takePhoto,
                    child: Container(
                      width: 140,
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: _busy
                          ? const Center(child: CircularProgressIndicator())
                          : const Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.photo_camera, size: 40),
                                Text('Ambil foto'),
                              ],
                            ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // ---- Nomor & nama ----
            TextField(
              controller: _houseNo,
              decoration: const InputDecoration(
                  labelText: 'Nomor rumah / 番地', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _namePlate,
              decoration: const InputDecoration(
                  labelText: 'Nama di papan (表札) — opsional',
                  border: OutlineInputBorder()),
            ),
            const SizedBox(height: 16),
            // ---- Sisi ----
            const Text('Rumah ada di sisi mana saat berjalan?',
                style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            SegmentedButton<Side>(
              segments: const [
                ButtonSegment(
                    value: Side.left,
                    icon: Icon(Icons.arrow_back),
                    label: Text('KIRI')),
                ButtonSegment(
                    value: Side.right,
                    icon: Icon(Icons.arrow_forward),
                    label: Text('KANAN')),
              ],
              emptySelectionAllowed: true,
              selected: {?_side},
              onSelectionChanged: (s) =>
                  setState(() => _side = s.isEmpty ? null : s.first),
            ),
            if (_isNew && widget.suggestedSide != null)
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text('Terdeteksi otomatis dari arah HP — koreksi bila salah.',
                    style: TextStyle(fontSize: 12, color: Colors.black54)),
              ),
            const SizedBox(height: 16),
            // ---- Koran ----
            const Text('Koran',
                style: TextStyle(fontWeight: FontWeight.bold)),
            for (final t in _types)
              Row(children: [
                Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                        color: Color(t.color), shape: BoxShape.circle)),
                const SizedBox(width: 8),
                Expanded(child: Text(t.name, style: const TextStyle(fontSize: 16))),
                IconButton(
                  icon: const Icon(Icons.remove_circle_outline),
                  onPressed: (_papers[t.id] ?? 0) == 0
                      ? null
                      : () => setState(
                          () => _papers[t.id!] = (_papers[t.id] ?? 0) - 1),
                ),
                SizedBox(
                  width: 28,
                  child: Text('${_papers[t.id] ?? 0}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.bold)),
                ),
                IconButton(
                  icon: const Icon(Icons.add_circle_outline),
                  onPressed: () => setState(
                      () => _papers[t.id!] = (_papers[t.id] ?? 0) + 1),
                ),
              ]),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              maxLines: 2,
              decoration: const InputDecoration(
                  labelText: 'Catatan (mis. kotak pos biru, libur Minggu)',
                  border: OutlineInputBorder()),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Aktif (diantar)'),
              subtitle: const Text('Matikan bila langganan berhenti sementara'),
              value: _active,
              onChanged: (v) => setState(() => _active = v),
            ),
            // ---- Lokasi ----
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.place),
              title: Text(_pos == null
                  ? 'Lokasi belum ada'
                  : '${_pos!.latitude.toStringAsFixed(6)}, '
                      '${_pos!.longitude.toStringAsFixed(6)}'),
              trailing: TextButton(
                  onPressed: _useMyPosition,
                  child: const Text('Pakai posisi saya')),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _busy ? null : _save,
              icon: const Icon(Icons.save),
              label: const Padding(
                padding: EdgeInsets.all(12),
                child: Text('Simpan', style: TextStyle(fontSize: 18)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
