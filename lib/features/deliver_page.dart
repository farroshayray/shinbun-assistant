import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:vibration/vibration.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../data/db.dart';
import '../data/models.dart';
import '../services/geo.dart';
import '../services/location_service.dart';
import '../widgets/common.dart';
import '../widgets/route_map.dart';

/// Mode Antar: menuntun dari titik start ke rumah demi rumah.
class DeliverPage extends StatefulWidget {
  const DeliverPage({super.key, required this.routeId});
  final int routeId;

  @override
  State<DeliverPage> createState() => _DeliverPageState();
}

class _DeliverPageState extends State<DeliverPage> {
  static const double arriveRadius = 15; // m: dianggap sudah di depan rumah
  static const double leaveRadius = 35; // m: dianggap sudah lewat
  static const double startRadius = 25;

  final db = AppDb.instance;
  final _map = MapController();
  DeliveryRoute? _route;
  List<Stop> _stops = [];
  List<NewspaperType> _types = [];
  final Set<int> _done = {};
  int _idx = 0;
  bool _atStart = false; // sudah sampai/lewati titik start
  bool _arrived = false;
  bool _autoAdvance = true;
  bool _follow = true;
  LatLng? _me;
  final List<LatLng> _myTrack = [];
  String? _error;
  StreamSubscription? _sub;

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
    _init();
  }

  Future<void> _init() async {
    _route = await db.route(widget.routeId);
    _stops = await db.stops(widget.routeId, onlyActive: true);
    _types = await db.papers();
    _atStart = _route!.start == null;
    _error = await LocationService.ensurePermission();
    if (mounted) setState(() {});
    if (_error != null) return;
    _sub = LocationService.stream().listen(_onPos);
  }

  @override
  void dispose() {
    _sub?.cancel();
    WakelockPlus.disable();
    super.dispose();
  }

  void _safeMove(LatLng ll) {
    try {
      _map.move(ll, _map.camera.zoom);
    } catch (_) {}
  }

  Stop? get _current =>
      _idx >= 0 && _idx < _stops.length ? _stops[_idx] : null;

  /// Target saat ini: titik start (bila belum sampai) atau rumah berikutnya.
  LatLng? get _target => !_atStart ? _route?.start : _current?.pos;

  void _onPos(Position p) {
    final ll = p.latLng;
    _me = ll;
    if (_myTrack.isEmpty || distanceM(_myTrack.last, ll) >= 2) {
      _myTrack.add(ll);
      if (_myTrack.length > 50) _myTrack.removeAt(0);
    }
    if (!_atStart) {
      if (distanceM(ll, _route!.start!) <= startRadius) {
        _atStart = true;
        _buzz();
      }
    } else if (_current != null) {
      final d = distanceM(ll, _current!.pos);
      if (!_arrived && d <= arriveRadius) {
        _arrived = true;
        _buzz();
      } else if (_arrived && _autoAdvance && d >= leaveRadius) {
        _markDone();
      }
    }
    if (_follow) _safeMove(ll);
    if (mounted) setState(() {});
  }

  Future<void> _buzz() async {
    try {
      if (await Vibration.hasVibrator()) Vibration.vibrate(duration: 400);
    } catch (_) {}
  }

  void _markDone() {
    final s = _current;
    if (s == null) return;
    setState(() {
      _done.add(s.id!);
      _goNext();
    });
  }

  void _goNext() {
    _arrived = false;
    var i = _idx + 1;
    while (i < _stops.length && _done.contains(_stops[i].id)) {
      i++;
    }
    _idx = i;
    if (_idx >= _stops.length) _finishedDialog();
  }

  void _skip() => setState(_goNext);

  void _prev() => setState(() {
        _arrived = false;
        if (_idx > 0) _idx--;
        _done.remove(_stops[_idx].id);
      });

  void _jumpTo(int i) => setState(() {
        _atStart = true;
        _arrived = false;
        _idx = i;
        _done.remove(_stops[i].id);
      });

  Future<void> _finishedDialog() async {
    await Future<void>.delayed(Duration.zero);
    if (!mounted) return;
    final skipped = _stops.length - _done.length;
    await showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Selesai! 🎉'),
        content: Text('${_done.length} rumah diantar'
            '${skipped > 0 ? ', $skipped dilewati' : ''}.'),
        actions: [
          if (skipped > 0)
            TextButton(
              onPressed: () {
                Navigator.pop(c);
                final first =
                    _stops.indexWhere((s) => !_done.contains(s.id));
                if (first >= 0) _jumpTo(first);
              },
              child: const Text('Ke rumah yang dilewati'),
            ),
          FilledButton(
            onPressed: () {
              Navigator.pop(c);
              Navigator.pop(context);
            },
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  /// Panah relatif: ke mana target dibanding arah jalan saat ini.
  double? get _relativeAngle {
    final me = _me, t = _target;
    if (me == null || t == null) return null;
    final heading = travelHeadingFromTrack(_myTrack, lookBackM: 6);
    if (heading == null) return null;
    return angleDiff(heading, bearingDeg(me, t));
  }

  void _showPhotos(Stop s, int initial) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
              backgroundColor: Colors.black,
              foregroundColor: Colors.white,
              title: Text(s.title)),
          body: PageView(
            controller: PageController(initialPage: initial),
            children: [
              for (final ph in s.photos)
                InteractiveViewer(
                    child: LocalImage(ph.path, fit: BoxFit.contain)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = _route;
    return Scaffold(
      appBar: AppBar(
        title: Text(r == null
            ? 'Antar'
            : '${r.name}  ${_done.length}/${_stops.length}'),
        actions: [
          IconButton(
            tooltip: 'Maju otomatis saat sudah lewat',
            icon: Icon(_autoAdvance ? Icons.fast_forward : Icons.touch_app),
            onPressed: () {
              setState(() => _autoAdvance = !_autoAdvance);
              toast(
                  context,
                  _autoAdvance
                      ? 'Maju otomatis: ON'
                      : 'Maju otomatis: OFF (tekan Selesai)');
            },
          ),
        ],
      ),
      body: r == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: Stack(children: [
                    RouteMap(
                      controller: _map,
                      stops: _stops,
                      track: r.track,
                      start: r.start,
                      me: _me,
                      highlightIndex: _atStart ? _idx : null,
                      doneIds: _done,
                      onStopTap: _jumpTo,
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
                    if (_error != null)
                      Positioned(
                        bottom: 8,
                        left: 8,
                        right: 8,
                        child: Material(
                          color: Colors.red.shade100,
                          child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: Text(_error!)),
                        ),
                      ),
                  ]),
                ),
                _buildCard(),
              ],
            ),
    );
  }

  Widget _buildCard() {
    final dist = (_me != null && _target != null)
        ? distanceM(_me!, _target!)
        : null;
    final rel = _relativeAngle;
    final arrow = rel == null
        ? const SizedBox(width: 48)
        : Transform.rotate(
            angle: rel * 3.1415926535 / 180,
            child: const Icon(Icons.navigation, size: 48, color: Colors.blue),
          );

    // ---- Menuju titik start ----
    if (!_atStart) {
      return _CardShell(
        color: Colors.green.shade50,
        child: Row(children: [
          const Icon(Icons.flag, size: 40, color: Colors.green),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Menuju TITIK START',
                    style:
                        TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                Text(dist == null ? 'Menunggu GPS…' : formatDistance(dist),
                    style: const TextStyle(fontSize: 18)),
              ],
            ),
          ),
          arrow,
          const SizedBox(width: 8),
          FilledButton(
            onPressed: () => setState(() => _atStart = true),
            child: const Text('Mulai'),
          ),
        ]),
      );
    }

    final s = _current;
    if (s == null) {
      return const _CardShell(
          child: Center(
              child: Text('Semua rumah selesai.',
                  style: TextStyle(fontSize: 18))));
    }

    return _CardShell(
      color: _arrived ? Colors.yellow.shade100 : null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Foto rumah
              GestureDetector(
                onTap: s.photos.isEmpty ? null : () => _showPhotos(s, 0),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: s.photos.isEmpty
                      ? Container(
                          width: 140,
                          height: 140,
                          color: Colors.grey.shade300,
                          child: const Icon(Icons.home, size: 48))
                      : LocalImage(s.photos.first.path,
                          width: 140, height: 140),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('#${s.seq}  ${s.houseNo.isEmpty ? '' : s.houseNo}',
                        style: const TextStyle(
                            fontSize: 26, fontWeight: FontWeight.w900)),
                    if (s.namePlate.isNotEmpty)
                      Text(s.namePlate, style: const TextStyle(fontSize: 16)),
                    const SizedBox(height: 6),
                    SideBadge(s.side, big: true),
                    const SizedBox(height: 6),
                    Row(children: [
                      arrow,
                      const SizedBox(width: 4),
                      Text(
                        dist == null ? 'GPS…' : formatDistance(dist),
                        style: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                    ]),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          PaperChips(papers: s.papers, types: _types, big: true),
          if (s.note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('📝 ${s.note}', style: const TextStyle(fontSize: 16)),
            ),
          const SizedBox(height: 10),
          Row(children: [
            IconButton.outlined(
                tooltip: 'Sebelumnya',
                onPressed: _idx > 0 ? _prev : null,
                icon: const Icon(Icons.undo)),
            const SizedBox(width: 8),
            OutlinedButton(onPressed: _skip, child: const Text('Lewati')),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16)),
                onPressed: _markDone,
                icon: const Icon(Icons.check, size: 28),
                label: const Text('Selesai', style: TextStyle(fontSize: 20)),
              ),
            ),
          ]),
        ],
      ),
    );
  }
}

class _CardShell extends StatelessWidget {
  const _CardShell({required this.child, this.color});
  final Widget child;
  final Color? color;

  @override
  Widget build(BuildContext context) => Material(
        elevation: 8,
        color: color ?? Theme.of(context).colorScheme.surface,
        child: SafeArea(
          top: false,
          child: Padding(padding: const EdgeInsets.all(12), child: child),
        ),
      );
}
