import 'dart:io';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../app_settings.dart';
import '../data/db.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';
import '../services/geo.dart';
import '../services/location_service.dart';
import '../services/photo_service.dart';
import '../widgets/common.dart';

/// Tambah / ubah data satu rumah.
class StopEditPage extends StatefulWidget {
  const StopEditPage({
    super.key,
    required this.areaId,
    this.stop,
    this.newPos,
    this.suggestedSide,
    this.openCamera = false,
  });

  final int areaId;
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
    db.area(widget.areaId).then((a) => db.papers(companyId: a.companyId)).then((
      t,
    ) {
      if (mounted) setState(() => _types = t);
    });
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
    final l = L10n.of(context);
    setState(() => _busy = true);
    try {
      final ph = await PhotoService.captureAndCompress();
      if (ph != null) {
        setState(() {
          _photos.add(ph);
          _newUnsaved.add(ph);
        });
        if (mounted) toast(context, l.photoSaved(formatBytes(ph.bytes)));
      }
    } catch (e) {
      if (mounted) toast(context, errorText(l, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _useMyPosition() async {
    final l = L10n.of(context);
    final issue = await LocationService.ensurePermission();
    if (issue != null) {
      if (mounted) toast(context, locationIssueText(l, issue));
      return;
    }
    final p = await LocationService.current();
    if (p != null) setState(() => _pos = p);
  }

  Future<void> _save() async {
    if (_pos == null) {
      toast(context, L10n.of(context).needLocation);
      return;
    }
    setState(() => _busy = true);
    final seq = widget.stop?.seq ?? await db.nextSeq(widget.areaId);
    await db.saveStop(
      Stop(
        id: widget.stop?.id,
        areaId: widget.areaId,
        seq: seq,
        pos: _pos!,
        houseNo: _houseNo.text.trim(),
        namePlate: _namePlate.text.trim(),
        side: _side,
        note: _note.text.trim(),
        active: _active,
        papers: _papers,
        photos: _photos,
      ),
    );
    _saved = true;
    if (mounted) Navigator.pop(context, true);
  }

  Future<void> _delete() async {
    if (!await confirm(context, L10n.of(context).stopDeleteConfirm)) return;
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
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? l.stopNew : l.stopEdit(widget.stop!.seq)),
        actions: [
          if (!_isNew)
            IconButton(
              tooltip: l.delete,
              icon: const Icon(Icons.delete_outline),
              onPressed: _delete,
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
            onPressed: _busy ? null : _save,
            icon: const Icon(Icons.check),
            label: Text(l.save, style: const TextStyle(fontSize: 18)),
          ),
        ),
      ),
      body: AbsorbPointer(
        absorbing: _busy,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            // ---- Foto ----
            SectionHeader(
              l.photos,
              icon: Icons.photo_camera_outlined,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            ),
            SizedBox(
              height: 150,
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                children: [
                  for (final ph in _photos)
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: LocalImage(
                              ph.thumb,
                              width: 150,
                              height: 150,
                            ),
                          ),
                          Positioned(
                            right: 4,
                            top: 4,
                            child: IconButton.filledTonal(
                              visualDensity: VisualDensity.compact,
                              iconSize: 18,
                              onPressed: () => _removePhoto(ph),
                              icon: const Icon(Icons.close),
                            ),
                          ),
                          Positioned(
                            left: 6,
                            bottom: 6,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black54,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                formatBytes(ph.bytes),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  Material(
                    color: cs.primaryContainer,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: _takePhoto,
                      child: SizedBox(
                        width: 150,
                        child: _busy
                            ? const Center(child: CircularProgressIndicator())
                            : Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.add_a_photo_outlined,
                                    size: 40,
                                    color: cs.onPrimaryContainer,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    l.takePhoto,
                                    style: TextStyle(
                                      color: cs.onPrimaryContainer,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // ---- Rumah ----
            SectionHeader(l.houseInfo, icon: Icons.home_outlined),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  TextField(
                    controller: _houseNo,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                    decoration: InputDecoration(
                      labelText: l.houseNo,
                      prefixIcon: const Icon(Icons.tag),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _namePlate,
                    decoration: InputDecoration(
                      labelText: l.namePlate,
                      prefixIcon: const Icon(Icons.badge_outlined),
                    ),
                  ),
                ],
              ),
            ),

            // ---- Sisi ----
            SectionHeader(l.sideQuestion, icon: Icons.swap_horiz),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: _SideButton(
                      side: Side.left,
                      selected: _side == Side.left,
                      onTap: () => setState(
                        () => _side = _side == Side.left ? null : Side.left,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _SideButton(
                      side: Side.right,
                      selected: _side == Side.right,
                      onTap: () => setState(
                        () => _side = _side == Side.right ? null : Side.right,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (_isNew && widget.suggestedSide != null)
              HintText(
                l.sideAuto,
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              ),

            // ---- Koran ----
            SectionHeader(l.papers, icon: Icons.newspaper),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in _types)
                    _PaperCounter(
                      type: t,
                      qty: _papers[t.id] ?? 0,
                      onChanged: (q) => setState(() => _papers[t.id!] = q),
                    ),
                ],
              ),
            ),

            // ---- Catatan ----
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
              child: TextField(
                controller: _note,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: l.note,
                  prefixIcon: const Icon(Icons.sticky_note_2_outlined),
                ),
              ),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              title: Text(l.activeTitle),
              subtitle: Text(l.activeSub),
              value: _active,
              onChanged: (v) => setState(() => _active = v),
            ),

            // ---- Lokasi ----
            ListTile(
              leading: Icon(Icons.place_outlined, color: cs.primary),
              title: Text(l.location),
              subtitle: Text(
                _pos == null
                    ? l.noLocation
                    : '${_pos!.latitude.toStringAsFixed(6)}, '
                          '${_pos!.longitude.toStringAsFixed(6)}',
              ),
              trailing: TextButton.icon(
                onPressed: _useMyPosition,
                icon: const Icon(Icons.my_location, size: 18),
                label: Text(l.useMyPosition),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SideButton extends StatelessWidget {
  const _SideButton({
    required this.side,
    required this.selected,
    required this.onTap,
  });
  final Side side;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    final left = side == Side.left;
    final color = left ? SideBadge.leftColor : SideBadge.rightColor;
    return Material(
      color: selected ? color : cs.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: SizedBox(
          height: 64,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (left)
                Icon(
                  Icons.arrow_back_rounded,
                  color: selected ? Colors.white : color,
                ),
              const SizedBox(width: 6),
              Text(
                left ? l.sideLeft : l.sideRight,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: selected ? Colors.white : color,
                ),
              ),
              const SizedBox(width: 6),
              if (!left)
                Icon(
                  Icons.arrow_forward_rounded,
                  color: selected ? Colors.white : color,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kartu koran: ketuk untuk +1, tombol − untuk mengurangi.
class _PaperCounter extends StatelessWidget {
  const _PaperCounter({
    required this.type,
    required this.qty,
    required this.onChanged,
  });
  final NewspaperType type;
  final int qty;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = Color(type.color);
    final on = qty > 0;
    final fg = on ? onColor(color) : cs.onSurface;
    return Material(
      color: on ? color : cs.surfaceContainerHigh,
      shape: StadiumBorder(
        side: BorderSide(color: on ? color : color.withValues(alpha: 0.6)),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: () => onChanged(qty + 1),
        child: Padding(
          padding: EdgeInsets.fromLTRB(14, 6, on ? 4 : 14, 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!on)
                Container(
                  width: 10,
                  height: 10,
                  margin: const EdgeInsets.only(right: 8),
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
              Text(
                type.name,
                style: TextStyle(
                  color: fg,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
              if (on) ...[
                Text(
                  '  ×$qty',
                  style: TextStyle(
                    color: fg,
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  iconSize: 20,
                  color: fg,
                  onPressed: () => onChanged(qty - 1),
                  icon: const Icon(Icons.remove_circle_outline),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
