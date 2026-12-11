import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart';
import 'package:vector_map_tiles_pmtiles/vector_map_tiles_pmtiles.dart';

import '../data/models.dart';
import '../l10n/app_localizations.dart';
import '../services/map_service.dart';
import '../services/route_guide.dart';
import 'map_download.dart';

/// Peta rute: peta offline (PMTiles) + jejak + titik start + marker rumah.
/// Bila belum ada file peta, memakai tile OpenStreetMap online sebagai
/// cadangan (butuh internet).
class RouteMap extends StatefulWidget {
  const RouteMap({
    super.key,
    this.controller,
    this.stops = const [],
    this.track = const [],
    this.start,
    this.office,
    this.me,
    this.highlightIndex,
    this.doneIds = const {},
    this.onStopTap,
    this.initialCenter,
    this.onUserGesture,
    this.onMove,
    this.initialZoom = 17,
    this.extraTracks = const [],
    this.markerColor,
    this.labels,
    this.fitAll = false,
    this.heading,
    this.guide,
    this.scalebar = false,
    this.leg,
  });

  /// Garis panduan dari posisi sekarang ke tujuan (mode antar): tebal dan
  /// mencolok, digambar di atas jejak.
  final List<LatLng>? guide;

  /// Tampilkan skala jarak (mis. ⊢ 20 m ⊣) di kiri bawah peta.
  final bool scalebar;

  /// Bagian rute yang sedang ditempuh (rumah sebelumnya → rumah berikutnya),
  /// digambar oranye lebar di bawah [guide] sehingga tampak beda dari
  /// keseluruhan rute.
  final List<LatLng>? leg;

  /// Jejak tambahan (mis. wilayah lain dalam rute gabungan).
  final List<List<LatLng>> extraTracks;

  /// Warna marker per indeks rumah (mis. warna perusahaan). Default indigo.
  final Color Function(int index)? markerColor;

  /// Label marker per indeks; default nomor urut rekaman.
  final List<String>? labels;

  /// Bila true, peta awal di-zoom agar semua rumah/jejak terlihat.
  final bool fitAll;

  /// Arah hadap HP (derajat dari utara). Bila ada, posisi saya tampil
  /// dengan kerucut sorotan yang ikut berputar.
  final ValueListenable<double?>? heading;

  /// Dipanggil saat pengguna menggeser/zoom peta dengan jari.
  final VoidCallback? onUserGesture;

  /// Pusat peta berubah (digeser pengguna atau lewat controller).
  final ValueChanged<LatLng>? onMove;
  final double initialZoom;

  final MapController? controller;
  final List<Stop> stops;
  final List<LatLng> track;
  final LatLng? start;

  /// Lokasi kantor (tujuan setelah wilayah selesai), bila ada.
  final LatLng? office;
  final LatLng? me;
  final int? highlightIndex;
  final Set<int> doneIds;
  final void Function(int index)? onStopTap;
  final LatLng? initialCenter;

  @override
  State<RouteMap> createState() => _RouteMapState();
}

class _RouteMapState extends State<RouteMap> {
  static final _theme = ProtomapsThemes.lightV4();

  /// Sumber peta offline saat ini (null = peta online cadangan).
  VectorTileProvider? _provider;
  bool _loaded = false;

  /// Versi sumber peta yang dipakai; berubah → lapisan peta diganti di
  /// tempat (posisi & zoom tetap), tanpa membuka ulang halaman.
  int _mapVersion = MapService.instance.version.value;

  @override
  void initState() {
    super.initState();
    MapService.instance.version.addListener(_reloadProvider);
    _reloadProvider();
  }

  @override
  void dispose() {
    MapService.instance.version.removeListener(_reloadProvider);
    super.dispose();
  }

  Future<void> _reloadProvider() async {
    final v = MapService.instance.version.value;
    final p = await MapService.instance.provider();
    if (!mounted || v != MapService.instance.version.value) return;
    setState(() {
      _provider = p;
      _loaded = true;
      _mapVersion = v;
    });
  }

  LatLng get _center =>
      widget.initialCenter ??
      widget.me ??
      widget.start ??
      (widget.stops.isNotEmpty ? widget.stops.first.pos : null) ??
      (widget.track.isNotEmpty ? widget.track.first : null) ??
      const LatLng(35.681, 139.767); // Tokyo sebagai default

