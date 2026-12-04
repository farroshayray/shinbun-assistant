import 'dart:async';
import 'dart:io';

import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'backup_service.dart';
import 'drive_config.dart';

/// Satu file backup di Google Drive.
class DriveBackupFile {
  const DriveBackupFile({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.bytes,
  });
  final String id;
  final String name;
  final DateTime createdAt;
  final int bytes;
}

/// Backup ke Google Drive milik pengguna.
///
/// Memakai izin `drive.file`: aplikasi HANYA bisa melihat file yang ia buat
/// sendiri (folder "Haitatsu Navi Backup"), bukan file lain di Drive.
class DriveBackup {
  DriveBackup._();
  static final DriveBackup instance = DriveBackup._();

  static const folderName = 'Haitatsu Navi Backup';
  static const _folderMime = 'application/vnd.google-apps.folder';
  static const _scopes = [drive.DriveApi.driveFileScope];

  /// Akun yang sedang masuk (null = belum login).
  final ValueNotifier<GoogleSignInAccount?> account = ValueNotifier(null);

  /// Login Google sudah dikonfigurasi (Client ID diisi)?
  bool get configured => googleWebClientId.isNotEmpty;

  Future<void>? _init;

  /// Siapkan Google Sign-In dan coba masuk diam-diam (akun terakhir).
  Future<void> init() => _init ??= _doInit().catchError((Object e) {
    _init = null; // boleh dicoba lagi
    throw e;
  });

  Future<void> _doInit() async {
    if (!configured) return;
    final g = GoogleSignIn.instance;
    await g.initialize(serverClientId: googleWebClientId);
    g.authenticationEvents.listen((e) {
      account.value = switch (e) {
        GoogleSignInAuthenticationEventSignIn() => e.user,
        GoogleSignInAuthenticationEventSignOut() => null,
      };
    }, onError: (_) {});
    try {
      final r = g.attemptLightweightAuthentication();
      if (r != null) account.value = await r;
    } catch (_) {}
  }

  /// Masuk dengan akun Google (dari tombol) dan minta izin Drive.
  Future<GoogleSignInAccount> signIn() async {
    await init();
    final user = await GoogleSignIn.instance.authenticate(scopeHint: _scopes);
    account.value = user;
    await user.authorizationClient.authorizeScopes(_scopes);
    return user;
  }

  Future<void> signOut() async {
    await init();
    await GoogleSignIn.instance.signOut();
    account.value = null;
  }

  /// Klien Drive API dengan token terbaru. Bila izin belum ada, minta izin
  /// (hanya dari aksi pengguna, mis. tombol).
  Future<drive.DriveApi> _api() async {
    final user = account.value;
    if (user == null) throw StateError('not signed in');
    final c = user.authorizationClient;
    final authz =
        await c.authorizationForScopes(_scopes) ??
        await c.authorizeScopes(_scopes);
    return drive.DriveApi(authz.authClient(scopes: _scopes));
  }

  String? _folderId;

  /// Folder backup di Drive (dibuat bila belum ada).
  Future<String> _folder(drive.DriveApi api) async {
    if (_folderId != null) return _folderId!;
    final found = await api.files.list(
      q: "mimeType='$_folderMime' and name='$folderName' and trashed=false",
      spaces: 'drive',
      $fields: 'files(id)',
    );
    final existing = found.files ?? const [];
    if (existing.isNotEmpty) return _folderId = existing.first.id!;
    final created = await api.files.create(
      drive.File()
        ..name = folderName
        ..mimeType = _folderMime,
      $fields: 'id',
    );
    return _folderId = created.id!;
  }

  /// Semua backup di Drive, terbaru dulu.
  Future<List<DriveBackupFile>> list() async {
    final api = await _api();
    final folder = await _folder(api);
    final out = <DriveBackupFile>[];
    String? page;
    do {
      final r = await api.files.list(
        q: "'$folder' in parents and trashed=false",
        orderBy: 'createdTime desc',
        spaces: 'drive',
        pageToken: page,
        $fields: 'nextPageToken, files(id, name, size, createdTime)',
      );
      for (final f in r.files ?? const <drive.File>[]) {
        out.add(
          DriveBackupFile(
            id: f.id!,
            name: f.name ?? '',
            createdAt: (f.createdTime ?? DateTime.now()).toLocal(),
            bytes: int.tryParse(f.size ?? '') ?? 0,
          ),
        );
      }
      page = r.nextPageToken;
    } while (page != null);
    return out;
  }

  /// Buat backup baru dan unggah ke Drive. [onProgress] 0..1.
  Future<DriveBackupFile> upload({void Function(double)? onProgress}) async {
    final zip = await BackupService.buildZip();
    try {
      final api = await _api();
      final folder = await _folder(api);
      final length = await zip.length();
      var sent = 0;
      final stream = zip.openRead().map((chunk) {
        sent += chunk.length;
        onProgress?.call(length == 0 ? 1 : sent / length);
        return chunk;
      });
      final f = await api.files.create(
        drive.File()
          ..name = p.basename(zip.path)
          ..parents = [folder]
          ..mimeType = 'application/zip',
        uploadMedia: drive.Media(
          stream,
          length,
          contentType: 'application/zip',
        ),
        uploadOptions: drive.ResumableUploadOptions(),
        $fields: 'id, name, size, createdTime',
      );
      return DriveBackupFile(
        id: f.id!,
        name: f.name ?? '',
        createdAt: (f.createdTime ?? DateTime.now()).toLocal(),
        bytes: int.tryParse(f.size ?? '') ?? length,
      );
    } finally {
      if (await zip.exists()) await zip.delete();
    }
  }

  /// Unduh backup lalu pulihkan semua data & pengaturan darinya.
  Future<void> restore(
    DriveBackupFile file, {
    void Function(double)? onProgress,
  }) async {
    final api = await _api();
    final media =
        await api.files.get(
              file.id,
              downloadOptions: drive.DownloadOptions.fullMedia,
            )
            as drive.Media;
    final tmp = await getTemporaryDirectory();
    final out = File(p.join(tmp.path, 'drive-restore.zip'));
    final sink = out.openWrite();
    final total = media.length ?? file.bytes;
    var got = 0;
    try {
      await for (final chunk in media.stream) {
        sink.add(chunk);
        got += chunk.length;
        if (total > 0) onProgress?.call(got / total);
      }
    } finally {
      await sink.close();
    }
    try {
      await BackupService.restoreZip(out);
    } finally {
      if (await out.exists()) await out.delete();
    }
  }

  Future<void> delete(DriveBackupFile file) async {
    final api = await _api();
    await api.files.delete(file.id);
  }
}
