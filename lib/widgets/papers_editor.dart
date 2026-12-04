import 'package:flutter/material.dart';

import '../data/db.dart';
import '../data/models.dart';
import '../data/paper_presets.dart';
import '../l10n/app_localizations.dart';
import 'color_picker.dart';
import 'common.dart';

/// Daftar jenis koran milik satu perusahaan: tambah, ganti nama/warna, hapus.
class PapersEditor extends StatefulWidget {
  const PapersEditor({super.key, required this.companyId, this.onChanged});
  final int companyId;
  final VoidCallback? onChanged;

  @override
  State<PapersEditor> createState() => _PapersEditorState();
}

class _PapersEditorState extends State<PapersEditor> {
  final db = AppDb.instance;
  List<NewspaperType> _types = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final t = await db.papers(companyId: widget.companyId);
    if (mounted) setState(() => _types = t);
  }

  Future<void> _changed() async {
    await _load();
    widget.onChanged?.call();
  }

  Future<void> _add() async {
    final l = L10n.of(context);
    final r = await _paperDialog(context, l.paperNew);
    if (r == null || !mounted) return;
    final (name, romaji) = r;
    final used = _types.map((t) => t.color).toSet();
    final suggestion = colorPalette.firstWhere(
      (c) => !used.contains(c),
      orElse: () => colorPalette.first,
    );
    final color = await showColorPicker(
      context,
      initial: suggestion,
      label: name,
    );
    await db.savePaper(
      NewspaperType(
        companyId: widget.companyId,
        name: name,
        romaji: romaji,
        color: color ?? suggestion,
      ),
    );
    _changed();
  }

  Future<void> _rename(NewspaperType t) async {
    final r = await _paperDialog(
      context,
      L10n.of(context).paperEdit,
      initial: t,
    );
    if (r == null) return;
    await db.savePaper(t.copyWith(name: r.$1, romaji: r.$2));
    _changed();
  }

  Future<void> _recolor(NewspaperType t) async {
    final c = await showColorPicker(context, initial: t.color, label: t.name);
    if (c == null) return;
    await db.savePaper(t.copyWith(color: c));
    _changed();
  }

  Future<void> _delete(NewspaperType t) async {
    if (!await confirm(context, L10n.of(context).paperDeleteConfirm(t.name))) {
      return;
    }
    await db.deletePaper(t.id!);
    _changed();
  }

  Future<void> _fromPresets() async {
    final picked = await pickPaperPresets(
      context,
      existing: _types.map((t) => t.name).toSet(),
    );
    if (picked == null || picked.isEmpty) return;
    for (final p in picked) {
      await db.savePaper(
        NewspaperType(
          companyId: widget.companyId,
          name: p.name,
          romaji: p.romaji,
          color: p.color,
        ),
      );
    }
    _changed();
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final t in _types)
          ListTile(
            contentPadding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
            leading: Tooltip(
              message: l.paperColor,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _recolor(t),
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: Color(t.color),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Stack(
                    children: [
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: FittedBox(
                            child: Text(
                              t.name.characters.take(2).toString(),
                              style: TextStyle(
                                color: onColor(Color(t.color)),
                                fontWeight: FontWeight.w900,
                                fontSize: 18,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        right: 2,
                        bottom: 2,
                        child: Icon(
                          Icons.palette,
                          size: 13,
                          color: onColor(Color(t.color)).withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            title: Text(
              t.name,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            subtitle: Text(
              t.romaji.isEmpty ? '—' : t.romaji,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: cs.onSurfaceVariant,
              ),
            ),
            onTap: () => _rename(t),
            trailing: IconButton(
              tooltip: l.delete,
              icon: Icon(Icons.delete_outline, color: cs.outline),
              onPressed: () => _delete(t),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _add,
                  icon: const Icon(Icons.add),
                  label: Text(l.addPaper),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _fromPresets,
                  icon: const Icon(Icons.playlist_add),
                  label: Text(l.addFromPreset),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Lembar pilih koran dari daftar koran Jepang.
/// [preselected] sudah dicentang saat dibuka (mis. untuk perusahaan baru).
Future<List<PaperPreset>?> pickPaperPresets(
  BuildContext context, {
  Set<String> existing = const {},
  Iterable<PaperPreset> preselected = const [],
  String? title,
}) => showModalBottomSheet<List<PaperPreset>>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) =>
      _PresetSheet(existing: existing, preselected: preselected, title: title),
);

class _PresetSheet extends StatefulWidget {
  const _PresetSheet({
    required this.existing,
    required this.preselected,
    this.title,
  });
  final Set<String> existing;
  final Iterable<PaperPreset> preselected;
  final String? title;

  @override
  State<_PresetSheet> createState() => _PresetSheetState();
}

class _PresetSheetState extends State<_PresetSheet> {
  late final Set<PaperPreset> _selected = {...widget.preselected};

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      builder: (_, scroll) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.title ?? l.presetsTitle,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () => Navigator.pop(context, _selected.toList()),
                  child: Text(l.presetsAdd(_selected.length)),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              controller: scroll,
              children: [
                for (final p in paperPresets)
                  Builder(
                    builder: (_) {
                      final added = widget.existing.contains(p.name);
                      return CheckboxListTile(
                        value: added || _selected.contains(p),
                        onChanged: added
                            ? null
                            : (v) => setState(
                                () =>
                                    v! ? _selected.add(p) : _selected.remove(p),
                              ),
                        secondary: CircleAvatar(
                          backgroundColor: Color(p.color),
                        ),
                        title: Align(
                          alignment: Alignment.centerLeft,
                          child: PaperChip(
                            name: p.name,
                            romaji: p.romaji,
                            color: Color(p.color),
                          ),
                        ),
                        subtitle: Text(
                          [p.romaji, if (added) l.alreadyAdded].join(' · '),
                          style: TextStyle(color: cs.onSurfaceVariant),
                        ),
                      );
                    },
                  ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Romaji dari daftar koran Jepang bila nama cocok, selain itu kosong.
String presetRomaji(String name) {
  final n = name.trim();
  for (final p in paperPresets) {
    if (p.name == n) return p.romaji;
  }
  return '';
}

/// Dialog nama + romaji. Romaji terisi otomatis bila nama ada di daftar.
Future<(String, String)?> _paperDialog(
  BuildContext context,
  String title, {
  NewspaperType? initial,
}) {
  final l = L10n.of(context);
  final name = TextEditingController(text: initial?.name);
  final romaji = TextEditingController(text: initial?.romaji);
  // Romaji otomatis hanya bila pengguna belum mengetiknya sendiri.
  var autoRomaji =
      initial == null ||
      initial.romaji.isEmpty ||
      initial.romaji == presetRomaji(initial.name);
  return showDialog<(String, String)>(
    context: context,
    builder: (c) {
      void submit() {
        final n = name.text.trim();
        if (n.isEmpty) return;
        Navigator.pop(c, (n, romaji.text.trim()));
      }

      return AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              autofocus: true,
              decoration: InputDecoration(
                labelText: l.paperName,
                hintText: l.paperHint,
              ),
              onChanged: (v) {
                final r = presetRomaji(v);
                if (autoRomaji && (r.isNotEmpty || romaji.text.isNotEmpty)) {
                  romaji.text = r;
                }
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: romaji,
              decoration: InputDecoration(
                labelText: l.paperRomaji,
                helperText: l.paperRomajiHint,
                helperMaxLines: 2,
              ),
              onChanged: (_) => autoRomaji = false,
              onSubmitted: (_) => submit(),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: Text(l.cancel)),
          FilledButton(onPressed: submit, child: Text(l.save)),
        ],
      );
    },
  );
}
