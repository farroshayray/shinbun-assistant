// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Indonesian (`id`).
class L10nId extends L10n {
  L10nId([String locale = 'id']) : super(locale);

  @override
  String get appTitle => 'Haitatsu Navi';

  @override
  String get cancel => 'Batal';

  @override
  String get save => 'Simpan';

  @override
  String get yes => 'Ya';

  @override
  String get delete => 'Hapus';

  @override
  String get rename => 'Ganti nama';

  @override
  String get close => 'Tutup';

  @override
  String get settings => 'Pengaturan';

  @override
  String get area => 'Area';

  @override
  String get route => 'Rute';

  @override
  String get sideLeft => 'KIRI';

  @override
  String get sideRight => 'KANAN';

  @override
  String get noPapers => 'Belum ada koran';

  @override
  String houseFallback(int seq) {
    return 'Rumah #$seq';
  }

  @override
  String housesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rumah',
      zero: 'Belum ada rumah',
    );
    return '$_temp0';
  }

  @override
  String get errLocationOff => 'GPS mati. Nyalakan lokasi di HP.';

  @override
  String get errLocationDenied => 'Izin lokasi ditolak.';

  @override
  String get errCompress => 'Gagal mengompres foto.';

  @override
  String get errNotPmtiles => 'File harus berekstensi .pmtiles.';

  @override
  String get errNotBackup => 'Bukan file backup Haitatsu Navi.';

  @override
  String get errMapList => 'Gagal mengambil daftar peta. Cek internet.';

  @override
  String errFailed(String error) {
    return 'Gagal: $error';
  }

  @override
  String get homeEmptyTitle => 'Belum ada area';

  @override
  String get homeEmptyBody =>
      'Buat area (mis. wilayah antarmu), tambah rute, lalu rekam rumah-rumah yang diantar.';

  @override
  String get areaNew => 'Area baru';

  @override
  String get areaHint => 'mis. 区域 3 / Chuo 2-chome';

  @override
  String get areaRename => 'Ganti nama area';

  @override
  String areaDeleteConfirm(String name) {
    return 'Hapus wilayah \"$name\" beserta semua rumah & fotonya?';
  }

  @override
  String routeNewIn(String area) {
    return 'Rute baru di $area';
  }

  @override
  String get routeHint => 'mis. Pagi';

  @override
  String get addRoute => 'Tambah rute';

  @override
  String get routeRename => 'Ganti nama rute';

  @override
  String get routeClearTrack => 'Hapus jejak GPS';

  @override
  String get routeClearTrackConfirm =>
      'Hapus jejak GPS rute ini? (Rumah tidak terhapus.)';

  @override
  String get routeDelete => 'Hapus rute';

  @override
  String routeDeleteConfirm(String name) {
    return 'Hapus rute \"$name\" beserta semua rumah & fotonya?';
  }

  @override
  String get recordRoute => 'Rekam rute';

  @override
  String get recordMore => 'Rekam / tambah';

  @override
  String get startDelivery => 'Mulai antar';

  @override
  String get cargo => 'Muatan yang dibawa';

  @override
  String get routeEmptyTitle => 'Belum ada rumah';

  @override
  String get routeEmptyBody =>
      'Tekan \"Rekam rute\", jalan dari titik start, lalu tekan \"+ Rumah\" di depan tiap rumah.';

  @override
  String get reorderHint => 'Tekan lama lalu geser untuk mengubah urutan';

  @override
  String get stopNew => 'Rumah baru';

  @override
  String stopEdit(int seq) {
    return 'Ubah rumah #$seq';
  }

  @override
  String get stopDeleteConfirm => 'Hapus rumah ini beserta fotonya?';

  @override
  String get photos => 'Foto';

  @override
  String photoSaved(String size) {
    return 'Foto disimpan ($size)';
  }

  @override
  String get takePhoto => 'Ambil foto';

  @override
  String get houseInfo => 'Rumah';

  @override
  String get houseNo => 'Nomor rumah';

  @override
  String get namePlate => 'Nama di papan (表札) — opsional';

  @override
  String get sideQuestion => 'Rumah ada di sisi mana saat berjalan?';

  @override
  String get sideAuto => 'Terdeteksi dari arah HP — koreksi bila salah.';

  @override
  String get papers => 'Koran';

  @override
  String get note => 'Catatan (mis. kotak pos biru, libur hari Minggu)';

  @override
  String get activeTitle => 'Aktif (diantar)';

  @override
  String get activeSub => 'Matikan bila langganan berhenti sementara';

  @override
  String get location => 'Lokasi';

  @override
  String get noLocation => 'Lokasi belum ada';

  @override
  String get useMyPosition => 'Pakai posisi saya';

  @override
  String get needLocation => 'Lokasi belum ada. Tekan \"Pakai posisi saya\".';

  @override
  String recordTitle(String name) {
    return 'Rekam: $name';
  }

  @override
  String get setStart => 'Jadikan titik start';

  @override
  String get startSaved => 'Titik start disimpan';

  @override
  String get pauseTrack => 'Jeda rekam jejak';

  @override
  String get resumeTrack => 'Lanjut rekam jejak';

  @override
  String get waitingGps => 'Menunggu GPS…';

  @override
  String gpsAccuracy(int m) {
    return 'GPS ±$m m';
  }

  @override
  String get recording => 'Merekam';

  @override
  String get paused => 'Jeda';

  @override
  String get recordHint =>
      'Berdiri di depan rumah, hadapkan HP ke rumah, lalu tekan + Rumah.';

  @override
  String get addHouse => '+ Rumah';

  @override
  String get finish => 'Selesai';

  @override
  String get delivery => 'Antar';

  @override
  String get autoAdvanceTip => 'Maju otomatis setelah melewati rumah';

  @override
  String get autoOn => 'Maju otomatis: ON';

  @override
  String get autoOff => 'Maju otomatis: OFF (tekan Selesai)';

  @override
  String get toStart => 'Menuju TITIK START';

  @override
  String get start => 'Mulai';

  @override
  String get allDone => 'Semua rumah selesai.';

  @override
  String get finishedTitle => 'Selesai! 🎉';

  @override
  String deliveredCount(int count) {
    return '$count rumah diantar';
  }

  @override
  String skippedCount(int count) {
    return '$count dilewati';
  }

  @override
  String get goSkipped => 'Ke rumah yang dilewati';

  @override
  String get previous => 'Sebelumnya';

  @override
  String get skip => 'Lewati';

  @override
  String get done => 'Selesai';

  @override
  String get mapOnlineBanner => 'Peta offline belum ada — memakai peta online.';

  @override
  String get download => 'Download';

  @override
  String get searchingGps => 'Mencari posisi GPS…';

  @override
  String get gpsNotFound => 'Posisi GPS tidak ditemukan. Coba di luar ruangan.';

  @override
  String get dlTitle => 'Download peta sekitar posisimu';

  @override
  String dlBody(String pos) {
    return 'Posisi: $pos\nButuh internet sekali ini saja. Pilih jangkauan:';
  }

  @override
  String dlRadius(int km) {
    return 'Radius $km km';
  }

  @override
  String get dlProgress => 'Mengunduh peta…';

  @override
  String get preparing => 'Menyiapkan…';

  @override
  String tilesProgress(int done, int total) {
    return '$done / $total tile';
  }

  @override
  String get dlCancelled => 'Dibatalkan (yang sudah terunduh tetap disimpan)';

  @override
  String get dlAlready => 'Area ini sudah terunduh sebelumnya';

  @override
  String dlDone(String size) {
    return 'Peta terunduh ($size). Sekarang bisa offline.';
  }

  @override
  String get language => 'Bahasa';

  @override
  String get langSystem => 'Ikuti HP';

  @override
  String get offlineMap => 'Peta offline';

  @override
  String get tilesNone => 'Belum ada peta yang diunduh';

  @override
  String tilesInfo(int count, String size) {
    return 'Terunduh: $count tile · $size';
  }

  @override
  String get tilesHint =>
      'Berdiri di area kerjamu, lalu tekan Download. Ulangi di tempat lain untuk menambah area.';

  @override
  String get downloadAroundMe => 'Download peta sekitar saya';

  @override
  String get deleteTilesConfirm => 'Hapus semua peta yang diunduh?';

  @override
  String get importAlt => 'Cara lain: impor file .pmtiles dari PC';

  @override
  String get pmNone => 'Belum ada file .pmtiles';

  @override
  String pmInstalled(String size) {
    return 'File peta terpasang ($size)';
  }

  @override
  String get pmHint => 'Bila ada, file ini dipakai menggantikan peta unduhan.';

  @override
  String get importPm => 'Impor .pmtiles';

  @override
  String get copyingMap => 'Menyalin peta…';

  @override
  String mapImported(String size) {
    return 'Peta diimpor ($size)';
  }

  @override
  String get deleteMapConfirm => 'Hapus file peta?';

  @override
  String get pmHowto =>
      'Buat file di PC dengan tools/make_map.ps1, salin ke HP, lalu impor.';

  @override
  String get paperTypes => 'Jenis koran';

  @override
  String get paperTypesHint =>
      'Nama koran adalah nama merek, jadi tidak diterjemahkan. Ketuk warna untuk menggantinya.';

  @override
  String get paperNew => 'Koran baru';

  @override
  String get paperEdit => 'Ubah koran';

  @override
  String get paperName => 'Nama';

  @override
  String get paperHint => 'mis. 読売 / 朝日 / スポーツ報知';

  @override
  String get paperColor => 'Warna';

  @override
  String paperDeleteConfirm(String name) {
    return 'Hapus \"$name\"? Koran ini juga hilang dari semua rumah.';
  }

  @override
  String get addPaper => 'Tambah koran';

  @override
  String get addFromPreset => 'Dari daftar';

  @override
  String get presetsTitle => 'Koran Jepang';

  @override
  String presetsAdd(int count) {
    return 'Tambah ($count)';
  }

  @override
  String get alreadyAdded => 'sudah ada';

  @override
  String get hue => 'Warna dasar';

  @override
  String get saturation => 'Kepekatan';

  @override
  String get brightness => 'Kecerahan';

  @override
  String get photoStorage => 'Penyimpanan foto';

  @override
  String photoInfo(int count, String size) {
    return '$count foto · $size';
  }

  @override
  String get photoInfoSub =>
      'Foto otomatis dikompres (±1280 px, JPEG 70%) + thumbnail.';

  @override
  String get recompressAll => 'Kompres ulang semua foto';

  @override
  String get recompressConfirm =>
      'Kompres ulang semua foto ke ukuran lebih kecil (1024 px)? Kualitas sedikit turun.';

  @override
  String get compressing => 'Mengompres foto…';

  @override
  String recompressResult(String saved, String now) {
    return 'Hemat $saved ($now sekarang)';
  }

  @override
  String get backup => 'Backup';

  @override
  String get exportBackup => 'Ekspor backup (.zip)';

  @override
  String get exportSub => 'Data + foto. Simpan di Drive / PC.';

  @override
  String get creatingBackup => 'Membuat backup…';

  @override
  String get backupSaved => 'Backup tersimpan';

  @override
  String get restore => 'Pulihkan dari backup';

  @override
  String get restoreSub => 'Mengganti SEMUA data di HP ini';

  @override
  String get restoreConfirm =>
      'Semua data sekarang akan diganti isi backup. Lanjut?';

  @override
  String get restoring => 'Memulihkan…';

  @override
  String get restored => 'Data dipulihkan';

  @override
  String get appearance => 'Tampilan';

  @override
  String get themeColor => 'Warna tema';

  @override
  String get themeMode => 'Mode';

  @override
  String get modeSystem => 'Ikuti HP';

  @override
  String get modeLight => 'Terang';

  @override
  String get modeDark => 'Gelap';

  @override
  String get paletteAi => 'Indigo';

  @override
  String get paletteAsayake => 'Fajar';

  @override
  String get paletteMatcha => 'Matcha';

  @override
  String get paletteSumi => 'Arang';

  @override
  String get paletteSakura => 'Sakura';

  @override
  String get recommended => 'Disarankan';

  @override
  String get greetingMorning => 'Selamat pagi';

  @override
  String get greetingDay => 'Selamat siang';

  @override
  String get greetingEvening => 'Selamat malam';

  @override
  String homeSummary(int routes, int houses) {
    return '$routes wilayah · $houses rumah';
  }

  @override
  String papersTotal(int count) {
    return 'Total $count koran';
  }

  @override
  String get arrivedHere => 'Sudah sampai!';

  @override
  String get tabHome => 'Beranda';

  @override
  String get tabCompanies => 'Perusahaan';

  @override
  String get tabMap => 'Peta';

  @override
  String get tabHistory => 'Riwayat';

  @override
  String get companies => 'Perusahaan';

  @override
  String get companyNew => 'Perusahaan baru';

  @override
  String get companyHint => 'mis. Yomiuri Center Chuo';

  @override
  String get companiesEmptyTitle => 'Belum ada perusahaan';

  @override
  String get companiesEmptyBody =>
      'Tambahkan agen koran tempatmu bekerja. Tiap perusahaan punya jenis koran dan wilayahnya sendiri.';

  @override
  String get addCompany => 'Tambah perusahaan';

  @override
  String get editCompany => 'Ubah perusahaan';

  @override
  String companyDeleteConfirm(String name) {
    return 'Hapus perusahaan \"$name\" beserta semua wilayah, rumah & fotonya?';
  }

  @override
  String companyStats(int areas, int houses) {
    return '$areas wilayah · $houses rumah';
  }

  @override
  String get areas => 'Wilayah';

  @override
  String get addArea => 'Tambah wilayah';

  @override
  String get areasEmpty =>
      'Belum ada wilayah. Tambah wilayah, lalu rekam rumah-rumahnya.';

  @override
  String get companyName => 'Nama perusahaan';

  @override
  String get companyNote => 'Catatan (telepon, alamat, …)';

  @override
  String get companyColor => 'Warna';

  @override
  String get choosePapersTitle => 'Koran apa saja yang diantar perusahaan ini?';

  @override
  String get areaDelete => 'Hapus wilayah';

  @override
  String get homeNoCompaniesTitle => 'Selamat datang di Haitatsu Navi';

  @override
  String get homeNoCompaniesBody =>
      'Mulai dengan menambahkan perusahaan tempatmu mengantar, lalu wilayah-wilayahnya.';

  @override
  String get goCompanies => 'Ke Perusahaan';

  @override
  String get homeNoAreasBody =>
      'Tambah wilayah di perusahaanmu dan rekam rumah-rumahnya dulu.';

  @override
  String get pickAreas => 'Pilih wilayah yang diantar';

  @override
  String get selectedCargo => 'Muatan wilayah terpilih';

  @override
  String startDeliveryN(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Mulai antar ($count wilayah)',
      zero: 'Pilih wilayah',
    );
    return '$_temp0';
  }

  @override
  String get recent => 'Terakhir';

  @override
  String get planTitle => 'Rute antar';

  @override
  String get planHint =>
      'Urutan & arah dipilih otomatis agar sambungan antar-wilayah terpendek. Geser untuk mengubah urutan, ketuk panah untuk membalik arah.';

  @override
  String get forward => 'Sesuai rekaman';

  @override
  String get reversedSide => 'Mundur · kiri ⇄ kanan ditukar';

  @override
  String legToArea(String dist) {
    return '$dist menuju sini';
  }

  @override
  String totalConnect(String dist) {
    return 'Jalan antar-wilayah: $dist';
  }

  @override
  String get reverse => 'Balik arah';

  @override
  String get calculating => 'Menghitung rute terbaik…';

  @override
  String newArea(String name) {
    return 'Wilayah baru: $name';
  }

  @override
  String get historyEmptyTitle => 'Belum ada riwayat';

  @override
  String get historyEmptyBody =>
      'Pengantaran yang selesai maupun belum selesai akan muncul di sini.';

  @override
  String get deliverAgain => 'Antar lagi';

  @override
  String minutes(int m) {
    return '$m menit';
  }

  @override
  String walked(String dist) {
    return '$dist ditempuh';
  }

  @override
  String get historyDeleteConfirm => 'Hapus catatan ini?';

  @override
  String get areaGone => 'Sebagian wilayah di catatan ini sudah tidak ada.';

  @override
  String get searchHint => 'Cari nomor rumah, nama, atau catatan';

  @override
  String get allCompanies => 'Semua';

  @override
  String get noResults => 'Tidak ditemukan';

  @override
  String get paperRomaji => 'Romaji (cara baca)';

  @override
  String get paperRomajiHint =>
      'mis. Yomiuri — terisi otomatis untuk koran yang dikenal';

  @override
  String get papersManage => 'Kelola';

  @override
  String papersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count jenis',
      zero: 'Belum ada jenis koran',
    );
    return '$_temp0';
  }

  @override
  String get papersPageHint => 'Ketuk nama untuk mengubah nama dan romaji.';

  @override
  String copiesShort(int count) {
    return '$count eks';
  }

  @override
  String get notRecorded => 'Belum direkam';

  @override
  String get deliver => 'Antar';

  @override
  String get statHouses => 'rumah';

  @override
  String get statCopies => 'eks/hari';

  @override
  String get compassCalibrate => 'Kalibrasi kompas';

  @override
  String get compassCalibrateBody =>
      'Kompas HP sedang kurang akurat. Gerakkan HP membentuk angka 8 beberapa kali, dan jauhkan dari mobil, tiang besi, atau casing bermagnet.';

  @override
  String get kindHouse => 'Rumah';

  @override
  String get kindBuilding => 'Gedung / Apt.';

  @override
  String get buildingInfo => 'Gedung';

  @override
  String get buildingName => 'Nama gedung (mis. メゾン桜)';

  @override
  String get buildingAddress => 'Alamat / nomor (番地)';

  @override
  String get dropMode => 'Cara antar';

  @override
  String get dropMailbox => 'Kotak surat lobi';

  @override
  String get dropDoor => 'Ke pintu kamar';

  @override
  String get rooms => 'Kamar';

  @override
  String roomsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count kamar',
      zero: 'Belum ada kamar',
    );
    return '$_temp0';
  }

  @override
  String get roomNo => 'No. kamar';

  @override
  String get roomName => 'Nama penghuni (opsional)';

  @override
  String get addRoom => 'Tambah';

  @override
  String get addRoomRange => 'Tambah rentang';

  @override
  String get roomFrom => 'Dari';

  @override
  String get roomTo => 'Sampai';

  @override
  String get roomRangeInvalid => 'Rentang tidak valid (mis. 101 sampai 108).';

  @override
  String get roomsEmpty =>
      'Belum ada kamar. Ketik nomor kamar di bawah lalu tekan Tambah.';

  @override
  String get quickAddHint =>
      'Nomor berikutnya terisi otomatis; koran disalin dari kamar sebelumnya.';

  @override
  String get editRoom => 'Ubah kamar';

  @override
  String roomFallback(int n) {
    return 'Kamar #$n';
  }

  @override
  String buildingFallback(int seq) {
    return 'Gedung #$seq';
  }

  @override
  String get addBuilding => '+ Gedung';

  @override
  String get nextRoom => 'Kamar berikutnya';

  @override
  String roomsLeft(int count) {
    return '$count kamar lagi';
  }

  @override
  String get roomDeleteConfirm => 'Hapus kamar ini?';

  @override
  String get exitDeliveryTitle => 'Keluar dari mode antar?';

  @override
  String exitDeliveryBody(int done, int total) {
    return '$done dari $total sudah diantar. Progres tersimpan sebagai belum selesai — bisa dilanjutkan dari Riwayat atau halaman wilayah.';
  }

  @override
  String get exitNoProgress =>
      'Belum ada rumah yang diantar. Tidak ada yang disimpan.';

  @override
  String get exitSave => 'Simpan & keluar';

  @override
  String get exitDiscard => 'Hapus progres';

  @override
  String get exitDiscardConfirm =>
      'Hapus progres pengantaran ini? Tidak akan muncul di Riwayat.';

  @override
  String get exitContinue => 'Lanjut antar';

  @override
  String get exitLeave => 'Keluar';

  @override
  String get pipTip => 'Jendela mengambang';

  @override
  String get exitFinishHere => 'Selesai di sini';

  @override
  String get stopListTitle => 'Daftar titik di rute';

  @override
  String get stopListHint =>
      'Ketuk titik untuk lanjut dari sana. Tekan lama untuk mengedit.';

  @override
  String startFromTitle(String label) {
    return 'Lanjut dari no. $label?';
  }

  @override
  String get startFromBody =>
      'Kalau sudah mengantar sampai sini (mis. tadi tidak sengaja keluar), tandai titik-titik sebelumnya sudah diantar.';

  @override
  String get startFromMarkBefore => 'Tandai sebelumnya sudah diantar';

  @override
  String get startFromMoveOnly => 'Pindah ke sini saja';

  @override
  String progressUpdated(int done, int total) {
    return 'Progres: $done/$total';
  }

  @override
  String get unfinished => 'Belum selesai';

  @override
  String get unfinishedTitle => 'Progres belum selesai';

  @override
  String get unfinishedHint => 'Tersimpan otomatis. Maksimal 5 per wilayah.';

  @override
  String get resume => 'Lanjutkan';

  @override
  String resumeAsk(int done, int total, String when) {
    return 'Ada progres belum selesai di sini ($done/$total, $when). Lanjutkan?';
  }

  @override
  String get resumeStartNew => 'Mulai baru';

  @override
  String get resumeGone => 'Wilayah pada progres ini sudah tidak ada.';

  @override
  String get unfinishedDeleteConfirm => 'Hapus progres belum selesai ini?';

  @override
  String seeAll(int count) {
    return 'Lihat semua ($count)';
  }

  @override
  String get completed => 'Selesai';

  @override
  String get driveBackup => 'Backup Google Drive';

  @override
  String get driveSub => 'Backup & pulihkan lewat akun Google';

  @override
  String get driveNotSignedIn => 'Belum masuk';

  @override
  String get driveNotConfiguredTitle => 'Login Google belum disiapkan';

  @override
  String get driveNotConfiguredBody =>
      'Versi aplikasi ini belum punya Google Client ID. Isi di lib/services/drive_config.dart (lihat README → Backup Google Drive), lalu build ulang aplikasi.';

  @override
  String get driveSignInTitle => 'Simpan datamu dengan aman di Google Drive';

  @override
  String get driveSignIn => 'Masuk dengan Google';

  @override
  String get driveSignInFailed =>
      'Gagal masuk Google. Periksa koneksi dan pengaturan aplikasi.';

  @override
  String get driveSignOut => 'Keluar';

  @override
  String get driveSignOutConfirm =>
      'Keluar dari akun Google? Backup yang sudah ada di Drive tetap tersimpan.';

  @override
  String driveIntro(String folder) {
    return 'Semua data (perusahaan, koran, wilayah, rumah, kamar, foto, riwayat) dan semua pengaturan dicadangkan ke Google Drive kamu, di folder \"$folder\". Aplikasi hanya bisa melihat file yang ia buat sendiri. Peta offline tidak ikut.';
  }

  @override
  String get driveBackupNow => 'Backup sekarang';

  @override
  String get driveUploading => 'Mengunggah backup…';

  @override
  String get driveDownloading => 'Mengunduh & memulihkan…';

  @override
  String get driveBackupDone => 'Backup tersimpan di Google Drive';

  @override
  String get driveListTitle => 'Backup di Drive';

  @override
  String get driveEmpty => 'Belum ada backup di Drive.';

  @override
  String get driveLatest => 'Terbaru';

  @override
  String get driveRestore => 'Pulihkan';

  @override
  String driveRestoreConfirm(String date) {
    return 'Pulihkan backup $date? Semua data & pengaturan di HP ini akan diganti isi backup.';
  }

  @override
  String driveDeleteConfirm(String date) {
    return 'Hapus backup $date dari Google Drive?';
  }

  @override
  String get driveDeleteOld => 'Hapus yang lama';

  @override
  String driveDeleteOldConfirm(int count) {
    return 'Hapus $count backup lama? Hanya backup terbaru yang disimpan.';
  }

  @override
  String get driveDeleted => 'Backup dihapus';

  @override
  String get deleting => 'Menghapus…';

  @override
  String get refresh => 'Muat ulang';

  @override
  String zonesSelected(int count) {
    return '$count wilayah dipilih · urutan rute';
  }

  @override
  String get zoneGone => 'dihapus';

  @override
  String get paletteHaitatsu => 'Haitatsu (merek)';

  @override
  String get editStop => 'Edit rumah ini';

  @override
  String get navViewOn => 'Tampilan navigasi (arah jalan di atas)';

  @override
  String get navViewOff => 'Tampilan peta (utara di atas)';

  @override
  String get goStraight => 'Lurus terus';

  @override
  String get turnLeft => 'Belok kiri';

  @override
  String get turnRight => 'Belok kanan';

  @override
  String get turnSlightLeft => 'Serong kiri';

  @override
  String get turnSlightRight => 'Serong kanan';

  @override
  String get turnSharpLeft => 'Belok tajam ke kiri';

  @override
  String get turnSharpRight => 'Belok tajam ke kanan';

  @override
  String get turnUturn => 'Putar balik';

  @override
  String get arriveLeft => 'Rumah di KIRI';

  @override
  String get arriveRight => 'Rumah di KANAN';

  @override
  String navTotal(String dist) {
    return 'sisa $dist';
  }

  @override
  String get zoomIn => 'Perbesar';

  @override
  String get zoomOut => 'Perkecil';

  @override
  String get snapTrackTip => 'Rapikan rute mengikuti jalan';

  @override
  String get snapTrackOn =>
      'Rute dirapikan mengikuti jalan (rekaman asli tetap)';

  @override
  String get snapTrackOff => 'Menampilkan rute asli hasil rekam';

  @override
  String get snapTrackNoMap =>
      'Belum ada peta offline di area ini: rute tidak bisa dirapikan';

  @override
  String get photoBrightness => 'Kecerahan';

  @override
  String get photoBrightnessAuto => 'Otomatis';

  @override
  String get photoBrightnessOriginal => 'Asli';

  @override
  String get photoAutoLight => 'Terangkan foto gelap otomatis';

  @override
  String get photoAutoLightSub =>
      'Foto yang diambil dini hari ditampilkan lebih terang. File foto asli tidak diubah.';

  @override
  String get splitHandleTip =>
      'Geser untuk mengatur ukuran peta / foto (ketuk 2× = semula)';

  @override
  String get pickOnMap => 'Atur di peta';

  @override
  String get pickOnMapHint => 'Geser peta supaya pin tepat di titik rumah';

  @override
  String movedFromOld(String d) {
    return 'Dipindah $d dari posisi lama';
  }

  @override
  String get useThisLocation => 'Pakai lokasi ini';

  @override
  String get addStopTip => 'Tambah titik';

  @override
  String addStopBefore(String name) {
    return 'Sisipkan titik baru sebelum $name';
  }

  @override
  String get addStopFirst => 'Sisipkan titik baru sebelum rumah pertama';

  @override
  String get addStopEnd => 'Tambahkan titik baru di akhir rute';

  @override
  String get addStopHint =>
      'Lokasi dari GPS sekarang (bisa diatur di peta). Titik baru langsung jadi tujuan.';

  @override
  String addedBefore(String name) {
    return 'Titik ditambahkan sebelum $name';
  }

  @override
  String get addedEnd => 'Titik ditambahkan di akhir rute';

  @override
  String get customFields => 'Input tambahan';

  @override
  String get customFieldsSub =>
      'Isian buatan sendiri untuk tiap rumah, mis. cara lipat atau cara masuk koran';

  @override
  String get customFieldAdd => 'Tambah input';

  @override
  String get customFieldNew => 'Input baru';

  @override
  String get customFieldEdit => 'Edit input';

  @override
  String get customFieldName => 'Nama input';

  @override
  String get fieldKind => 'Jenis isian';

  @override
  String get kindSingle => 'Pilih satu';

  @override
  String get kindSingleSub => 'Hanya satu pilihan, mis. cara lipat';

  @override
  String get kindMulti => 'Pilih beberapa';

  @override
  String get kindMultiSub => 'Boleh lebih dari satu, tanpa jumlah';

  @override
  String get kindQty => 'Pilih + jumlah';

  @override
  String get kindQtySub => 'Tiap pilihan ada jumlahnya, seperti koran';

  @override
  String get kindText => 'Teks bebas';

  @override
  String get kindTextSub => 'Ketik bebas, mis. kode kotak pos';

  @override
  String get kindLocked =>
      'Sudah dipakai, jadi tidak bisa diganti ke/dari teks bebas';

  @override
  String get fieldOptions => 'Pilihan';

  @override
  String get optionAddHint => 'Ketik pilihan baru, lalu Enter';

  @override
  String get optionRename => 'Ganti nama pilihan';

  @override
  String get noOptionsYet => 'Belum ada pilihan';

  @override
  String get fieldDelete => 'Hapus input';

  @override
  String get templateStart => 'Mulai dari';

  @override
  String get templateBlank => 'Kosong';

  @override
  String get templateFold => 'Cara lipat';

  @override
  String get foldV2 => 'Lipat 2 vertikal';

  @override
  String get foldH2 => 'Lipat 2 horizontal';

  @override
  String get foldH3 => 'Lipat 3 horizontal';

  @override
  String get foldRoll => 'Digulung';

  @override
  String get templateDrop => 'Cara masuk koran';

  @override
  String get dropPost => 'Kotak pos';

  @override
  String get dropUnder => 'Bawah pintu';

  @override
  String get dropFront => 'Depan pintu';

  @override
  String get noCustomFields => 'Belum ada input tambahan';

  @override
  String fieldDeleteConfirm(String name, int n) {
    return 'Hapus \"$name\"? Sudah diisi di $n rumah/kamar, isiannya ikut terhapus.';
  }

  @override
  String optionsCount(int n) {
    return '$n pilihan';
  }

  @override
  String get slideHint => 'Geser ke kanan untuk menandai selesai';

  @override
  String get holdToSkip => 'Tekan lama untuk melewati';

  @override
  String get holdToToggleRoom => 'Tekan lama untuk menandai kamar ini';

  @override
  String nearbyHouses(int n) {
    return '$n rumah berdekatan';
  }

  @override
  String nearbyTitle(String m) {
    return 'Rumah berdekatan (≤ $m)';
  }

  @override
  String get officeLocation => 'Lokasi kantor';

  @override
  String get officeNotSet =>
      'Kantor belum diatur. Atur supaya setelah tiap wilayah selesai, navigasi diarahkan ke kantor.';

  @override
  String get officeIsSet =>
      'Setelah tiap wilayah selesai, navigasi diarahkan ke kantor';

  @override
  String get officeSetAction => 'Atur';

  @override
  String get officeRemove => 'Hapus lokasi kantor';

  @override
  String get officeSaved => 'Lokasi kantor disimpan';

  @override
  String get toOffice => 'Kembali ke kantor';

  @override
  String get officeLast => 'Setelah ini pengantaran selesai';

  @override
  String get officeArrived => 'Sudah di kantor';

  @override
  String get slideContinue => 'Lanjut';

  @override
  String get slideFinish => 'Selesai antar';

  @override
  String get officeSlideHint => 'Geser bila sudah siap lanjut';

  @override
  String officeNext(String name) {
    return 'Berikutnya: $name';
  }

  @override
  String areaDoneToOffice(String name) {
    return '$name selesai — kembali ke kantor';
  }
}
