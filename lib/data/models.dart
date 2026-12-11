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

  /// Lokasi kantor (opsional): tujuan navigasi setelah satu wilayah selesai.
  final LatLng? office;

  Company({
    this.id,
    required this.name,
    this.color = 0xFF1F4E79,
    this.note = '',
    this.office,
  });

  static const _keep = Object();

  /// [office]: LatLng baru, null = hapus, tidak diisi = tetap.
  Company copyWith({
    String? name,
    int? color,
    String? note,
    Object? office = _keep,
  }) => Company(
    id: id,
    name: name ?? this.name,
    color: color ?? this.color,
    note: note ?? this.note,
    office: identical(office, _keep) ? this.office : office as LatLng?,
  );

  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'color': color,
    'note': note,
    'office_lat': office?.latitude,
    'office_lng': office?.longitude,
  };
  factory Company.fromMap(Map<String, Object?> m) {
    final lat = (m['office_lat'] as num?)?.toDouble();
    final lng = (m['office_lng'] as num?)?.toDouble();
    return Company(
      id: m['id'] as int,
      name: m['name'] as String,
      color: (m['color'] as int?) ?? 0xFF1F4E79,
      note: (m['note'] as String?) ?? '',
      office: lat != null && lng != null ? LatLng(lat, lng) : null,
    );
  }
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

/// Jenis input tambahan: pilih satu, pilih beberapa, pilih beberapa dengan
/// jumlah (seperti koran), atau teks bebas.
enum FieldKind {
  single,
  multi,
  qty,
  text;

  bool get isChoice => this != text;

  static FieldKind fromName(String? n) =>
      values.firstWhere((k) => k.name == n, orElse: () => single);
}

/// Satu pilihan dari input tambahan (mis. "Lipat 3 horizontal").
class CustomOption {
  final int? id;
  final String name;
  final int color;

  const CustomOption({this.id, required this.name, this.color = 0xFF546E7A});

  CustomOption copyWith({String? name, int? color}) =>
      CustomOption(id: id, name: name ?? this.name, color: color ?? this.color);

  factory CustomOption.fromMap(Map<String, Object?> m) => CustomOption(
    id: m['id'] as int,
    name: m['name'] as String,
    color: m['color'] as int,
  );
}

/// Input tambahan buatan pengguna milik satu perusahaan (mis. "Cara lipat").
class CustomField {
  final int? id;
  final int companyId;
  final int seq;
  final String name;
  final FieldKind kind;

  /// (Lama) tampil saat antar. Sekarang semua isian terisi selalu tampil;
  /// kolomnya dibiarkan agar skema tidak berubah.
  final bool showDeliver;
  final List<CustomOption> options;

  const CustomField({
    this.id,
    required this.companyId,
    this.seq = 0,
    required this.name,
    this.kind = FieldKind.single,
    this.showDeliver = true,
    this.options = const [],
  });

  CustomField copyWith({
    int? seq,
    String? name,
    FieldKind? kind,
    bool? showDeliver,
    List<CustomOption>? options,
  }) => CustomField(
    id: id,
    companyId: companyId,
    seq: seq ?? this.seq,
    name: name ?? this.name,
    kind: kind ?? this.kind,
    showDeliver: showDeliver ?? this.showDeliver,
    options: options ?? this.options,
  );

  CustomOption? option(int id) {
    for (final o in options) {
      if (o.id == id) return o;
    }
    return null;
  }

  Map<String, Object?> toMap() => {
    'id': id,
    'company_id': companyId,
    'seq': seq,
    'name': name,
    'kind': kind.name,
    'show_deliver': showDeliver ? 1 : 0,
  };

  factory CustomField.fromMap(
    Map<String, Object?> m, {
    List<CustomOption> options = const [],
  }) => CustomField(
    id: m['id'] as int,
    companyId: m['company_id'] as int,
    seq: m['seq'] as int? ?? 0,
    name: m['name'] as String,
    kind: FieldKind.fromName(m['kind'] as String?),
    showDeliver: (m['show_deliver'] as int? ?? 1) == 1,
    options: options,
  );
}

/// Isian input tambahan satu rumah/kamar: fieldId → (optionId → jumlah)
/// untuk input pilihan, atau fieldId → teks. Tidak bisa diubah (immutable).
class Extras {
  const Extras._(this._m);
  static const empty = Extras._({});

  final Map<int, Object> _m;

  bool get isEmpty => _m.isEmpty;
  bool get isNotEmpty => _m.isNotEmpty;
  Iterable<int> get fieldIds => _m.keys;

  /// Pilihan terisi untuk input [fieldId] (optionId → jumlah).
  Map<int, int> choices(int fieldId) {
    final v = _m[fieldId];
    return v is Map<int, int> ? v : const {};
  }

  String text(int fieldId) {
    final v = _m[fieldId];
    return v is String ? v : '';
  }

  Extras withChoices(int fieldId, Map<int, int> c) {
    final clean = {
      for (final e in c.entries)
        if (e.value > 0) e.key: e.value,
    };
    final m = Map.of(_m);
    if (clean.isEmpty) {
      m.remove(fieldId);
    } else {
      m[fieldId] = Map<int, int>.unmodifiable(clean);
    }
    return Extras._(Map.unmodifiable(m));
  }

