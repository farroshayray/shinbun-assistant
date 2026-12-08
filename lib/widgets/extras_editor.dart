import 'package:flutter/material.dart';

import '../data/models.dart';
import '../l10n/app_localizations.dart';
import 'common.dart';
import 'paper_counter.dart';

/// Isian semua input tambahan perusahaan untuk satu rumah/kamar.
/// Pilih satu = chip tunggal (ketuk lagi untuk mengosongkan), pilih
/// beberapa = chip centang, pilih + jumlah = penghitung seperti koran,
/// teks = kolom ketik.
class ExtrasEditor extends StatefulWidget {
  const ExtrasEditor({
    super.key,
    required this.fields,
    required this.value,
    required this.onChanged,
    this.dense = false,
  });
  final List<CustomField> fields;
  final Extras value;
  final ValueChanged<Extras> onChanged;

  /// Judul lebih rapat (di lembar kamar).
  final bool dense;

  @override
  State<ExtrasEditor> createState() => _ExtrasEditorState();
}

class _ExtrasEditorState extends State<ExtrasEditor> {
  final _texts = <int, TextEditingController>{};

  TextEditingController _ctrl(CustomField f) => _texts.putIfAbsent(
    f.id!,
    () => TextEditingController(text: widget.value.text(f.id!)),
  );

  @override
  void dispose() {
    for (final c in _texts.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _set(CustomField f, Map<int, int> c) =>
      widget.onChanged(widget.value.withChoices(f.id!, c));

  Widget _chipLabel(CustomOption o, bool on, ColorScheme cs) => Text(
    o.name,
    style: TextStyle(
      color: on ? onColor(Color(o.color)) : cs.onSurface,
      fontWeight: FontWeight.w700,
    ),
  );

  Widget _dot(CustomOption o) => Container(
    width: 10,
    height: 10,
    decoration: BoxDecoration(color: Color(o.color), shape: BoxShape.circle),
  );

  Widget _field(CustomField f) {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    if (f.kind == FieldKind.text) {
      return TextField(
        key: ValueKey('extra-text-${f.id}'),
        controller: _ctrl(f),
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          hintText: f.name,
          prefixIcon: const Icon(Icons.short_text),
        ),
        onChanged: (v) => widget.onChanged(widget.value.withText(f.id!, v)),
      );
    }
    if (f.options.isEmpty) return HintText(l.noOptionsYet);
    final sel = widget.value.choicesFor(f);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final o in f.options)
          switch (f.kind) {
            FieldKind.qty => PaperCounter.plain(
              key: ValueKey('extra-${f.id}-${o.id}'),
              name: o.name,
              colorValue: o.color,
              qty: sel[o.id] ?? 0,
              onChanged: (q) => _set(f, {...sel, o.id!: q}),
            ),
            FieldKind.multi => FilterChip(
              key: ValueKey('extra-${f.id}-${o.id}'),
              avatar: sel.containsKey(o.id) ? null : _dot(o),
              label: _chipLabel(o, sel.containsKey(o.id), cs),
              selected: sel.containsKey(o.id),
              selectedColor: Color(o.color),
              checkmarkColor: onColor(Color(o.color)),
              onSelected: (on) => _set(f, {...sel, o.id!: on ? 1 : 0}),
            ),
            _ => ChoiceChip(
              key: ValueKey('extra-${f.id}-${o.id}'),
              avatar: sel.containsKey(o.id) ? null : _dot(o),
              label: _chipLabel(o, sel.containsKey(o.id), cs),
              selected: sel.containsKey(o.id),
              selectedColor: Color(o.color),
              checkmarkColor: onColor(Color(o.color)),
              onSelected: (on) => _set(f, on ? {o.id!: 1} : const {}),
            ),
          },
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final f in widget.fields)
        if (f.id != null) ...[
          SectionHeader(
            f.name,
            icon: f.kind == FieldKind.text
                ? Icons.short_text
                : Icons.tune_rounded,
            padding: widget.dense
                ? const EdgeInsets.fromLTRB(0, 14, 0, 6)
                : null,
          ),
          Padding(
            padding: widget.dense
                ? EdgeInsets.zero
                : const EdgeInsets.symmetric(horizontal: 16),
            child: _field(f),
          ),
        ],
    ],
  );
}

/// Isian titik untuk ringkasan: rumah = isiannya; gedung = gabungan semua
/// kamar aktif.
Extras extrasOfStop(Stop s, List<CustomField> fields) => s.isBuilding
    ? Extras.sum(s.activeUnits.map((u) => u.extras), fields)
    : s.extras;

/// Ringkasan isian input tambahan sebagai chip kecil, urut seperti
/// [fields]: "Lipat 3 horizontal", "Kotak pos ×2", "Kode: 1234".
/// [onlyDeliver] = hanya input yang ditampilkan saat antar; [dark] = untuk
/// di atas foto.
class ExtrasChips extends StatelessWidget {
  const ExtrasChips({
    super.key,
    required this.extras,
    required this.fields,
    this.onlyDeliver = false,
    this.dark = false,
  });
  final Extras extras;
  final List<CustomField> fields;
  final bool onlyDeliver, dark;

  /// Ada yang akan ditampilkan?
  static bool hasAny(
    Extras extras,
    List<CustomField> fields, {
    bool onlyDeliver = false,
  }) =>
      extras.isNotEmpty &&
      fields.any(
        (f) =>
            (!onlyDeliver || f.showDeliver) &&
            (extras.choicesFor(f).isNotEmpty || extras.textFor(f).isNotEmpty),
      );

  @override
  Widget build(BuildContext context) {
    final items = <(String, int?)>[];
    for (final f in fields) {
      if (onlyDeliver && !f.showDeliver) continue;
      if (f.kind == FieldKind.text) {
        final t = extras.textFor(f);
        if (t.isNotEmpty) items.add(('${f.name}: $t', null));
        continue;
      }
      final c = extras.choicesFor(f);
      for (final o in f.options) {
        final q = c[o.id];
        if (q == null) continue;
        final showQty = f.kind == FieldKind.qty || q > 1;
        items.add((showQty ? '${o.name} ×$q' : o.name, o.color));
      }
    }
    if (items.isEmpty) return const SizedBox.shrink();
    final cs = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: [
        for (final (text, color) in items)
          Container(
            padding: const EdgeInsets.fromLTRB(7, 2, 9, 2),
            decoration: BoxDecoration(
              color: dark
                  ? Colors.black.withValues(alpha: 0.55)
                  : Color(color ?? 0xFF607D8B).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
              border: dark
                  ? null
                  : Border.all(
                      color: Color(color ?? 0xFF607D8B).withValues(alpha: 0.55),
                    ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (color != null)
                  Container(
                    width: 8,
                    height: 8,
                    margin: const EdgeInsets.only(right: 5),
                    decoration: BoxDecoration(
                      color: Color(color),
                      shape: BoxShape.circle,
                      border: dark
                          ? Border.all(color: Colors.white70, width: 1)
                          : null,
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: Icon(
                      Icons.short_text,
                      size: 13,
                      color: dark ? Colors.white : cs.onSurfaceVariant,
                    ),
                  ),
                Flexible(
                  child: Text(
                    text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: dark ? Colors.white : cs.onSurface,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
