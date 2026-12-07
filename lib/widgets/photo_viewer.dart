import 'package:flutter/material.dart';

import '../app_settings.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';
import '../services/photo_light.dart';
import 'common.dart';

/// Kecerahan foto diubah: [light] null = otomatis.
typedef PhotoLightChanged = void Function(int index, double? light);

/// Buka foto layar penuh: geser kiri/kanan antar foto, cubit/ketuk dua kali
/// untuk memperbesar. Bila [onLightChanged] diisi, ada tombol ☀ untuk
/// mengatur kecerahan tiap foto (file asli tidak diubah).
Future<void> showPhotoViewer(
  BuildContext context,
  List<StopPhoto> photos, {
  int initial = 0,
  String? title,
  PhotoLightChanged? onLightChanged,
}) {
  if (photos.isEmpty) return Future.value();
  return Navigator.push(
    context,
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => PhotoViewerPage(
        photos: photos,
        initial: initial,
        title: title,
        onLightChanged: onLightChanged,
      ),
    ),
  );
}

class PhotoViewerPage extends StatefulWidget {
  const PhotoViewerPage({
    super.key,
    required this.photos,
    this.initial = 0,
    this.title,
    this.onLightChanged,
  });
  final List<StopPhoto> photos;
  final int initial;
  final String? title;
  final PhotoLightChanged? onLightChanged;

  @override
  State<PhotoViewerPage> createState() => _PhotoViewerPageState();
}

class _PhotoViewerPageState extends State<PhotoViewerPage> {
  late final _pages = PageController(initialPage: widget.initial);
  late int _index = widget.initial;
  late final List<StopPhoto> _photos = [...widget.photos];
  bool _showLight = false;

  /// Halaman dikunci saat foto sedang diperbesar (supaya geser = menggeser
  /// foto, bukan pindah foto).
  bool _zoomed = false;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.photos.length;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        actions: [
          if (widget.onLightChanged != null)
            IconButton(
              key: const ValueKey('photo-light'),
              tooltip: L10n.of(context).photoBrightness,
              isSelected: _showLight,
              icon: const Icon(Icons.wb_sunny_outlined),
              selectedIcon: const Icon(Icons.wb_sunny),
              onPressed: () => setState(() => _showLight = !_showLight),
            ),
        ],
        title: Text(
          [
            if (widget.title != null && widget.title!.isNotEmpty) widget.title!,
            if (n > 1) '${_index + 1}/$n',
          ].join(' · '),
          style: const TextStyle(color: Colors.white),
        ),
      ),
      bottomNavigationBar: _showLight ? _lightPanel(context) : null,
      body: PageView.builder(
        controller: _pages,
        physics: _zoomed ? const NeverScrollableScrollPhysics() : null,
        itemCount: n,
        onPageChanged: (i) => setState(() {
          _index = i;
          _zoomed = false;
        }),
        itemBuilder: (_, i) => _ZoomablePhoto(
          key: ValueKey(_photos[i].path),
          photo: _photos[i],
          onZoomChanged: (z) {
            if (z != _zoomed) setState(() => _zoomed = z);
          },
        ),
      ),
    );
  }

  void _setLight(double? light) {
    setState(() => _photos[_index] = _photos[_index].copyWith(light: light));
    widget.onLightChanged?.call(_index, light);
  }

  /// Panel kecerahan: Otomatis / slider / Asli.
  Widget _lightPanel(BuildContext context) {
    final l = L10n.of(context);
    final ph = _photos[_index];
    final auto = ph.light == null;
    final gain = PhotoLight.gainFor(
      ph,
      auto: photoAutoLight.value,
    ).clamp(PhotoLight.minManual, PhotoLight.maxManual);
    return SafeArea(
      child: Container(
        color: Colors.black,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Icon(Icons.brightness_low, color: Colors.white70),
                Expanded(
                  child: Slider(
                    key: const ValueKey('photo-light-slider'),
                    min: PhotoLight.minManual,
                    max: PhotoLight.maxManual,
                    value: gain,
                    label: '×${gain.toStringAsFixed(1)}',
                    divisions: 34,
                    onChanged: _setLight,
                  ),
                ),
                const Icon(Icons.brightness_high, color: Colors.white70),
              ],
            ),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  key: const ValueKey('photo-light-auto'),
                  label: Text(l.photoBrightnessAuto),
                  selected: auto,
                  onSelected: (_) => _setLight(null),
                ),
                ChoiceChip(
                  label: Text(l.photoBrightnessOriginal),
                  selected: !auto && (ph.light! - 1).abs() < 0.01,
                  onSelected: (_) => _setLight(1),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ZoomablePhoto extends StatefulWidget {
  const _ZoomablePhoto({
    super.key,
    required this.photo,
    required this.onZoomChanged,
  });
  final StopPhoto photo;
  final ValueChanged<bool> onZoomChanged;

  @override
  State<_ZoomablePhoto> createState() => _ZoomablePhotoState();
}

class _ZoomablePhotoState extends State<_ZoomablePhoto> {
  final _ctrl = TransformationController();
  TapDownDetails? _tap;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _report() =>
      widget.onZoomChanged(_ctrl.value.getMaxScaleOnAxis() > 1.01);

  /// Ketuk dua kali: perbesar 2.5× di titik yang diketuk, atau kembali.
  void _doubleTap() {
    if (_ctrl.value.getMaxScaleOnAxis() > 1.01) {
      _ctrl.value = Matrix4.identity();
    } else {
      final p = _tap?.localPosition ?? Offset.zero;
      const s = 2.5;
      _ctrl.value = Matrix4.identity()
        ..translateByDouble(-p.dx * (s - 1), -p.dy * (s - 1), 0, 1)
        ..scaleByDouble(s, s, 1, 1);
    }
    _report();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onDoubleTapDown: (d) => _tap = d,
    onDoubleTap: _doubleTap,
    child: InteractiveViewer(
      transformationController: _ctrl,
      minScale: 1,
      maxScale: 6,
      onInteractionEnd: (_) => _report(),
      child: SizedBox.expand(
        child: PhotoImage(widget.photo, fit: BoxFit.contain),
      ),
    ),
  );
}
