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
import '../widgets/extras_editor.dart';
import '../widgets/photo_viewer.dart';
import '../widgets/paper_counter.dart';
import '../widgets/units_editor.dart';
import 'location_picker_page.dart';

/// Tambah / ubah data satu rumah atau gedung (apartemen dengan kamar).
class StopEditPage extends StatefulWidget {
  const StopEditPage({
    super.key,
    required this.areaId,
    this.stop,
    this.newPos,
    this.suggestedSide,
    this.openCamera = false,
    this.building = false,
    this.insertSeq,
    this.onSaved,
  });

  final int areaId;
  final Stop? stop; // null = rumah baru
  final LatLng? newPos;
  final Side? suggestedSide;
  final bool openCamera;

  /// Untuk titik baru: langsung sebagai gedung.
  final bool building;

  /// Titik baru disisipkan di nomor urut ini (titik sesudahnya bergeser),
  /// bukan di akhir. Dipakai saat menambah titik dari mode antar.
  final int? insertSeq;

  /// Dipanggil dengan id titik setelah disimpan.
  final ValueChanged<int>? onSaved;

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
  late final Map<int, int> _papers = {
    if (!(widget.stop?.isBuilding ?? false)) ...?widget.stop?.papers,
  };
  late bool _isBuilding = widget.stop?.isBuilding ?? widget.building;
  late DropMode _dropMode = widget.stop?.dropMode ?? DropMode.mailbox;
  late List<Unit> _units = [...?widget.stop?.units];
  late final List<StopPhoto> _photos = [...?widget.stop?.photos];
  final List<StopPhoto> _newUnsaved = [];
  List<NewspaperType> _types = [];
  late Extras _extras = widget.stop?.extras ?? Extras.empty;
  List<CustomField> _fields = [];
  bool _fieldsLoaded = false;
  bool _busy = false;
  bool _saved = false;

  bool get _isNew => widget.stop == null;

