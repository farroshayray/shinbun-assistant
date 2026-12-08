import 'package:flutter/material.dart';

import '../data/models.dart';
import '../l10n/app_localizations.dart';
import '../services/rooms.dart';
import 'common.dart';
import 'extras_editor.dart';
import 'paper_counter.dart';

/// Daftar kamar sebuah gedung + bar tambah cepat.
///
/// Dirancang untuk merekam cepat di depan kotak surat: ketik nomor kamar,
/// tekan Tambah, nomor berikutnya terisi otomatis dan koran disalin dari
/// kamar sebelumnya.
class UnitsEditor extends StatefulWidget {
  const UnitsEditor({
    super.key,
    required this.units,
    required this.types,
    required this.onChanged,
    this.fields = const [],
  });

  final List<Unit> units;
  final List<NewspaperType> types;
  final ValueChanged<List<Unit>> onChanged;

  /// Input tambahan perusahaan (diisi per kamar).
  final List<CustomField> fields;

  @override
  State<UnitsEditor> createState() => _UnitsEditorState();
}

class _UnitsEditorState extends State<UnitsEditor> {
  late final _room = TextEditingController(
    text: widget.units.isEmpty ? '' : nextRoomNumber(widget.units.last.room),
  );
  final _roomFocus = FocusNode();

  /// Koran untuk kamar yang akan ditambahkan (disalin dari kamar terakhir).
  late Map<int, int> _papers = {...?widget.units.lastOrNull?.papers};

  Map<int, int> get _cleanPapers =>
      Map.of(_papers)..removeWhere((_, q) => q <= 0);

  /// Input pilihan untuk kamar berikutnya (disalin dari kamar terakhir).
  /// Teks bebas tidak disalin (biasanya khas tiap kamar).
  List<CustomField> get _choiceFields =>
      widget.fields.where((f) => f.kind.isChoice).toList();
  late Extras _extras = widget.units.lastOrNull?.extras ?? Extras.empty;

  Extras get _nextExtras => _extras.prune(_choiceFields);

  @override
  void dispose() {
    _room.dispose();
    _roomFocus.dispose();
    super.dispose();
  }

  void _add() {
    final room = _room.text.trim();
    final units = [
      ...widget.units,
      Unit(room: room, papers: _cleanPapers, extras: _nextExtras),
    ];
    widget.onChanged(units);
    setState(() => _room.text = nextRoomNumber(room));
    _roomFocus.requestFocus(); // keyboard tetap terbuka untuk kamar berikutnya
  }

