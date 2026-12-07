import 'dart:convert';

import 'package:latlong2/latlong.dart';

import '../services/geo.dart';

List<LatLng> _decodeTrack(String? raw) => raw == null || raw.isEmpty
    ? <LatLng>[]
    : (jsonDecode(raw) as List)
          .map(
            (e) => LatLng((e[0] as num).toDouble(), (e[1] as num).toDouble()),
          )
          .toList();

String _encodeTrack(List<LatLng> t) =>
    jsonEncode(t.map((p) => [p.latitude, p.longitude]).toList());

/// Perusahaan / agen koran (販売店). Punya jenis koran & wilayah sendiri.
class Company {
  final int? id;
  final String name;
  final int color;
  final String note;

  Company({
    this.id,
    required this.name,
    this.color = 0xFF1F4E79,
    this.note = '',
  });

  Company copyWith({String? name, int? color, String? note}) => Company(
    id: id,
    name: name ?? this.name,
    color: color ?? this.color,
    note: note ?? this.note,
  );

  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'color': color,
    'note': note,
  };
  factory Company.fromMap(Map<String, Object?> m) => Company(
    id: m['id'] as int,
    name: m['name'] as String,
    color: (m['color'] as int?) ?? 0xFF1F4E79,
    note: (m['note'] as String?) ?? '',
  );
}

/// Wilayah (区域): satu rekaman orisinil — titik start, jejak GPS, rumah.
class Area {
  final int? id;
  final int companyId;
  final String name;
  final LatLng? start;
  final List<LatLng> track;

  Area({
    this.id,
    required this.companyId,
    required this.name,
    this.start,
    this.track = const [],
  });

  Area copyWith({String? name, LatLng? start, List<LatLng>? track}) => Area(
    id: id,
    companyId: companyId,
    name: name ?? this.name,
    start: start ?? this.start,
    track: track ?? this.track,
  );

  /// Salinan tanpa jejak GPS (titik start tetap).
  Area withoutTrack() =>
      Area(id: id, companyId: companyId, name: name, start: start);

  Map<String, Object?> toMap() => {
    'id': id,
    'company_id': companyId,
    'name': name,
    'start_lat': start?.latitude,
    'start_lng': start?.longitude,
    'track': _encodeTrack(track),
  };

  factory Area.fromMap(Map<String, Object?> m) {
    final lat = m['start_lat'] as double?;
    final lng = m['start_lng'] as double?;
    return Area(
      id: m['id'] as int,
      companyId: m['company_id'] as int,
      name: m['name'] as String,
      start: lat != null && lng != null ? LatLng(lat, lng) : null,
      track: _decodeTrack(m['track'] as String?),
    );
  }
}

class NewspaperType {
  final int? id;
  final int? companyId;
  final String name;
  final int color; // ARGB

  /// Cara baca nama koran dalam huruf latin (mis. 読売 → Yomiuri).
  final String romaji;

  NewspaperType({
    this.id,
    this.companyId,
    required this.name,
    this.color = 0xFF1565C0,
    this.romaji = '',
  });

  NewspaperType copyWith({String? name, int? color, String? romaji}) =>
      NewspaperType(
        id: id,
        companyId: companyId,
        name: name ?? this.name,
        color: color ?? this.color,
        romaji: romaji ?? this.romaji,
      );

  Map<String, Object?> toMap() => {
    'id': id,
    'company_id': companyId,
    'name': name,
    'color': color,
    'romaji': romaji,
  };
  factory NewspaperType.fromMap(Map<String, Object?> m) => NewspaperType(
    id: m['id'] as int,
    companyId: m['company_id'] as int?,
    name: m['name'] as String,
    color: m['color'] as int,
    romaji: (m['romaji'] as String?) ?? '',
  );
}

class StopPhoto {
  final int? id;
  final int? stopId;
  final String path; // relatif terhadap folder dokumen aplikasi
  final String thumb; // relatif
  final int bytes;

  /// Tingkat terang rata-rata foto (0 = hitam, 1 = putih); null = belum
  /// diukur. Dipakai untuk menerangkan foto gelap secara otomatis.
  final double? luma;

  /// Kecerahan pilihan pengguna (pengali, mis. 2.0); null = otomatis.
  /// File foto asli tidak pernah diubah.
  final double? light;

  StopPhoto({
    this.id,
    this.stopId,
    required this.path,
    required this.thumb,
    required this.bytes,
    this.luma,
    this.light,
  });

  static const _keep = Object();

