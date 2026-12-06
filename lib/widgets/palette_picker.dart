import 'package:flutter/material.dart';

import '../app_settings.dart';
import '../l10n/app_localizations.dart';
import '../theme.dart';

String paletteName(L10n l, AppPalette p) => switch (p) {
  AppPalette.haitatsu => l.paletteHaitatsu,
  AppPalette.ai => l.paletteAi,
  AppPalette.asayake => l.paletteAsayake,
  AppPalette.matcha => l.paletteMatcha,
  AppPalette.sumi => l.paletteSumi,
  AppPalette.sakura => l.paletteSakura,
};

/// Pilihan warna tema: 5 kolom sama lebar, lingkaran sejajar.
class PalettePicker extends StatelessWidget {
  const PalettePicker({super.key});

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    final showKanji = Localizations.localeOf(context).languageCode != 'ja';
    return ValueListenableBuilder<AppLook>(
      valueListenable: appLook,
      builder: (_, look, _) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final p in AppPalette.values)
              Expanded(
                child: Tooltip(
                  message: p == AppPalette.haitatsu
                      ? '${paletteName(l, p)} · ${l.recommended}'
                      : paletteName(l, p),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => setPalette(p),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        children: [
                          SizedBox(
                            width: 54,
                            height: 54,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  width: 54,
                                  height: 54,
                                  padding: const EdgeInsets.all(3),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: look.palette == p
                                          ? cs.onSurface
                                          : Colors.transparent,
                                      width: 2.5,
                                    ),
                                  ),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [
                                          p.seed,
                                          p.accent ??
                                              Color.lerp(
                                                p.seed,
                                                Colors.white,
                                                0.45,
                                              )!,
                                        ],
                                      ),
                                    ),
                                    child: look.palette == p
                                        ? const Icon(
                                            Icons.check,
                                            color: Colors.white,
                                          )
                                        : null,
                                  ),
                                ),
                                if (p == AppPalette.ai)
                                  Positioned(
                                    right: -2,
                                    top: -2,
                                    child: Container(
                                      padding: const EdgeInsets.all(2),
                                      decoration: BoxDecoration(
                                        color: arrivalColor,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: cs.surfaceContainerLow,
                                          width: 2,
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.star_rounded,
                                        size: 12,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            paletteName(l, p),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: look.palette == p
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                          if (showKanji)
                            Text(
                              p.kanji,
                              maxLines: 1,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
