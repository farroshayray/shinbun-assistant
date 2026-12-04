import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../data/db.dart';
import '../data/models.dart';
import '../services/geo.dart';
import '../services/location_service.dart';
import '../widgets/common.dart';
import '../widgets/route_map.dart';
import 'stop_edit_page.dart';

/// Mode Rekam: menyusuri rute sambil merekam jejak GPS dan menambah rumah.
class RecordPage extends StatefulWidget {
  const RecordPage({super.key, required this.routeId});
  final int routeId;

  @override
  State<RecordPage> createState() => _RecordPageState();
}

class _RecordPageState extends State<RecordPage> {
  final db = AppDb.instance;
  final _map = MapController();
  DeliveryRoute? _route;
  List<Stop> _stops = [];
  final List<LatLng> _newTrack = [];
  LatLng? _me;
  double? _accuracy;
  double? _compass;
  bool _follow = true;
  bool _recording = true;
  String? _error;
  StreamSubscription? _posSub, _compassSub;

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
    _init();
  }

  Future<void> _init() async {
    _route = await db.route(widget.routeId);
    _stops = await db.stops(widget.routeId);
    _error = await LocationService.ensurePermission();
    if (mounted) setState(() {});
    if (_error != null) return;
    _posSub = LocationService.stream().listen((p) {
      final ll = p.latLng;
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
    _compassSub = FlutterCompass.events?.listen((e) {
      _compass = e.headingForCameraMode ?? e.heading;
    });
  }

  void _safeMove(LatLng ll) {
    try {
      _map.move(ll, _map.camera.zoom);
    } catch (_) {/* peta belum siap */}
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _compassSub?.cancel();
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
    await db.saveRoute(_route!);
  }

  Future<void> _setStartHere() async {
    if (_me == null) return;
    _route = _route!.copyWith(start: _me);
    await db.saveRoute(_route!);
    setState(() {});
    if (mounted) toast(context, 'Titik start disimpan');
  }

  Future<void> _addHouse() async {
    final pos = _me;
    if (pos == null) {
      toast(context, 'Menunggu sinyal GPS…');
      return;
    }
    // Sisi: bandingkan arah jalan (dari jejak) dengan arah HP ke rumah.
    final travel = travelHeadingFromTrack(_fullTrack);
    final facing = _compass;
    final side = (travel != null && facing != null)
        ? sideFromHeadings(travel, facing)
        : null;

    await _saveTrack();
    if (!mounted) return;
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => StopEditPage(
          routeId: widget.routeId,
          newPos: pos,
          suggestedSide: side,
          openCamera: true,
        ),
      ),
    );
    if (saved == true) {
      _stops = await db.stops(widget.routeId);
      if (mounted) setState(() {});
    }
  }

  Future<void> _finish() async {
    await _saveTrack();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final r = _route;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _finish();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text('Rekam: ${r?.name ?? ''}'),
          actions: [
            IconButton(
              tooltip: 'Jadikan titik start',
              icon: const Icon(Icons.flag),
              onPressed: _setStartHere,
            ),
            IconButton(
              tooltip: _recording ? 'Jeda rekam jejak' : 'Lanjut rekam jejak',
              icon: Icon(_recording ? Icons.pause : Icons.play_arrow),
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
                    onUserGesture: () {
                      if (_follow) setState(() => _follow = false);
                    },
                  ),
                  Positioned(
                    top: 56,
                    right: 12,
                    child: FloatingActionButton.small(
                      heroTag: 'follow',
                      onPressed: () {
                        setState(() => _follow = true);
                        if (_me != null) _safeMove(_me!);
                      },
                      child: Icon(_follow
                          ? Icons.my_location
                          : Icons.location_searching),
                    ),
                  ),
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 16,
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              _error ??
                                  (_me == null
                                      ? 'Menunggu GPS…'
                                      : 'GPS ±${_accuracy?.round()} m · '
                                          '${_stops.length} rumah · '
                                          '${_recording ? '● merekam jejak' : '❚❚ jeda'}'),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Berdiri di depan rumah, hadapkan HP ke rumah, '
                              'lalu tekan + Rumah.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  fontSize: 12, color: Colors.black54),
                            ),
                            const SizedBox(height: 8),
                            Row(children: [
                              Expanded(
                                flex: 2,
                                child: FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                      padding: const EdgeInsets.all(18)),
                                  onPressed: _me == null ? null : _addHouse,
                                  icon: const Icon(Icons.add_home, size: 28),
                                  label: const Text('+ Rumah',
                                      style: TextStyle(fontSize: 20)),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.all(18)),
                                  onPressed: _finish,
                                  child: const Text('Selesai'),
                                ),
                              ),
                            ]),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
