import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../data/db.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';
import '../services/geo.dart';
import '../services/heading_service.dart';
import '../services/location_service.dart';
import '../widgets/common.dart';
import '../widgets/route_map.dart';
import 'stop_edit_page.dart';

/// Mode Rekam: menyusuri rute sambil merekam jejak GPS dan menambah rumah.
class RecordPage extends StatefulWidget {
  const RecordPage({super.key, required this.areaId});
  final int areaId;

  @override
  State<RecordPage> createState() => _RecordPageState();
}

class _RecordPageState extends State<RecordPage> {
  final db = AppDb.instance;
  final _map = MapController();
  Area? _route;
  List<Stop> _stops = [];
  final List<LatLng> _newTrack = [];
  LatLng? _me;
  double? _accuracy;
  final _compass = HeadingService();
  bool _follow = true;
  bool _recording = true;
  LocationIssue? _issue;
  StreamSubscription? _posSub;

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
    _init();
  }

  Future<void> _init() async {
    _route = await db.area(widget.areaId);
    _stops = await db.stops(widget.areaId);
    _issue = await LocationService.ensurePermission();
    if (mounted) setState(() {});
    if (_issue != null) return;
    _posSub = LocationService.stream().listen((p) {
      final ll = p.latLng;
      _compass.position = ll;
      setState(() {
        _me = ll;
        _accuracy = p.accuracy;
        // Abaikan titik yang sangat tidak akurat.
        if (_recording && p.accuracy < 25) {
          if (_newTrack.isEmpty || distanceM(_newTrack.last, ll) >= 2) {
            _newTrack.add(ll);
          }
        }
      });
      if (_follow) _safeMove(ll);
    });
    _compass.start();
  }

  void _safeMove(LatLng ll) {
    try {
      _map.move(ll, _map.camera.zoom);
    } catch (_) {
      /* peta belum siap */
    }
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _compass.dispose();
    WakelockPlus.disable();
    super.dispose();
  }

  List<LatLng> get _fullTrack => [...?_route?.track, ..._newTrack];

  Future<void> _saveTrack() async {
    final r = _route;
    if (r == null) return;
    final track = _fullTrack;
    final start = r.start ?? (track.isNotEmpty ? track.first : _me);
    _route = r.copyWith(track: track, start: start);
    _newTrack.clear();
    await db.saveArea(_route!);
  }

  Future<void> _setStartHere() async {
    if (_me == null) return;
    final msg = L10n.of(context).startSaved;
    _route = _route!.copyWith(start: _me);
    await db.saveArea(_route!);
    setState(() {});
    if (mounted) toast(context, msg);
  }

  Future<void> _addHouse({bool building = false}) async {
    final pos = _me;
    if (pos == null) {
      toast(context, L10n.of(context).waitingGps);
      return;
    }
    // Sisi: bandingkan arah jalan (dari jejak) dengan arah HP ke rumah.
    final travel = travelHeadingFromTrack(_fullTrack);
    final facing = _compass.latest;
    final side = (travel != null && facing != null)
        ? sideFromHeadings(travel, facing)
        : null;

    await _saveTrack();
    if (!mounted) return;
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => StopEditPage(
          areaId: widget.areaId,
          newPos: pos,
          suggestedSide: side,
          openCamera: true,
          building: building,
        ),
      ),
    );
    if (saved == true) {
      _stops = await db.stops(widget.areaId);
      if (mounted) setState(() {});
    }
  }

  Future<void> _finish() async {
    await _saveTrack();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    final r = _route;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _finish();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(l.recordTitle(r?.name ?? '')),
          actions: [
            IconButton(
              tooltip: l.setStart,
              icon: const Icon(Icons.flag_outlined),
              onPressed: _setStartHere,
            ),
            IconButton(
              tooltip: _recording ? l.pauseTrack : l.resumeTrack,
              icon: Icon(
                _recording
                    ? Icons.pause_circle_outline
                    : Icons.play_circle_outline,
              ),
              onPressed: () => setState(() => _recording = !_recording),
            ),
          ],
        ),
        body: r == null
            ? const Center(child: CircularProgressIndicator())
            : Stack(
                children: [
                  RouteMap(
                    controller: _map,
                    stops: _stops,
                    track: _fullTrack,
                    start: r.start,
                    me: _me,
                    heading: _compass.heading,
                    onUserGesture: () {
                      if (_follow) setState(() => _follow = false);
                    },
                  ),
                  // Status GPS / rekam
                  Positioned(
                    top: 12,
                    left: 12,
                    child: _StatusPill(
                      color: _issue != null
                          ? cs.error
                          : _recording
                          ? Colors.red
                          : cs.outline,
                      text: _issue != null
                          ? locationIssueText(l, _issue!)
                          : _me == null
                          ? l.waitingGps
                          : '${_recording ? l.recording : l.paused} · '
                                '${l.gpsAccuracy(_accuracy?.round() ?? 0)} · '
                                '${l.housesCount(_stops.length)}',
                    ),
                  ),
                  Positioned(
                    top: 64,
                    right: 12,
                    child: FloatingActionButton.small(
                      heroTag: 'follow',
                      onPressed: () {
                        setState(() => _follow = true);
                        if (_me != null) _safeMove(_me!);
                      },
                      child: Icon(
                        _follow ? Icons.my_location : Icons.location_searching,
                      ),
                    ),
                  ),
                ],
              ),
        bottomNavigationBar: r == null
            ? null
            : Material(
                elevation: 8,
                color: cs.surface,
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.info_outline,
                              size: 16,
                              color: cs.onSurfaceVariant,
                            ),
                            const SizedBox(width: 6),
                            Expanded(child: HintText(l.recordHint)),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(0, 60),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                ),
                                onPressed: _me == null ? null : _addHouse,
                                icon: const Icon(Icons.add_home, size: 26),
                                label: Text(
                                  l.addHouse,
                                  style: const TextStyle(fontSize: 18),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: FilledButton.tonalIcon(
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(0, 60),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                ),
                                onPressed: _me == null
                                    ? null
                                    : () => _addHouse(building: true),
                                icon: const Icon(Icons.apartment, size: 26),
                                label: FittedBox(
                                  child: Text(
                                    l.addBuilding,
                                    style: const TextStyle(fontSize: 18),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton.outlined(
                              tooltip: l.finish,
                              style: IconButton.styleFrom(
                                minimumSize: const Size(60, 60),
                              ),
                              onPressed: _finish,
                              icon: const Icon(Icons.check),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.color, required this.text});
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      elevation: 2,
      color: cs.surface,
      shape: const StadiumBorder(),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.circle, size: 10, color: color),
            const SizedBox(width: 6),
            Text(text, style: const TextStyle(fontSize: 13)),
          ],
        ),
      ),
    );
  }
}
