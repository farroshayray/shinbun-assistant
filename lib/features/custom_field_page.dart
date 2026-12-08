import 'package:flutter/material.dart';

import '../data/db.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';
import '../widgets/color_picker.dart';
import '../widgets/common.dart';

String fieldKindLabel(L10n l, FieldKind k) => switch (k) {
  FieldKind.single => l.kindSingle,
  FieldKind.multi => l.kindMulti,
  FieldKind.qty => l.kindQty,
  FieldKind.text => l.kindText,
};

String _kindSub(L10n l, FieldKind k) => switch (k) {
  FieldKind.single => l.kindSingleSub,
  FieldKind.multi => l.kindMultiSub,
  FieldKind.qty => l.kindQtySub,
  FieldKind.text => l.kindTextSub,
};

IconData fieldKindIcon(FieldKind k) => switch (k) {
  FieldKind.single => Icons.radio_button_checked,
  FieldKind.multi => Icons.check_box_outlined,
  FieldKind.qty => Icons.exposure_plus_1,
  FieldKind.text => Icons.short_text,
};

/// Template input siap pakai: 0 = kosong, 1 = cara lipat, 2 = cara masuk.
CustomField fieldTemplate(L10n l, int companyId, int template) =>
    switch (template) {
      1 => CustomField(
        companyId: companyId,
        name: l.templateFold,
        options: [
          CustomOption(name: l.foldV2, color: 0xFF1E5AA8),
          CustomOption(name: l.foldH2, color: 0xFF00897B),
          CustomOption(name: l.foldH3, color: 0xFF8E24AA),
          CustomOption(name: l.foldRoll, color: 0xFFFB8C00),
        ],
      ),
      2 => CustomField(
        companyId: companyId,
        name: l.templateDrop,
        options: [
          CustomOption(name: l.dropPost, color: 0xFF2E7D32),
          CustomOption(name: l.dropUnder, color: 0xFFE76F51),
          CustomOption(name: l.dropFront, color: 0xFF5E35B1),
        ],
      ),
      _ => CustomField(companyId: companyId, name: ''),
    };

/// Pilih template lalu buka editor input baru.
Future<void> addCustomField(BuildContext context, int companyId) async {
  final l = L10n.of(context);
  final t = await showModalBottomSheet<int>(
    context: context,
    showDragHandle: true,
    builder: (c) {
      Widget tile(int t, IconData icon, String title, String? sub) => ListTile(
        key: ValueKey('template-$t'),
        leading: Icon(icon),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: sub == null ? null : Text(sub),
        onTap: () => Navigator.pop(c, t),
      );
      String opts(int t) =>
          fieldTemplate(l, 0, t).options.map((o) => o.name).join(' · ');
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                l.templateStart,
                style: Theme.of(c).textTheme.titleMedium,
              ),
            ),
            tile(1, Icons.layers_outlined, l.templateFold, opts(1)),
            tile(2, Icons.markunread_mailbox_outlined, l.templateDrop, opts(2)),
            tile(0, Icons.add_box_outlined, l.templateBlank, null),
            const SizedBox(height: 8),
          ],
        ),
      );
    },
  );
  if (t == null || !context.mounted) return;
  await Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => CustomFieldPage(field: fieldTemplate(l, companyId, t)),
    ),
  );
}

/// Edit satu input tambahan: nama, jenis, tampil saat antar, pilihan.
class CustomFieldPage extends StatefulWidget {
  const CustomFieldPage({super.key, required this.field});
  final CustomField field;

  @override
  State<CustomFieldPage> createState() => _CustomFieldPageState();
}

class _CustomFieldPageState extends State<CustomFieldPage> {
  final db = AppDb.instance;
  late final _name = TextEditingController(text: widget.field.name);
  final _newOpt = TextEditingController();
  final _newOptFocus = FocusNode();
  late FieldKind _kind = widget.field.kind;
  late bool _show = widget.field.showDeliver;
  late final List<CustomOption> _opts = [...widget.field.options];

  /// Kunci stabil tiap baris pilihan (untuk seret-urutkan).
  late final List<int> _keys = [for (var i = 0; i < _opts.length; i++) i];
  late int _nextKey = _opts.length;
  int _use = 0;
  bool _saving = false;

  bool get _isNew => widget.field.id == null;

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
    if (!_isNew) {
      db.customFieldUse(widget.field).then((n) {
        if (mounted) setState(() => _use = n);
      });
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _newOpt.dispose();
    _newOptFocus.dispose();
    super.dispose();
  }

  /// Ganti ke/dari teks bebas tidak boleh bila input sudah dipakai.
  bool _allowed(FieldKind k) =>
      _isNew || _use == 0 || k.isChoice == widget.field.kind.isChoice;

  void _addOption() {
    final name = _newOpt.text.trim();
    if (name.isEmpty) return;
    final used = _opts.map((o) => o.color).toSet();
    final color = colorPalette
        .skip(9) // mulai dari biru agar tidak semua merah
        .followedBy(colorPalette.take(9))
        .firstWhere((c) => !used.contains(c), orElse: () => 0xFF546E7A);
    setState(() {
      _opts.add(CustomOption(name: name, color: color));
      _keys.add(_nextKey++);
    });
    _newOpt.clear();
    _newOptFocus.requestFocus();
  }