  Extras withText(int fieldId, String t) {
    final m = Map.of(_m);
    if (t.trim().isEmpty) {
      m.remove(fieldId);
    } else {
      m[fieldId] = t;
    }
    return Extras._(Map.unmodifiable(m));
  }

  /// Isian [f] menurut jenis input saat ini: pilihan yang sudah dihapus
  /// dibuang; pilih satu = pilihan pertama; tanpa jumlah = 1.
  Map<int, int> choicesFor(CustomField f) {
    if (f.id == null || !f.kind.isChoice) return const {};
    final c = choices(f.id!);
    if (c.isEmpty) return const {};
    final out = <int, int>{};
    for (final o in f.options) {
      final q = c[o.id];
      if (q == null || q <= 0) continue;
      out[o.id!] = f.kind == FieldKind.qty ? q : 1;
      if (f.kind == FieldKind.single) break;
    }
    return out;
  }

  String textFor(CustomField f) =>
      f.id == null || f.kind != FieldKind.text ? '' : text(f.id!).trim();

  /// Hanya isian yang masih sesuai dengan [fields] (dipakai saat menyimpan).
  Extras prune(Iterable<CustomField> fields) {
    var out = Extras.empty;
    for (final f in fields) {
      if (f.id == null) continue;
      out = f.kind.isChoice
          ? out.withChoices(f.id!, choicesFor(f))
          : out.withText(f.id!, textFor(f));
    }
    return out;
  }

  /// Gabungan isian beberapa kamar: jumlah pilihan dijumlah (pilih satu /
  /// beberapa = jumlah kamar), teks yang berbeda digabung dengan " / ".
  static Extras sum(Iterable<Extras> all, Iterable<CustomField> fields) {
    final m = <int, Object>{};
    for (final f in fields) {
      if (f.id == null) continue;
      if (f.kind.isChoice) {
        final t = <int, int>{};
        for (final e in all) {
          e.choicesFor(f).forEach((k, v) => t[k] = (t[k] ?? 0) + v);
        }
        if (t.isNotEmpty) m[f.id!] = Map<int, int>.unmodifiable(t);
      } else {
        final texts = {
          for (final e in all)
            if (e.textFor(f).isNotEmpty) e.textFor(f),
        };
        if (texts.isNotEmpty) m[f.id!] = texts.join(' / ');
      }
    }
    return Extras._(Map.unmodifiable(m));
  }

  /// JSON untuk kolom database; null bila kosong.
  String? encode() => _m.isEmpty
      ? null
      : jsonEncode({
          for (final e in _m.entries)
            '${e.key}': e.value is Map<int, int>
                ? {
                    for (final c in (e.value as Map<int, int>).entries)
                      '${c.key}': c.value,
                  }
                : e.value,
        });

  static Extras decode(String? raw) {
    if (raw == null || raw.isEmpty) return empty;
    try {
      final j = jsonDecode(raw);
      if (j is! Map) return empty;
      final m = <int, Object>{};
      for (final e in j.entries) {
        final k = int.tryParse('${e.key}');
        if (k == null) continue;
        final v = e.value;
        if (v is String) {
          if (v.isNotEmpty) m[k] = v;
        } else if (v is Map) {
          final c = <int, int>{
            for (final o in v.entries)
              if (int.tryParse('${o.key}') != null && o.value is num)
                int.parse('${o.key}'): (o.value as num).toInt(),
          }..removeWhere((_, q) => q <= 0);
          if (c.isNotEmpty) m[k] = Map<int, int>.unmodifiable(c);
        }
      }
      return Extras._(Map.unmodifiable(m));
    } catch (_) {
      return empty;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is Extras && other.encode() == encode();

  @override
  int get hashCode => encode().hashCode;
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
    this.extras = Extras.empty,
  });

  /// Isian input tambahan perusahaan untuk kamar ini.
  final Extras extras;

  Unit copyWith({
    int? seq,
    String? room,
    String? name,
    String? note,
    bool? active,
    Map<int, int>? papers,
    Extras? extras,
  }) => Unit(
    id: id,
    seq: seq ?? this.seq,
    room: room ?? this.room,
    name: name ?? this.name,
    note: note ?? this.note,
    active: active ?? this.active,
    papers: papers ?? this.papers,
    extras: extras ?? this.extras,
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
    'extras': extras.encode(),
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
    extras: Extras.decode(m['extras'] as String?),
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
    this.extras = Extras.empty,
  }) : papers = papers ?? (isBuilding ? unitsCargo(units) : const {});

  /// Isian input tambahan perusahaan (rumah; gedung: per kamar di [units]).
  final Extras extras;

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
    extras: extras,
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
    extras: extras,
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
    'extras': extras.encode(),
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
      extras: Extras.decode(m['extras'] as String?),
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

  /// Sedang menuju kantor setelah wilayah selesai.
  final bool toOffice;

  const DeliveryState({
    required this.segments,
    this.doneStops = const {},
    this.unitsDone = const {},
    this.unitsSkipped = const {},
    this.currentStopId,
    this.atStart = false,
    this.walked = 0,
    this.toOffice = false,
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
    if (toOffice) 'office': true,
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
    toOffice: j['office'] as bool? ?? false,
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
