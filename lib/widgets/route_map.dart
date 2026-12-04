import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart';
import 'package:vector_map_tiles_pmtiles/vector_map_tiles_pmtiles.dart';

import '../data/models.dart';
import '../l10n/app_localizations.dart';
import '../services/map_service.dart';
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
    this.me,
    this.highlightIndex,
    this.doneIds = const {},
    this.onStopTap,
    this.initialCenter,
    this.onUserGesture,
  });

  /// Dipanggil saat pengguna menggeser/zoom peta dengan jari.
  final VoidCallback? onUserGesture;

  final MapController? controller;
  final List<Stop> stops;
  final List<LatLng> track;
  final LatLng? start;
  final LatLng? me;
  final int? highlightIndex;
  final Set<int> doneIds;
  final void Function(int index)? onStopTap;
  final LatLng? initialCenter;

  @override
  State<RouteMap> createState() => _RouteMapState();
}

class _RouteMapState extends State<RouteMap> {
  late Future<VectorTileProvider?> _provider = MapService.instance.provider();
  static final _theme = ProtomapsThemes.lightV4();

  LatLng get _center =>
      widget.initialCenter ??
      widget.me ??
      widget.start ??
      (widget.stops.isNotEmpty ? widget.stops.first.pos : null) ??
      (widget.track.isNotEmpty ? widget.track.first : null) ??
      const LatLng(35.681, 139.767); // Tokyo sebagai default

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<VectorTileProvider?>(
      future: _provider,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final provider = snap.data;
        return Stack(
          children: [
            FlutterMap(
              mapController: widget.controller,
              options: MapOptions(
                initialCenter: _center,
                initialZoom: 17,
                maxZoom: 20,
                minZoom: 3,
                onPositionChanged: (camera, hasGesture) {
                  if (hasGesture) widget.onUserGesture?.call();
                },
                interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
              ),
              children: [
                if (provider != null)
                  VectorTileLayer(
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
                if (widget.track.length > 1)
                  PolylineLayer(polylines: [
                    Polyline(
                      points: widget.track,
                      strokeWidth: 5,
                      color: Colors.blue.withValues(alpha: 0.6),
                    ),
                  ]),
                MarkerLayer(markers: [
                  if (widget.start != null)
                    Marker(
                      point: widget.start!,
                      width: 44,
                      height: 44,
                      child: const _StartMarker(),
                    ),
                  for (var i = 0; i < widget.stops.length; i++)
                    Marker(
                      point: widget.stops[i].pos,
                      width: i == widget.highlightIndex ? 44 : 32,
                      height: i == widget.highlightIndex ? 44 : 32,
                      child: GestureDetector(
                        onTap: widget.onStopTap == null
                            ? null
                            : () => widget.onStopTap!(i),
                        child: _StopMarker(
                          number: widget.stops[i].seq,
                          highlighted: i == widget.highlightIndex,
                          done: widget.doneIds.contains(widget.stops[i].id),
                        ),
                      ),
                    ),
                  if (widget.me != null)
                    Marker(
                      point: widget.me!,
                      width: 24,
                      height: 24,
                      child: const _MeMarker(),
                    ),
                ]),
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
                    child: Row(children: [
                      Expanded(
                        child: Text(
                          L10n.of(context).mapOnlineBanner,
                          style: TextStyle(
                              fontSize: 12,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onTertiaryContainer),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () async {
                          if (await downloadMapAroundMe(context)) {
                            setState(() => _provider =
                                MapService.instance.provider());
                          }
                        },
                        icon: const Icon(Icons.download, size: 18),
                        label: Text(L10n.of(context).download),
                      ),
                    ]),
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
          child: Text('© OpenStreetMap',
              style: TextStyle(fontSize: 9, color: Colors.black54)),
        ),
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
  const _StopMarker(
      {required this.number, required this.highlighted, required this.done});
  final int number;
  final bool highlighted;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final color = done
        ? Colors.grey
        : highlighted
            ? Colors.red.shade700
            : Colors.indigo;
    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: const [BoxShadow(blurRadius: 3, color: Colors.black26)],
      ),
      child: Text('$number',
          style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: highlighted ? 16 : 12)),
    );
  }
}

class _MeMarker extends StatelessWidget {
  const _MeMarker();
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: Colors.blue,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: const [BoxShadow(blurRadius: 4, color: Colors.black38)],
        ),
      );
}
