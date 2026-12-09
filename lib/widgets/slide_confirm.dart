import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Tombol "geser untuk konfirmasi": jempol bulat ditarik ke kanan sampai
/// ujung. Ketukan saja (mis. tetesan hujan di layar) tidak melakukan apa-apa;
/// jempol hanya bergoyang dan [onHint] dipanggil (mis. tampilkan petunjuk).
class SlideToConfirm extends StatefulWidget {
  const SlideToConfirm({
    super.key,
    required this.label,
    required this.onConfirmed,
    this.onHint,
    this.icon = Icons.check_rounded,
    this.height = 56,
  });

  final String label;
  final VoidCallback onConfirmed;
  final VoidCallback? onHint;
  final IconData icon;
  final double height;

  /// Bagian jalur yang harus dilewati agar terkonfirmasi.
  static const threshold = 0.8;

  @override
  State<SlideToConfirm> createState() => _SlideToConfirmState();
}

class _SlideToConfirmState extends State<SlideToConfirm>
    with TickerProviderStateMixin {
  /// Posisi jempol 0..1 (0 = kiri, 1 = ujung kanan).
  late final _pos = AnimationController(vsync: this);
  late final _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  bool _dragging = false;

  /// Sedang menjalankan konfirmasi (abaikan geser baru sampai selesai).
  bool _confirming = false;

  @override
  void dispose() {
    _pos.dispose();
    _shake.dispose();
    super.dispose();
  }

  void _back() => _pos.animateTo(
    0,
    duration: const Duration(milliseconds: 260),
    curve: Curves.easeOutCubic,
  );

  void _end(double travel) {
    if (!_dragging) return;
    _dragging = false;
    if (_pos.value >= SlideToConfirm.threshold) {
      _confirming = true;
      HapticFeedback.mediumImpact();
      _pos
          .animateTo(
            1,
            duration: const Duration(milliseconds: 90),
            curve: Curves.easeOut,
          )
          .whenComplete(() {
            widget.onConfirmed();
            _confirming = false;
            if (mounted) _back();
          });
    } else {
      _back();
    }
  }

  void _tap() {
    if (_dragging || _confirming) return;
    HapticFeedback.selectionClick();
    _shake.forward(from: 0);
    widget.onHint?.call();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final h = widget.height;
    const pad = 4.0;
    final thumb = h - pad * 2;
    return LayoutBuilder(
      builder: (context, c) {
        final travel = math.max(1.0, c.maxWidth - thumb - pad * 2);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _tap,
          onHorizontalDragStart: (_) {
            if (_confirming) return;
            _pos.stop();
            _dragging = true;
          },
          onHorizontalDragUpdate: (d) {
            if (!_dragging) return;
            _pos.value = (_pos.value + d.delta.dx / travel).clamp(0.0, 1.0);
          },
          onHorizontalDragEnd: (_) => _end(travel),
          onHorizontalDragCancel: () => _end(travel),
          child: AnimatedBuilder(
            animation: Listenable.merge([_pos, _shake]),
            builder: (context, _) {
              final p = _pos.value;
              final shake =
                  math.sin(_shake.value * math.pi * 4) *
                  (1 - _shake.value) *
                  10;
              final ready = p >= SlideToConfirm.threshold;
              return Container(
                height: h,
                decoration: BoxDecoration(
                  color: cs.primary,
                  borderRadius: BorderRadius.circular(h / 2),
                ),
                child: Stack(
                  children: [
                    // Jejak yang sudah digeser.
                    Positioned(
                      left: 0,
                      top: 0,
                      bottom: 0,
                      width: thumb + pad * 2 + p * travel,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: cs.onPrimary.withValues(
                            alpha: ready ? 0.32 : 0.16,
                          ),
                          borderRadius: BorderRadius.circular(h / 2),
                        ),
                      ),
                    ),
                    // Label di tengah, memudar saat digeser.
                    Positioned.fill(
                      left: thumb + pad * 2,
                      right: 12,
                      child: Opacity(
                        opacity: (1 - p * 1.6).clamp(0.0, 1.0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  widget.label,
                                  maxLines: 1,
                                  style: TextStyle(
                                    color: cs.onPrimary,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(
                              Icons.keyboard_double_arrow_right_rounded,
                              color: cs.onPrimary.withValues(alpha: 0.75),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      left: pad + p * travel + shake,
                      top: pad,
                      child: Container(
                        key: const ValueKey('slide-thumb'),
                        width: thumb,
                        height: thumb,
                        decoration: BoxDecoration(
                          color: cs.onPrimary,
                          shape: BoxShape.circle,
                          boxShadow: const [
                            BoxShadow(color: Colors.black26, blurRadius: 4),
                          ],
                        ),
                        child: Icon(widget.icon, size: 30, color: cs.primary),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}
