# 配達ナビ · Haitatsu Navi 📰

Aplikasi Android (Flutter) untuk pengantar koran: menyimpan **foto rumah, titik GPS, nomor rumah, dan jenis koran** per wilayah, lalu menuntun saat mengantar (rumah berikutnya, **KIRI/KANAN**, jarak, foto). Semua jalan **offline**.

## Menjalankan di HP
1. Aktifkan *Developer options* → *USB debugging* di HP, lalu colok ke PC.
2. `flutter run` (debug) atau `flutter build apk --release` lalu instal `build/app/outputs/flutter-apk/app-release.apk`.

## Peta offline
**Cara mudah (dari HP):** berdiri di area kerjamu, lalu buka **Pengaturan → Download peta sekitar saya** dan pilih radius 1–5 km. Kamu juga bisa menekan tombol **Download** di banner peta. Aplikasi membaca GPS dan hanya mengunduh peta di sekitarmu (±2–3 MB per km² di pusat kota), lalu menyimpannya di HP. Ulangi di tempat lain untuk menambah area. Internet hanya dibutuhkan saat download.

**Cara alternatif (dari PC):**
```powershell
powershell -ExecutionPolicy Bypass -File .\tools\make_map.ps1 -BBox "139.70,35.65,139.75,35.69" -Out area.pmtiles
```
Salin file `.pmtiles` ke HP, lalu buka **Pengaturan → Cara lain → Impor .pmtiles**.

Setelah peta diunduh atau diimpor, semua peta yang sedang terbuka (tab Peta, halaman wilayah, mode antar) **langsung berganti** ke peta hasil unduhan di posisi dan zoom yang sama, tanpa perlu membuka ulang halaman.

## Cara pakai
Menu bawah: **Beranda · Perusahaan · Peta · Riwayat · Pengaturan**.

Struktur data: **Perusahaan** (販売店, punya jenis koran sendiri) → **Wilayah** (区域) → **rumah**.

1. **Perusahaan → + Perusahaan**: isi nama, lalu centang koran yang diantar (daftar koran Jepang). Jenis koran dan warnanya diatur di halaman perusahaan.
   - **Lokasi kantor**: di halaman perusahaan, ketuk **Lokasi kantor → Atur**, lalu geser peta sampai pin tepat di kantor. Kalau kantor sudah diatur, setiap kali rumah terakhir sebuah wilayah selesai (diantar atau dilewati), navigasi otomatis diarahkan ke **kantor** (ikon 🏪 ungu di peta), lengkap dengan jarak, arah, dan rute jalan. Di kantor, **geser "Lanjut"** untuk menuju wilayah berikutnya. Pada wilayah terakhir, **geser "Selesai antar"** untuk menyelesaikan pengantaran. Kalau mengantar beberapa wilayah, alurnya: wilayah 1 → kantor → wilayah 2 → kantor → … Progres "menuju kantor" ikut tersimpan. Kantor yang belum diatur dilewati saja.
   - **Input tambahan**: di halaman perusahaan, bagian **Input tambahan → + Tambah input**, kamu bisa membuat isian sendiri. Pilih template (**Cara lipat**, **Cara masuk koran**) atau mulai kosong. Ada 4 jenis isian: **Pilih satu**, **Pilih beberapa**, **Pilih + jumlah** (seperti koran), dan **Teks bebas**. Pilihan bisa ditambah, diganti nama/warna, dihapus, dan diurutkan. Urutan input diatur dengan tekan lama lalu seret. Isiannya muncul di halaman edit rumah. Untuk gedung, isian diatur **per kamar**, dan kamar baru otomatis menyalin pilihan dari kamar sebelumnya. Semua isian yang terisi muncul sebagai label kecil di foto saat mode antar dan di daftar ☰: untuk gedung yang diantar ke pintu tampil isian kamar berikutnya, sedangkan untuk kotak pos bersama tampil gabungan isian semua kamar. Semua ikut backup.
