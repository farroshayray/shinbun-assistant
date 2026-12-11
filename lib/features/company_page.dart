import 'package:flutter/material.dart';

import 'package:latlong2/latlong.dart';

import '../data/db.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';
import '../services/location_service.dart';
import '../widgets/color_picker.dart';
import '../widgets/common.dart';
import '../widgets/papers_editor.dart';
import 'area_page.dart';
import 'companies_page.dart';
import 'custom_field_page.dart';
import 'location_picker_page.dart';
import 'plan_page.dart';

/// Detail perusahaan: wilayah, jenis koran, info.
class CompanyPage extends StatefulWidget {
  const CompanyPage({super.key, required this.companyId});
  final int companyId;

  @override
  State<CompanyPage> createState() => _CompanyPageState();
}

class _CompanyPageState extends State<CompanyPage> {
  final db = AppDb.instance;
  Company? _company;
  List<(Area, List<Stop>)> _areas = [];
  List<NewspaperType> _types = [];
  List<CustomField> _fields = [];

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
    final cs = await db.companies();
    final c = cs.where((c) => c.id == widget.companyId).firstOrNull;
    if (c == null) return; // sudah dihapus
    final areas = <(Area, List<Stop>)>[];
    for (final a in await db.areas(companyId: c.id)) {
      areas.add((a, await db.stops(a.id!)));
    }
    final types = await db.papers(companyId: c.id);
    final fields = await db.customFields(c.id!);
    if (!mounted) return;
    setState(() {
      _company = c;
      _areas = areas;
      _types = types;
      _fields = fields;
    });
  }

  Future<void> _addArea() async {
    final l = L10n.of(context);
    final name = await promptText(context, l.areaNew, hint: l.areaHint);
    if (name == null || name.isEmpty) return;
    final id = await db.saveArea(Area(companyId: widget.companyId, name: name));
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => AreaPage(areaId: id)),
    );
  }

  Future<void> _menu(String v) async {
    final l = L10n.of(context);
    final c = _company!;
    switch (v) {
      case 'rename':
        final name = await promptText(
          context,
          l.editCompany,
          initial: c.name,
          hint: l.companyHint,
        );
        if (name == null || name.isEmpty) return;
        await db.saveCompany(c.copyWith(name: name));
      case 'color':
        final color = await showColorPicker(
          context,
          initial: c.color,
          label: c.name,
        );
        if (color == null) return;
        await db.saveCompany(c.copyWith(color: color));
      case 'note':
        await _editNote();
      case 'delete':
        if (!await confirm(context, l.companyDeleteConfirm(c.name))) return;
        await db.deleteCompany(c.id!);
        if (mounted) Navigator.pop(context);
    }
  }

  /// Atur lokasi kantor di peta (pin di tengah). Posisi awal: kantor lama,
  /// titik start / rumah wilayah pertama, atau GPS sekarang.
  Future<void> _setOffice() async {
    final l = L10n.of(context);
    final c = _company!;
    final stops = [for (final a in _areas) ...a.$2];
    LatLng? initial =
        c.office ??
        _areas.map((a) => a.$1.start).whereType<LatLng>().firstOrNull ??
        stops.firstOrNull?.pos;
    initial ??= await LocationService.current();
    if (!mounted) return;
    final p = await pickLocationOnMap(
      context,
      initial: initial ?? const LatLng(35.681, 139.767),
      stops: stops,
    );
    if (p == null) return;
    await db.saveCompany(c.copyWith(office: p));
    if (mounted) toast(context, l.officeSaved);
  }

  Widget _officeBar(Company c) {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    final set = c.office != null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Material(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          key: const ValueKey('office-bar'),
          borderRadius: BorderRadius.circular(14),
          onTap: _setOffice,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: set ? cs.primary : cs.surfaceContainerHigh,
                  child: Icon(
                    Icons.storefront,
                    size: 20,
                    color: set ? cs.onPrimary : cs.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l.officeLocation,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        set ? l.officeIsSet : l.officeNotSet,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (set)
                  IconButton(
                    tooltip: l.officeRemove,
                    onPressed: () async {
                      if (await confirm(context, '${l.officeRemove}?')) {
                        await db.saveCompany(c.copyWith(office: null));
                      }
                    },
                    icon: const Icon(Icons.close),
                  )
                else
                  TextButton(
                    onPressed: _setOffice,
                    child: Text(l.officeSetAction),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _editNote() async {
    final l = L10n.of(context);
    final c = _company!;
    final note = await promptText(context, l.companyNote, initial: c.note);
    if (note == null) return;
    await db.saveCompany(c.copyWith(note: note));
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final c = _company;
    if (c == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            CompanyBadge(c, size: 32),
            const SizedBox(width: 10),
            Expanded(child: Text(c.name, overflow: TextOverflow.ellipsis)),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            onSelected: _menu,
            itemBuilder: (_) => [
              PopupMenuItem(value: 'rename', child: Text(l.rename)),
              PopupMenuItem(value: 'color', child: Text(l.companyColor)),
              PopupMenuItem(value: 'note', child: Text(l.companyNote)),
              PopupMenuItem(value: 'delete', child: Text(l.delete)),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'addArea',
        onPressed: _addArea,
        icon: const Icon(Icons.add_location_alt_outlined),
        label: Text(l.addArea),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 100),
        children: [
          _hero(c),
          if (c.note.isNotEmpty) _noteBar(c),
          _officeBar(c),
          // Jenis koran di atas (rak koran horizontal), agar tidak tenggelam
          // di bawah daftar wilayah yang panjang.
          _papersRack(c),
          _customFields(c),
          _sectionTitle(Icons.map_outlined, l.areas, '${_areas.length}'),
          if (_areas.isEmpty)
            HintText(
              l.areasEmpty,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            ),
          for (final (area, stops) in _areas) _areaCard(c, area, stops),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Kepala halaman: warna perusahaan + ringkasan angka.
  Widget _hero(Company c) {
    final l = L10n.of(context);
    final base = Color(c.color);
    final hsl = HSLColor.fromColor(base);
    final dark = hsl
        .withLightness((hsl.lightness * 0.7).clamp(0.12, 0.35))
        .toColor();
    final fg = onColor(dark);
    final houses = _areas.fold<int>(0, (n, a) => n + householdsOf(a.$2));
    final copies = cargoOf(
      _areas.expand((a) => a.$2),
    ).values.fold<int>(0, (n, v) => n + v);
    Widget stat(IconData icon, String value, String label) => Expanded(
      child: Column(
        children: [
          Icon(icon, size: 20, color: fg.withValues(alpha: 0.8)),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: fg,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: fg.withValues(alpha: 0.8), fontSize: 12),
          ),
        ],
      ),
    );
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [dark, Color.lerp(dark, base, 0.55)!],
        ),
      ),
      child: Row(
        children: [
          stat(Icons.map_outlined, '${_areas.length}', l.areas),
          stat(Icons.home_outlined, '$houses', l.statHouses),
          stat(Icons.newspaper, '$copies', l.statCopies),
        ],
      ),
    );
  }

  Widget _noteBar(Company c) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Material(
        color: Color.alphaBlend(
          Colors.amber.withValues(alpha: 0.16),
          cs.surfaceContainerLow,
        ),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: _editNote,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Icon(
                  Icons.sticky_note_2_outlined,
                  color: Colors.amber.shade700,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(c.note, style: TextStyle(color: cs.onSurface)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(
    IconData icon,
    String title,
    String count, {
    Widget? action,
  }) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: Row(
        children: [
          Icon(icon, size: 20, color: cs.primary),
          const SizedBox(width: 8),
          Text(
            title,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
            decoration: BoxDecoration(
              color: cs.primaryContainer,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              count,
              style: TextStyle(
                color: cs.onPrimaryContainer,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const Spacer(),
          ?action,
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Rak koran: deretan "koran mini" yang bisa digeser ke samping.
  Widget _papersRack(Company c) {
    final l = L10n.of(context);
    final cargo = cargoOf(_areas.expand((a) => a.$2));
    void open() => Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => PapersPage(company: c)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle(
          Icons.newspaper,
          l.paperTypes,
          '${_types.length}',
          action: TextButton.icon(
            onPressed: open,
            icon: const Icon(Icons.tune, size: 18),
            label: Text(l.papersManage),
          ),
        ),
        SizedBox(
          height: 118,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
            children: [
              for (final t in _types)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: _MiniPaper(
                    type: t,
                    copies: cargo[t.id] ?? 0,
                    onTap: open,
                  ),
                ),
              _AddPaperTile(
                label: _types.isEmpty ? l.addPaper : null,
                onTap: open,
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Input tambahan buatan pengguna (cara lipat, cara masuk, dll).
  Widget _customFields(Company c) {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    void edit(CustomField f) => Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => CustomFieldPage(field: f)),
    );
    Widget card(int i) {
      final f = _fields[i];
      return Padding(
        key: ValueKey('field-card-${f.id}'),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Material(
          color: cs.surfaceContainerLow,
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: ReorderableDelayedDragStartListener(
            index: i,
            child: InkWell(
              onTap: () => edit(f),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          fieldKindIcon(f.kind),
                          size: 20,
                          color: cs.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            f.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Text(
                          fieldKindLabel(l, f.kind),
                          style: TextStyle(
                            color: cs.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                        Icon(Icons.chevron_right, color: cs.outline),
                      ],
                    ),
                    if (f.kind.isChoice) ...[
                      const SizedBox(height: 6),
                      f.options.isEmpty
                          ? HintText(l.noOptionsYet)
                          : Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                for (final o in f.options) _OptionPill(o),
                              ],
                            ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle(
          Icons.tune_rounded,
          l.customFields,
          '${_fields.length}',
          action: TextButton.icon(
            key: const ValueKey('field-add'),
            onPressed: () => addCustomField(context, c.id!),
            icon: const Icon(Icons.add, size: 18),
            label: Text(l.customFieldAdd),
          ),
        ),
        if (_fields.isEmpty)
          HintText(
            l.customFieldsSub,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          )
        else
          ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            onReorderItem: (from, to) {
              final list = [..._fields];
              list.insert(to, list.removeAt(from));
              setState(() => _fields = list);
              db.reorderCustomFields([for (final f in list) f.id!]);
            },
            children: [for (var i = 0; i < _fields.length; i++) card(i)],
          ),
        const SizedBox(height: 6),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Kartu wilayah: nomor, statistik, campuran koran, tombol antar.
  Widget _areaCard(Company c, Area area, List<Stop> stops) {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    final active = householdsOf(stops);
    final cargo = cargoOf(stops);
    final copies = cargo.values.fold<int>(0, (n, v) => n + v);
    final accent = Color(c.color);
    final index = _areas.indexWhere((a) => a.$1.id == area.id) + 1;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Material(
        color: cs.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: cs.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => AreaPage(areaId: area.id!)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
                child: Row(
                  children: [
                    // Nomor wilayah dalam "pin" berwarna.
                    Container(
                      width: 46,
                      height: 46,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: accent.withValues(
                          alpha: Theme.of(context).brightness == Brightness.dark
                              ? 0.32
                              : 0.14,
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        '$index',
                        style: TextStyle(
                          color: Theme.of(context).brightness == Brightness.dark
                              ? Color.lerp(accent, Colors.white, 0.55)
                              : accent,
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            area.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: active == 0
                                ? [
                                    _Pill(
                                      icon: Icons.fiber_manual_record,
                                      text: l.notRecorded,
                                      color: cs.error,
                                    ),
                                  ]
                                : [
                                    _Pill(
                                      icon: Icons.home_outlined,
                                      text: l.housesCount(active),
                                      color: cs.onSurfaceVariant,
                                    ),
                                    if (copies > 0)
                                      _Pill(
                                        icon: Icons.newspaper,
                                        text: l.copiesShort(copies),
                                        color: cs.onSurfaceVariant,
                                      ),
                                  ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Tombol antar bulat dengan label kecil.
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton.filled(
                          style: IconButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: onColor(accent),
                            minimumSize: const Size(48, 48),
                          ),
                          tooltip: l.startDelivery,
                          onPressed: active == 0
                              ? null
                              : () => launchDelivery(context, [area.id!]),
                          icon: const Icon(Icons.navigation_rounded),
                        ),
                        Text(
                          l.deliver,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: active == 0 ? cs.outline : accent,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              // Campuran koran: batang berwarna sebanding jumlah eksemplar.
              if (copies > 0)
                _PaperMixBar(cargo: cargo, types: _types)
              else
                Container(height: 6, color: cs.surfaceContainerHigh),
            ],
          ),
        ),
      ),
    );
  }
}

/// Koran mini: kepala berwarna (seperti logo koran), nama, romaji, jumlah.
class _MiniPaper extends StatelessWidget {
  const _MiniPaper({required this.type, required this.copies, this.onTap});
  final NewspaperType type;
  final int copies;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = Color(type.color);
    return Material(
      color: cs.surfaceContainerLowest,
      elevation: 1.5,
      shadowColor: Colors.black26,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 104,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Kepala koran
              Container(
                height: 40,
                color: color,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    type.name,
                    style: TextStyle(
                      color: onColor(color),
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
                child: Text(
                  type.romaji.isEmpty ? '—' : type.romaji,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ),
              // "Baris teks" tipis agar tampak seperti halaman koran.
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 5, 10, 0),
                child: Column(
                  children: [
                    for (final w in [1.0, 0.75])
                      FractionallySizedBox(
                        widthFactor: w,
                        child: Container(
                          height: 3,
                          margin: const EdgeInsets.only(bottom: 3),
                          decoration: BoxDecoration(
                            color: cs.outlineVariant,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const Spacer(),
              Text(
                L10n.of(context).copiesShort(copies),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: copies == 0 ? cs.outline : color,
                ),
              ),
              const SizedBox(height: 6),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ubin "+" di ujung rak koran.
class _AddPaperTile extends StatelessWidget {
  const _AddPaperTile({this.label, this.onTap});
  final String? label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: cs.outline, width: 1.2),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: label == null ? 64 : 160,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.add, color: cs.primary, size: 28),
              if (label != null)
                Text(
                  label!,
                  style: TextStyle(
                    color: cs.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pilihan input tambahan (titik warna + nama).
class _OptionPill extends StatelessWidget {
  const _OptionPill(this.o);
  final CustomOption o;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(7, 2, 9, 2),
      decoration: BoxDecoration(
        color: Color(o.color).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Color(o.color).withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            margin: const EdgeInsets.only(right: 5),
            decoration: BoxDecoration(
              color: Color(o.color),
              shape: BoxShape.circle,
            ),
          ),
          Text(
            o.name,
            style: TextStyle(
              color: cs.onSurface,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Label kecil berikon.
class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.text, required this.color});
  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Text(
          text,
          style: TextStyle(
            fontSize: 12.5,
            color: color,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}

/// Batang berwarna di bawah kartu wilayah: porsi tiap jenis koran,
/// dengan label nama & jumlah di atasnya.
class _PaperMixBar extends StatelessWidget {
  const _PaperMixBar({required this.cargo, required this.types});
  final Map<int, int> cargo;
  final List<NewspaperType> types;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final items = [
      for (final t in types)
        if ((cargo[t.id] ?? 0) > 0) (t, cargo[t.id]!),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: Wrap(
            spacing: 12,
            runSpacing: 2,
            children: [
              for (final (t, n) in items)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: Color(t.color),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(width: 5),
                    PaperName(
                      t.name,
                      romaji: t.romaji,
                      romajiColor: cs.onSurfaceVariant,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: cs.onSurface,
                      ),
                    ),
                    Text(
                      ' $n',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: cs.onSurface,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
        SizedBox(
          height: 6,
          child: Row(
            children: [
              for (final (t, n) in items)
                Expanded(
                  flex: n,
                  child: Container(color: Color(t.color)),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Halaman jenis koran satu perusahaan.
class PapersPage extends StatelessWidget {
  const PapersPage({super.key, required this.company});
  final Company company;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l.paperTypes),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(24),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(company.name),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          HintText(
            '${l.paperTypesHint}\n${l.papersPageHint}',
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
          ),
          Card(child: PapersEditor(companyId: company.id!)),
        ],
      ),
    );
  }
}
