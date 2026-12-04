import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../app_settings.dart';
import '../l10n/app_localizations.dart';
import '../services/drive_backup.dart';
import '../services/photo_service.dart';
import '../widgets/common.dart';

/// Backup ke Google Drive: login, backup sekarang, daftar backup
/// (pulihkan / hapus), hapus backup lama.
class DriveBackupPage extends StatefulWidget {
  const DriveBackupPage({super.key});

  @override
  State<DriveBackupPage> createState() => _DriveBackupPageState();
}

class _DriveBackupPageState extends State<DriveBackupPage> {
  final drv = DriveBackup.instance;
  List<DriveBackupFile>? _files;
  bool _listing = false;
  String? _busyMsg;
  final _progress = ValueNotifier<double?>(null);

  @override
  void initState() {
    super.initState();
    drv.account.addListener(_onAccount);
    drv.init().then((_) => _onAccount(), onError: (Object _) {});
  }

  @override
  void dispose() {
    drv.account.removeListener(_onAccount);
    _progress.dispose();
    super.dispose();
  }

  void _onAccount() {
    if (!mounted) return;
    if (drv.account.value == null) {
      setState(() => _files = null);
    } else {
      _refresh();
    }
  }

  Future<void> _refresh() async {
    setState(() => _listing = true);
    try {
      final f = await drv.list();
      if (mounted) setState(() => _files = f);
    } catch (e) {
      if (mounted) toast(context, errorText(L10n.of(context), e));
    } finally {
      if (mounted) setState(() => _listing = false);
    }
  }

  /// Jalankan pekerjaan panjang dengan layar tunggu + progres.
  Future<void> _busy(String msg, Future<String?> Function() job) async {
    final l = L10n.of(context);
    _progress.value = null;
    setState(() => _busyMsg = msg);
    try {
      final done = await job();
      if (done != null && mounted) toast(context, done);
    } catch (e) {
      if (mounted) toast(context, errorText(l, e));
    } finally {
      if (mounted) setState(() => _busyMsg = null);
    }
  }