  StopPhoto copyWith({
    int? id,
    int? stopId,
    int? bytes,
    Object? luma = _keep,
    Object? light = _keep,
  }) => StopPhoto(
    id: id ?? this.id,
    stopId: stopId ?? this.stopId,
    path: path,
    thumb: thumb,
    bytes: bytes ?? this.bytes,
    luma: identical(luma, _keep) ? this.luma : (luma as num?)?.toDouble(),
    light: identical(light, _keep) ? this.light : (light as num?)?.toDouble(),
  );

  Map<String, Object?> toMap() => {
    'id': id,
    'stop_id': stopId,
    'path': path,
    'thumb': thumb,
    'bytes': bytes,
    'luma': luma,
    'light': light,
  };
  factory StopPhoto.fromMap(Map<String, Object?> m) => StopPhoto(
    id: m['id'] as int,
    stopId: m['stop_id'] as int,
    path: m['path'] as String,
    thumb: m['thumb'] as String,
    bytes: m['bytes'] as int,
    luma: (m['luma'] as num?)?.toDouble(),
    light: (m['light'] as num?)?.toDouble(),
  );
}

/// Cara antar di gedung: kotak surat lobi (集合ポスト) atau ke pintu kamar.
enum DropMode { mailbox, door }

/// Satu kamar di dalam gedung/apartemen.
class Unit {
  final int? id;
  final int seq;
  final String room; // nomor kamar, mis. 203
  final String name; // nama penghuni (opsional)
  final String note;
  final bool active;

  /// newspaperTypeId -> jumlah
  final Map<int, int> papers;

  Unit({
    this.id,
    this.seq = 0,
    this.room = '',
    this.name = '',
    this.note = '',
    this.active = true,
    this.papers = const {},
  });

  Unit copyWith({
    int? seq,
    String? room,
    String? name,
    String? note,
    bool? active,
    Map<int, int>? papers,
  }) => Unit(
    id: id,
    seq: seq ?? this.seq,
    room: room ?? this.room,
    name: name ?? this.name,
    note: note ?? this.note,
    active: active ?? this.active,
    papers: papers ?? this.papers,
  );

  /// Judul kamar: "203 · Tanaka", atau [fallback].
  String titleOr(String fallback) {
    final parts = [room, name].where((s) => s.trim().isNotEmpty);
    return parts.isEmpty ? fallback : parts.join(' · ');
  }

  Map<String, Object?> toMap(int stopId) => {
    'id': id,
    'stop_id': stopId,
    'seq': seq,
    'room': room,
    'name': name,
    'note': note,
    'active': active ? 1 : 0,
  };

  factory Unit.fromMap(
    Map<String, Object?> m, {
    Map<int, int> papers = const {},
  }) => Unit(
    id: m['id'] as int,
    seq: m['seq'] as int,
    room: (m['room'] as String?) ?? '',
    name: (m['name'] as String?) ?? '',
    note: (m['note'] as String?) ?? '',
    active: (m['active'] as int? ?? 1) == 1,
    papers: papers,
  );
}

/// Satu titik di rute: rumah biasa, atau gedung berisi beberapa kamar.
class Stop {
  final int? id;
  final int areaId;
  final int seq;
  final LatLng pos;

  /// Rumah: nomor rumah. Gedung: alamat/番地.
  final String houseNo;

  /// Rumah: nama di papan (表札). Gedung: nama gedung.
  final String namePlate;
  final Side? side;
  final String note;
  final bool active;

  /// true = gedung/apartemen dengan [units].
  final bool isBuilding;
  final DropMode dropMode;
  final List<Unit> units;

  /// newspaperTypeId -> jumlah. Untuk gedung: total semua kamar aktif
  /// (diisi saat dimuat), sehingga muatan & ringkasan tetap benar.
  final Map<int, int> papers;
  final List<StopPhoto> photos;

  Stop({
    this.id,
    required this.areaId,
    required this.seq,
    required this.pos,
    this.houseNo = '',
    this.namePlate = '',
    this.side,
    this.note = '',
    this.active = true,
    this.isBuilding = false,
    this.dropMode = DropMode.mailbox,
    this.units = const [],
    Map<int, int>? papers,
    this.photos = const [],
  }) : papers = papers ?? (isBuilding ? unitsCargo(units) : const {});

  /// Kamar aktif (berlangganan).
  List<Unit> get activeUnits => units.where((u) => u.active).toList();

  /// Jumlah rumah tangga yang diantar: kamar aktif untuk gedung, 1 untuk
  /// rumah aktif.
  int get households => !active ? 0 : (isBuilding ? activeUnits.length : 1);

