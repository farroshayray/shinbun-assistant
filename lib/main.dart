import 'dart:async';

import 'package:flutter/material.dart';

import 'app_settings.dart';
import 'data/db.dart';
import 'features/shell_page.dart';
import 'l10n/app_localizations.dart';
import 'services/drive_backup.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppDb.instance.open();
  await loadLocale();
  await loadLook();
  runApp(const HaitatsuNaviApp());
  // Masuk Google diam-diam (akun terakhir) agar status backup Drive siap.
  unawaited(DriveBackup.instance.init().catchError((Object _) {}));
}

class HaitatsuNaviApp extends StatelessWidget {
  const HaitatsuNaviApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([appLocale, appLook]),
      builder: (context, _) => MaterialApp(
        onGenerateTitle: (c) => L10n.of(c).appTitle,
        debugShowCheckedModeBanner: false,
        theme: buildTheme(appLook.value.palette, Brightness.light),
        darkTheme: buildTheme(appLook.value.palette, Brightness.dark),
        themeMode: appLook.value.mode,
        locale: appLocale.value, // null = ikuti bahasa HP
        localizationsDelegates: L10n.localizationsDelegates,
        supportedLocales: L10n.supportedLocales,
        // Bahasa HP yang tidak didukung -> English.
        localeResolutionCallback: (device, supported) {
          for (final s in supported) {
            if (s.languageCode == device?.languageCode) return s;
          }
          return const Locale('en');
        },
        home: const ShellPage(),
      ),
    );
  }
}
