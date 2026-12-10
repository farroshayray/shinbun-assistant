import 'dart:io';

import 'package:flutter/material.dart';

import '../app_settings.dart';
import '../data/db.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';
import '../theme.dart';
import '../services/geo.dart';
import '../services/location_service.dart';
import '../services/photo_light.dart';

/// Warna teks yang terbaca di atas [bg] (hitam di warna terang, putih di gelap).
Color onColor(Color bg) =>
    bg.computeLuminance() > 0.45 ? Colors.black87 : Colors.white;

String stopTitle(L10n l, Stop s) => s.titleOr(
  s.isBuilding ? l.buildingFallback(s.seq) : l.houseFallback(s.seq),
);

String unitTitle(L10n l, Unit u, int index) =>
    u.titleOr(l.roomFallback(index + 1));

String locationIssueText(L10n l, LocationIssue issue) => switch (issue) {
  LocationIssue.serviceOff => l.errLocationOff,
  LocationIssue.denied => l.errLocationDenied,
};

/// Jumlah lebih dari 1 dibuat mencolok (lencana kuning, angka hitam tebal)
/// agar pengantar sadar harus memasukkan lebih dari satu.
class QtyBadge extends StatelessWidget {
  const QtyBadge(this.qty, {super.key, this.fontSize = 13});
  final int qty;
  final double fontSize;

  static const color = Color(0xFFFFD54F);

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('qty-badge'),
    margin: const EdgeInsets.only(left: 5),
    padding: EdgeInsets.symmetric(horizontal: fontSize * 0.42, vertical: 0),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(fontSize * 0.6),
      border: Border.all(color: Colors.black87, width: 1.2),
    ),
    child: Text(
      '×$qty',
      style: TextStyle(
        color: Colors.black,
        fontSize: fontSize * 1.12,
        fontWeight: FontWeight.w900,
        height: 1.25,
      ),
    ),
  );
}

/// Chip daftar koran: "読売 ×1". Jumlah > 1 disorot ([QtyBadge]) kecuali
/// [highlight] = false (mis. total muatan).
class PaperChips extends StatelessWidget {
  const PaperChips({
    super.key,
    required this.papers,
    required this.types,
    this.big = false,
    this.highlight = true,
  });
  final Map<int, int> papers;
  final List<NewspaperType> types;
  final bool big, highlight;

  @override
  Widget build(BuildContext context) {
    final byId = {for (final t in types) t.id: t};
    final entries = papers.entries.where((e) => e.value > 0).toList();
    if (entries.isEmpty) {
      return Text(
        L10n.of(context).noPapers,
        style: TextStyle(color: Theme.of(context).colorScheme.outline),
      );
    }
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final e in entries)
          PaperChip(
            name: byId[e.key]?.name ?? '?',
            romaji: byId[e.key]?.romaji ?? '',
            color: Color(byId[e.key]?.color ?? 0xFF607D8B),
            qty: e.value,
            big: big,
            highlight: highlight,
          ),
      ],
    );
  }
}

/// Nama koran (kanji) dengan romaji kecil tepat di bawahnya, rata tengah.
/// Romaji kosong → hanya kanji.
class PaperName extends StatelessWidget {
  const PaperName(
    this.name, {
    super.key,
    this.romaji = '',
    required this.style,
    this.romajiColor,
  });
  final String name;
  final String romaji;
  final TextStyle style;

  /// Warna romaji (default: warna teks kanji, sedikit pudar).
  final Color? romajiColor;

  @override
  Widget build(BuildContext context) {
    final size = style.fontSize ?? 14;
    final base = style.color ?? DefaultTextStyle.of(context).style.color;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(name, style: style.copyWith(height: romaji.isEmpty ? null : 1.1)),
        if (romaji.isNotEmpty)
          Text(
            romaji,
            maxLines: 1,
            style: TextStyle(
              color: romajiColor ?? base?.withValues(alpha: 0.8),
              fontSize: (size * 0.5).clamp(8.5, 12).toDouble(),
              fontWeight: FontWeight.w600,
              height: 1.0,
              letterSpacing: 0.2,
              decoration: style.decoration,
            ),
          ),
      ],
    );
  }
}

