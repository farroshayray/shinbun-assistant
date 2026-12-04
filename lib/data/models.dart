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

  StopPhoto({
    this.id,
    this.stopId,
    required this.path,
    required this.thumb,
    required this.bytes,
  });

  Map<String, Object?> toMap() => {
    'id': id,
    'stop_id': stopId,
    'path': path,
    'thumb': thumb,
    'bytes': bytes,
  };
  factory StopPhoto.fromMap(Map<String, Object?> m) => StopPhoto(
    id: m['id'] as int,
    stopId: m['stop_id'] as int,
    path: m['path'] as String,
    thumb: m['thumb'] as String,
    bytes: m['bytes'] as int,
  );
}

class Stop {
  final int? id;
  final int areaId;
  final int seq;
  final LatLng pos;
  final String houseNo;
  final String namePlate;
  final Side? side;
  final String note;
  final bool active;

  /// newspaperTypeId -> jumlah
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
    this.papers = const {},
    this.photos = const [],
  });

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
    papers: papers,
    photos: photos,
  );

  /// Judul rumah: nomor · nama papan, atau [fallback] bila keduanya kosong.
  String titleOr(String fallback) {
    final parts = [houseNo, namePlate].where((s) => s.trim().isNotEmpty);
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
  };

  factory Stop.fromMap(
    Map<String, Object?> m, {
    Map<int, int> papers = const {},
    List<StopPhoto> photos = const [],
  }) => Stop(
    id: m['id'] as int,
    areaId: m['area_id'] as int,
    seq: m['seq'] as int,
    pos: LatLng(m['lat'] as double, m['lng'] as double),
    houseNo: (m['house_no'] as String?) ?? '',
    namePlate: (m['name_plate'] as String?) ?? '',
    side: SideX.fromCode(m['side'] as String?),
    note: (m['note'] as String?) ?? '',
    active: (m['active'] as int? ?? 1) == 1,
    papers: papers,
    photos: photos,
  );
}

/// Satu catatan pengantaran (untuk Riwayat).
class DeliveryRecord {
  final int? id;
  final DateTime startedAt;
  final DateTime finishedAt;
  final List<int> areaIds;
  final List<String>
  areaNames; // disimpan agar tetap terbaca bila wilayah dihapus
  final int done;
  final int skipped;
  final double distanceM;

  DeliveryRecord({
    this.id,
    required this.startedAt,
    required this.finishedAt,
    required this.areaIds,
    required this.areaNames,
    required this.done,
    required this.skipped,
    required this.distanceM,
  });

  Duration get duration => finishedAt.difference(startedAt);

  Map<String, Object?> toMap() => {
    'id': id,
    'started_at': startedAt.millisecondsSinceEpoch,
    'finished_at': finishedAt.millisecondsSinceEpoch,
    'area_ids': jsonEncode(areaIds),
    'area_names': jsonEncode(areaNames),
    'done': done,
    'skipped': skipped,
    'distance_m': distanceM,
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