  CameraFit? _fit() {
    if (!widget.fitAll) return null;
    final pts = [
      ...widget.stops.map((s) => s.pos),
      ...widget.track,
      for (final t in widget.extraTracks) ...t,
    ];
    if (pts.length < 2) return null;
    return CameraFit.coordinates(
      coordinates: pts,
      padding: const EdgeInsets.all(40),
      maxZoom: 18,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) return const Center(child: CircularProgressIndicator());
    final provider = _provider;
    return Builder(
      builder: (context) {
        return Stack(
          children: [
            FlutterMap(
              mapController: widget.controller,
              options: MapOptions(
                initialCenter: _center,
                initialZoom: widget.initialZoom,
                initialCameraFit: _fit(),
                maxZoom: 20,
                minZoom: 3,
                onPositionChanged: (camera, hasGesture) {
                  if (hasGesture) widget.onUserGesture?.call();
                  widget.onMove?.call(camera.center);
                },
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                ),
              ),
              children: [
                if (provider != null)
                  VectorTileLayer(
                    key: ValueKey('tiles-$_mapVersion'),
                    theme: _theme,
                    tileProviders: TileProviders({'protomaps': provider}),
                    // File peta sudah lokal; matikan cache file agar tidak
                    // tertinggal tile lama saat peta diganti.
                    fileCacheTtl: Duration.zero,
                    maximumZoom: 20,
                  )
                else
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.haitatsunavi.app',
                    maxNativeZoom: 19,
                  ),
                PolylineLayer(
                  polylines: [
                    for (final t in [widget.track, ...widget.extraTracks])
                      if (t.length > 1)
                        Polyline(
                          points: t,
                          strokeWidth: 5,
                          color: Colors.blue.withValues(alpha: 0.7),
                        ),
                    if ((widget.leg?.length ?? 0) > 1)
                      Polyline(
                        points: widget.leg!,
                        strokeWidth: 8,
                        color: legColor,
                        strokeCap: StrokeCap.round,
                        strokeJoin: StrokeJoin.round,
                      ),
                    if ((widget.guide?.length ?? 0) > 1)
                      Polyline(
                        points: widget.guide!,
                        strokeWidth: 9,
                        color: const Color(0xFF1A73E8),
                        borderStrokeWidth: 2.5,
                        borderColor: Colors.white,
                        strokeCap: StrokeCap.round,
                        strokeJoin: StrokeJoin.round,
                      ),
                  ],
                ),
                if ((widget.leg?.length ?? 0) > 1) _LegArrows(widget.leg!),
                MarkerLayer(
                  markers: [
                    if (widget.office != null)
                      Marker(
                        point: widget.office!,
                        width: 44,
                        height: 44,
                        rotate: true,
                        child: const _OfficeMarker(),
                      ),
                    if (widget.start != null)
                      Marker(
                        point: widget.start!,
                        width: 44,
                        height: 44,
                        rotate: true,
                        child: const _StartMarker(),
                      ),
                    for (var i = 0; i < widget.stops.length; i++)
                      Marker(
                        point: widget.stops[i].pos,
                        width: i == widget.highlightIndex ? 44 : 32,
                        height: i == widget.highlightIndex ? 44 : 32,
                        rotate: true, // nomor tetap tegak saat peta berputar
                        child: GestureDetector(
                          onTap: widget.onStopTap == null
                              ? null
                              : () => widget.onStopTap!(i),
                          child: _StopMarker(
                            label:
                                widget.labels?[i] ?? '${widget.stops[i].seq}',
                            color: widget.markerColor?.call(i),
                            highlighted: i == widget.highlightIndex,
                            done: widget.doneIds.contains(widget.stops[i].id),
                            rooms: widget.stops[i].isBuilding
                                ? widget.stops[i].activeUnits.length
                                : 0,
                          ),
                        ),
                      ),
                    if (widget.me != null)
                      Marker(
                        point: widget.me!,
                        width: 80,
                        height: 80,
                        child: widget.heading == null
                            ? const MeMarker()
                            : ValueListenableBuilder<double?>(
                                valueListenable: widget.heading!,
                                builder: (_, h, _) => MeMarker(heading: h),
                              ),
                      ),
                  ],
                ),
                if (widget.scalebar)
                  const Scalebar(
                    alignment: Alignment.bottomLeft,
                    padding: EdgeInsets.fromLTRB(12, 0, 0, 14),
                    lineColor: Color(0xFF213456),
                    strokeWidth: 3,
                    textStyle: TextStyle(
                      color: Color(0xFF213456),
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      shadows: [Shadow(color: Colors.white, blurRadius: 3)],
                    ),
                  ),
                const _Attribution(),
              ],
            ),
            if (provider == null)
              Positioned(
                top: 8,
                left: 8,
                right: 8,
                child: Material(
                  color: Theme.of(context).colorScheme.tertiaryContainer,
                  borderRadius: BorderRadius.circular(12),
                  elevation: 2,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 4, 4, 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            L10n.of(context).mapOnlineBanner,
                            style: TextStyle(
                              fontSize: 12,
                              color: Theme.of(
                                context,
                              ).colorScheme.onTertiaryContainer,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          // Setelah selesai, peta ini (dan peta lain yang
                          // sedang terbuka) otomatis berganti ke hasil unduhan.
                          onPressed: () => downloadMapAroundMe(context),
                          icon: const Icon(Icons.download, size: 18),
                          label: Text(L10n.of(context).download),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Attribution extends StatelessWidget {
  const _Attribution();
  @override
  Widget build(BuildContext context) => const Align(
    alignment: Alignment.bottomLeft,
    child: Padding(
      padding: EdgeInsets.all(2),
      child: Text(
        '© OpenStreetMap',
        style: TextStyle(fontSize: 9, color: Colors.black54),
      ),
    ),
  );
}

class _OfficeMarker extends StatelessWidget {
  const _OfficeMarker();
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: const Color(0xFF6A1B9A),
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white, width: 3),
      boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4)],
    ),
    child: const Icon(Icons.storefront, color: Colors.white, size: 22),
  );
}

class _StartMarker extends StatelessWidget {
  const _StartMarker();
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: Colors.green.shade700,
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white, width: 3),
    ),
    child: const Icon(Icons.flag, color: Colors.white, size: 22),
  );
}