class PaperChip extends StatelessWidget {
  const PaperChip({
    super.key,
    required this.name,
    required this.color,
    this.romaji = '',
    this.qty,
    this.big = false,
    this.highlight = true,
  });
  final String name;
  final String romaji;
  final Color color;
  final int? qty;
  final bool big, highlight;

  @override
  Widget build(BuildContext context) {
    final fg = onColor(color);
    final style = TextStyle(
      color: fg,
      fontWeight: FontWeight.bold,
      fontSize: big ? 20 : 13,
    );
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: big ? 14 : 9,
        vertical: big ? 6 : 3,
      ),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(big ? 16 : 12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PaperName(name, romaji: romaji, style: style),
          if (qty != null && qty! > 1 && highlight)
            QtyBadge(qty!, fontSize: style.fontSize!)
          else if (qty != null)
            Text(
              ' ×$qty',
              style: style.copyWith(color: fg.withValues(alpha: 0.85)),
            ),
        ],
      ),
    );
  }
}

/// Gambar dari path relatif folder aplikasi.
class LocalImage extends StatelessWidget {
  const LocalImage(
    this.rel, {
    super.key,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
  });
  final String rel;
  final BoxFit fit;
  final double? width, height;

  @override
  Widget build(BuildContext context) => Image.file(
    File(AppDb.instance.abs(rel)),
    fit: fit,
    width: width,
    height: height,
    errorBuilder: (_, _, _) => HousePlaceholder(width: width, height: height),
  );
}

/// Foto rumah: foto gelap otomatis ditampilkan lebih terang (lihat
/// [PhotoLight]); kecerahan pilihan pengguna ([StopPhoto.light]) dipakai
/// bila ada. [light] menimpa keduanya (pratinjau slider).
class PhotoImage extends StatefulWidget {
  const PhotoImage(
    this.photo, {
    super.key,
    this.thumb = false,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.light,
  });
  final StopPhoto photo;
  final bool thumb;
  final BoxFit fit;
  final double? width, height;
  final double? light;

  @override
  State<PhotoImage> createState() => _PhotoImageState();
}

class _PhotoImageState extends State<PhotoImage> {
  double? _luma;

  @override
  void initState() {
    super.initState();
    _measure();
  }

  @override
  void didUpdateWidget(PhotoImage old) {
    super.didUpdateWidget(old);
    if (old.photo.path != widget.photo.path) {
      _luma = null;
      _measure();
    }
  }

  void _measure() {
    final ph = widget.photo;
    _luma = ph.luma ?? PhotoLight.cached(ph.path);
    if (_luma != null) return;
    PhotoLight.ensureLuma(ph).then((l) {
      if (mounted && l != null) setState(() => _luma = l);
    });
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: photoAutoLight,
    builder: (context, auto, _) {
      final gain =
          widget.light ??
          PhotoLight.gainFor(widget.photo, auto: auto, luma: _luma);
      final img = LocalImage(
        widget.thumb ? widget.photo.thumb : widget.photo.path,
        fit: widget.fit,
        width: widget.width,
        height: widget.height,
      );
      if ((gain - 1).abs() < 0.01) return img;
      return ColorFiltered(
        colorFilter: ColorFilter.matrix(PhotoLight.matrix(gain)),
        child: img,
      );
    },
  );
}

class HousePlaceholder extends StatelessWidget {
  const HousePlaceholder({super.key, this.width, this.height});
  final double? width, height;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: width,
      height: height,
      color: cs.surfaceContainerHighest,
      child: Icon(Icons.home_outlined, color: cs.outline),
    );
  }
}

/// Lencana sisi kiri/kanan.
class SideBadge extends StatelessWidget {
  const SideBadge(this.side, {super.key, this.big = false, this.fontSize});
  final Side? side;
  final bool big;

