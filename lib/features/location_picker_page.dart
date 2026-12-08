import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../data/models.dart';
import '../l10n/app_localizations.dart';
import '../services/geo.dart';
import '../services/location_service.dart';
import '../widgets/common.dart';
import '../widgets/route_map.dart';

/// Pilih lokasi titik di peta: pin tetap di tengah layar, peta digeser di
/// bawahnya. Mengembalikan posisi baru, atau null bila batal.
Future<LatLng?> pickLocationOnMap(
  BuildContext context, {
  required LatLng initial,
  List<LatLng> track = const [],
  List<Stop> stops = const [],
  int? selfIndex,
}) => Navigator.push<LatLng>(
  context,
  MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => LocationPickerPage(
      initial: initial,
      track: track,
      stops: stops,
      selfIndex: selfIndex,
    ),
  ),
);

class LocationPickerPage extends StatefulWidget {
  const LocationPickerPage({
    super.key,
    required this.initial,
    this.track = const [],
    this.stops = const [],
    this.selfIndex,
  });

  /// Posisi awal (posisi lama titik, atau GPS untuk titik baru).
  final LatLng initial;

  /// Jejak wilayah & titik-titik lain sebagai patokan.
  final List<LatLng> track;
  final List<Stop> stops;

  /// Indeks titik ini di [stops] (penanda posisi lama), bila ada.
  final int? selfIndex;

  @override
  State<LocationPickerPage> createState() => _LocationPickerPageState();
}

class _LocationPickerPageState extends State<LocationPickerPage> {
  final _map = MapController();
  late LatLng _center = widget.initial;
  LatLng? _me;
  bool _locating = false;

  void _zoom(double d) {
    try {
      final cam = _map.camera;
      _map.move(cam.center, (cam.zoom + d).clamp(3.0, 20.0));
    } catch (_) {}
  }

  Future<void> _goToMe() async {
    final l = L10n.of(context);
    setState(() => _locating = true);
    try {
      final issue = await LocationService.ensurePermission();
      if (issue != null) {
        if (mounted) toast(context, locationIssueText(l, issue));
        return;
      }
      final p = await LocationService.current();
      if (p == null || !mounted) return;
      setState(() => _me = p);
      try {
        _map.move(p, _map.camera.zoom < 18 ? 19 : _map.camera.zoom);
      } catch (_) {}
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    final moved = distanceM(widget.initial, _center);
    return Scaffold(
      appBar: AppBar(title: Text(l.pickOnMap)),
      body: Stack(
        children: [
          RouteMap(
            controller: _map,
            initialCenter: widget.initial,
            initialZoom: 19,
            track: widget.track,
            stops: widget.stops,
            highlightIndex: widget.selfIndex,
            me: _me,
            onMove: (c) => setState(() => _center = c),
          ),
          // Pin tetap di tengah: ujung bawahnya = titik yang dipilih.
          IgnorePointer(
            child: Center(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: cs.primary,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                  ),
                  Transform.translate(
                    offset: const Offset(0, -26),
                    child: Icon(
                      Icons.location_on,
                      size: 56,
                      color: cs.error,
                      shadows: const [
                        Shadow(color: Colors.black45, blurRadius: 6),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            top: 12,
            left: 12,
            right: 72,
            child: Material(
              color: cs.surface.withValues(alpha: 0.94),
              elevation: 3,
              borderRadius: BorderRadius.circular(14),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Icon(Icons.open_with, color: cs.primary, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        moved < 0.5
                            ? l.pickOnMapHint
                            : l.movedFromOld(formatDistance(moved)),
                        key: const ValueKey('moved-text'),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: 12,
            right: 12,
            child: Column(
              children: [
                FloatingActionButton.small(
                  heroTag: 'pick-me',
                  tooltip: l.useMyPosition,
                  onPressed: _locating ? null : _goToMe,
                  child: _locating
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.my_location),
                ),
                const SizedBox(height: 8),
                FloatingActionButton.small(
                  heroTag: 'pick-in',
                  tooltip: l.zoomIn,
                  onPressed: () => _zoom(1),
                  child: const Icon(Icons.add),
                ),
                const SizedBox(height: 8),
                FloatingActionButton.small(
                  heroTag: 'pick-out',
                  tooltip: l.zoomOut,
                  onPressed: () => _zoom(-1),
                  child: const Icon(Icons.remove),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(
            children: [
              OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)),
                onPressed: () => Navigator.pop(context),
                child: Text(l.cancel),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  key: const ValueKey('pick-use'),
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
                  onPressed: () => Navigator.pop(context, _center),
                  icon: const Icon(Icons.check),
                  label: Text(l.useThisLocation),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
