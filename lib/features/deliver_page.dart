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
import '../services/pip_service.dart';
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
    this.resume,
  });
  final DeliveryPlan plan;
  final Map<int, Color> areaColors;

  /// Progres belum selesai yang dilanjutkan (null = pengantaran baru).
  final DeliveryRecord? resume;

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
  DateTime _startedAt = DateTime.now();
  double _walked = 0;
  LatLng? _lastWalk;

  /// Catatan di Riwayat untuk pengantaran ini. Progres disimpan otomatis
  /// setiap ada perubahan (status "belum selesai"), jadi tetap aman walau
  /// aplikasi tertutup tiba-tiba.
  int? _recordId;
  Future<void> _saving = Future.value();

  /// true setelah ditandai selesai / dihapus: tidak disimpan lagi.
  bool _closed = false;
  late final AppLifecycleListener _life;
  List<NewspaperType> _types = [];
  final Set<int> _done = {};

  /// Gedung mode ke pintu: indeks kamar aktif yang sudah diantar / dilewati.
  final Map<int, Set<int>> _unitsDone = {};
  final Map<int, Set<int>> _unitsSkipped = {};
  late final int _totalHouseholds = householdsOf(_stops);
  int _idx = 0;
  bool _atStart = false; // sudah sampai/lewati titik start
  bool _arrived = false;

  /// Maju otomatis setelah lewat rumah. Default OFF; selanjutnya mengikuti
  /// pilihan terakhir pengguna (disimpan di pengaturan).
  static const _autoAdvanceKey = 'auto_advance';
  bool _autoAdvance = false;

  /// true setelah pengguna memilih keluar (lolos dari konfirmasi).
  bool _leaving = false;
  bool _pipSupported = false;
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
    _life = AppLifecycleListener(
      onStateChange: (st) {
        if (st == AppLifecycleState.paused ||
            st == AppLifecycleState.hidden ||
            st == AppLifecycleState.detached) {
          _persist();
        }
      },
    );
    PipService.instance.setAuto(true).then((ok) {
      if (mounted) setState(() => _pipSupported = ok);
    });
    _init();
  }

  Future<void> _init() async {
    _types = await db.papers();
    _autoAdvance = await db.getSetting(_autoAdvanceKey) == '1';
    _atStart = _startPoint == null;
    _restore();
    _ready = true;
    _issue = await LocationService.ensurePermission();
    if (mounted) setState(() {});
    if (_issue != null) return;
    _sub = LocationService.stream().listen(_onPos);
  }

  @override
  void dispose() {
    _persist(); // keluar tanpa lewat dialog (mis. sistem menutup halaman)
    _life.dispose();
    _sub?.cancel();
    _compass.dispose();
    PipService.instance.setAuto(false);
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

  /// Kembalikan keadaan dari progres yang dilanjutkan.
  void _restore() {
    final r = widget.resume, st = r?.state;
    if (r == null || st == null) return;
    _recordId = r.id;
    _startedAt = r.startedAt;
    _walked = st.walked;
    final byId = {for (final s in _stops) s.id: s};
    _done.addAll(st.doneStops.where(byId.containsKey));
    for (final (src, dst) in [
      (st.unitsDone, _unitsDone),
      (st.unitsSkipped, _unitsSkipped),
    ]) {
      src.forEach((id, units) {
        final s = byId[id];
        if (s == null || !_isDoor(s)) return;
        final n = s.activeUnits.length;
        final ok = units.where((u) => u < n).toSet();
        if (ok.isNotEmpty) dst[id] = ok;
      });
    }
    _atStart = st.atStart || _startPoint == null;
    var i = st.currentStopId == null
        ? -1
        : _stops.indexWhere((s) => s.id == st.currentStopId);
    if (i < 0 || _done.contains(_stops[i].id)) {
      i = _stops.indexWhere((s) => !_done.contains(s.id));
    }
    _idx = i < 0 ? 0 : i;
  }

  bool get _hasProgress => _doneCount > 0 || _idx > 0;

  /// Simpan progres ke Riwayat. [finished] = tandai selesai (bukan lagi
  /// "belum selesai"). Penulisan diantrekan agar tidak saling mendahului.
  Future<void> _persist({bool finished = false}) {
    if (_closed || !_ready) return _saving;
    if (finished) _closed = true;
    if (_recordId == null && !_hasProgress) return _saving;
    final segs = widget.plan.segments;
    final done = _doneCount;
    final rec = DeliveryRecord(
      startedAt: _startedAt,
      finishedAt: DateTime.now(),
      areaIds: [for (final s in segs) s.area.id!],
      areaNames: [for (final s in segs) s.area.name],
      done: done,
      skipped: _totalHouseholds - done,
      distanceM: _walked,
      status: finished ? DeliveryStatus.done : DeliveryStatus.unfinished,
      state: DeliveryState(
        segments: [
          for (final s in segs) (areaId: s.area.id!, reversed: s.reversed),
        ],
        doneStops: {..._done},
        unitsDone: {
          for (final e in _unitsDone.entries) e.key: {...e.value},
        },
        unitsSkipped: {
          for (final e in _unitsSkipped.entries) e.key: {...e.value},
        },
        currentStopId: _current?.id,
        atStart: _atStart,
        walked: _walked,
      ),
    );
    return _saving = _saving
        .then((_) async {
          if (finished && done == 0) {
            // Tidak ada yang diantar: tidak perlu catatan.
            if (_recordId != null) await db.deleteDelivery(_recordId!);
            _recordId = null;
            return;
          }
          _recordId = await db.saveDelivery(rec.withId(_recordId));
        })
        .catchError((Object _) {});
  }

  /// Ubah keadaan lalu simpan progres.
  void _change(VoidCallback f) {
    setState(f);
    _persist();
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
        _persist();
      }
    } else if (_current != null) {
      final d = distanceM(ll, _current!.pos);
      if (!_arrived && d <= arriveRadius) {
        _arrived = true;
        _buzz();
      } else if (_arrived &&
          _autoAdvance &&
          d >= leaveRadius &&
          !_isDoor(_current!)) {
        // Gedung mode ke pintu tidak ditutup otomatis: kamar dicentang manual.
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

  bool _isDoor(Stop s) => s.isBuilding && s.dropMode == DropMode.door;

  /// Kamar berikutnya (indeks di activeUnits) di gedung mode ke pintu.
  int? _nextUnit(Stop s) {
    final done = _unitsDone[s.id] ?? const {};
    final skipped = _unitsSkipped[s.id] ?? const {};
    final n = s.activeUnits.length;
    for (var i = 0; i < n; i++) {
      if (!done.contains(i) && !skipped.contains(i)) return i;
    }
    return null;
  }

  /// Jumlah rumah tangga yang sudah diantar (kamar dihitung satu per satu).
  int get _doneCount {
    var n = 0;
    for (final s in _stops) {
      if (_isDoor(s)) {
        n += _unitsDone[s.id]?.length ?? 0;
      } else if (_done.contains(s.id)) {
        n += s.households;
      }
    }
    return n;
  }

  void _markDone() {
    final s = _current;
    if (s == null) return;
    _change(() {
      if (_isDoor(s)) {
        final u = _nextUnit(s);
        if (u != null) (_unitsDone[s.id!] ??= {}).add(u);
        if (_nextUnit(s) != null) return; // masih ada kamar
        if ((_unitsDone[s.id] ?? const {}).length == s.activeUnits.length) {
          _done.add(s.id!);
        }
      } else {
        _done.add(s.id!);
      }
      _goNext();
    });
  }

  /// Ketuk kamar di kartu (mode ke pintu): centang / batalkan.
  void _toggleUnit(Stop s, int i) => _change(() {
    final done = _unitsDone[s.id!] ??= {};
    if (!done.remove(i)) {
      done.add(i);
      _unitsSkipped[s.id]?.remove(i);
    }
    if (done.length == s.activeUnits.length) {
      _done.add(s.id!);
      _goNext();
    } else {
      _done.remove(s.id);
    }
  });

  void _goNext() {
    _arrived = false;
    var i = _idx + 1;
    while (i < _stops.length && _done.contains(_stops[i].id)) {
      i++;
    }
    _idx = i;
    if (_idx >= _stops.length) _finishedDialog();
  }

  void _skip() => _change(() {
    final s = _current;
    if (s != null && _isDoor(s)) {
      final u = _nextUnit(s);
      if (u != null) (_unitsSkipped[s.id!] ??= {}).add(u);
      if (_nextUnit(s) != null) return; // lewati satu kamar saja
    }
    _goNext();
  });

  void _prev() => _change(() {
    _arrived = false;
    if (_idx > 0) _idx--;
    final s = _stops[_idx];
    _done.remove(s.id);
    _unitsDone.remove(s.id);
    _unitsSkipped.remove(s.id);
  });

  void _jumpTo(int i) => _change(() {
    _atStart = true;
    _arrived = false;
    _idx = i;
    _done.remove(_stops[i].id);
    _unitsSkipped.remove(_stops[i].id); // kamar yang dilewati dicoba lagi
  });

  /// Atur progres manual: mulai dari titik [i]. Bila [markBefore], semua
  /// titik sebelumnya ditandai sudah diantar (mis. setelah tidak sengaja
  /// keluar padahal sudah sampai titik tertentu).
  void _startFrom(int i, {required bool markBefore}) => _change(() {
    if (markBefore) {
      for (var k = 0; k < i; k++) {
        final s = _stops[k];
        _done.add(s.id!);
        if (_isDoor(s)) {
          _unitsDone[s.id!] = {
            for (var u = 0; u < s.activeUnits.length; u++) u,
          };
          _unitsSkipped.remove(s.id);
        }
      }
    }
    _atStart = true;
    _arrived = false;
    _idx = i;
    _done.remove(_stops[i].id);
    _unitsSkipped.remove(_stops[i].id);
  });

  /// Daftar semua titik yang akan dilewati; ketuk untuk loncat ke sana.
  Future<void> _showStopList() async {
    final l = L10n.of(context);
    final picked = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.95,
        builder: (c, scroll) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
              child: Text(
                l.stopListTitle,
                style: Theme.of(c).textTheme.titleLarge,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                l.stopListHint,
                style: TextStyle(
                  color: Theme.of(c).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            Expanded(
              child: ListView.builder(
                controller: scroll,
                itemCount: _stops.length,
                itemBuilder: (c, i) => _stopListTile(c, i),
              ),
            ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    final markBefore = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.low_priority, size: 36),
        title: Text(l.startFromTitle(_label(picked))),
        content: Text(l.startFromBody),
        actionsOverflowDirection: VerticalDirection.up,
        actionsOverflowButtonSpacing: 4,
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: Text(l.cancel)),
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(l.startFromMoveOnly),
          ),
          if (picked > 0)
            FilledButton.icon(
              onPressed: () => Navigator.pop(c, true),
              icon: const Icon(Icons.done_all),
              label: Text(l.startFromMarkBefore),
            ),
        ],
      ),
    );
    if (markBefore == null) return;
    _startFrom(picked, markBefore: markBefore);
    if (mounted) {
      toast(context, l.progressUpdated(_doneCount, _totalHouseholds));
    }
  }

  Widget _stopListTile(BuildContext c, int i) {
    final l = L10n.of(c);
    final cs = Theme.of(c).colorScheme;
    final s = _stops[i];
    final isCurrent = _atStart && i == _idx;
    final done = _done.contains(s.id);
    final doorDone = _isDoor(s) ? (_unitsDone[s.id]?.length ?? 0) : 0;
    final color = _colorOf(i);
    final showArea = _multi && (i == 0 || _segOf[i] != _segOf[i - 1]);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showArea)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 2),
            child: Text(
              widget.plan.segments[_segOf[i]].area.name,
              style: TextStyle(color: color, fontWeight: FontWeight.w800),
            ),
          ),
        ListTile(
          selected: isCurrent,
          selectedTileColor: cs.primaryContainer.withValues(alpha: 0.5),
          onTap: () => Navigator.pop(c, i),
          leading: Container(
            width: 40,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: done ? cs.surfaceContainerHighest : color,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              _label(i),
              style: TextStyle(
                color: done ? cs.onSurfaceVariant : onColor(color),
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          title: Text(
            stopTitle(l, s),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              decoration: done ? TextDecoration.lineThrough : null,
              color: done ? cs.onSurfaceVariant : null,
            ),
          ),
          subtitle: s.isBuilding
              ? Text(
                  _isDoor(s)
                      ? '${l.roomsCount(s.activeUnits.length)} · $doorDone/${s.activeUnits.length}'
                      : l.roomsCount(s.activeUnits.length),
                )
              : null,
          trailing: done
              ? Icon(Icons.check_circle, color: cs.primary)
              : isCurrent
              ? Icon(Icons.navigation_rounded, color: cs.primary)
              : SideBadge(s.side),
        ),
      ],
    );
  }

  Future<void> _finishedDialog() async {
    await Future<void>.delayed(Duration.zero);
    if (!mounted) return;
    final l = L10n.of(context);
    final done = _doneCount;
    final skipped = _totalHouseholds - done;
    await showDialog(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.celebration_outlined, size: 40),
        title: Text(l.finishedTitle),
        content: Text(
          [
            l.deliveredCount(done),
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
              _exit('finish');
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
    final total = _totalHouseholds;
    final segs = widget.plan.segments;
    return PopScope(
      canPop: _leaving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmExit();
      },
      child: ValueListenableBuilder<bool>(
        valueListenable: PipService.instance.inPip,
        builder: (context, pip, page) => pip ? _pipView() : page!,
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
                                value: _doneCount / total,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            '$_doneCount/$total',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  ),
            actions: [
              IconButton(
                tooltip: l.stopListTitle,
                icon: const Icon(Icons.format_list_numbered),
                onPressed: _ready ? _showStopList : null,
              ),
              if (_pipSupported)
                IconButton(
                  tooltip: l.pipTip,
                  icon: const Icon(Icons.picture_in_picture_alt_outlined),
                  onPressed: PipService.instance.enterNow,
                ),
              IconButton(
                tooltip: l.autoAdvanceTip,
                icon: Icon(
                  _autoAdvance
                      ? Icons.fast_forward_rounded
                      : Icons.touch_app_outlined,
                ),
                onPressed: () {
                  setState(() => _autoAdvance = !_autoAdvance);
                  db.setSetting(_autoAdvanceKey, _autoAdvance ? '1' : '0');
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
                                      tooltip: L10n.of(
                                        context,
                                      ).compassCalibrate,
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
                                    style: TextStyle(
                                      color: cs.onErrorContainer,
                                    ),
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
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Keluar dari mode antar: selalu dengan konfirmasi.

  /// [how]: 'keep' = simpan sebagai belum selesai, 'finish' = tandai selesai,
  /// 'discard' = hapus progres.
  Future<void> _exit(String how) async {
    if (how == 'discard') {
      _closed = true;
      await _saving;
      if (_recordId != null) await db.deleteDelivery(_recordId!);
      _recordId = null;
    } else {
      await _persist(finished: how == 'finish');
    }
    if (!mounted) return;
    setState(() => _leaving = true);
    Navigator.pop(context);
  }

  Future<void> _confirmExit() async {
    final l = L10n.of(context);
    final done = _doneCount;
    final progress = _hasProgress || _recordId != null;
    final choice = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.exit_to_app, size: 36),
        title: Text(l.exitDeliveryTitle),
        content: Text(
          !progress
              ? l.exitNoProgress
              : l.exitDeliveryBody(done, _totalHouseholds),
        ),
        actionsOverflowDirection: VerticalDirection.up,
        actionsOverflowButtonSpacing: 4,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: Text(l.exitContinue),
          ),
          if (!progress)
            FilledButton(
              onPressed: () => Navigator.pop(c, 'keep'),
              child: Text(l.exitLeave),
            )
          else ...[
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(c).colorScheme.error,
              ),
              onPressed: () async {
                if (await confirm(c, l.exitDiscardConfirm) && c.mounted) {
                  Navigator.pop(c, 'discard');
                }
              },
              child: Text(l.exitDiscard),
            ),
            if (done > 0)
              OutlinedButton.icon(
                onPressed: () => Navigator.pop(c, 'finish'),
                icon: const Icon(Icons.flag_outlined),
                label: Text(l.exitFinishHere),
              ),
            FilledButton.icon(
              onPressed: () => Navigator.pop(c, 'keep'),
              icon: const Icon(Icons.bookmark_added_outlined),
              label: Text(l.exitSave),
            ),
          ],
        ],
      ),
    );
    if (choice == null) return; // lanjut antar
    await _exit(choice);
  }

  // ---------------------------------------------------------------------------
  // Picture-in-Picture: tampilan ringkas di jendela kecil mengambang.

  Widget _pipView() {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    final s = _current;
    final dist = (_me != null && _target != null)
        ? distanceM(_me!, _target!)
        : null;
    final distText = dist == null ? 'GPS…' : formatDistance(dist);

    Widget body;
    if (!_atStart) {
      body = Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.flag, size: 48, color: Colors.green.shade700),
          Text(
            l.toStart,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [_directionArrow(), _pipDistance(distText)],
          ),
        ],
      );
    } else if (s == null) {
      body = Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.celebration_outlined, size: 56, color: cs.primary),
          Text(
            l.allDone,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
        ],
      );
    } else {
      final door = _isDoor(s) ? _nextUnit(s) : null;
      final title = door != null
          ? unitTitle(l, s.activeUnits[door], door)
          : (s.isBuilding ? s.namePlate : s.houseNo);
      final papers = door != null ? s.activeUnits[door].papers : s.papers;
      body = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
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
              if (s.isBuilding) ...[
                const SizedBox(width: 4),
                Icon(Icons.apartment, size: 20, color: cs.tertiary),
              ],
              const Spacer(),
              Text(
                '$_doneCount/$_totalHouseholds',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: cs.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (title.isNotEmpty)
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900),
            ),
          const SizedBox(height: 6),
          SideBadge(s.side, big: true),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [_directionArrow(), _pipDistance(distText)],
          ),
          if (papers.isNotEmpty) ...[
            const SizedBox(height: 8),
            PaperChips(papers: papers, types: _types),
          ],
        ],
      );
    }

    // Didesain pada ukuran tetap lalu diskalakan ke ukuran jendela PiP.
    return Material(
      color: _arrived
          ? Color.alphaBlend(arrivalColor.withValues(alpha: 0.25), cs.surface)
          : cs.surface,
      child: Center(
        child: FittedBox(
          child: SizedBox(
            width: 220,
            height: 275,
            child: Padding(padding: const EdgeInsets.all(12), child: body),
          ),
        ),
      ),
    );
  }

  Widget _pipDistance(String text) => Text(
    text,
    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
  );

  /// Daftar kamar di kartu antar.
  ///  - Kotak surat: total koran + semua kamar (nomor besar + koran).
  ///  - Ke pintu: kamar berikutnya disorot, sisanya bisa dicentang manual.
  Widget _unitsPanel(Stop s) {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    final units = s.activeUnits;
    final door = _isDoor(s);
    final next = door ? _nextUnit(s) : null;
    final done = _unitsDone[s.id] ?? const {};
    final skipped = _unitsSkipped[s.id] ?? const {};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (door && next != null)
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: cs.primaryContainer,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      l.nextRoom,
                      style: TextStyle(
                        color: cs.onPrimaryContainer,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      l.roomsLeft(units.length - done.length),
                      style: TextStyle(color: cs.onPrimaryContainer),
                    ),
                  ],
                ),
                Text(
                  unitTitle(l, units[next], next),
                  style: TextStyle(
                    color: cs.onPrimaryContainer,
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                PaperChips(
                  papers: units[next].papers,
                  types: _types,
                  big: true,
                ),
                if (units[next].note.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      units[next].note,
                      style: TextStyle(color: cs.onPrimaryContainer),
                    ),
                  ),
              ],
            ),
          )
        else if (!door)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: PaperChips(papers: s.papers, types: _types, big: true),
          ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 150),
          child: SingleChildScrollView(
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var i = 0; i < units.length; i++)
                  _UnitChip(
                    unit: units[i],
                    title: unitTitle(l, units[i], i),
                    types: _types,
                    done: done.contains(i),
                    skipped: skipped.contains(i),
                    current: i == next,
                    onTap: door ? () => _toggleUnit(s, i) : null,
                  ),
              ],
            ),
          ),
        ),
      ],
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
                            s.isBuilding ? s.namePlate : s.houseNo,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if ((s.isBuilding ? s.houseNo : s.namePlate).isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          s.isBuilding ? s.houseNo : s.namePlate,
                          style: tt.titleMedium?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ),
                    if (s.isBuilding) ...[
                      const SizedBox(height: 6),
                      _BuildingModeChip(stop: s),
                    ],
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
          if (s.isBuilding)
            _unitsPanel(s)
          else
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
                  label: FittedBox(
                    child: Text(
                      _isDoor(s) && _nextUnit(s) != null
                          ? '${l.done} · ${unitTitle(l, s.activeUnits[_nextUnit(s)!], _nextUnit(s)!)}'
                          : l.done,
                      style: const TextStyle(fontSize: 20),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Label cara antar gedung + jumlah kamar.
class _BuildingModeChip extends StatelessWidget {
  const _BuildingModeChip({required this.stop});
  final Stop stop;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    final door = stop.dropMode == DropMode.door;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: cs.tertiaryContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            door
                ? Icons.door_front_door_outlined
                : Icons.markunread_mailbox_outlined,
            size: 16,
            color: cs.onTertiaryContainer,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              '${door ? l.dropDoor : l.dropMailbox} · '
              '${l.roomsCount(stop.activeUnits.length)}',
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: cs.onTertiaryContainer,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Satu kamar di kartu antar: nomor besar + koran kecil.
class _UnitChip extends StatelessWidget {
  const _UnitChip({
    required this.unit,
    required this.title,
    required this.types,
    required this.done,
    required this.skipped,
    required this.current,
    this.onTap,
  });

  final Unit unit;
  final String title;
  final List<NewspaperType> types;
  final bool done, skipped, current;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bg = done
        ? cs.surfaceContainerHighest
        : current
        ? cs.primary
        : cs.surfaceContainerHigh;
    final fg = current && !done ? cs.onPrimary : cs.onSurface;
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 5, 8, 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (done)
                Icon(Icons.check_circle, size: 16, color: cs.primary)
              else if (skipped)
                Icon(Icons.skip_next, size: 16, color: cs.error),
              if (done || skipped) const SizedBox(width: 3),
              Text(
                title,
                style: TextStyle(
                  color: fg,
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                  decoration: done ? TextDecoration.lineThrough : null,
                ),
              ),
              const SizedBox(width: 6),
              for (final t in types)
                if ((unit.papers[t.id] ?? 0) > 0)
                  Container(
                    margin: const EdgeInsets.only(left: 2),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: Color(t.color),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        PaperName(
                          t.name,
                          romaji: t.romaji,
                          style: TextStyle(
                            color: onColor(Color(t.color)),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (unit.papers[t.id]! > 1)
                          Text(
                            '×${unit.papers[t.id]}',
                            style: TextStyle(
                              color: onColor(Color(t.color)),
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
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