  /// Salinan dengan foto lain (mis. kecerahan diubah saat antar).
  Stop withPhotos(List<StopPhoto> ph) => withSide(side)._replacePhotos(ph);

  Stop _replacePhotos(List<StopPhoto> ph) => Stop(
    id: id,
    areaId: areaId,
    seq: seq,
    pos: pos,
    houseNo: houseNo,
    namePlate: namePlate,
    side: side,
    note: note,
    active: active,
    isBuilding: isBuilding,
    dropMode: dropMode,
    units: units,
    papers: papers,
    photos: ph,
  );

  /// Salinan dengan sisi lain (dipakai saat wilayah dijalani mundur).
  Stop withSide(Side? s) => Stop(
    id: id,
    areaId: areaId,
    seq: seq,
    pos: pos,
    houseNo: houseNo,
    namePlate: namePlate,
    side: s,
    note: note,
    active: active,
    isBuilding: isBuilding,
    dropMode: dropMode,
    units: units,
    papers: papers,
    photos: photos,
  );

  /// Judul: nomor · nama papan (gedung: nama gedung · alamat), atau
  /// [fallback] bila kosong.
  String titleOr(String fallback) {
    final parts = (isBuilding ? [namePlate, houseNo] : [houseNo, namePlate])
        .where((s) => s.trim().isNotEmpty);
    return parts.isEmpty ? fallback : parts.join(' · ');
  }

  Map<String, Object?> toMap() => {
    'id': id,
    'area_id': areaId,
    'seq': seq,
    'lat': pos.latitude,
    'lng': pos.longitude,
    'house_no': houseNo,
    'name_plate': namePlate,
    'side': side?.code,
    'note': note,
    'active': active ? 1 : 0,
    'kind': isBuilding ? 'building' : 'house',
    'drop_mode': dropMode.name,
  };

  factory Stop.fromMap(
    Map<String, Object?> m, {
    Map<int, int> papers = const {},
    List<StopPhoto> photos = const [],
    List<Unit> units = const [],
  }) {
    final building = m['kind'] == 'building';
    return Stop(
      id: m['id'] as int,
      areaId: m['area_id'] as int,
      seq: m['seq'] as int,
      pos: LatLng(m['lat'] as double, m['lng'] as double),
      houseNo: (m['house_no'] as String?) ?? '',
      namePlate: (m['name_plate'] as String?) ?? '',
      side: SideX.fromCode(m['side'] as String?),
      note: (m['note'] as String?) ?? '',
      active: (m['active'] as int? ?? 1) == 1,
      isBuilding: building,
      dropMode: m['drop_mode'] == 'door' ? DropMode.door : DropMode.mailbox,
      units: units,
      papers: building ? null : papers,
      photos: photos,
    );
  }
}

/// Total koran semua kamar aktif.
Map<int, int> unitsCargo(Iterable<Unit> units) {
  final total = <int, int>{};
  for (final u in units.where((u) => u.active)) {
    u.papers.forEach((k, v) => total[k] = (total[k] ?? 0) + v);
  }
  return total;
}

/// Jumlah rumah tangga aktif dari sekumpulan titik.
int householdsOf(Iterable<Stop> stops) =>
    stops.fold(0, (n, s) => n + s.households);

/// Satu catatan pengantaran (untuk Riwayat).
/// Keadaan pengantaran yang belum selesai, agar bisa dilanjutkan.
/// Disimpan sebagai JSON di kolom deliveries.state.
class DeliveryState {
  /// Urutan wilayah dan arahnya (dibalik atau tidak), sama seperti rencana.
  final List<({int areaId, bool reversed})> segments;
  final Set<int> doneStops;

  /// stopId → indeks kamar (dalam activeUnits) yang sudah / dilewati.
  final Map<int, Set<int>> unitsDone;
  final Map<int, Set<int>> unitsSkipped;

  /// Titik yang sedang dituju (null = belum berangkat dari titik awal).
  final int? currentStopId;
  final bool atStart;
  final double walked;

  const DeliveryState({
    required this.segments,
    this.doneStops = const {},
    this.unitsDone = const {},
    this.unitsSkipped = const {},
    this.currentStopId,
    this.atStart = false,
    this.walked = 0,
  });

  static Map<String, List<int>> _encUnits(Map<int, Set<int>> m) => {
    for (final e in m.entries)
      if (e.value.isNotEmpty) '${e.key}': (e.value.toList()..sort()),
  };

  static Map<int, Set<int>> _decUnits(Object? o) => {
    if (o is Map)
      for (final e in o.entries)
        int.parse('${e.key}'): {for (final v in e.value as List) v as int},
  };

