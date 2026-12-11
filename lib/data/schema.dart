import 'package:sqflite/sqflite.dart';

import 'paper_presets.dart';

/// Versi skema database.
///  v1: areas → routes → stops, papers global
///  v2: companies → (papers, areas) ; areas → stops ; deliveries (riwayat)
///  v3: papers.romaji (cara baca nama koran)
///  v4: gedung/apartemen — stops.kind & drop_mode, tabel units & unit_papers
///  v5: deliveries.status/state/updated_at — progres belum selesai bisa dilanjut
///  v6: photos.luma/light — foto gelap diterangkan (tanpa mengubah file)
///  v7: input tambahan per perusahaan (custom_fields/options) +
///      stops.extras & units.extras (JSON)
///  v8: companies.office_lat/lng — lokasi kantor (tujuan setelah wilayah)
const schemaVersion = 8;

Future<void> createSchema(DatabaseExecutor db) async {
  await db.execute('''CREATE TABLE companies(
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL, color INTEGER NOT NULL, note TEXT)''');
  await db.execute('''CREATE TABLE papers(
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    company_id INTEGER REFERENCES companies(id) ON DELETE CASCADE,
    name TEXT NOT NULL, color INTEGER NOT NULL,
    romaji TEXT NOT NULL DEFAULT '')''');
  await _createAreasStops(db, 'areas', 'stops');
  await db.execute('''CREATE TABLE photos(
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    stop_id INTEGER NOT NULL REFERENCES stops(id) ON DELETE CASCADE,
    path TEXT NOT NULL, thumb TEXT NOT NULL, bytes INTEGER NOT NULL)''');
  await db.execute('''CREATE TABLE stop_papers(
    stop_id INTEGER NOT NULL REFERENCES stops(id) ON DELETE CASCADE,
    paper_id INTEGER NOT NULL REFERENCES papers(id) ON DELETE CASCADE,
    qty INTEGER NOT NULL, PRIMARY KEY(stop_id, paper_id))''');
  await db.execute('CREATE TABLE settings(key TEXT PRIMARY KEY, value TEXT)');
  await _createDeliveries(db);
  await migrateV3ToV4(db);
  await migrateV4ToV5(db);
  await migrateV5ToV6(db);
  await migrateV6ToV7(db);
  await migrateV7ToV8(db);
}

Future<void> _createAreasStops(
  DatabaseExecutor db,
  String areas,
  String stops,
) async {
  await db.execute('''CREATE TABLE $areas(
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    company_id INTEGER NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    name TEXT NOT NULL, start_lat REAL, start_lng REAL, track TEXT)''');
  await db.execute('''CREATE TABLE $stops(
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    area_id INTEGER NOT NULL REFERENCES areas(id) ON DELETE CASCADE,
    seq INTEGER NOT NULL, lat REAL NOT NULL, lng REAL NOT NULL,
    house_no TEXT, name_plate TEXT, side TEXT, note TEXT,
    active INTEGER NOT NULL DEFAULT 1)''');
}

Future<void> _createDeliveries(DatabaseExecutor db) => db.execute(
  '''
  CREATE TABLE deliveries(
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    started_at INTEGER NOT NULL, finished_at INTEGER NOT NULL,
    area_ids TEXT NOT NULL, area_names TEXT NOT NULL,
    done INTEGER NOT NULL, skipped INTEGER NOT NULL, distance_m REAL NOT NULL)''',
);

/// Migrasi v1 → v2. Harus dijalankan dengan foreign key MATI (lihat AppDb).
///  - Semua koran lama masuk ke satu perusahaan default.
///  - Setiap rute lama menjadi satu wilayah (id sama dengan id rute, jadi
///    stops.route_id langsung menjadi stops.area_id).
Future<void> migrateV1ToV2(
  DatabaseExecutor db, {
  required String defaultCompanyName,
}) async {
  await db.execute('''CREATE TABLE companies(
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL, color INTEGER NOT NULL, note TEXT)''');
  final companyId = await db.insert('companies', {
    'name': defaultCompanyName,
    'color': 0xFF1F4E79,
    'note': '',
  });

  // papers: tambahkan company_id
  await db.execute(
    'ALTER TABLE papers ADD COLUMN company_id INTEGER '
    'REFERENCES companies(id) ON DELETE CASCADE',
  );
  await db.update('papers', {'company_id': companyId});

  // areas + routes lama → areas baru
  await _createAreasStops(db, 'areas_v2', 'stops_v2');
  final oldAreas = {
    for (final a in await db.query('areas'))
      a['id'] as int: a['name'] as String,
  };
  final routes = await db.query('routes', orderBy: 'area_id, name');
  final routesPerArea = <int, int>{};
  for (final r in routes) {
    final a = r['area_id'] as int;
    routesPerArea[a] = (routesPerArea[a] ?? 0) + 1;
  }
  for (final r in routes) {
    final areaId = r['area_id'] as int;
    final areaName = oldAreas[areaId] ?? '';
    final name = (routesPerArea[areaId] ?? 0) <= 1 || areaName.isEmpty
        ? (areaName.isEmpty ? r['name'] as String : areaName)
        : '$areaName – ${r['name']}';
    await db.insert('areas_v2', {
      'id': r['id'],
      'company_id': companyId,
      'name': name,
      'start_lat': r['start_lat'],
      'start_lng': r['start_lng'],
      'track': r['track'],
    });
  }

  await db.execute('''INSERT INTO stops_v2
    (id, area_id, seq, lat, lng, house_no, name_plate, side, note, active)
    SELECT id, route_id, seq, lat, lng, house_no, name_plate, side, note, active
    FROM stops''');

  await db.execute('DROP TABLE stops');
  await db.execute('DROP TABLE routes');
  await db.execute('DROP TABLE areas');
  await db.execute('ALTER TABLE areas_v2 RENAME TO areas');
  await db.execute('ALTER TABLE stops_v2 RENAME TO stops');

  await _createDeliveries(db);
}

