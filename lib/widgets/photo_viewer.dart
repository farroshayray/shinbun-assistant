import 'package:flutter/material.dart';

import '../data/models.dart';
import 'common.dart';

/// Buka foto layar penuh: geser kiri/kanan antar foto, cubit/ketuk dua kali
/// untuk memperbesar.
Future<void> showPhotoViewer(
  BuildContext context,
  List<StopPhoto> photos, {
  int initial = 0,
  String? title,
}) {
  if (photos.isEmpty) return Future.value();
  return Navigator.push(
    context,
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) =>
          PhotoViewerPage(photos: photos, initial: initial, title: title),
    ),
  );
}

class PhotoViewerPage extends StatefulWidget {
  const PhotoViewerPage({
    super.key,
    required this.photos,
    this.initial = 0,
    this.title,
  });
  final List<StopPhoto> photos;
  final int initial;
  final String? title;

  @override
  State<PhotoViewerPage> createState() => _PhotoViewerPageState();
}

class _PhotoViewerPageState extends State<PhotoViewerPage> {
  late final _pages = PageController(initialPage: widget.initial);
  late int _index = widget.initial;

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
        title: Text(
          [
            if (widget.title != null && widget.title!.isNotEmpty) widget.title!,
            if (n > 1) '${_index + 1}/$n',
          ].join(' · '),
          style: const TextStyle(color: Colors.white),
        ),
      ),
      body: PageView.builder(
        controller: _pages,
        physics: _zoomed ? const NeverScrollableScrollPhysics() : null,
        itemCount: n,
        onPageChanged: (i) => setState(() {
          _index = i;
          _zoomed = false;
        }),
        itemBuilder: (_, i) => _ZoomablePhoto(
          key: ValueKey(widget.photos[i].path),
          path: widget.photos[i].path,
          onZoomChanged: (z) {
            if (z != _zoomed) setState(() => _zoomed = z);
          },
        ),
      ),
    );
  }
}

class _ZoomablePhoto extends StatefulWidget {
  const _ZoomablePhoto({
    super.key,
    required this.path,
    required this.onZoomChanged,
  });
  final String path;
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
        child: LocalImage(widget.path, fit: BoxFit.contain),
      ),
    ),
  );
}
