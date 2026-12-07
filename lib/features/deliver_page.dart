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
import '../services/road_router.dart';
import '../services/route_guide.dart';
import '../services/route_planner.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/photo_viewer.dart';
import '../widgets/route_map.dart';
import 'plan_page.dart';
import 'stop_edit_page.dart';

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
  int get _totalHouseholds => householdsOf(_stops);
  int _idx = 0;
  bool _atStart = false; // sudah sampai/lewati titik start
  bool _arrived = false;

  /// Maju otomatis setelah lewat rumah. Default OFF; selanjutnya mengikuti
  /// pilihan terakhir pengguna (disimpan di pengaturan).
  static const _autoAdvanceKey = 'auto_advance';
  bool _autoAdvance = false;

  /// Tampilan navigasi (heading-up seperti Google Maps): peta berputar
  /// mengikuti arah jalan, posisi saya di bagian bawah, ada garis panduan &
  /// petunjuk belok. Default nyala; pilihan terakhir diingat.
  static const _navViewKey = 'nav_view';
  bool _navView = true;

  /// Rute dirapikan mengikuti jalan di peta offline (jejak asli tetap
  /// tersimpan; ini hanya tampilan saat antar). Diingat di pengaturan.
  static const _snapKey = 'snap_track';
  bool _snapTrack = false;
  bool _snapping = false;

  /// Ruas rute yang dirapikan (start → rumah 1 → rumah 2 → …, lihat
  /// [buildLegs]). Disimpan per susunan rute selama aplikasi terbuka.
  static final _legsCache = <String, List<List<LatLng>>>{};
  List<List<LatLng>>? _legs;
  String? _legsKey;
  List<LatLng>? _chain; // semua ruas digabung (untuk garis & panduan)

  /// Titik-titik rute sekarang: start (bila ada) lalu semua rumah.
  List<LatLng> get _chainPoints => [
    if (_startPoint != null) _startPoint,
    for (final s in _stops) s.pos,
  ];

  String _chainKey() {
    final segs = widget.plan.segments;
    return [
      for (final p in _chainPoints)
        '${p.latitude.toStringAsFixed(6)},${p.longitude.toStringAsFixed(6)}',
      for (final s in segs)
        '${s.area.id}:${s.area.track.length}:'
            '${s.area.track.isEmpty ? '' : s.area.track.last}',
    ].join('|');
  }

  /// Ruas yang masih sesuai susunan rute sekarang (null bila rumah diedit
  /// dan ruasnya belum dihitung ulang).
  List<List<LatLng>>? get _validLegs =>
      _snapTrack && _legs != null && _legsKey == _chainKey() ? _legs : null;

  /// Jejak segmen [seg] untuk tampilan & panduan. Saat rute dirapikan:
  /// gabungan semua ruas.
  List<LatLng> _trackOf(int seg) {
    if (_validLegs != null && _chain != null) return _chain!;
    return widget.plan.segments[seg].area.track;
  }

  /// Hitung ruas rapi untuk susunan rute sekarang.
  /// Hasil: false bila tidak bisa (tidak ada peta offline).
  Future<bool> _loadSnapped() async {
    final key = _chainKey();
    var legs = _legsCache[key];
    if (legs == null) {
      setState(() => _snapping = true);
      final offset = _startPoint != null ? 1 : 0;
      // Ruas k menuju titik k+1; titik ke-(k+1) = rumah (k+1-offset).
      final legTrack = <int>[
        for (var k = 0; k + 1 < _chainPoints.length; k++)
          () {
            final to = k + 1 - offset;
            final from = k - offset;
            if (from < 0) return _segOf[to]; // start → rumah pertama
            return _segOf[from] == _segOf[to] ? _segOf[to] : -1;
          }(),
      ];
      try {
        legs = await RoadRouter.instance.legs(_chainPoints, [
          for (final s in widget.plan.segments) s.area.track,
        ], legTrack);
      } catch (_) {
        legs = null;
      }
      if (legs != null) _legsCache[key] = legs;
    }
    if (!mounted) return legs != null;
    setState(() {
      _snapping = false;
      if (legs != null) {
        _legs = legs;
        _legsKey = key;
        _chain = [
          for (var k = 0; k < legs.length; k++)
            ...k == 0 ? legs[k] : legs[k].skip(1),
        ];
      }
    });
    return legs != null;
  }

  Future<void> _toggleSnap() async {
    final l = L10n.of(context);
    setState(() => _snapTrack = !_snapTrack);
    await db.setSetting(_snapKey, _snapTrack ? '1' : '0');
    if (!mounted) return;
    if (!_snapTrack) {
      toast(context, l.snapTrackOff);
      return;
    }
    final ok = await _loadSnapped();
    if (mounted) toast(context, ok ? l.snapTrackOn : l.snapTrackNoMap);
  }

  /// Zoom tampilan navigasi (tombol + / −), diingat di pengaturan.
  static const _navZoomKey = 'nav_zoom';
  static const _navZoomMin = 15.0, _navZoomMax = 20.0;
  double _navZoom = 18.5;

  /// Kecepatan GPS terakhir (m/s): saat berjalan, arah peta mengikuti arah
  /// jalan (GPS); saat diam, mengikuti arah HP (kompas).
  double _speed = 0;

  /// Rute jalan raya (dari peta offline) ke [_roadTarget], untuk bagian yang
  /// tidak tercakup jejak rekaman — mis. dari posisi sekarang ke titik start.
  List<LatLng>? _road;
  LatLng? _roadTarget;
  bool _routing = false;
  DateTime _lastRouteTry = DateTime(2000);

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
    _compass.heading.addListener(_onHeadingChanged);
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
    _navView = await db.getSetting(_navViewKey) != '0';
    _snapTrack = await db.getSetting(_snapKey) == '1';
    _navZoom =
        (double.tryParse(await db.getSetting(_navZoomKey) ?? '') ?? _navZoom)
            .clamp(_navZoomMin, _navZoomMax);
    _atStart = _startPoint == null;
    _restore();
    _ready = true;
    if (_snapTrack) unawaited(_loadSnapped());
    _issue = await LocationService.ensurePermission();
    if (mounted) setState(() {});
    if (_issue != null) return;
    _sub = LocationService.stream().listen(_onPos);
  }

  @override
  void dispose() {
    _persist(); // keluar tanpa lewat dialog (mis. sistem menutup halaman)
    // Kecerahan foto yang belum sempat tersimpan: simpan sekarang.
    for (final t in _lightTimers.values) {
      t.cancel();
    }
    _pendingLight.forEach((id, light) => db.setPhotoLight(id, light));
    _life.dispose();
    _sub?.cancel();
    _compass.heading.removeListener(_onHeadingChanged);
    _compass.dispose();
    PipService.instance.setAuto(false);
    WakelockPlus.disable();
    super.dispose();
  }

  /// Arah untuk memutar peta di tampilan navigasi.
  double? _navHeading() {
    final gps = travelHeadingFromTrack(_myTrack, lookBackM: 6);
    if (gps != null && _speed > 1.0) return gps;
    return _compass.heading.value ?? gps;
  }

  void _onHeadingChanged() {
    if (_navView && _follow) _updateCamera();
  }

  /// Ikuti posisi saya. Tampilan navigasi: peta diputar sehingga arah jalan
  /// menghadap ke atas, dan posisi saya di ±75% tinggi peta (lebih banyak
  /// jalan di depan yang terlihat). Tampilan biasa: utara di atas.
  void _updateCamera() {
    final me = _me;
    if (me == null || !_follow) return;
    try {
      final cam = _map.camera;
      if (_navView) {
        final h = _navHeading() ?? -cam.rotation;
        final z = _navZoom;
        final mpp =
            156543.03392 *
            math.cos(me.latitude * math.pi / 180) /
            math.pow(2, z);
        final ahead = cam.nonRotatedSize.height * 0.25 * mpp;
        _map.moveAndRotate(destinationPoint(me, h, ahead), z, -h);
      } else if (cam.rotation != 0) {
        _map.moveAndRotate(me, cam.zoom, 0);
      } else {
        _map.move(me, cam.zoom);
      }
    } catch (_) {}
  }

  /// Tombol + / −. Tampilan navigasi yang mengikuti posisi: ubah zoom
  /// navigasi (diingat). Selain itu: zoom peta di tengah layar.
  void _zoomBy(double d) {
    if (_navView && _follow) {
      final z = (_navZoom + d).clamp(_navZoomMin, _navZoomMax);
      if (z == _navZoom) return;
      setState(() => _navZoom = z);
      _updateCamera();
      db.setSetting(_navZoomKey, '$z');
      return;
    }
    try {
      final cam = _map.camera;
      _map.move(cam.center, (cam.zoom + d).clamp(3.0, 20.0));
    } catch (_) {}
  }

  Future<void> _toggleNavView() async {
    final l = L10n.of(context);
    setState(() {
      _navView = !_navView;
      _follow = true;
    });
    _updateCamera();
    await db.setSetting(_navViewKey, _navView ? '1' : '0');
    if (mounted) toast(context, _navView ? l.navViewOn : l.navViewOff);
  }

  /// Potongan jejak rekaman yang sedang ditempuh: dari rumah sebelumnya
  /// (atau titik start untuk rumah pertama) ke rumah berikutnya. Ditampilkan
  /// dengan warna lain supaya kelihatan bagian rute mana yang sedang dijalani.
  /// Null bila tidak ada jejak yang menghubungkan keduanya.
  ((LatLng?, LatLng, List<LatLng>), List<LatLng>?)? _legCache;
  List<LatLng>? _legPath() {
    if (!_atStart || _current == null || widget.plan.segments.isEmpty) {
      return null;
    }
    final legs = _validLegs;
    if (legs != null) {
      final k = _idx + (_startPoint != null ? 1 : 0) - 1;
      return k >= 0 && k < legs.length ? legs[k] : null;
    }
    final seg = _segOf[_idx];
    final LatLng? from = _idx == 0
        ? _startPoint
        : _segOf[_idx - 1] == seg
        ? _stops[_idx - 1].pos
        : null; // pindah wilayah: jejaknya beda
    final track = _trackOf(seg);
    // Berubah bila rumah diedit/dihapus atau rute dirapikan.
    final key = (from, _current!.pos, track);
    final cached = _legCache;
    if (cached != null && cached.$1 == key) return cached.$2;
    List<LatLng>? leg;
    if (from != null) {
      // Hanya titik-titik jejak rekaman (tanpa garis tambahan ke rumah).
      final p = trackSlice(from, _current!.pos, track);
      if (p != null && p.length > 1) leg = p;
    }
    _legCache = (key, leg);
    return leg;
  }

  /// Garis panduan dari posisi saya ke tujuan, mengikuti jejak wilayahnya.
  List<LatLng>? _guidePath() {
    final me = _me, t = _target;
    if (me == null || t == null) return null;
    final seg = !_atStart ? 0 : (_current == null ? null : _segOf[_idx]);
    if (seg == null || widget.plan.segments.isEmpty) return null;
    // 1) Ikuti jejak rekaman bila posisi & tujuan dekat jejak.
    final viaTrack = guidePath(me, t, _trackOf(seg));
    if (viaTrack.length > 2) return viaTrack;
    // 2) Ikuti jalan raya (dihitung dari peta offline).
    final sameTarget =
        _roadTarget != null && distanceM(_roadTarget!, t) < 1 && _road != null;
    final road = sameTarget ? remainingAlong(_road!, me) : null;
    if (road == null) _requestRoute(me, t, retry: !sameTarget);
    // 3) Sementara / bila tidak ada peta: garis lurus.
    return road ?? viaTrack;
  }

  /// Hitung rute jalan raya di latar belakang. Tidak diulang terlalu sering:
  /// tujuan baru → segera; keluar rute → paling cepat tiap 8 detik.
  void _requestRoute(LatLng me, LatLng t, {required bool retry}) {
    if (_routing) return;
    final wait = retry && _road == null
        ? const Duration(seconds: 30) // tadi gagal untuk tujuan ini
        : const Duration(seconds: 8);
    final newTarget = _roadTarget == null || distanceM(_roadTarget!, t) >= 1;
    if (!newTarget && DateTime.now().difference(_lastRouteTry) < wait) return;
    _routing = true;
    _lastRouteTry = DateTime.now();
    RoadRouter.instance.route(me, t).catchError((Object _) => null).then((r) {
      _routing = false;
      if (!mounted) return;
      setState(() {
        _road = r;
        _roadTarget = t;
      });
    });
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
    _speed = p.speed.isFinite ? p.speed : 0;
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
    _updateCamera();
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

  /// Edit rumah/gedung ke-[i] langsung dari mode antar. Setelah disimpan,
  /// data di rute diperbarui (sisi tetap disesuaikan arah jalan); bila
  /// dihapus, titik itu keluar dari rute.
  Future<void> _editStop(int i) async {
    if (i < 0 || i >= _stops.length) return;
    final cur = _stops[i];
    final seg = widget.plan.segments[_segOf[i]];
    final areaId = seg.area.id!;
    Future<Stop?> load() async =>
        (await db.stops(areaId)).where((s) => s.id == cur.id).firstOrNull;
    final original = await load();
    if (original == null || !mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StopEditPage(areaId: areaId, stop: original),
      ),
    );
    if (!mounted) return;
    final fresh = await load();
    if (!mounted) return;
    _change(() {
      if (fresh == null) {
        _stops.removeAt(i);
        _segOf.removeAt(i);
        _done.remove(cur.id);
        _unitsDone.remove(cur.id);
        _unitsSkipped.remove(cur.id);
        if (i < _idx) _idx--;
        _idx = _idx.clamp(0, math.max(0, _stops.length - 1));
        _arrived = false;
        return;
      }
      _stops[i] = seg.reversed
          ? fresh.withSide(effectiveSide(fresh.side, true))
          : fresh;
      // Kamar bisa berubah: buang indeks kamar yang sudah tidak ada.
      final n = fresh.activeUnits.length;
      for (final m in [_unitsDone, _unitsSkipped]) {
        m[fresh.id!]?.removeWhere((u) => u >= n);
      }
      if (_isDoor(fresh) &&
          n > 0 &&
          (_unitsDone[fresh.id] ?? const {}).length == n) {
        _done.add(fresh.id!);
      }
    });
    if (_stops.isEmpty && mounted) {
      await _exit('keep');
      return;
    }
    if (_snapTrack && mounted) unawaited(_loadSnapped());
  }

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
          onLongPress: () {
            Navigator.pop(c);
            _editStop(i);
          },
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

  void _showPhotos(Stop s, int initial) => showPhotoViewer(
    context,
    s.photos,
    initial: initial,
    title: stopTitle(L10n.of(context), s),
    // Kecerahan bisa diatur langsung saat antar; tersimpan otomatis.
    onLightChanged: (i, light) => _setPhotoLight(s.id, i, light),
  );

  final _lightTimers = <int, Timer>{};
  final _pendingLight = <int, double?>{};

  void _setPhotoLight(int? stopId, int i, double? light) {
    final at = _stops.indexWhere((x) => x.id == stopId);
    if (at < 0 || i >= _stops[at].photos.length) return;
    final ph = _stops[at].photos[i].copyWith(light: light);
    setState(() {
      _stops[at] = _stops[at].withPhotos([..._stops[at].photos]..[i] = ph);
    });
    final id = ph.id;
    if (id == null) return;
    // Slider mengirim banyak nilai: simpan setelah berhenti digeser.
    _pendingLight[id] = light;
    _lightTimers[id]?.cancel();
    _lightTimers[id] = Timer(const Duration(milliseconds: 400), () {
      _lightTimers.remove(id);
      _pendingLight.remove(id);
      db.setPhotoLight(id, light);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    final total = _totalHouseholds;
    final segs = widget.plan.segments;
    final guide = _ready ? _guidePath() : null;
    final turn = _navView && guide != null ? nextTurn(guide) : null;
    final fabTop = turn != null ? 104.0 : 64.0;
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
                            guide: guide,
                            controller: _map,
                            stops: _stops,
                            extraTracks: _validLegs != null && _chain != null
                                ? [_chain!]
                                : [for (final s in segs) s.area.track],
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
                            scalebar: true,
                            leg: _ready ? _legPath() : null,
                            onUserGesture: () {
                              if (_follow) setState(() => _follow = false);
                            },
                          ),
                          if (turn != null)
                            Positioned(
                              top: 8,
                              left: 8,
                              right: 8,
                              child: _turnBanner(turn),
                            ),
                          Positioned(
                            top: fabTop,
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
                            top: fabTop + 52,
                            right: 12,
                            child: FloatingActionButton.small(
                              heroTag: 'navview',
                              tooltip: _navView ? l.navViewOff : l.navViewOn,
                              onPressed: _toggleNavView,
                              child: Icon(
                                _navView
                                    ? Icons.explore_outlined
                                    : Icons.navigation_outlined,
                              ),
                            ),
                          ),
                          Positioned(
                            top: fabTop + 212,
                            right: 12,
                            child: FloatingActionButton.small(
                              heroTag: 'snaptrack',
                              tooltip: l.snapTrackTip,
                              backgroundColor: _snapTrack ? cs.primary : null,
                              foregroundColor: _snapTrack ? cs.onPrimary : null,
                              onPressed: _snapping ? null : _toggleSnap,
                              child: _snapping
                                  ? SizedBox.square(
                                      dimension: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.5,
                                        color: _snapTrack ? cs.onPrimary : null,
                                      ),
                                    )
                                  : Icon(
                                      _snapTrack
                                          ? Icons.auto_fix_high
                                          : Icons.auto_fix_off,
                                    ),
                            ),
                          ),
                          Positioned(
                            top: fabTop + 112,
                            right: 12,
                            child: _ZoomButtons(
                              onIn: () => _zoomBy(0.5),
                              onOut: () => _zoomBy(-0.5),
                              zoomInTip: l.zoomIn,
                              zoomOutTip: l.zoomOut,
                            ),
                          ),
                          Positioned(
                            top: fabTop,
                            right: 12,
                            child: FloatingActionButton.small(
                              heroTag: 'follow',
                              onPressed: () {
                                setState(() => _follow = true);
                                _updateCamera();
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

  /// Petunjuk belok berikutnya (tampilan navigasi), seperti Google Maps.
  Widget _turnBanner(TurnHint t) {
    final l = L10n.of(context);
    final s = _atStart ? _current : null;
    final (icon, text) = switch (t.dir) {
      TurnDir.straight => (Icons.straight, l.goStraight),
      TurnDir.slightLeft => (Icons.turn_slight_left, l.turnSlightLeft),
      TurnDir.left => (Icons.turn_left, l.turnLeft),
      TurnDir.sharpLeft => (Icons.turn_sharp_left, l.turnSharpLeft),
      TurnDir.slightRight => (Icons.turn_slight_right, l.turnSlightRight),
      TurnDir.right => (Icons.turn_right, l.turnRight),
      TurnDir.sharpRight => (Icons.turn_sharp_right, l.turnSharpRight),
      TurnDir.uTurn => (Icons.u_turn_left, l.turnUturn),
      TurnDir.arrive => (
        s?.side == Side.left
            ? Icons.subdirectory_arrow_left
            : s?.side == Side.right
            ? Icons.subdirectory_arrow_right
            : Icons.straight,
        !_atStart
            ? l.toStart
            : s?.side == Side.left
            ? l.arriveLeft
            : s?.side == Side.right
            ? l.arriveRight
            : l.goStraight,
      ),
    };
    const bg = Color(0xFF0B5C3B); // hijau navigasi
    return Material(
      color: bg,
      elevation: 4,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
        child: Row(
          children: [
            Icon(icon, color: Colors.white, size: 52),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    formatDistance(t.distanceM),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      height: 1.05,
                    ),
                  ),
                  Text(
                    text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            if (t.dir != TurnDir.arrive)
              Text(
                l.navTotal(formatDistance(t.totalM)),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.8),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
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
                          : PhotoImage(s.photos.first, width: 140, height: 140),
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
                        IconButton(
                          tooltip: l.editStop,
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _editStop(_idx),
                          icon: const Icon(Icons.edit_outlined),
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

/// Tombol zoom + / − bertumpuk (gaya Google Maps).
class _ZoomButtons extends StatelessWidget {
  const _ZoomButtons({
    required this.onIn,
    required this.onOut,
    required this.zoomInTip,
    required this.zoomOutTip,
  });
  final VoidCallback onIn, onOut;
  final String zoomInTip, zoomOutTip;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget btn(IconData icon, String tip, VoidCallback onTap) => IconButton(
      tooltip: tip,
      onPressed: onTap,
      icon: Icon(icon, color: cs.onPrimaryContainer),
      constraints: const BoxConstraints.tightFor(width: 40, height: 44),
      padding: EdgeInsets.zero,
    );
    return Material(
      color: cs.primaryContainer,
      elevation: 3,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn(Icons.add, zoomInTip, onIn),
          Container(
            width: 24,
            height: 1,
            color: cs.onPrimaryContainer.withValues(alpha: 0.25),
          ),
          btn(Icons.remove, zoomOutTip, onOut),
        ],
      ),
    );
  }
}