/// Migrasi v2 → v3: kolom romaji untuk jenis koran, diisi otomatis bila
/// namanya ada di daftar koran Jepang.
Future<void> migrateV2ToV3(DatabaseExecutor db) async {
  await db.execute(
    "ALTER TABLE papers ADD COLUMN romaji TEXT NOT NULL DEFAULT ''",
  );
  for (final p in paperPresets) {
    await db.update(
      'papers',
      {'romaji': p.romaji},
      where: 'name=?',
      whereArgs: [p.name],
    );
  }
}

/// Migrasi v3 → v4: gedung dengan beberapa kamar dalam satu titik.
/// Rumah lama otomatis menjadi kind = 'house' (tidak ada yang berubah).
Future<void> migrateV3ToV4(DatabaseExecutor db) async {
  await db.execute(
    "ALTER TABLE stops ADD COLUMN kind TEXT NOT NULL DEFAULT 'house'",
  );
  await db.execute(
    "ALTER TABLE stops ADD COLUMN drop_mode TEXT NOT NULL DEFAULT 'mailbox'",
  );
  await db.execute('''CREATE TABLE units(
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    stop_id INTEGER NOT NULL REFERENCES stops(id) ON DELETE CASCADE,
    seq INTEGER NOT NULL, room TEXT NOT NULL DEFAULT '',
    name TEXT NOT NULL DEFAULT '', note TEXT NOT NULL DEFAULT '',
    active INTEGER NOT NULL DEFAULT 1)''');
  await db.execute('''CREATE TABLE unit_papers(
    unit_id INTEGER NOT NULL REFERENCES units(id) ON DELETE CASCADE,
    paper_id INTEGER NOT NULL REFERENCES papers(id) ON DELETE CASCADE,
    qty INTEGER NOT NULL, PRIMARY KEY(unit_id, paper_id))''');
  await db.execute('CREATE INDEX units_stop ON units(stop_id)');
}

/// Migrasi v4 → v5: catatan pengantaran bisa "belum selesai" dan menyimpan
/// keadaan (rumah yang sudah diantar, posisi) agar bisa dilanjutkan.
/// Catatan lama otomatis berstatus 'done'.
Future<void> migrateV4ToV5(DatabaseExecutor db) async {
  await db.execute(
    "ALTER TABLE deliveries ADD COLUMN status TEXT NOT NULL DEFAULT 'done'",
  );
  await db.execute('ALTER TABLE deliveries ADD COLUMN state TEXT');
  await db.execute('ALTER TABLE deliveries ADD COLUMN updated_at INTEGER');
  await db.execute('UPDATE deliveries SET updated_at = finished_at');
}

/// Migrasi v5 → v6: tingkat terang foto (diukur otomatis) & kecerahan
/// pilihan pengguna. Foto lama: keduanya null (diukur saat ditampilkan).
Future<void> migrateV5ToV6(DatabaseExecutor db) async {
  await db.execute('ALTER TABLE photos ADD COLUMN luma REAL');
  await db.execute('ALTER TABLE photos ADD COLUMN light REAL');
}

/// Migrasi v6 → v7: input tambahan buatan pengguna per perusahaan (mis. cara
/// lipat, cara masuk koran). Isian titik/kamar disimpan sebagai JSON.
Future<void> migrateV6ToV7(DatabaseExecutor db) async {
  await db.execute('''CREATE TABLE custom_fields(
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    company_id INTEGER NOT NULL REFERENCES companies(id) ON DELETE CASCADE,
    seq INTEGER NOT NULL DEFAULT 0, name TEXT NOT NULL,
    kind TEXT NOT NULL DEFAULT 'single',
    show_deliver INTEGER NOT NULL DEFAULT 1)''');
  await db.execute('''CREATE TABLE custom_options(
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    field_id INTEGER NOT NULL REFERENCES custom_fields(id) ON DELETE CASCADE,
    seq INTEGER NOT NULL DEFAULT 0, name TEXT NOT NULL,
    color INTEGER NOT NULL)''');
  await db.execute(
    'CREATE INDEX custom_fields_company ON custom_fields(company_id)',
  );
  await db.execute(
    'CREATE INDEX custom_options_field ON custom_options(field_id)',
  );
  await db.execute('ALTER TABLE stops ADD COLUMN extras TEXT');
  await db.execute('ALTER TABLE units ADD COLUMN extras TEXT');
}

/// Migrasi v7 → v8: lokasi kantor perusahaan (opsional). Setelah semua
/// rumah satu wilayah selesai, navigasi diarahkan ke kantor.
Future<void> migrateV7ToV8(DatabaseExecutor db) async {
  await db.execute('ALTER TABLE companies ADD COLUMN office_lat REAL');
  await db.execute('ALTER TABLE companies ADD COLUMN office_lng REAL');
}
