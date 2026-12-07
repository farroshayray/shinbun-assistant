import 'package:flutter/material.dart';

import '../data/models.dart';
import '../widgets/common.dart';

/// Foto rumah besar di layar antar, dengan info yang menumpuk di atasnya:
/// atas = nomor, judul, catatan, tombol edit; bawah = sisi KIRI/KANAN,
/// arah + jarak, koran. Gradasi gelap di atas & bawah menjaga teks tetap
/// terbaca di foto terang maupun gelap. Geser = foto lain, ketuk = layar
/// penuh.
class DeliverPhotoHero extends StatefulWidget {
  const DeliverPhotoHero({
    super.key,
    required this.photos,
    required this.badge,
    required this.title,
    this.subtitle = '',
    this.note = '',
    this.pills = const [],
    this.arrived = false,
    this.arrivedColor = const Color(0xFF2E7D32),
    required this.side,
    required this.distance,
    required this.bottom,
    required this.onEdit,
    required this.onOpenPhoto,
    this.editTooltip,
  });

  final List<StopPhoto> photos;
  final Widget badge;
  final String title, subtitle, note;

  /// Label kecil di bawah judul (sudah sampai, wilayah, cara antar gedung).
  final List<Widget> pills;
  final bool arrived;
  final Color arrivedColor;
  final Widget side, distance, bottom;
  final VoidCallback onEdit;
  final ValueChanged<int> onOpenPhoto;
  final String? editTooltip;

  /// Di bawah tinggi ini: catatan disembunyikan, judul lebih kecil.
  static const compactHeight = 300.0;

  @override
  State<DeliverPhotoHero> createState() => _DeliverPhotoHeroState();
}

const _shadow = [
  Shadow(color: Colors.black87, blurRadius: 6),
  Shadow(color: Colors.black54, blurRadius: 2),
];

class _DeliverPhotoHeroState extends State<DeliverPhotoHero> {
  final _pages = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Widget _gradient({required bool top}) => IgnorePointer(
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: top ? Alignment.topCenter : Alignment.bottomCenter,
          end: top ? Alignment.bottomCenter : Alignment.topCenter,
          colors: [
            Colors.black.withValues(alpha: 0.72),
            Colors.black.withValues(alpha: 0.35),
            Colors.transparent,
          ],
          stops: const [0, 0.55, 1],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final n = w.photos.length;
    return LayoutBuilder(
      builder: (context, c) {
        final compact = c.maxHeight < DeliverPhotoHero.compactHeight;
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: w.arrived
                ? Border.all(color: w.arrivedColor, width: 4)
                : null,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(w.arrived ? 16 : 20),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // ---- Foto ----
                if (n == 0)
                  const HousePlaceholder()
                else
                  PageView.builder(
                    controller: _pages,
                    itemCount: n,
                    onPageChanged: (i) => setState(() => _page = i),
                    itemBuilder: (_, i) => GestureDetector(
                      onTap: () => w.onOpenPhoto(i),
                      child: PhotoImage(
                        w.photos[i],
                        fit: BoxFit.cover,
                        width: double.infinity,
                        height: double.infinity,
                      ),
                    ),
                  ),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: c.maxHeight * (compact ? 0.5 : 0.42),
                  child: _gradient(top: true),
                ),
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  height: c.maxHeight * (compact ? 0.6 : 0.5),
                  child: _gradient(top: false),
                ),

                // ---- Atas: nomor, judul, catatan, edit ----
                Positioned(
                  top: 10,
                  left: 10,
                  right: 8,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          w.badge,
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  w.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: compact ? 20 : 24,
                                    fontWeight: FontWeight.w900,
                                    height: 1.15,
                                    shadows: _shadow,
                                  ),
                                ),
                                if (!compact && w.subtitle.isNotEmpty)
                                  Text(
                                    w.subtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      shadows: _shadow,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Material(
                            color: Colors.black.withValues(alpha: 0.45),
                            shape: const CircleBorder(),
                            child: IconButton(
                              key: const ValueKey('deliver-edit'),
                              tooltip: w.editTooltip,
                              visualDensity: VisualDensity.compact,
                              onPressed: w.onEdit,
                              icon: const Icon(
                                Icons.edit_outlined,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (w.pills.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Wrap(spacing: 6, runSpacing: 4, children: w.pills),
                      ],
                      if (!compact && w.note.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.sticky_note_2_outlined,
                                size: 16,
                                color: Colors.white,
                                shadows: _shadow,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  w.note,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    shadows: _shadow,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),

                // ---- Penanda jumlah foto ----
                if (n > 1)
                  Positioned(
                    right: 12,
                    top: c.maxHeight * 0.5 - 4,
                    child: IgnorePointer(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var i = 0; i < n; i++)
                            Container(
                              margin: const EdgeInsets.symmetric(vertical: 2),
                              width: 7,
                              height: i == _page ? 16 : 7,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(
                                  alpha: i == _page ? 0.95 : 0.55,
                                ),
                                borderRadius: BorderRadius.circular(4),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Colors.black45,
                                    blurRadius: 3,
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),

                // ---- Bawah: sisi, arah + jarak, koran ----
                Positioned(
                  left: 10,
                  right: 10,
                  bottom: 10,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(child: w.side),
                          const SizedBox(width: 8),
                          w.distance,
                        ],
                      ),
                      const SizedBox(height: 8),
                      w.bottom,
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Pil kecil di atas foto (latar solid supaya terbaca).
class HeroPill extends StatelessWidget {
  const HeroPill({
    super.key,
    required this.icon,
    required this.text,
    required this.color,
    this.fg = Colors.white,
  });
  final IconData icon;
  final String text;
  final Color color, fg;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: fg),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: fg,
              fontWeight: FontWeight.w800,
              fontSize: 13,
            ),
          ),
        ),
      ],
    ),
  );
}
