import 'package:flutter/material.dart';

import 'data/db.dart';
import 'l10n/app_localizations.dart';
import 'theme.dart';

/// Bahasa aplikasi. null = ikuti bahasa HP.
final ValueNotifier<Locale?> appLocale = ValueNotifier(null);

const _localeKey = 'locale';

Future<void> loadLocale() async {
  final code = await AppDb.instance.getSetting(_localeKey);
  appLocale.value = (code == null || code.isEmpty) ? null : Locale(code);
}

Future<void> setLocale(String? code) async {
  await AppDb.instance.setSetting(_localeKey, code);
  appLocale.value = code == null ? null : Locale(code);
}

/// Tema: warna + mode terang/gelap.
typedef AppLook = ({AppPalette palette, ThemeMode mode});
final ValueNotifier<AppLook> appLook = ValueNotifier((
  palette: AppPalette.haitatsu,
  mode: ThemeMode.system,
));

const _paletteKey = 'palette';
const _modeKey = 'theme_mode';

/// Sekali saja setelah branding baru: ganti ke warna merek. Setelah itu
/// pilihan pengguna di Pengaturan tetap dihormati.
const _brandAppliedKey = 'brand_v1_applied';

Future<void> loadLook() async {
  final db = AppDb.instance;
  if (await db.getSetting(_brandAppliedKey) == null) {
    await db.setSetting(_brandAppliedKey, '1');
    await db.setSetting(_paletteKey, AppPalette.haitatsu.name);
  }
  final p = AppPalette.fromName(await db.getSetting(_paletteKey));
  final modeName = await db.getSetting(_modeKey);
  final m = ThemeMode.values.firstWhere(
    (m) => m.name == modeName,
    orElse: () => ThemeMode.system,
  );
  appLook.value = (palette: p, mode: m);
  photoAutoLight.value = await db.getSetting(_photoAutoLightKey) != '0';
}

/// Foto gelap (diambil dini hari) otomatis ditampilkan lebih terang.
/// File foto asli tidak diubah. Default nyala.
final ValueNotifier<bool> photoAutoLight = ValueNotifier(true);
const _photoAutoLightKey = 'photo_auto_light';

Future<void> setPhotoAutoLight(bool on) async {
  await AppDb.instance.setSetting(_photoAutoLightKey, on ? '1' : '0');
  photoAutoLight.value = on;
}

Future<void> setPalette(AppPalette p) async {
  await AppDb.instance.setSetting(_paletteKey, p.name);
  appLook.value = (palette: p, mode: appLook.value.mode);
}

Future<void> setThemeMode(ThemeMode m) async {
  await AppDb.instance.setSetting(_modeKey, m.name);
  appLook.value = (palette: appLook.value.palette, mode: m);
}

/// Nama bahasa ditulis dalam bahasanya sendiri.
const languageNames = {'id': 'Bahasa Indonesia', 'en': 'English', 'ja': '日本語'};

/// Kesalahan yang pesannya diterjemahkan di UI.
enum AppErrorCode { compress, notPmtiles, notBackup, mapList }

class AppError implements Exception {
  const AppError(this.code);
  final AppErrorCode code;
  @override
  String toString() => 'AppError($code)';
}

/// Pesan kesalahan yang bisa dibaca pengguna, dalam bahasa aktif.
String errorText(L10n l, Object e) {
  if (e is AppError) {
    return switch (e.code) {
      AppErrorCode.compress => l.errCompress,
      AppErrorCode.notPmtiles => l.errNotPmtiles,
      AppErrorCode.notBackup => l.errNotBackup,
      AppErrorCode.mapList => l.errMapList,
    };
  }
  final s = e.toString().replaceFirst('Exception: ', '');
  return l.errFailed(s);
}
