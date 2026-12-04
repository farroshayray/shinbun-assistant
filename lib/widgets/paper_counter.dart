import 'package:flutter/material.dart';

import '../data/models.dart';
import 'common.dart';

/// Kartu koran: ketuk untuk +1, tombol − untuk mengurangi.
class PaperCounter extends StatelessWidget {
  const PaperCounter({
    super.key,
    required this.type,
    required this.qty,
    required this.onChanged,
  });
  final NewspaperType type;
  final int qty;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = Color(type.color);
    final on = qty > 0;
    final fg = on ? onColor(color) : cs.onSurface;
    return Material(
      color: on ? color : cs.surfaceContainerHigh,
      shape: StadiumBorder(
        side: BorderSide(color: on ? color : color.withValues(alpha: 0.6)),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: () => onChanged(qty + 1),
        child: Padding(
          padding: EdgeInsets.fromLTRB(14, 6, on ? 4 : 14, 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!on)
                Container(
                  width: 10,
                  height: 10,
                  margin: const EdgeInsets.only(right: 8),
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
              PaperName(
                type.name,
                romaji: type.romaji,
                style: TextStyle(
                  color: fg,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
              if (on) ...[
                Text(
                  '  ×$qty',
                  style: TextStyle(
                    color: fg,
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  iconSize: 20,
                  color: fg,
                  onPressed: () => onChanged(qty - 1),
                  icon: const Icon(Icons.remove_circle_outline),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