  Map<String, Object?> toJson() => {
    'segments': [
      for (final s in segments) {'area': s.areaId, 'rev': s.reversed},
    ],
    'done': doneStops.toList()..sort(),
    'unitsDone': _encUnits(unitsDone),
    'unitsSkipped': _encUnits(unitsSkipped),
    'current': currentStopId,
    'atStart': atStart,
    'walked': walked,
  };

  factory DeliveryState.fromJson(Map<String, Object?> j) => DeliveryState(
    segments: [
      for (final s in (j['segments'] as List? ?? const []))
        (
          areaId: (s as Map)['area'] as int,
          reversed: s['rev'] as bool? ?? false,
        ),
    ],
    doneStops: {for (final v in (j['done'] as List? ?? const [])) v as int},
    unitsDone: _decUnits(j['unitsDone']),
    unitsSkipped: _decUnits(j['unitsSkipped']),
    currentStopId: j['current'] as int?,
    atStart: j['atStart'] as bool? ?? false,
    walked: (j['walked'] as num?)?.toDouble() ?? 0,
  );

  String encode() => jsonEncode(toJson());
  static DeliveryState? decode(String? s) {
    if (s == null || s.isEmpty) return null;
    try {
      return DeliveryState.fromJson(
        (jsonDecode(s) as Map).cast<String, Object?>(),
      );
    } catch (_) {
      return null;
    }
  }
}

/// Status catatan pengantaran.
enum DeliveryStatus { done, unfinished }

class DeliveryRecord {
  final int? id;
  final DateTime startedAt;

  /// Waktu selesai (untuk yang belum selesai: waktu progres terakhir).
  final DateTime finishedAt;
  final List<int> areaIds;
  final List<String>
  areaNames; // disimpan agar tetap terbaca bila wilayah dihapus
  final int done;
  final int skipped;
  final double distanceM;
  final DeliveryStatus status;

  /// Keadaan untuk melanjutkan (hanya untuk yang belum selesai).
  final DeliveryState? state;

  DeliveryRecord({
    this.id,
    required this.startedAt,
    required this.finishedAt,
    required this.areaIds,
    required this.areaNames,
    required this.done,
    required this.skipped,
    required this.distanceM,
    this.status = DeliveryStatus.done,
    this.state,
  });

  bool get unfinished => status == DeliveryStatus.unfinished;

  DeliveryRecord withId(int? newId) => DeliveryRecord(
    id: newId,
    startedAt: startedAt,
    finishedAt: finishedAt,
    areaIds: areaIds,
    areaNames: areaNames,
    done: done,
    skipped: skipped,
    distanceM: distanceM,
    status: status,
    state: state,
  );
  int get total => done + skipped;
  Duration get duration => finishedAt.difference(startedAt);

  Map<String, Object?> toMap() => {
    'id': id,
    'started_at': startedAt.millisecondsSinceEpoch,
    'finished_at': finishedAt.millisecondsSinceEpoch,
    'updated_at': finishedAt.millisecondsSinceEpoch,
    'area_ids': jsonEncode(areaIds),
    'area_names': jsonEncode(areaNames),
    'done': done,
    'skipped': skipped,
    'distance_m': distanceM,
    'status': status.name,
    'state': unfinished ? state?.encode() : null,
  };

  factory DeliveryRecord.fromMap(Map<String, Object?> m) => DeliveryRecord(
    id: m['id'] as int,
    startedAt: DateTime.fromMillisecondsSinceEpoch(m['started_at'] as int),
    finishedAt: DateTime.fromMillisecondsSinceEpoch(m['finished_at'] as int),
    areaIds: (jsonDecode(m['area_ids'] as String) as List).cast<int>(),
    areaNames: (jsonDecode(m['area_names'] as String) as List).cast<String>(),
    done: m['done'] as int,
    skipped: m['skipped'] as int,
    distanceM: (m['distance_m'] as num).toDouble(),
    status: m['status'] == 'unfinished'
        ? DeliveryStatus.unfinished
        : DeliveryStatus.done,
    state: DeliveryState.decode(m['state'] as String?),
  );
}

/// Total koran per jenis dari rumah-rumah aktif (untuk menyiapkan muatan).
Map<int, int> cargoOf(Iterable<Stop> stops) {
  final total = <int, int>{};
  for (final s in stops.where((s) => s.active)) {
    s.papers.forEach((k, v) => total[k] = (total[k] ?? 0) + v);
  }
  return total;
}
