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

## Cara pakai
Menu bawah: **Beranda · Perusahaan · Peta · Riwayat · Pengaturan**.

Struktur data: **Perusahaan** (販売店, punya jenis koran sendiri) → **Wilayah** (区域) → **rumah**.

1. **Perusahaan → + Perusahaan**: isi nama, lalu centang koran yang diantar (daftar koran Jepang). Jenis koran dan warnanya diatur di halaman perusahaan.
2. **+ Wilayah → Rekam**: berdiri di titik start (ikon 🚩 = jadikan start). Jalan menyusuri wilayah. Di depan tiap rumah, **hadapkan HP ke rumah** lalu tekan **+ Rumah**. Kamera terbuka, foto otomatis dikompres. Isi nomor, koran, dan cek KIRI/KANAN (terdeteksi otomatis lewat kompas). Rekaman ini adalah data asli dan tidak diubah oleh fitur rute gabungan.
3. **Beranda**: centang satu atau beberapa wilayah (boleh dari perusahaan berbeda). Muatan gabungan per jenis koran langsung terlihat. Tekan **Mulai antar**.
   - **2+ wilayah**: aplikasi menyusun **rute gabungan terpendek**. Urutan rumah di tiap wilayah tetap; yang diatur hanya urutan wilayah dan arahnya. Wilayah yang dijalani **mundur** otomatis menukar **KIRI ⇄ KANAN**. Di layar pratinjau, urutan bisa digeser dan arah bisa dibalik manual.
4. **Mode antar**: aplikasi menuntun rumah demi rumah. HP bergetar saat sudah dekat (±15 m). Tekan **Selesai** untuk lanjut. Tombol ⏩ di kanan atas menyalakan **maju otomatis** setelah kamu lewat (default mati; pilihan terakhir diingat). Saat pindah wilayah, muncul banner "Wilayah baru". Progres **tersimpan otomatis** setiap ada perubahan, jadi tetap aman walau aplikasi tertutup (sengaja atau tidak). Tombol kembali meminta konfirmasi: **Simpan & keluar** (tersimpan sebagai *Belum selesai*), **Selesai di sini**, **Hapus progres**, atau **Lanjut antar**. Tombol daftar (☰ nomor) di kanan atas menampilkan semua titik di rute: ketuk satu titik untuk lanjut dari sana, dan pilih **Tandai sebelumnya sudah diantar** bila tadi sudah sampai titik itu. Saat aplikasi di-minimize (tombol Home), layar antar berubah menjadi **jendela mengambang (Picture-in-Picture)** berisi rumah berikutnya, KIRI/KANAN, arah, dan jarak (Android 8+).
5. **Progres belum selesai** muncul di tab **Riwayat** (satu daftar bersama pengantaran yang sudah selesai, urut waktu) dan di bagian **Riwayat** halaman wilayahnya (3 terbaru, selesai maupun belum, plus "Lihat semua"), lengkap dengan tombol **Lanjutkan** dan hapus. Yang disimpan paling banyak **5 progres belum selesai per wilayah** (yang paling lama dihapus otomatis). Saat memulai antar untuk wilayah yang sama, aplikasi menawarkan untuk melanjutkan progres terakhir.
6. **Riwayat**: setiap pengantaran tercatat (waktu, jumlah rumah, jarak jalan). Tombol **Antar lagi** memakai wilayah yang sama.
7. **Peta**: semua rumah dari semua wilayah, bisa difilter per perusahaan, plus pencarian nomor rumah, nama, atau catatan.
8. **Pengaturan**: tampilan, bahasa, peta offline, kompres foto, backup/pulihkan ZIP.

Data versi lama (Area → Rute) dimigrasi otomatis: semua koran masuk ke satu perusahaan "Perusahaan saya", dan tiap rute lama menjadi satu wilayah.

## Foto
Setiap foto disimpan ±1280 px JPEG 70% (≈100–250 KB) + thumbnail 320 px, tanpa EXIF. File sementara kamera dihapus.

## Struktur
- `lib/data/` — SQLite (sqflite) & model
- `lib/services/` — geo (kiri/kanan, jarak), foto, peta, lokasi, backup
- `lib/services/route_planner.dart` — rute gabungan (urutan & arah wilayah, tukar KIRI/KANAN)
- `lib/features/` — layar: shell (menu bawah), beranda, perusahaan, wilayah, pratinjau rute, rekam, antar, peta & cari, riwayat, pengaturan
- `test/` — `flutter test` (geo, migrasi DB, perencana rute, widget)

## iOS nanti
Kode yang sama. Build butuh Mac + Xcode, atau layanan CI seperti Codemagic. Izin kamera dan lokasi sudah ada di `ios/Runner/Info.plist`.