  /// Ukuran teks khusus (menimpa [big]), mis. 18 di atas foto antar.
  final double? fontSize;

  static const leftColor = Color(0xFF7B1FA2);
  static const rightColor = Color(0xFF00796B);

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final fs = fontSize ?? (big ? 28.0 : 12.0);
    if (side == null) {
      return Text(
        '?',
        style: TextStyle(
          fontSize: fs + 2,
          color: Theme.of(context).colorScheme.outline,
        ),
      );
    }
    final left = side == Side.left;
    final color = left ? leftColor : rightColor;
    final icon = Icon(
      left ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded,
      color: Colors.white,
      size: fs * 1.2,
    );
    return Container(
      padding: EdgeInsets.symmetric(horizontal: fs * 0.55, vertical: fs * 0.2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(fs * 0.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (left) icon,
          if (left) SizedBox(width: fs * 0.15),
          Text(
            left ? l.sideLeft : l.sideRight,
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              fontSize: fs,
            ),
          ),
          if (!left) SizedBox(width: fs * 0.15),
          if (!left) icon,
        ],
      ),
    );
  }
}

/// Tampilan kosong dengan ikon besar.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.body,
  });
  final IconData icon;
  final String title;
  final String? body;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: cs.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 44, color: cs.onPrimaryContainer),
            ),
            const SizedBox(height: 16),
            Text(title, style: tt.titleMedium, textAlign: TextAlign.center),
            if (body != null) ...[
              const SizedBox(height: 8),
              Text(
                body!,
                textAlign: TextAlign.center,
                style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Judul bagian kecil berwarna.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.text, {super.key, this.icon, this.padding});
  final String text;
  final IconData? icon;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: padding ?? const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: cs.primary),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: cs.primary,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Teks keterangan kecil yang sopan di mode terang & gelap.
class HintText extends StatelessWidget {
  const HintText(this.text, {super.key, this.padding});
  final String text;
  final EdgeInsets? padding;
  @override
  Widget build(BuildContext context) => Padding(
    padding: padding ?? EdgeInsets.zero,
    child: Text(
      text,
      style: TextStyle(
        fontSize: 12,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );
}

Future<bool> confirm(BuildContext context, String msg) async {
  final l = L10n.of(context);
  return await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          content: Text(msg),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(l.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(l.yes),
            ),
          ],
        ),
      ) ??
      false;
}

Future<String?> promptText(
  BuildContext context,
  String title, {
  String initial = '',
  String hint = '',
}) {
  final l = L10n.of(context);
  final ctrl = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        decoration: InputDecoration(hintText: hint),
        onSubmitted: (v) => Navigator.pop(c, v.trim()),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: Text(l.cancel)),
        FilledButton(
          onPressed: () => Navigator.pop(c, ctrl.text.trim()),
          child: Text(l.save),
        ),
      ],
    ),
  );
}

void toast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}

/// Logo aplikasi: pesawat kertas berisi koran + pin lokasi, di atas kartu
/// krem membulat (terlihat jelas di mode terang maupun gelap).
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 36});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    padding: EdgeInsets.all(size * 0.13),
    decoration: BoxDecoration(
      color: brandCream,
      borderRadius: BorderRadius.circular(size * 0.24),
      border: Border.all(
        color: Theme.of(context).colorScheme.outlineVariant,
        width: size > 60 ? 1.5 : 1,
      ),
    ),
    child: Image.asset(
      'assets/branding/logo_mark.png',
      filterQuality: FilterQuality.medium,
    ),
  );
}

/// Catatan singkat di kartu rumah: ikon kecil + teks miring, maks. 2 baris.
class NoteLine extends StatelessWidget {
  const NoteLine(this.note, {super.key, this.maxLines = 2});
  final String note;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final text = note.trim();
    if (text.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(
              Icons.sticky_note_2_outlined,
              size: 14,
              color: cs.tertiary,
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              text,
              maxLines: maxLines,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.25,
                fontStyle: FontStyle.italic,
                color: cs.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
