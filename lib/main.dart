import 'package:flutter/material.dart';

import 'app_settings.dart';
import 'data/db.dart';
import 'features/home_page.dart';
import 'l10n/app_localizations.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppDb.instance.open();
  await loadLocale();
  runApp(const HaitatsuNaviApp());
}

class HaitatsuNaviApp extends StatelessWidget {
  const HaitatsuNaviApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale?>(
      valueListenable: appLocale,
      builder: (context, locale, _) => MaterialApp(
        onGenerateTitle: (c) => L10n.of(c).appTitle,
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        locale: locale, // null = ikuti bahasa HP
        localizationsDelegates: L10n.localizationsDelegates,
        supportedLocales: L10n.supportedLocales,
        // Bahasa HP yang tidak didukung -> English.
        localeResolutionCallback: (device, supported) {
          for (final s in supported) {
            if (s.languageCode == device?.languageCode) return s;
          }
          return const Locale('en');
        },
        home: const HomePage(),
      ),
    );
  }
}
