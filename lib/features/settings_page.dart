import 'dart:io';

import 'package:flutter/material.dart';

import '../app_settings.dart';
import '../data/db.dart';
import '../data/models.dart';
import '../data/paper_presets.dart';
import '../l10n/app_localizations.dart';
import '../services/backup_service.dart';
import '../services/map_service.dart';
import '../services/offline_tiles.dart';
import '../services/photo_service.dart';
import '../widgets/color_picker.dart';
import '../widgets/common.dart';
import '../widgets/map_download.dart';
import '../widgets/palette_picker.dart';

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
    final l = L10n.of(context);
    setState(() {
      _busy = true;
      _busyMsg = msg;
    });
    try {
      final result = await job();
      if (result != null && mounted) toast(context, result);
    } catch (e) {
      if (mounted) toast(context, errorText(l, e));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        _load();
      }
    }
  }

  // ---------------- Bahasa ----------------
  Future<void> _pickLanguage() async {
    final l = L10n.of(context);
    final current = appLocale.value?.languageCode;
    final picked = await showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(
        title: Text(l.language),
        children: [
          for (final (code, label) in [
            ('', l.langSystem),
            ...languageNames.entries.map((e) => (e.key, e.value)),
          ])
            ListTile(
              leading: Icon(
                (current ?? '') == code
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                color: Theme.of(c).colorScheme.primary,
              ),
              title: Text(label),
              onTap: () => Navigator.pop(c, code),
            ),
        ],
      ),
    );
    if (picked == null) return;
    await setLocale(picked.isEmpty ? null : picked);
  }

  // ---------------- Koran ----------------
  Future<void> _addPaper() async {
    final l = L10n.of(context);
    final name =
        await promptText(context, l.paperNew, hint: l.paperHint);
    if (name == null || name.isEmpty || !mounted) return;
    final used = _types.map((t) => t.color).toSet();
    final suggestion = colorPalette.firstWhere((c) => !used.contains(c),
        orElse: () => colorPalette.first);
    final color =
        await showColorPicker(context, initial: suggestion, label: name);
    await db.savePaper(
        NewspaperType(name: name, color: color ?? suggestion));
    _load();
  }

  Future<void> _renamePaper(NewspaperType t) async {
    final l = L10n.of(context);
    final name = await promptText(context, l.paperEdit,
        initial: t.name, hint: l.paperHint);
    if (name == null || name.isEmpty) return;
    await db.savePaper(NewspaperType(id: t.id, name: name, color: t.color));
    _load();
  }

  Future<void> _recolorPaper(NewspaperType t) async {
    final c = await showColorPicker(context, initial: t.color, label: t.name);
    if (c == null) return;
    await db.savePaper(NewspaperType(id: t.id, name: t.name, color: c));
    _load();
  }

  Future<void> _deletePaper(NewspaperType t) async {
    if (!await confirm(context, L10n.of(context).paperDeleteConfirm(t.name))) {
      return;
    }
    await db.deletePaper(t.id!);
    _load();
  }

  Future<void> _addFromPresets() async {
    final existing = _types.map((t) => t.name).toSet();
    final picked = await showModalBottomSheet<List<PaperPreset>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _PresetSheet(existing: existing),
    );
    if (picked == null || picked.isEmpty) return;
    for (final p in picked) {
      await db.savePaper(NewspaperType(name: p.name, color: p.color));
    }
    _load();
  }

  Future<void> _recompressAll() async {
    final l = L10n.of(context);
    if (!await confirm(context, l.recompressConfirm)) return;
    await _run(l.compressing, () async {
      final before = await db.totalPhotoBytes();
      for (final ph in await db.allPhotos()) {
        await db.updatePhoto(await PhotoService.recompress(ph));
      }
      final after = await db.totalPhotoBytes();
      return l.recompressResult(
          formatBytes(before - after), formatBytes(after));
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    final langCode = appLocale.value?.languageCode;
    return Scaffold(
      appBar: AppBar(title: Text(l.settings)),
      body: Stack(children: [
        ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            // ---------- Tampilan & bahasa ----------
            SectionHeader(l.appearance,
                icon: Icons.palette_outlined,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8)),
            _Group(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                child: Text(l.themeColor,
                    style: Theme.of(context).textTheme.labelLarge),
              ),
              const PalettePicker(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                child: SegmentedButton<ThemeMode>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                        value: ThemeMode.system,
                        icon: const Icon(Icons.brightness_auto_outlined),
                        label: Text(l.modeSystem)),
                    ButtonSegment(
                        value: ThemeMode.light,
                        icon: const Icon(Icons.light_mode_outlined),
                        label: Text(l.modeLight)),
                    ButtonSegment(
                        value: ThemeMode.dark,
                        icon: const Icon(Icons.dark_mode_outlined),
                        label: Text(l.modeDark)),
                  ],
                  selected: {appLook.value.mode},
                  onSelectionChanged: (v) async {
                    await setThemeMode(v.first);
                    setState(() {});
                  },
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.translate),
                title: Text(l.language),
                subtitle: Text(langCode == null
                    ? l.langSystem
                    : languageNames[langCode] ?? langCode),
                trailing: const Icon(Icons.chevron_right),
                onTap: _pickLanguage,
              ),
            ]),

            // ---------- Peta ----------
            SectionHeader(l.offlineMap, icon: Icons.map_outlined),
            _Group(children: [
              ListTile(
                leading: const Icon(Icons.my_location),
                title: Text(_tiles.count == 0
                    ? l.tilesNone
                    : l.tilesInfo(_tiles.count, formatBytes(_tiles.bytes))),
                subtitle: Text(l.tilesHint),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Row(children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () async {
                        await downloadMapAroundMe(context);
                        _load();
                      },
                      icon: const Icon(Icons.download),
                      label: Text(l.downloadAroundMe),
                    ),
                  ),
                  if (_tiles.count > 0) ...[
                    const SizedBox(width: 8),
                    IconButton.outlined(
                      tooltip: l.delete,
                      onPressed: () async {
                        if (await confirm(context, l.deleteTilesConfirm)) {
                          await OfflineTileStore.instance.clear();
                          _load();
                        }
                      },
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ],
                ]),
              ),
              ExpansionTile(
                shape: const Border(),
                title: Text(l.importAlt, style: const TextStyle(fontSize: 14)),
                children: [
                  ListTile(
                    leading: const Icon(Icons.file_present_outlined),
                    title: Text(_mapBytes == null
                        ? l.pmNone
                        : l.pmInstalled(formatBytes(_mapBytes!))),
                    subtitle: Text(l.pmHint),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(children: [
                      OutlinedButton.icon(
                        onPressed: () => _run(l.copyingMap, () async {
                          final size =
                              await MapService.instance.importFromPicker();
                          return size == null
                              ? null
                              : l.mapImported(formatBytes(size));
                        }),
                        icon: const Icon(Icons.file_open_outlined),
                        label: Text(l.importPm),
                      ),
                      const SizedBox(width: 8),
                      if (_mapBytes != null)
                        TextButton(
                          onPressed: () async {
                            if (await confirm(context, l.deleteMapConfirm)) {
                              await MapService.instance.removeMap();
                              _load();
                            }
                          },
                          child: Text(l.delete),
                        ),
                    ]),
                  ),
                  HintText(l.pmHowto,
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12)),
                ],
              ),
            ]),

            // ---------- Koran ----------
            SectionHeader(l.paperTypes, icon: Icons.newspaper),
            HintText(l.paperTypesHint,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8)),
            _Group(children: [
              for (final t in _types)
                ListTile(
                  leading: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => _recolorPaper(t),
                    child: CircleAvatar(
                      backgroundColor: Color(t.color),
                      child: Icon(Icons.palette_outlined,
                          size: 18, color: onColor(Color(t.color))),
                    ),
                  ),
                  title: Align(
                    alignment: Alignment.centerLeft,
                    child: PaperChip(name: t.name, color: Color(t.color)),
                  ),
                  onTap: () => _renamePaper(t),
                  trailing: IconButton(
                    tooltip: l.delete,
                    icon: Icon(Icons.delete_outline, color: cs.outline),
                    onPressed: () => _deletePaper(t),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                child: Row(children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _addPaper,
                      icon: const Icon(Icons.add),
                      label: Text(l.addPaper),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _addFromPresets,
                      icon: const Icon(Icons.playlist_add),
                      label: Text(l.addFromPreset),
                    ),
                  ),
                ]),
              ),
            ]),

            // ---------- Penyimpanan ----------
            SectionHeader(l.photoStorage, icon: Icons.photo_library_outlined),
            _Group(children: [
              ListTile(
                leading: const Icon(Icons.sd_storage_outlined),
                title:
                    Text(l.photoInfo(_photoCount, formatBytes(_photoBytes))),
                subtitle: Text(l.photoInfoSub),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: OutlinedButton.icon(
                  onPressed: _photoCount == 0 ? null : _recompressAll,
                  icon: const Icon(Icons.compress),
                  label: Text(l.recompressAll),
                ),
              ),
            ]),

            // ---------- Backup ----------
            SectionHeader(l.backup, icon: Icons.backup_outlined),
            _Group(children: [
              ListTile(
                leading: const Icon(Icons.upload_file),
                title: Text(l.exportBackup),
                subtitle: Text(l.exportSub),
                onTap: () => _run(l.creatingBackup, () async {
                  final ok = await BackupService.export();
                  return ok ? l.backupSaved : null;
                }),
              ),
              const Divider(height: 1, indent: 56),
              ListTile(
                leading: const Icon(Icons.settings_backup_restore),
                title: Text(l.restore),
                subtitle: Text(l.restoreSub),
                onTap: () async {
                  if (!await confirm(context, l.restoreConfirm)) return;
                  await _run(l.restoring, () async {
                    final ok = await BackupService.import();
                    return ok ? l.restored : null;
                  });
                },
              ),
            ]),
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

