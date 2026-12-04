import 'package:flutter/material.dart';

import 'data/db.dart';
import 'l10n/app_localizations.dart';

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

/// Nama bahasa ditulis dalam bahasanya sendiri.
const languageNames = {
  'id': 'Bahasa Indonesia',
  'en': 'English',
  'ja': '日本語',
};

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
