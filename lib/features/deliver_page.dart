import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:vibration/vibration.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../data/db.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';
import '../services/geo.dart';
import '../services/heading_service.dart';
import '../services/location_service.dart';
import '../services/route_planner.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/route_map.dart';
import 'plan_page.dart';

/// Mode Antar: menuntun dari titik start ke rumah demi rumah, melewati
/// satu atau beberapa wilayah sesuai [plan]. Sisi rumah sudah disesuaikan
/// arah jalan (wilayah yang dijalani mundur: kiri ⇄ kanan).
class DeliverPage extends StatefulWidget {
  const DeliverPage({
    super.key,
    required this.plan,
    this.areaColors = const {},
  });
  final DeliveryPlan plan;
  final Map<int, Color> areaColors;

  @override
  State<DeliverPage> createState() => _DeliverPageState();
}

class _DeliverPageState extends State<DeliverPage> {
  static const double arriveRadius = 15; // m: dianggap sudah di depan rumah
  static const double leaveRadius = 35; // m: dianggap sudah lewat
  static const double startRadius = 25;

  final db = AppDb.instance;
  final _map = MapController();
  final _compass = HeadingService();
  late final List<Stop> _stops = widget.plan.stops;
  late final List<int> _segOf = widget.plan.segmentOfStop;
  late final LatLng? _startPoint = planStartPoint(widget.plan);
  bool _ready = false;
  final DateTime _startedAt = DateTime.now();
  double _walked = 0;
  LatLng? _lastWalk;
  bool _recorded = false;
  List<NewspaperType> _types = [];
  final Set<int> _done = {};
  int _idx = 0;
  bool _atStart = false; // sudah sampai/lewati titik start
  bool _arrived = false;
  bool _autoAdvance = true;
  bool _follow = true;
  LatLng? _me;
  final List<LatLng> _myTrack = [];
  LocationIssue? _issue;
  StreamSubscription? _sub;

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
    _compass.start();
    _init();
  }

  Future<void> _init() async {
    _types = await db.papers();
    _atStart = _startPoint == null;
    _ready = true;
    _issue = await LocationService.ensurePermission();
    if (mounted) setState(() {});
    if (_issue != null) return;
    _sub = LocationService.stream().listen(_onPos);
  }

  @override
  void dispose() {
    _sub?.cancel();
    _compass.dispose();
    WakelockPlus.disable();
    super.dispose();
  }

  void _safeMove(LatLng ll) {
    try {
      _map.move(ll, _map.camera.zoom);
    } catch (_) {}
  }

  Stop? get _current => _idx >= 0 && _idx < _stops.length ? _stops[_idx] : null;

  /// Target saat ini: titik start (bila belum sampai) atau rumah berikutnya.
  LatLng? get _target => !_atStart ? _startPoint : _current?.pos;

  bool get _multi => widget.plan.segments.length > 1;

  /// Nomor yang ditampilkan: urutan gabungan, atau nomor rekaman bila
  /// hanya satu wilayah yang dijalani maju.
  String _label(int i) => _multi || widget.plan.segments.first.reversed
      ? '${i + 1}'
      : '${_stops[i].seq}';

  Color _colorOf(int i) =>
      widget.areaColors[widget.plan.segments[_segOf[i]].area.id] ??
      Theme.of(context).colorScheme.primary;

  /// Simpan ke Riwayat (sekali), bila ada rumah yang sudah diantar.
  Future<void> _saveRecord() async {
    if (_recorded || _done.isEmpty) return;
    _recorded = true;
    final segs = widget.plan.segments;
    await db.saveDelivery(
      DeliveryRecord(
        startedAt: _startedAt,
        finishedAt: DateTime.now(),
        areaIds: [for (final s in segs) s.area.id!],
        areaNames: [for (final s in segs) s.area.name],
        done: _done.length,
        skipped: _stops.length - _done.length,
        distanceM: _walked,
      ),
    );
  }

  void _onPos(Position p) {
    final ll = p.latLng;
    _me = ll;
    _compass.position = ll;
    if (p.accuracy < 30) {
      if (_lastWalk != null) _walked += distanceM(_lastWalk!, ll);
      _lastWalk = ll;
    }
    if (_myTrack.isEmpty || distanceM(_myTrack.last, ll) >= 2) {
      _myTrack.add(ll);
      if (_myTrack.length > 50) _myTrack.removeAt(0);
    }
    if (!_atStart) {
      if (distanceM(ll, _startPoint!) <= startRadius) {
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
    final l = L10n.of(context);
    final skipped = _stops.length - _done.length;
    await showDialog(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.celebration_outlined, size: 40),
        title: Text(l.finishedTitle),
        content: Text(
          [
            l.deliveredCount(_done.length),
            if (skipped > 0) l.skippedCount(skipped),
          ].join(' · '),
        ),
        actions: [
          if (skipped > 0)
            TextButton(
              onPressed: () {
                Navigator.pop(c);
                final first = _stops.indexWhere((s) => !_done.contains(s.id));
                if (first >= 0) _jumpTo(first);
              },
              child: Text(l.goSkipped),
            ),
          FilledButton(
            onPressed: () {
              Navigator.pop(c);
              Navigator.pop(context);
            },
            child: Text(l.close),
          ),
        ],
      ),
    );
  }

  /// Panah relatif: ke mana target dibanding arah jalan saat ini.
  /// Pakai arah hadap HP (kompas) bila ada: panah langsung benar walau
  /// pengguna berdiri diam. Tanpa kompas: arah jalan dari jejak GPS.
  double? _relativeAngle(double? compass) {
    final me = _me, t = _target;
    if (me == null || t == null) return null;
    final heading = compass ?? travelHeadingFromTrack(_myTrack, lookBackM: 6);
    if (heading == null) return null;
    return angleDiff(heading, bearingDeg(me, t));
  }

  void _showPhotos(Stop s, int initial) {
    final l = L10n.of(context);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            title: Text(
              stopTitle(l, s),
              style: const TextStyle(color: Colors.white),
            ),
          ),
          body: PageView(
            controller: PageController(initialPage: initial),
            children: [
              for (final ph in s.photos)
                InteractiveViewer(
                  child: LocalImage(ph.path, fit: BoxFit.contain),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    final total = _stops.length;
    final segs = widget.plan.segments;
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _saveRecord();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            segs.length == 1
                ? segs.first.area.name
                : (_current != null
                      ? segs[_segOf[_idx]].area.name
                      : l.delivery),
          ),
          bottom: total == 0
              ? null
              : PreferredSize(
                  preferredSize: const Size.fromHeight(22),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              minHeight: 8,
                              value: _done.length / total,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          '${_done.length}/$total',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ),
          actions: [
            IconButton(
              tooltip: l.autoAdvanceTip,
              icon: Icon(
                _autoAdvance
                    ? Icons.fast_forward_rounded
                    : Icons.touch_app_outlined,
              ),
              onPressed: () {
                setState(() => _autoAdvance = !_autoAdvance);
                toast(context, _autoAdvance ? l.autoOn : l.autoOff);
              },
            ),
          ],
        ),
        body: !_ready
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  Expanded(
                    child: Stack(
                      children: [
                        RouteMap(
                          controller: _map,
                          stops: _stops,
                          extraTracks: [for (final s in segs) s.area.track],
                          start: _startPoint,
                          me: _me,
                          labels: [
                            for (var i = 0; i < _stops.length; i++) _label(i),
                          ],
                          markerColor: _multi ? _colorOf : null,
                          highlightIndex: _atStart ? _idx : null,
                          doneIds: _done,
                          onStopTap: _jumpTo,
                          heading: _compass.heading,
                          onUserGesture: () {
                            if (_follow) setState(() => _follow = false);
                          },
                        ),
                        Positioned(
                          top: 64,
                          left: 12,
                          child: ValueListenableBuilder<bool>(
                            valueListenable: _compass.needsCalibration,
                            builder: (context, bad, _) => !bad
                                ? const SizedBox.shrink()
                                : FloatingActionButton.small(
                                    heroTag: 'calibrate',
                                    tooltip: L10n.of(context).compassCalibrate,
                                    backgroundColor: Theme.of(
                                      context,
                                    ).colorScheme.errorContainer,
                                    onPressed: _showCalibration,
                                    child: const Icon(
                                      Icons.explore_off_outlined,
                                    ),
                                  ),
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
                              _follow
                                  ? Icons.my_location
                                  : Icons.location_searching,
                            ),
                          ),
                        ),
                        if (_issue != null)
                          Positioned(
                            bottom: 8,
                            left: 8,
                            right: 8,
                            child: Material(
                              color: cs.errorContainer,
                              borderRadius: BorderRadius.circular(12),
                              child: Padding(
                                padding: const EdgeInsets.all(10),
                                child: Text(
                                  locationIssueText(l, _issue!),
                                  style: TextStyle(color: cs.onErrorContainer),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  _buildCard(),
                ],
              ),
      ),
    );
  }

  /// Nama wilayah rumah saat ini; disorot saat baru masuk wilayah lain.
  Widget _areaStrip() {
    final l = L10n.of(context);
    final seg = widget.plan.segments[_segOf[_idx]];
    final boundary = _idx > 0 && _segOf[_idx] != _segOf[_idx - 1];
    final color = _colorOf(_idx);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: boundary ? color : color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            boundary ? Icons.flag_circle_outlined : Icons.place_outlined,
            size: 18,
            color: boundary ? onColor(color) : color,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              boundary ? l.newArea(seg.area.name) : seg.area.name,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: boundary ? onColor(color) : null,
              ),
            ),
          ),
          if (seg.reversed)
            Icon(
              Icons.swap_horiz_rounded,
              size: 18,
              color: boundary ? onColor(color) : color,
            ),
        ],
      ),
    );
  }

  Widget _directionArrow() => ValueListenableBuilder<double?>(
    valueListenable: _compass.heading,
    builder: (context, compass, _) {
      final rel = _relativeAngle(compass);
      if (rel == null) return const SizedBox(width: 40);
      return Transform.rotate(
        angle: rel * math.pi / 180,
        child: Icon(
          Icons.navigation_rounded,
          size: 40,
          color: Theme.of(context).colorScheme.primary,
        ),
      );
    },
  );

  void _showCalibration() {
    final l = L10n.of(context);
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.explore_outlined, size: 40),
        title: Text(l.compassCalibrate),
        content: Text(l.compassCalibrateBody),
        actions: [
          FilledButton(onPressed: () => Navigator.pop(c), child: Text(l.close)),
        ],
      ),
    );
  }

  Widget _buildCard() {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final dist = (_me != null && _target != null)
        ? distanceM(_me!, _target!)
        : null;

    // ---- Menuju titik start ----
    if (!_atStart) {
      return _CardShell(
        color: cs.secondaryContainer,
        child: Row(
          children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: Colors.green.shade700,
              child: const Icon(Icons.flag, color: Colors.white),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l.toStart,
                    style: tt.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    dist == null ? l.waitingGps : formatDistance(dist),
                    style: tt.titleLarge,
                  ),
                ],
              ),
            ),
            _directionArrow(),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: () => setState(() => _atStart = true),
              child: Text(l.start),
            ),
          ],
        ),
      );
    }

    final s = _current;
    if (s == null) {
      return _CardShell(
        child: Center(child: Text(l.allDone, style: tt.titleMedium)),
      );
    }

    return _CardShell(
      color: _arrived
          ? Color.alphaBlend(arrivalColor.withValues(alpha: 0.18), cs.surface)
          : null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_arrived)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: BoxDecoration(
                color: arrivalColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.where_to_vote, color: Colors.white),
                  const SizedBox(width: 6),
                  Text(
                    l.arrivedHere,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          if (_multi) _areaStrip(),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Foto rumah
              GestureDetector(
                onTap: s.photos.isEmpty ? null : () => _showPhotos(s, 0),
                child: Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: s.photos.isEmpty
                          ? const HousePlaceholder(width: 140, height: 140)
                          : LocalImage(
                              s.photos.first.path,
                              width: 140,
                              height: 140,
                            ),
                    ),
                    if (s.photos.length > 1)
                      Positioned(
                        right: 6,
                        bottom: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '+${s.photos.length - 1}',
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _colorOf(_idx),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            _label(_idx),
                            style: TextStyle(
                              color: onColor(_colorOf(_idx)),
                              fontWeight: FontWeight.w900,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            s.houseNo.isEmpty ? '' : s.houseNo,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (s.namePlate.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          s.namePlate,
                          style: tt.titleMedium?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ),
                    const SizedBox(height: 8),
                    SideBadge(s.side, big: true),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        _directionArrow(),
                        const SizedBox(width: 4),
                        Text(
                          dist == null ? 'GPS…' : formatDistance(dist),
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          PaperChips(papers: s.papers, types: _types, big: true),
          if (s.note.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.sticky_note_2_outlined, size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(s.note, style: const TextStyle(fontSize: 16)),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              IconButton.outlined(
                tooltip: l.previous,
                onPressed: _idx > 0 ? _prev : null,
                icon: const Icon(Icons.undo),
              ),
              const SizedBox(width: 8),
              OutlinedButton(onPressed: _skip, child: Text(l.skip)),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
                  onPressed: _markDone,
                  icon: const Icon(Icons.check_rounded, size: 28),
                  label: Text(l.done, style: const TextStyle(fontSize: 20)),
                ),
              ),
            ],
          ),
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
    elevation: 10,
    color: color ?? Theme.of(context).colorScheme.surface,
    borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: child,
      ),
    ),
  );
}