  Future<void> _signIn() async {
    final l = L10n.of(context);
    try {
      await drv.signIn();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled || !mounted) return;
      toast(context, l.driveSignInFailed);
    } catch (e) {
      if (mounted) toast(context, l.driveSignInFailed);
    }
  }

  Future<void> _backupNow() => _busy(L10n.of(context).driveUploading, () async {
    final l = L10n.of(context);
    await drv.upload(onProgress: (v) => _progress.value = v);
    await _refresh();
    return l.driveBackupDone;
  });

  String _date(DriveBackupFile f) {
    final ml = MaterialLocalizations.of(context);
    return '${ml.formatMediumDate(f.createdAt)} '
        '${ml.formatTimeOfDay(TimeOfDay.fromDateTime(f.createdAt))}';
  }

  Future<void> _restore(DriveBackupFile f) async {
    final l = L10n.of(context);
    if (!await confirm(context, l.driveRestoreConfirm(_date(f)))) return;
    if (!mounted) return;
    await _busy(l.driveDownloading, () async {
      await drv.restore(f, onProgress: (v) => _progress.value = v);
      return l.restored;
    });
  }

  Future<void> _delete(DriveBackupFile f) async {
    final l = L10n.of(context);
    if (!await confirm(context, l.driveDeleteConfirm(_date(f)))) return;
    if (!mounted) return;
    await _busy(l.deleting, () async {
      await drv.delete(f);
      await _refresh();
      return l.driveDeleted;
    });
  }

  Future<void> _deleteOld() async {
    final l = L10n.of(context);
    final old = (_files ?? const []).skip(1).toList();
    if (old.isEmpty) return;
    if (!await confirm(context, l.driveDeleteOldConfirm(old.length))) return;
    if (!mounted) return;
    await _busy(l.deleting, () async {
      for (var i = 0; i < old.length; i++) {
        _progress.value = i / old.length;
        await drv.delete(old[i]);
      }
      await _refresh();
      return l.driveDeleted;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return PopScope(
      canPop: _busyMsg == null,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l.driveBackup),
          actions: [
            if (drv.account.value != null)
              IconButton(
                tooltip: l.refresh,
                onPressed: _listing ? null : _refresh,
                icon: const Icon(Icons.refresh),
              ),
          ],
        ),
        body: Stack(
          children: [
            ValueListenableBuilder<GoogleSignInAccount?>(
              valueListenable: drv.account,
              builder: (context, user, _) => !drv.configured
                  ? _notConfigured()
                  : user == null
                  ? _signedOut()
                  : _signedIn(user),
            ),
            if (_busyMsg != null) _busyOverlay(),
          ],
        ),
      ),
    );
  }

  Widget _intro() {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    return Card(
      color: cs.secondaryContainer.withValues(alpha: 0.6),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline, color: cs.onSecondaryContainer),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                l.driveIntro(DriveBackup.folderName),
                style: TextStyle(color: cs.onSecondaryContainer),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _notConfigured() {
    final l = L10n.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        EmptyState(
          icon: Icons.cloud_off_outlined,
          title: l.driveNotConfiguredTitle,
          body: l.driveNotConfiguredBody,
        ),
      ],
    );
  }

  Widget _signedOut() {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const SizedBox(height: 24),
        Icon(Icons.cloud_upload_outlined, size: 72, color: cs.primary),
        const SizedBox(height: 12),
        Text(
          l.driveSignInTitle,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 16),
        _intro(),
        const SizedBox(height: 20),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
          onPressed: _signIn,
          icon: const Icon(Icons.login),
          label: Text(l.driveSignIn),
        ),
      ],
    );
  }

  Widget _signedIn(GoogleSignInAccount user) {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    final files = _files;
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundImage: user.photoUrl == null
                    ? null
                    : NetworkImage(user.photoUrl!),
                child: user.photoUrl == null
                    ? Text(
                        (user.displayName ?? user.email).characters.first
                            .toUpperCase(),
                      )
                    : null,
              ),
              title: Text(
                user.displayName ?? user.email,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                user.email,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: TextButton(
                onPressed: () async {
                  if (await confirm(context, l.driveSignOutConfirm)) {
                    await drv.signOut();
                  }
                },
                child: Text(l.driveSignOut),
              ),
            ),
          ),
          const SizedBox(height: 8),
          _intro(),
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
            onPressed: _backupNow,
            icon: const Icon(Icons.cloud_upload),
            label: Text(l.driveBackupNow),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: SectionHeader(
                  l.driveListTitle,
                  icon: Icons.folder_outlined,
                  padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
                ),
              ),
              if ((files?.length ?? 0) > 1)
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: cs.error),
                  onPressed: _deleteOld,
                  icon: const Icon(Icons.delete_sweep_outlined, size: 20),
                  label: Text(l.driveDeleteOld),
                ),
            ],
          ),
          if (files == null || (_listing && files.isEmpty))
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (files.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                l.driveEmpty,
                textAlign: TextAlign.center,
                style: TextStyle(color: cs.onSurfaceVariant),
              ),
            )
          else
            for (final (i, f) in files.indexed) _fileTile(f, latest: i == 0),
        ],
      ),
    );
  }

  Widget _fileTile(DriveBackupFile f, {required bool latest}) {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
        child: Row(
          children: [
            Icon(
              Icons.inventory_2_outlined,
              color: latest ? cs.primary : cs.onSurfaceVariant,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          _date(f),
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      if (latest) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: cs.primary,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            l.driveLatest,
                            style: TextStyle(
                              color: cs.onPrimary,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    formatBytes(f.bytes),
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: () => _restore(f),
              child: Text(l.driveRestore),
            ),
            IconButton(
              tooltip: l.delete,
              onPressed: () => _delete(f),
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ),
      ),
    );
  }

  Widget _busyOverlay() => Container(
    color: Colors.black45,
    alignment: Alignment.center,
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: SizedBox(
          width: 240,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_busyMsg ?? '', textAlign: TextAlign.center),
              const SizedBox(height: 16),
              ValueListenableBuilder<double?>(
                valueListenable: _progress,
                builder: (_, v, _) => Column(
                  children: [
                    LinearProgressIndicator(value: v),
                    if (v != null) ...[
                      const SizedBox(height: 6),
                      Text('${(v * 100).clamp(0, 100).round()}%'),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
