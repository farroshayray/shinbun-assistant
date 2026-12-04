import 'dart:convert';

import 'package:latlong2/latlong.dart';

import '../services/geo.dart';

class Area {
  final int? id;
  final String name;
  final String edition; // mis. "Pagi" / "Sore" / "朝刊"

  Area({this.id, required this.name, this.edition = ''});

  Map<String, Object?> toMap() => {'id': id, 'name': name, 'edition': edition};
  factory Area.fromMap(Map<String, Object?> m) => Area(
      id: m['id'] as int,
      name: m['name'] as String,
      edition: (m['edition'] as String?) ?? '');
}

class DeliveryRoute {
  final int? id;
  final int areaId;
  final String name;
  final LatLng? start;
  final List<LatLng> track;

  DeliveryRoute({
    this.id,
    required this.areaId,
    required this.name,
    this.start,
    this.track = const [],
  });

  DeliveryRoute copyWith({String? name, LatLng? start, List<LatLng>? track}) =>
      DeliveryRoute(
        id: id,
        areaId: areaId,
        name: name ?? this.name,
        start: start ?? this.start,
        track: track ?? this.track,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'area_id': areaId,
        'name': name,
        'start_lat': start?.latitude,
        'start_lng': start?.longitude,
        'track': jsonEncode(
            track.map((p) => [p.latitude, p.longitude]).toList()),
      };

  factory DeliveryRoute.fromMap(Map<String, Object?> m) {
    final lat = m['start_lat'] as double?;
    final lng = m['start_lng'] as double?;
    final raw = m['track'] as String?;
    final list = raw == null || raw.isEmpty
        ? <LatLng>[]
        : (jsonDecode(raw) as List)
            .map((e) => LatLng((e[0] as num).toDouble(), (e[1] as num).toDouble()))
            .toList();
    return DeliveryRoute(
      id: m['id'] as int,
      areaId: m['area_id'] as int,
      name: m['name'] as String,
      start: lat != null && lng != null ? LatLng(lat, lng) : null,
      track: list,
    );
  }
}

class NewspaperType {
  final int? id;
  final String name;
  final int color; // ARGB

  NewspaperType({this.id, required this.name, this.color = 0xFF1565C0});

  Map<String, Object?> toMap() => {'id': id, 'name': name, 'color': color};
  factory NewspaperType.fromMap(Map<String, Object?> m) => NewspaperType(
      id: m['id'] as int, name: m['name'] as String, color: m['color'] as int);
}

class StopPhoto {
  final int? id;
  final int? stopId;
  final String path; // relatif terhadap folder dokumen aplikasi
  final String thumb; // relatif
  final int bytes;

  StopPhoto(
      {this.id,
      this.stopId,
      required this.path,
      required this.thumb,
      required this.bytes});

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
  final int routeId;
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
    required this.routeId,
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

  /// Judul rumah: nomor · nama papan, atau [fallback] bila keduanya kosong.
  String titleOr(String fallback) {
    final parts = [houseNo, namePlate].where((s) => s.trim().isNotEmpty);
    return parts.isEmpty ? fallback : parts.join(' · ');
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'route_id': routeId,
        'seq': seq,
        'lat': pos.latitude,
        'lng': pos.longitude,
        'house_no': houseNo,
        'name_plate': namePlate,
        'side': side?.code,
        'note': note,
        'active': active ? 1 : 0,
      };

  factory Stop.fromMap(Map<String, Object?> m,
          {Map<int, int> papers = const {},
          List<StopPhoto> photos = const []}) =>
      Stop(
        id: m['id'] as int,
        routeId: m['route_id'] as int,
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
