import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import 'common.dart';

/// Palet warna siap pilih (urut seperti pelangi, lalu netral).
const colorPalette = <int>[
  0xFFB71C1C,
  0xFFD32F2F,
  0xFFE53935,
  0xFFC2185B,
  0xFFEC407A,
  0xFFF06292,
  0xFF6A1B9A,
  0xFF8E24AA,
  0xFF5E35B1,
  0xFF283593,
  0xFF3949AB,
  0xFF1E5AA8,
  0xFF0277BD,
  0xFF039BE5,
  0xFF00838F,
  0xFF00897B,
  0xFF00695C,
  0xFF2E7D32,
  0xFF43A047,
  0xFF7CB342,
  0xFF9E9D24,
  0xFFFBC02D,
  0xFFFFB300,
  0xFFFB8C00,
  0xFFE76F51,
  0xFFFF7043,
  0xFFF4511E,
  0xFF6D4C41,
  0xFF8D6E63,
  0xFFA1887F,
  0xFF212121,
  0xFF455A64,
  0xFF546E7A,
  0xFF757575,
  0xFF90A4AE,
  0xFFBDBDBD,
];

/// Dialog pemilih warna: palet + slider HSV untuk warna bebas.
/// [label] ditampilkan pada pratinjau (mis. nama koran).
Future<int?> showColorPicker(
  BuildContext context, {
  required int initial,
  String label = 'Aa',
}) {
  return showDialog<int>(
    context: context,
    builder: (_) => _ColorPickerDialog(initial: initial, label: label),
  );
}

class _ColorPickerDialog extends StatefulWidget {
  const _ColorPickerDialog({required this.initial, required this.label});
  final int initial;
  final String label;

  @override
  State<_ColorPickerDialog> createState() => _ColorPickerDialogState();
}

class _ColorPickerDialogState extends State<_ColorPickerDialog> {
  late HSVColor _hsv = HSVColor.fromColor(Color(widget.initial));

  Color get _color => _hsv.toColor();

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final selected = _color.toARGB32();
    return AlertDialog(
      title: Text(l.paperColor),
      contentPadding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Pratinjau seperti chip koran sungguhan.
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              decoration: BoxDecoration(
                color: _color,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Text(
                widget.label,
                style: TextStyle(
                  color: onColor(_color),
                  fontWeight: FontWeight.bold,
                  fontSize: 20,
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: 280,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in colorPalette)
                    _Swatch(
                      color: Color(c),
                      selected: c == selected,
                      onTap: () =>
                          setState(() => _hsv = HSVColor.fromColor(Color(c))),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _HsvSlider(
              label: l.hue,
              value: _hsv.hue / 360,
              gradient: [
                for (var h = 0; h <= 360; h += 60)
                  HSVColor.fromAHSV(1, h.toDouble(), 1, 1).toColor(),
              ],
              onChanged: (v) => setState(() => _hsv = _hsv.withHue(v * 360)),
            ),
            _HsvSlider(
              label: l.saturation,
              value: _hsv.saturation,
              gradient: [
                _hsv.withSaturation(0).toColor(),
                _hsv.withSaturation(1).toColor(),
              ],
              onChanged: (v) => setState(() => _hsv = _hsv.withSaturation(v)),
            ),
            _HsvSlider(
              label: l.brightness,
              value: _hsv.value,
              gradient: [Colors.black, _hsv.withValue(1).toColor()],
              onChanged: (v) => setState(() => _hsv = _hsv.withValue(v)),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, selected),
          child: Text(l.save),
        ),
      ],
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.color,
    required this.selected,
    required this.onTap,
  });
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(
          color: selected
              ? Theme.of(context).colorScheme.onSurface
              : Colors.transparent,
          width: 3,
        ),
      ),
      child: selected
          ? Icon(Icons.check, color: onColor(color), size: 20)
          : null,
    ),
  );
}

class _HsvSlider extends StatelessWidget {
  const _HsvSlider({
    required this.label,
    required this.value,
    required this.gradient,
    required this.onChanged,
  });
  final String label;
  final double value;
  final List<Color> gradient;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelMedium),
        const SizedBox(height: 4),
        SizedBox(
          height: 28,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                height: 12,
                margin: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: gradient),
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 0,
                  activeTrackColor: Colors.transparent,
                  inactiveTrackColor: Colors.transparent,
                  thumbColor: Colors.white,
                  overlayShape: SliderComponentShape.noOverlay,
                ),
                child: Slider(value: value.clamp(0, 1), onChanged: onChanged),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
