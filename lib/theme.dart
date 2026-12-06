import 'package:flutter/material.dart';

/// Pilihan warna tema bergaya warna tradisional Jepang.
enum AppPalette {
  /// Warna merek dari logo: navy + aksen emas (default).
  haitatsu(brandNavy, DynamicSchemeVariant.fidelity, '配達', accent: brandGold),
  ai(Color(0xFF1F4E79), DynamicSchemeVariant.fidelity, '藍'), // 藍 indigo
  asayake(Color(0xFFE2683C), DynamicSchemeVariant.fidelity, '朝焼け'), // 朝焼け fajar
  matcha(Color(0xFF5B8C3A), DynamicSchemeVariant.fidelity, '抹茶'), // 抹茶
  sumi(Color(0xFF3A3F44), DynamicSchemeVariant.neutral, '墨'), // 墨 arang
  sakura(Color(0xFFC85A7C), DynamicSchemeVariant.fidelity, '桜'); // 桜

  const AppPalette(this.seed, this.variant, this.kanji, {this.accent});
  final Color seed;
  final DynamicSchemeVariant variant;

  /// Warna kedua (aksen/tertiary). null = dari skema otomatis.
  final Color? accent;

  /// Nama Jepang, ditampilkan kecil di bawah nama bila bahasa bukan Jepang.
  final String kanji;

  static AppPalette fromName(String? n) =>
      AppPalette.values.firstWhere((p) => p.name == n, orElse: () => haitatsu);
}

/// Warna merek (diambil dari logo).
const brandNavy = Color(0xFF213456);
const brandGold = Color(0xFFCD9959);
const brandOrange = Color(0xFFC7774E);
const brandCream = Color(0xFFF9F9F4);

/// Aksen "朝焼け" untuk momen penting (mis. sudah sampai di rumah).
const arrivalColor = Color(0xFFF08A3E);

/// Latar kertas washi: putih hangat yang tidak silau di luar ruangan.
const _washi = Color(0xFFFAF8F3);
const _sumiNight = Color(0xFF121417);

ThemeData buildTheme(AppPalette palette, Brightness brightness) {
  final dark = brightness == Brightness.dark;
  var scheme = ColorScheme.fromSeed(
    seedColor: palette.seed,
    brightness: brightness,
    dynamicSchemeVariant: palette.variant,
  );
  // Aksen merek (emas) sebagai warna tertiary.
  if (palette.accent != null) {
    final acc = ColorScheme.fromSeed(
      seedColor: palette.accent!,
      brightness: brightness,
      dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
    );
    scheme = scheme.copyWith(
      tertiary: acc.primary,
      onTertiary: acc.onPrimary,
      tertiaryContainer: acc.primaryContainer,
      onTertiaryContainer: acc.onPrimaryContainer,
    );
  }
  // Permukaan bernuansa kertas (terang) / tinta (gelap), sedikit diwarnai tema.
  final base = dark ? _sumiNight : _washi;
  Color tint(double a) =>
      Color.alphaBlend(scheme.primary.withValues(alpha: a), base);
  scheme = scheme.copyWith(
    surface: base,
    surfaceContainerLowest: base,
    surfaceContainerLow: tint(dark ? 0.05 : 0.025),
    surfaceContainer: tint(dark ? 0.08 : 0.045),
    surfaceContainerHigh: tint(dark ? 0.11 : 0.07),
    surfaceContainerHighest: tint(dark ? 0.15 : 0.10),
  );

  final radius = BorderRadius.circular(18);
  final textTheme = ThemeData(brightness: brightness).textTheme.apply(
    bodyColor: scheme.onSurface,
    displayColor: scheme.onSurface,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    textTheme: textTheme.copyWith(
      titleLarge: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      titleMedium: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
    ),
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0.5,
      titleTextStyle: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w800,
        color: scheme.onSurface,
        letterSpacing: 0.2,
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 50),
        side: BorderSide(color: scheme.outlineVariant),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerHigh,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: scheme.primary, width: 2),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: scheme.primary,
      foregroundColor: scheme.onPrimary,
      shape: RoundedRectangleBorder(borderRadius: radius),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surfaceContainerLow,
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    dividerTheme: DividerThemeData(
      color: scheme.outlineVariant.withValues(alpha: 0.5),
    ),
    listTileTheme: const ListTileThemeData(
      contentPadding: EdgeInsets.symmetric(horizontal: 16),
    ),
  );
}

/// Warna kartu sapaan: tegas di mode terang, dalam & redup di mode gelap
/// supaya tidak silau saat subuh. Mengembalikan (warna awal, akhir, teks).
(Color, Color, Color) headerColors(ColorScheme cs) {
  final dark = cs.brightness == Brightness.dark;
  var start = dark ? cs.primaryContainer : cs.primary;
  if (dark) {
    final h = HSLColor.fromColor(start);
    if (h.lightness > 0.30) start = h.withLightness(0.30).toColor();
  }
  final hsl = HSLColor.fromColor(start);
  final end = hsl
      .withHue((hsl.hue + 6) % 360)
      .withLightness((hsl.lightness + (dark ? -0.06 : 0.12)).clamp(0.0, 1.0))
      .toColor();
  // Mode gelap: teks terang bernuansa warna tema (kontras tinggi di latar gelap).
  return (
    start,
    end,
    dark ? Color.lerp(cs.primary, Colors.white, 0.55)! : cs.onPrimary,
  );
}
