import 'dart:io';

import 'package:flutter/material.dart';

import '../app_settings.dart';
import '../data/db.dart';
import '../l10n/app_localizations.dart';
import '../services/backup_service.dart';
import '../services/drive_backup.dart';
import '../services/map_service.dart';
import '../services/offline_tiles.dart';
import '../services/photo_service.dart';
import '../widgets/common.dart';
import '../widgets/map_download.dart';
import '../widgets/palette_picker.dart';
import 'drive_backup_page.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final db = AppDb.instance;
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
        formatBytes(before - after),
        formatBytes(after),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final langCode = appLocale.value?.languageCode;
    return Scaffold(
      appBar: AppBar(title: Text(l.settings)),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              // ---------- Tampilan & bahasa ----------
              SectionHeader(
                l.appearance,
                icon: Icons.palette_outlined,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              ),
              _Group(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                    child: Text(
                      l.themeColor,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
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
                          label: Text(l.modeSystem),
                        ),
                        ButtonSegment(
                          value: ThemeMode.light,
                          icon: const Icon(Icons.light_mode_outlined),
                          label: Text(l.modeLight),
                        ),
                        ButtonSegment(
                          value: ThemeMode.dark,
                          icon: const Icon(Icons.dark_mode_outlined),
                          label: Text(l.modeDark),
                        ),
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
                    subtitle: Text(
                      langCode == null
                          ? l.langSystem
                          : languageNames[langCode] ?? langCode,
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _pickLanguage,
                  ),
                  const Divider(height: 1),
                  ValueListenableBuilder<bool>(
                    valueListenable: photoAutoLight,
                    builder: (context, on, _) => SwitchListTile(
                      secondary: const Icon(Icons.wb_sunny_outlined),
                      title: Text(l.photoAutoLight),
                      subtitle: Text(l.photoAutoLightSub),
                      value: on,
                      onChanged: setPhotoAutoLight,
                    ),
                  ),
                ],
              ),

              // ---------- Peta ----------
              SectionHeader(l.offlineMap, icon: Icons.map_outlined),
              _Group(
                children: [
                  ListTile(
                    leading: const Icon(Icons.my_location),
                    title: Text(
                      _tiles.count == 0
                          ? l.tilesNone
                          : l.tilesInfo(
                              _tiles.count,
                              formatBytes(_tiles.bytes),
                            ),
                    ),
                    subtitle: Text(l.tilesHint),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Row(
                      children: [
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
                              if (await confirm(
                                context,
                                l.deleteTilesConfirm,
                              )) {
                                await OfflineTileStore.instance.clear();
                                _load();
                              }
                            },
                            icon: const Icon(Icons.delete_outline),
                          ),
                        ],
                      ],
                    ),
                  ),
                  ExpansionTile(
                    shape: const Border(),
                    title: Text(
                      l.importAlt,
                      style: const TextStyle(fontSize: 14),
                    ),
                    children: [
                      ListTile(
                        leading: const Icon(Icons.file_present_outlined),
                        title: Text(
                          _mapBytes == null
                              ? l.pmNone
                              : l.pmInstalled(formatBytes(_mapBytes!)),
                        ),
                        subtitle: Text(l.pmHint),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          children: [
                            OutlinedButton.icon(
                              onPressed: () => _run(l.copyingMap, () async {
                                final size = await MapService.instance
                                    .importFromPicker();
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
                                  if (await confirm(
                                    context,
                                    l.deleteMapConfirm,
                                  )) {
                                    await MapService.instance.removeMap();
                                    _load();
                                  }
                                },
                                child: Text(l.delete),
                              ),
                          ],
                        ),
                      ),
                      HintText(
                        l.pmHowto,
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                      ),
                    ],
                  ),
                ],
              ),

              // ---------- Penyimpanan ----------
              SectionHeader(l.photoStorage, icon: Icons.photo_library_outlined),
              _Group(
                children: [
                  ListTile(
                    leading: const Icon(Icons.sd_storage_outlined),
                    title: Text(
                      l.photoInfo(_photoCount, formatBytes(_photoBytes)),
                    ),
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
                ],
              ),

              // ---------- Backup ----------
              SectionHeader(l.backup, icon: Icons.backup_outlined),
              _Group(
                children: [
                  ValueListenableBuilder(
                    valueListenable: DriveBackup.instance.account,
                    builder: (context, user, _) => ListTile(
                      leading: const Icon(Icons.add_to_drive),
                      title: Text(l.driveBackup),
                      subtitle: Text(
                        user == null
                            ? l.driveSub
                            : '${l.driveSub} · ${user.email}',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const DriveBackupPage(),
                        ),
                      ),
                    ),
                  ),
                  const Divider(height: 1, indent: 56),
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
                ],
              ),
            ],
          ),
          if (_busy)
            Container(
              color: Colors.black45,
              alignment: Alignment.center,
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(),
                      const SizedBox(width: 16),
                      Text(_busyMsg ?? ''),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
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