  Future<void> _addRange() async {
    final l = L10n.of(context);
    final from = TextEditingController(
      text: _room.text.trim().isEmpty ? '101' : _room.text.trim(),
    );
    final to = TextEditingController();
    final rooms = await showDialog<List<String>>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) {
          final list = roomRange(from.text, to.text);
          return AlertDialog(
            title: Text(l.addRoomRange),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: from,
                        decoration: InputDecoration(labelText: l.roomFrom),
                        onChanged: (_) => set(() {}),
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 10),
                      child: Text('–', style: TextStyle(fontSize: 20)),
                    ),
                    Expanded(
                      child: TextField(
                        controller: to,
                        autofocus: true,
                        decoration: InputDecoration(labelText: l.roomTo),
                        onChanged: (_) => set(() {}),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  to.text.trim().isEmpty
                      ? ''
                      : list.isEmpty
                      ? l.roomRangeInvalid
                      : '${l.roomsCount(list.length)}: '
                            '${list.first} … ${list.last}',
                  style: TextStyle(
                    color: list.isEmpty
                        ? Theme.of(c).colorScheme.error
                        : Theme.of(c).colorScheme.onSurfaceVariant,
                  ),
                ),
                if (_papers.values.any((q) => q > 0)) ...[
                  const SizedBox(height: 8),
                  PaperChips(papers: _papers, types: widget.types),
                ],
                if (_nextExtras.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  ExtrasChips(extras: _nextExtras, fields: widget.fields),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c),
                child: Text(l.cancel),
              ),
              FilledButton(
                onPressed: list.isEmpty ? null : () => Navigator.pop(c, list),
                child: Text(l.addRoom),
              ),
            ],
          );
        },
      ),
    );
    if (rooms == null || rooms.isEmpty) return;
    widget.onChanged([
      ...widget.units,
      for (final r in rooms)
        Unit(room: r, papers: _cleanPapers, extras: _nextExtras),
    ]);
    setState(() => _room.text = nextRoomNumber(rooms.last));
  }

  Future<void> _edit(int i) async {
    final result = await showModalBottomSheet<(Unit?,)>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _UnitSheet(
        unit: widget.units[i],
        types: widget.types,
        fields: widget.fields,
      ),
    );
    if (result == null) return;
    final units = [...widget.units];
    final u = result.$1;
    u == null ? units.removeAt(i) : units[i] = u;
    widget.onChanged(units);
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    final units = widget.units;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (units.isEmpty)
          HintText(
            l.roomsEmpty,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          )
        else
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: units.length,
            onReorderItem: (from, to) {
              final list = [...units];
              list.insert(to, list.removeAt(from));
              widget.onChanged(list);
            },
            itemBuilder: (_, i) => _UnitRow(
              key: ObjectKey(units[i]),
              index: i,
              unit: units[i],
              types: widget.types,
              fields: widget.fields,
              onTap: () => _edit(i),
            ),
          ),

        // ---- Bar tambah cepat ----
        Container(
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
          decoration: BoxDecoration(
            color: cs.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: cs.primary.withValues(alpha: 0.35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const ValueKey('quick-room'),
                      controller: _room,
                      focusNode: _roomFocus,
                      textInputAction: TextInputAction.done,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                      decoration: InputDecoration(
                        labelText: l.roomNo,
                        prefixIcon: const Icon(Icons.meeting_room_outlined),
                        isDense: true,
                      ),
                      onSubmitted: (_) => _add(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton.icon(
                    key: const ValueKey('quick-add'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 52),
                    ),
                    onPressed: _add,
                    icon: const Icon(Icons.add),
                    label: Text(l.addRoom),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final t in widget.types)
                    PaperCounter(
                      type: t,
                      qty: _papers[t.id] ?? 0,
                      onChanged: (q) => setState(
                        () => _papers = {..._papers, t.id!: q < 0 ? 0 : q},
                      ),
                    ),
                ],
              ),
              if (_choiceFields.isNotEmpty)
                ExtrasEditor(
                  dense: true,
                  fields: _choiceFields,
                  value: _extras,
                  onChanged: (e) => setState(() => _extras = e),
                ),
              Row(
                children: [
                  Expanded(
                    child: HintText(
                      l.quickAddHint,
                      padding: const EdgeInsets.only(top: 6),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _addRange,
                    icon: const Icon(Icons.playlist_add, size: 18),
                    label: Text(l.addRoomRange),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Satu baris kamar: nomor besar, nama, koran, pegangan geser.
class _UnitRow extends StatelessWidget {
  const _UnitRow({
    super.key,
    required this.index,
    required this.unit,
    required this.types,
    required this.onTap,
    this.fields = const [],
  });

  final int index;
  final Unit unit;
  final List<NewspaperType> types;
  final List<CustomField> fields;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    final off = !unit.active;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Opacity(
            opacity: off ? 0.5 : 1,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 0, 8),
              child: Row(
                children: [
                  Container(
                    constraints: const BoxConstraints(minWidth: 58),
                    height: 42,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      color: cs.secondaryContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      unit.room.isEmpty ? '#${index + 1}' : unit.room,
                      style: TextStyle(
                        color: cs.onSecondaryContainer,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        decoration: off ? TextDecoration.lineThrough : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (unit.name.isNotEmpty || unit.note.isNotEmpty)
                          Text(
                            [
                              unit.name,
                              unit.note,
                            ].where((s) => s.isNotEmpty).join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        const SizedBox(height: 2),
                        PaperChips(papers: unit.papers, types: types),
                        if (ExtrasChips.hasAny(unit.extras, fields))
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: ExtrasChips(
                              extras: unit.extras,
                              fields: fields,
                            ),
                          ),
                      ],
                    ),
                  ),
                  ReorderableDragStartListener(
                    index: index,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Icon(
                        Icons.drag_indicator,
                        color: cs.outline,
                        semanticLabel: l.editRoom,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Lembar ubah kamar. Hasil: (kamar baru,) atau (null,) = dihapus.
class _UnitSheet extends StatefulWidget {
  const _UnitSheet({
    required this.unit,
    required this.types,
    this.fields = const [],
  });
  final Unit unit;
  final List<NewspaperType> types;
  final List<CustomField> fields;

  @override
  State<_UnitSheet> createState() => _UnitSheetState();
}

class _UnitSheetState extends State<_UnitSheet> {
  late final _room = TextEditingController(text: widget.unit.room);
  late final _name = TextEditingController(text: widget.unit.name);
  late final _note = TextEditingController(text: widget.unit.note);
  late final Map<int, int> _papers = {...widget.unit.papers};
  late bool _active = widget.unit.active;
  late Extras _extras = widget.unit.extras;

  @override
  void dispose() {
    _room.dispose();
    _name.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        16 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l.editRoom,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: l.delete,
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    if (await confirm(context, l.roomDeleteConfirm) &&
                        context.mounted) {
                      Navigator.pop(context, (null,));
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _room,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              decoration: InputDecoration(
                labelText: l.roomNo,
                prefixIcon: const Icon(Icons.meeting_room_outlined),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _name,
              decoration: InputDecoration(
                labelText: l.roomName,
                prefixIcon: const Icon(Icons.badge_outlined),
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in widget.types)
                  PaperCounter(
                    type: t,
                    qty: _papers[t.id] ?? 0,
                    onChanged: (q) =>
                        setState(() => _papers[t.id!] = q < 0 ? 0 : q),
                  ),
              ],
            ),
            if (widget.fields.isNotEmpty)
              ExtrasEditor(
                dense: true,
                fields: widget.fields,
                value: _extras,
                onChanged: (e) => setState(() => _extras = e),
              ),
            const SizedBox(height: 14),
            TextField(
              controller: _note,
              decoration: InputDecoration(
                labelText: l.note,
                prefixIcon: const Icon(Icons.sticky_note_2_outlined),
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l.activeTitle),
              subtitle: Text(l.activeSub),
              value: _active,
              onChanged: (v) => setState(() => _active = v),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
              onPressed: () => Navigator.pop(context, (
                widget.unit.copyWith(
                  room: _room.text.trim(),
                  name: _name.text.trim(),
                  note: _note.text.trim(),
                  active: _active,
                  papers: Map.of(_papers)..removeWhere((_, q) => q <= 0),
                  extras: widget.fields.isEmpty
                      ? _extras
                      : _extras.prune(widget.fields),
                ),
              )),
              icon: const Icon(Icons.check),
              label: Text(l.save),
            ),
          ],
        ),
      ),
    );
  }
}