  Future<void> _rename(int i) async {
    final l = L10n.of(context);
    final n = await promptText(context, l.optionRename, initial: _opts[i].name);
    if (n == null || n.isEmpty || !mounted) return;
    setState(() => _opts[i] = _opts[i].copyWith(name: n));
  }

  Future<void> _recolor(int i) async {
    final c = await showColorPicker(
      context,
      initial: _opts[i].color,
      label: _opts[i].name,
    );
    if (c == null || !mounted) return;
    setState(() => _opts[i] = _opts[i].copyWith(color: c));
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty || _saving) return;
    setState(() => _saving = true);
    if (_newOpt.text.trim().isNotEmpty) _addOption();
    await db.saveCustomField(
      widget.field.copyWith(
        name: name,
        kind: _kind,
        showDeliver: _show,
        options: _kind.isChoice ? _opts : const [],
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final l = L10n.of(context);
    final ok = await confirm(
      context,
      l.fieldDeleteConfirm(widget.field.name, _use),
    );
    if (!ok) return;
    await db.deleteCustomField(widget.field.id!);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? l.customFieldNew : l.customFieldEdit),
        actions: [
          if (!_isNew)
            IconButton(
              key: const ValueKey('field-delete'),
              tooltip: l.fieldDelete,
              onPressed: _delete,
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            key: const ValueKey('field-save'),
            style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
            onPressed: _name.text.trim().isEmpty || _saving ? null : _save,
            icon: const Icon(Icons.check),
            label: Text(l.save, style: const TextStyle(fontSize: 18)),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: TextField(
              key: const ValueKey('field-name'),
              controller: _name,
              autofocus: _isNew && widget.field.name.isEmpty,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: l.customFieldName,
                prefixIcon: const Icon(Icons.label_outline),
              ),
            ),
          ),
          SectionHeader(l.fieldKind, icon: Icons.category_outlined),
          for (final k in FieldKind.values)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
              child: Material(
                color: _kind == k ? cs.primaryContainer : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
                child: ListTile(
                  key: ValueKey('kind-${k.name}'),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  enabled: _allowed(k),
                  leading: Icon(
                    fieldKindIcon(k),
                    color: _kind == k ? cs.onPrimaryContainer : null,
                  ),
                  title: Text(
                    fieldKindLabel(l, k),
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: _kind == k ? cs.onPrimaryContainer : null,
                    ),
                  ),
                  subtitle: Text(
                    _kindSub(l, k),
                    style: TextStyle(
                      color: _kind == k
                          ? cs.onPrimaryContainer.withValues(alpha: 0.8)
                          : null,
                    ),
                  ),
                  trailing: _kind == k
                      ? Icon(Icons.check_circle, color: cs.onPrimaryContainer)
                      : null,
                  onTap: () => setState(() => _kind = k),
                ),
              ),
            ),
          if (!_isNew && _use > 0)
            HintText(
              l.kindLocked,
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            ),
          const SizedBox(height: 8),
          SwitchListTile(
            key: const ValueKey('field-show'),
            secondary: const Icon(Icons.visibility_outlined),
            title: Text(l.showDeliver),
            subtitle: Text(l.showDeliverSub),
            value: _show,
            onChanged: (v) => setState(() => _show = v),
          ),
          if (_kind.isChoice) ...[
            SectionHeader(
              '${l.fieldOptions} · ${_opts.length}',
              icon: Icons.list_alt,
            ),
            if (_opts.isEmpty)
              HintText(
                l.noOptionsYet,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              ),
            ReorderableListView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              onReorderItem: (from, to) => setState(() {
                _opts.insert(to, _opts.removeAt(from));
                _keys.insert(to, _keys.removeAt(from));
              }),
              children: [
                for (var i = 0; i < _opts.length; i++)
                  ListTile(
                    key: ValueKey('opt-${_keys[i]}'),
                    contentPadding: const EdgeInsets.only(left: 8, right: 4),
                    leading: IconButton(
                      tooltip: l.companyColor,
                      onPressed: () => _recolor(i),
                      icon: Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: Color(_opts[i].color),
                          shape: BoxShape.circle,
                          border: Border.all(color: cs.outlineVariant),
                        ),
                      ),
                    ),
                    title: Text(
                      _opts[i].name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    onTap: () => _rename(i),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: l.delete,
                          onPressed: () => setState(() {
                            _opts.removeAt(i);
                            _keys.removeAt(i);
                          }),
                          icon: const Icon(Icons.close),
                        ),
                        ReorderableDragStartListener(
                          index: i,
                          child: const Padding(
                            padding: EdgeInsets.all(8),
                            child: Icon(Icons.drag_handle),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: TextField(
                key: const ValueKey('option-new'),
                controller: _newOpt,
                focusNode: _newOptFocus,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _addOption(),
                decoration: InputDecoration(
                  hintText: l.optionAddHint,
                  prefixIcon: const Icon(Icons.add),
                  suffixIcon: IconButton(
                    onPressed: _addOption,
                    icon: const Icon(Icons.keyboard_return),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