/// Kelompok item pengaturan dalam satu kartu.
class _Group extends StatelessWidget {
  const _Group({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      );
}

/// Lembar pilih koran dari daftar koran Jepang.
class _PresetSheet extends StatefulWidget {
  const _PresetSheet({required this.existing});
  final Set<String> existing;

  @override
  State<_PresetSheet> createState() => _PresetSheetState();
}

class _PresetSheetState extends State<_PresetSheet> {
  final Set<PaperPreset> _selected = {};

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    // Romaji ditampilkan sebagai keterangan bila bahasa bukan Jepang.
    final showRomaji = Localizations.localeOf(context).languageCode != 'ja';
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      builder: (_, scroll) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Row(children: [
            Expanded(
              child: Text(l.presetsTitle,
                  style: Theme.of(context).textTheme.titleLarge),
            ),
            FilledButton(
              onPressed: _selected.isEmpty
                  ? null
                  : () => Navigator.pop(context, _selected.toList()),
              child: Text(l.presetsAdd(_selected.length)),
            ),
          ]),
        ),
        Expanded(
          child: ListView(
            controller: scroll,
            children: [
              for (final p in paperPresets)
                Builder(builder: (_) {
                  final added = widget.existing.contains(p.name);
                  return CheckboxListTile(
                    value: added || _selected.contains(p),
                    onChanged: added
                        ? null
                        : (v) => setState(() =>
                            v! ? _selected.add(p) : _selected.remove(p)),
                    secondary: CircleAvatar(backgroundColor: Color(p.color)),
                    title: Align(
                      alignment: Alignment.centerLeft,
                      child: PaperChip(name: p.name, color: Color(p.color)),
                    ),
                    subtitle: Text(
                      [
                        if (showRomaji) p.romaji,
                        if (added) l.alreadyAdded,
                      ].join(' · '),
                      style: TextStyle(color: cs.onSurfaceVariant),
                    ),
                  );
                }),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ]),
    );
  }
}