  @override
  void initState() {
    super.initState();
    db.area(widget.areaId).then((a) async {
      final t = await db.papers(companyId: a.companyId);
      final f = await db.customFields(a.companyId);
      if (mounted) {
        setState(() {
          _types = t;
          _fields = f;
          _fieldsLoaded = true;
        });
      }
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

  /// Atur lokasi dengan menggeser peta di bawah pin.
  Future<void> _pickOnMap() async {
    final start = _pos ?? await LocationService.current();
    if (!mounted) return;
    if (start == null) {
      toast(context, L10n.of(context).waitingGps);
      return;
    }
    // Patokan: jejak & titik lain di wilayah ini.
    var track = const <LatLng>[];
    var stops = const <Stop>[];
    try {
      track = (await db.area(widget.areaId)).track;
      stops = await db.stops(widget.areaId);
    } catch (_) {}
    if (!mounted) return;
    final self = widget.stop?.id == null
        ? null
        : stops.indexWhere((x) => x.id == widget.stop!.id);
    final p = await pickLocationOnMap(
      context,
      initial: start,
      track: track,
      stops: stops,
      selfIndex: self != null && self >= 0 ? self : null,
    );
    if (p != null && mounted) setState(() => _pos = p);
  }

  Future<void> _save() async {
    if (_pos == null) {
      toast(context, L10n.of(context).needLocation);
      return;
    }
    setState(() => _busy = true);
    final insert = widget.stop == null ? widget.insertSeq : null;
    final seq = widget.stop?.seq ?? insert ?? await db.nextSeq(widget.areaId);
    final id = await db.saveStop(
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
        isBuilding: _isBuilding,
        dropMode: _dropMode,
        units: _isBuilding ? _units : const [],
        papers: _isBuilding ? null : _papers,
        photos: _photos,
        // Gedung: isian per kamar. Isian input yang sudah dihapus dibuang
        // (hanya bila daftar input sudah termuat).
        extras: _isBuilding
            ? Extras.empty
            : _fieldsLoaded
            ? _extras.prune(_fields)
            : _extras,
      ),
      insertAt: insert,
    );
    widget.onSaved?.call(id);
    _saved = true;
    if (mounted) Navigator.pop(context, true);
  }

  Future<void> _delete() async {
    if (!await confirm(context, L10n.of(context).stopDeleteConfirm)) return;
    await db.deleteStop(widget.stop!);
    _saved = true;
    if (mounted) Navigator.pop(context, true);
  }

  /// Ganti Rumah ⇄ Gedung. Koran rumah pindah ke kamar pertama (dan
  /// sebaliknya total koran kamar menjadi koran rumah).
  void _setBuilding(bool b) => setState(() {
    if (b == _isBuilding) return;
    _isBuilding = b;
    if (b && _units.isEmpty && _papers.values.any((q) => q > 0)) {
      _units = [
        Unit(
          papers: Map.of(_papers)..removeWhere((_, q) => q <= 0),
          extras: _extras,
        ),
      ];
    } else if (!b && _papers.isEmpty && _units.isNotEmpty) {
      _papers.addAll(unitsCargo(_units));
    }
    if (!b && _extras.isEmpty && _units.isNotEmpty) {
      _extras = _units.first.extras;
    }
  });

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
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<bool>(
                segments: [
                  ButtonSegment(
                    value: false,
                    icon: const Icon(Icons.home_outlined),
                    label: Text(l.kindHouse),
                  ),
                  ButtonSegment(
                    value: true,
                    icon: const Icon(Icons.apartment),
                    label: Text(l.kindBuilding),
                  ),
                ],
                selected: {_isBuilding},
                onSelectionChanged: (v) => _setBuilding(v.first),
              ),
            ),
          ),
        ),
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
                          // Ketuk = lihat foto layar penuh (bisa diperbesar).
                          GestureDetector(
                            onTap: () => showPhotoViewer(
                              context,
                              _photos,
                              initial: _photos.indexOf(ph),
                              // Atur kecerahan (tersimpan saat Simpan).
                              onLightChanged: (i, light) => setState(
                                () => _photos[i] = _photos[i].copyWith(
                                  light: light,
                                ),
                              ),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: PhotoImage(
                                ph,
                                thumb: true,
                                width: 150,
                                height: 150,
                              ),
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

            // ---- Rumah / gedung ----
            SectionHeader(
              _isBuilding ? l.buildingInfo : l.houseInfo,
              icon: _isBuilding ? Icons.apartment : Icons.home_outlined,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  if (_isBuilding) ...[
                    TextField(
                      controller: _namePlate,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                      ),
                      decoration: InputDecoration(
                        labelText: l.buildingName,
                        prefixIcon: const Icon(Icons.apartment),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _houseNo,
                      decoration: InputDecoration(
                        labelText: l.buildingAddress,
                        prefixIcon: const Icon(Icons.tag),
                      ),
                    ),
                  ] else ...[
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

            if (_isBuilding) ...[
              // ---- Cara antar ----
              SectionHeader(
                l.dropMode,
                icon: Icons.markunread_mailbox_outlined,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SegmentedButton<DropMode>(
                  segments: [
                    ButtonSegment(
                      value: DropMode.mailbox,
                      icon: const Icon(Icons.markunread_mailbox_outlined),
                      label: Text(l.dropMailbox),
                    ),
                    ButtonSegment(
                      value: DropMode.door,
                      icon: const Icon(Icons.door_front_door_outlined),
                      label: Text(l.dropDoor),
                    ),
                  ],
                  selected: {_dropMode},
                  onSelectionChanged: (v) =>
                      setState(() => _dropMode = v.first),
                ),
              ),
              // ---- Kamar ----
              SectionHeader(
                '${l.rooms} · ${l.roomsCount(_units.where((u) => u.active).length)}',
                icon: Icons.meeting_room_outlined,
              ),
              if (_units.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: PaperChips(
                    papers: unitsCargo(_units),
                    types: _types,
                    highlight: false,
                  ),
                ),
              UnitsEditor(
                units: _units,
                types: _types,
                fields: _fields,
                onChanged: (u) => setState(() => _units = u),
              ),
            ] else ...[
              // ---- Koran ----
              SectionHeader(l.papers, icon: Icons.newspaper),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final t in _types)
                      PaperCounter(
                        type: t,
                        qty: _papers[t.id] ?? 0,
                        onChanged: (q) => setState(() => _papers[t.id!] = q),
                      ),
                  ],
                ),
              ),
              // ---- Input tambahan perusahaan ----
              if (_fields.isNotEmpty)
                ExtrasEditor(
                  fields: _fields,
                  value: _extras,
                  onChanged: (e) => setState(() => _extras = e),
                ),
            ],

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
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _useMyPosition,
                      icon: const Icon(Icons.my_location, size: 18),
                      label: Text(l.useMyPosition),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.tonalIcon(
                      key: const ValueKey('pick-on-map'),
                      onPressed: _pickOnMap,
                      icon: const Icon(Icons.map_outlined, size: 18),
                      label: Text(l.pickOnMap),
                    ),
                  ),
                ],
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