class _StopMarker extends StatelessWidget {
  const _StopMarker({
    required this.label,
    required this.highlighted,
    required this.done,
    this.color,
    this.rooms = 0,
  });
  final String label;
  final bool highlighted;
  final bool done;
  final Color? color;

  /// > 0 = gedung: kotak bersudut + jumlah kamar.
  final int rooms;

  @override
  Widget build(BuildContext context) {
    final fill = done
        ? Colors.grey
        : highlighted
        ? Colors.red.shade700
        : (color ?? const Color(0xFF1F4E79));
    final body = Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fill,
        shape: rooms > 0 ? BoxShape.rectangle : BoxShape.circle,
        borderRadius: rooms > 0 ? BorderRadius.circular(7) : null,
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: const [BoxShadow(blurRadius: 3, color: Colors.black26)],
      ),
      child: FittedBox(
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: Text(
            label,
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: highlighted ? 16 : 12,
            ),
          ),
        ),
      ),
    );
    if (rooms == 0) return body;
    // Gedung: lencana kecil berisi jumlah kamar di pojok kanan atas.
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(child: body),
        Positioned(
          right: -8,
          top: -8,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: fill, width: 1.5),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.apartment, size: 10, color: fill),
                Text(
                  '$rooms',
                  style: TextStyle(
                    color: fill,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Posisi saya: titik biru; bila [heading] ada, ditambah kerucut sorotan
/// ke arah hadap HP (seperti Google Maps).
class MeMarker extends StatelessWidget {
  const MeMarker({super.key, this.heading});
  final double? heading;

  @override
  Widget build(BuildContext context) {
    final dot = Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        color: Colors.blue,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: const [BoxShadow(blurRadius: 4, color: Colors.black38)],
      ),
    );
    return Stack(
      alignment: Alignment.center,
      children: [
        if (heading != null)
          Transform.rotate(
            key: const ValueKey('heading-beam'),
            angle: heading! * math.pi / 180,
            child: const CustomPaint(
              size: Size(80, 80),
              painter: _BeamPainter(),
            ),
          ),
        dot,
      ],
    );
  }
}

/// Kerucut sorotan yang mengarah ke atas (utara); diputar oleh pemanggil.
class _BeamPainter extends CustomPainter {
  const _BeamPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    const spread = 35 * math.pi / 180; // lebar ±35°
    final rect = Rect.fromCircle(center: c, radius: r);
    final path = ui.Path()
      ..moveTo(c.dx, c.dy)
      ..arcTo(rect, -math.pi / 2 - spread, spread * 2, false)
      ..close();
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          Colors.blue.withValues(alpha: 0.7),
          Colors.blue.withValues(alpha: 0.0),
        ],
      ).createShader(rect);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_BeamPainter oldDelegate) => false;
}

/// Warna bagian rute yang sedang ditempuh (rumah sebelumnya → berikutnya).
const legColor = Color(0xFFF57C00);

/// Panah arah di sepanjang [leg], berjarak ±70 piksel di layar (jaraknya
/// menyesuaikan zoom). Panah ikut berputar bersama peta, jadi selalu searah
/// garis.
class _LegArrows extends StatelessWidget {
  const _LegArrows(this.leg);
  final List<LatLng> leg;

  @override
  Widget build(BuildContext context) {
    final cam = MapCamera.of(context);
    // Zoom dibulatkan per 0.5 supaya panah tidak "melompat" saat dicubit.
    final z = (cam.zoom * 2).round() / 2;
    final mpp =
        156543.03392 *
        math.cos(leg.first.latitude * math.pi / 180) /
        math.pow(2, z);
    return MarkerLayer(
      markers: [
        for (final (p, brg) in pointsAlong(leg, 70 * mpp))
          Marker(
            point: p,
            width: 18,
            height: 18,
            child: Transform.rotate(
              angle: brg * math.pi / 180,
              child: const CustomPaint(painter: _ChevronPainter()),
            ),
          ),
      ],
    );
  }
}

/// Panah ">" menghadap ke atas (utara sebelum diputar).
class _ChevronPainter extends CustomPainter {
  const _ChevronPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final path = ui.Path()
      ..moveTo(w * 0.18, h * 0.78)
      ..lineTo(w * 0.5, h * 0.3)
      ..lineTo(w * 0.82, h * 0.78);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..drawPath(
        path,
        stroke
          ..color = const Color(0xFF7A3500)
          ..strokeWidth = 5.5,
      )
      ..drawPath(
        path,
        stroke
          ..color = Colors.white
          ..strokeWidth = 3,
      );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