2. **+ Wilayah → Rekam**: berdiri di titik start (ikon 🚩 = jadikan start). Jalan menyusuri wilayah. Di depan tiap rumah, **hadapkan HP ke rumah** lalu tekan **+ Rumah**. Kamera terbuka, foto otomatis dikompres. Isi nomor, koran, dan cek KIRI/KANAN (terdeteksi otomatis lewat kompas). Rekaman ini adalah data asli dan tidak diubah oleh fitur rute gabungan.
3. **Beranda**: centang satu atau beberapa wilayah (boleh dari perusahaan berbeda). Muatan gabungan per jenis koran langsung terlihat. Tekan **Mulai antar**.
   - **2+ wilayah**: aplikasi menyusun **rute gabungan terpendek**. Urutan rumah di tiap wilayah tetap; yang diatur hanya urutan wilayah dan arahnya. Wilayah yang dijalani **mundur** otomatis menukar **KIRI ⇄ KANAN**. Di layar pratinjau, urutan bisa digeser dan arah bisa dibalik manual.
4. **Mode antar**: aplikasi menuntun rumah demi rumah. Layar dibagi dua: **peta di atas**, **foto rumah besar di bawah**. Info rumah ditumpuk tipis di atas foto supaya foto tidak banyak tertutup. Di atas: nomor, nama, koran (chip kecil), catatan, dan tombol ✏️ edit. Di bawah, satu baris: KIRI/KANAN serta arah + jarak. Geser pembatas di antara peta dan foto untuk mengatur ukurannya (diingat; ketuk dua kali untuk kembali semula). Geser foto ke kiri/kanan bila ada beberapa foto, dan ketuk untuk layar penuh. HP bergetar saat sudah dekat (±15 m). Semua info yang terisi (papan nama, koran, input tambahan, catatan) **selalu tampil** di foto, walau area fotonya kecil. Ketuk catatan untuk membaca teks lengkapnya. Jumlah koran **lebih dari 1** untuk satu jenis ditandai **lencana kuning** (mis. **×2**) supaya tidak terlewat. Bila ada rumah **berikutnya dalam urutan** yang berjarak **±15 m** (bersebelahan atau berseberangan, tanpa perlu naik sepeda lagi), muncul label oranye **"N rumah berdekatan"**. Yang dihitung hanya rumah yang **urutannya langsung bersambung** (berikutnya, lalu berikutnya lagi, …) dan berhenti di rumah pertama yang jauh. Rumah dengan urutan sebelumnya, atau rumah dekat yang baru diantar jauh kemudian (mis. #6 dekat #45), tidak dihitung. Ketuk label itu untuk melihat daftarnya, lengkap dengan jarak, sisi, koran, dan status sudah diantar atau belum. Untuk lanjut, **geser tombol Selesai ke kanan**. Ketukan saja tidak berpengaruh, supaya tidak terpencet tetesan hujan. **Lewati** dan chip kamar gedung juga memakai **tekan lama**. Tombol ⏩ di kanan atas menyalakan **maju otomatis** setelah kamu lewat (default mati; pilihan terakhir diingat). Saat pindah wilayah, muncul banner "Wilayah baru". Progres **tersimpan otomatis** setiap ada perubahan, jadi tetap aman walau aplikasi tertutup (sengaja atau tidak). Tombol kembali meminta konfirmasi: **Simpan & keluar** (tersimpan sebagai *Belum selesai*), **Selesai di sini**, **Hapus progres**, atau **Lanjut antar**. Tombol daftar (☰ nomor) di kanan atas menampilkan semua titik di rute: ketuk satu titik untuk lanjut dari sana, dan pilih **Tandai sebelumnya sudah diantar** bila tadi sudah sampai titik itu. **Tampilan navigasi** (tombol kompas/panah di peta, default nyala): peta berputar mengikuti arah jalan seperti Google Maps, posisimu ada di bagian bawah, ada garis biru tebal ke rumah berikutnya yang mengikuti jejak rekaman (bila belum ada jejak, misalnya dari posisimu ke titik pertama, garis **mengikuti jalan raya dari peta offline**: dihitung di HP tanpa internet, menghindari jalan tol, dan dihitung ulang otomatis bila kamu keluar rute; tanpa peta offline di area itu, garisnya lurus), dan banner hijau berisi petunjuk **belok kiri/kanan + jarak** atau "Rumah di KIRI/KANAN". Bagian jejak rekaman yang sedang ditempuh (dari rumah sebelumnya, atau titik start, ke rumah berikutnya) diberi **warna oranye** langsung di atas garis rekamannya, lengkap dengan **panah arah** (›) supaya jelas ke mana garis harus disusuri. Tombol **✨ rapikan rute** (di bawah tombol zoom) menyusun ulang rute sebagai **ruas dari rumah ke rumah** memakai peta offline. Setiap ruas selalu berawal dan berakhir tepat di rumah, jadi garisnya tidak pernah putus. Rumah yang berdekatan atau yang jejaknya menyusuri jalan memakai **jalan di peta**. Jejak yang lewat jalan tembus atau gang yang tidak ada di peta dipakai **apa adanya** (bolak-balik naik-turun sepeda dibuang). Garis dari pintu ke jalan dipakai untuk masuk dan keluar sekaligus, misalnya di apartemen. Rekaman asli tidak diubah, dan tombolnya bisa dinyalakan atau dimatikan kapan saja (pilihan diingat). Tombol **+ / −** di kanan mengatur zoom peta (zoom tampilan navigasi diingat), dan **skala jarak** di kiri bawah membantu memperkirakan jarak antar titik. Saat diam, arah peta mengikuti kompas HP. Saat berjalan, arah peta mengikuti arah GPS. Tombol ✏️ di kartu (atau tekan lama di daftar titik) membuka **edit rumah** langsung dari mode antar. Tombol **📍+** di kanan bawah peta menambah **titik baru tepat sebelum rumah yang sedang dituju** (atau sebelum rumah pertama bila masih menuju start, atau di akhir bila semua sudah selesai). Pilih Rumah atau Gedung, kamera langsung terbuka, lokasi diambil dari GPS, dan sisi KIRI/KANAN ditebak dari arah jalan. Setelah disimpan, titik baru langsung menjadi tujuan dan nomor rumah sesudahnya bergeser +1. Urutan ini tersimpan permanen untuk pengantaran berikutnya. Saat aplikasi di-minimize (tombol Home), layar antar berubah menjadi **jendela mengambang (Picture-in-Picture)** berisi rumah berikutnya, KIRI/KANAN, arah, dan jarak (Android 8+).
5. **Progres belum selesai** muncul di tab **Riwayat** (satu daftar bersama pengantaran yang sudah selesai, urut waktu) dan di bagian **Riwayat** halaman wilayahnya (3 terbaru, selesai maupun belum, plus "Lihat semua"), lengkap dengan tombol **Lanjutkan** dan hapus. Yang disimpan paling banyak **5 progres belum selesai per wilayah** (yang paling lama dihapus otomatis). Progres belum selesai juga tampil di **Beranda** (3 terbaru, plus "Lihat semua"), lengkap dengan wilayah mana saja yang dulu dipilih, sesuai urutan rute, beserta progres tiap wilayah (mis. Chuo 2 · 2/3). Saat memulai antar untuk wilayah yang sama, aplikasi menawarkan untuk melanjutkan progres terakhir.
   - Di halaman edit rumah/gedung, tombol **Atur di peta** membuka peta dengan pin di tengah layar. Geser peta sampai pin tepat di rumah (ada info "Dipindah N m"), lalu tekan **Pakai lokasi ini** dan **Simpan**.
   - Di kartu rumah, **catatan** tampil kecil di bawah koran. Foto di layar edit bisa diketuk untuk dilihat **layar penuh** (cubit atau ketuk dua kali untuk memperbesar).
6. **Riwayat**: setiap pengantaran tercatat (waktu, jumlah rumah, jarak jalan). Tombol **Antar lagi** memakai wilayah yang sama.
7. **Peta**: semua rumah dari semua wilayah, bisa difilter per perusahaan, plus pencarian nomor rumah, nama, atau catatan.
8. **Pengaturan**: tampilan, bahasa, peta offline, kompres foto, backup/pulihkan ZIP, dan **Backup Google Drive** (login Google, backup sekarang, pulihkan, hapus backup lama).

Data versi lama (Area → Rute) dimigrasi otomatis: semua koran masuk ke satu perusahaan "Perusahaan saya", dan tiap rute lama menjadi satu wilayah.

## Backup Google Drive

Backup berisi **semua data** (perusahaan, koran, wilayah, rumah, kamar, foto, riwayat) dan **semua pengaturan** (bahasa, tema, maju otomatis, dll.). Setelah dipulihkan, pengaturan langsung berlaku. File peta offline tidak ikut karena besar; peta yang sudah ada di HP tetap dipakai.

File disimpan di folder **Haitatsu Navi Backup** di Google Drive pengguna. Aplikasi memakai izin `drive.file`, jadi hanya bisa melihat file yang ia buat sendiri.

### Menyiapkan login Google (sekali saja)

1. Buka <https://console.cloud.google.com/>, lalu buat project baru (mis. "Haitatsu Navi").
2. **APIs & Services → Library**: cari **Google Drive API**, lalu **Enable**.
3. **Google Auth Platform → Branding / OAuth consent screen**:
   - Isi nama aplikasi dan email dukungan. Tipe: **External**.
   - Di **Data Access**, tambahkan scope `.../auth/drive.file`.
   - Di **Audience**, selama masih *Testing*, tambahkan akun Gmail yang akan dipakai login sebagai **Test users**.
4. **Clients → Create client → Android**:
   - Package name: `com.haitatsunavi.app`
   - SHA-1: sidik jari kunci yang menandatangani APK. Lihat dengan `cd android` lalu `gradlew signingReport`, atau di Android Studio: Gradle → app → signingReport. Kalau APK rilis memakai kunci lain, buat juga client Android untuk SHA-1 kunci itu.
5. **Clients → Create client → Web application**: beri nama bebas, lalu salin **Client ID**-nya (`xxxx.apps.googleusercontent.com`).
6. Tempel Client ID **Web** itu di [lib/services/drive_config.dart](lib/services/drive_config.dart) (ganti `defaultValue: ''`), atau isi saat build:
   `flutter build apk --dart-define=GOOGLE_WEB_CLIENT_ID=xxxx.apps.googleusercontent.com`
7. Build ulang aplikasi. Di **Pengaturan → Backup Google Drive**, tekan **Masuk dengan Google**.

Kalau login gagal atau langsung "dibatalkan", biasanya SHA-1, package name, atau Client ID Web-nya tidak cocok.

## Branding

Logo sumber ada di `mydesign/shinbun_logo.jpg` (pesawat kertas berisi koran dan pin lokasi). Semua aset dibuat otomatis darinya:

```powershell
python tools/make_brand_assets.py
```

Hasilnya:
- Icon peluncur Android: biasa, bulat, adaptif, dan monokrom (untuk ikon bertema Android 13+).
- Gambar splash.
- `assets/branding/logo_mark.png` dan `logo_tile.png` untuk di dalam aplikasi.

Kalau logonya diganti, cukup timpa file JPG itu lalu jalankan ulang skripnya.

Warna merek: navy `#213456`, emas `#CD9959`, oranye `#C7774E`, krem `#F9F9F4`. Tema **Haitatsu** (navy + aksen emas) menjadi tema default dan bisa diganti di Pengaturan.

## Foto
Setiap foto disimpan ±1280 px JPEG 70% (≈100–250 KB) + thumbnail 320 px, tanpa EXIF. File sementara kamera dihapus.

**Foto gelap** (diambil dini hari) otomatis **ditampilkan lebih terang** di semua tempat. Saat foto diambil, aplikasi mengukur tingkat terangnya. Foto lama diukur saat pertama kali ditampilkan. File foto asli tidak diubah: yang disimpan hanya angka kecerahan, jadi bisa dikembalikan kapan saja dan ikut ter-backup. Di layar edit, ketuk foto lalu tombol ☀ untuk mengatur kecerahan per foto (**Otomatis**, slider, atau **Asli**). Simpan rumah untuk menyimpannya. Saat **mode antar**, ketuk foto di kartu lalu ☀: perubahan langsung tersimpan tanpa tombol Simpan. Fitur otomatis bisa dimatikan di **Pengaturan → Terangkan foto gelap otomatis**.

## Struktur
- `lib/data/` — SQLite (sqflite) & model
- `lib/services/` — geo (kiri/kanan, jarak), foto, peta, lokasi, backup
- `lib/services/route_planner.dart` — rute gabungan (urutan & arah wilayah, tukar KIRI/KANAN)
- `lib/features/` — layar: shell (menu bawah), beranda, perusahaan, wilayah, pratinjau rute, rekam, antar, peta & cari, riwayat, pengaturan
- `test/` — `flutter test` (geo, migrasi DB, perencana rute, widget)

## iOS nanti
Kode yang sama. Build butuh Mac + Xcode, atau layanan CI seperti Codemagic. Izin kamera dan lokasi sudah ada di `ios/Runner/Info.plist`.
