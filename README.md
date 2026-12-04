# 配達ナビ · Haitatsu Navi 📰

Aplikasi Android (Flutter) untuk pengantar koran: menyimpan **foto rumah, titik GPS, nomor rumah, dan jenis koran** per rute, lalu menuntun saat mengantar (rumah berikutnya, **KIRI/KANAN**, jarak, foto). Semua jalan **offline**.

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
1. **+ Area** → **+ Rute**.
2. **Rekam rute**: berdiri di titik start (ikon 🚩 = jadikan start). Jalan menyusuri rute. Di depan tiap rumah, **hadapkan HP ke rumah** lalu tekan **+ Rumah**. Kamera terbuka, foto otomatis dikompres. Isi nomor, koran, dan cek KIRI/KANAN (terdeteksi otomatis lewat kompas).
3. **Mulai antar**: aplikasi menuntun ke titik start, lalu ke rumah demi rumah. HP bergetar saat sudah dekat (±15 m), dan maju otomatis setelah kamu lewat (bisa dimatikan).
4. **Pengaturan**: jenis koran, ukuran foto, kompres ulang, backup/pulihkan ZIP.

## Foto
Setiap foto disimpan ±1280 px JPEG 70% (≈100–250 KB) + thumbnail 320 px, tanpa EXIF. File sementara kamera dihapus.

## Struktur
- `lib/data/` — SQLite (sqflite) & model
- `lib/services/` — geo (kiri/kanan, jarak), foto, peta, lokasi, backup
- `lib/features/` — layar: beranda, rute, rekam, antar, edit rumah, pengaturan
- `test/geo_test.dart` — `flutter test`

## iOS nanti
Kode yang sama. Build butuh Mac + Xcode, atau layanan CI seperti Codemagic. Izin kamera dan lokasi sudah ada di `ios/Runner/Info.plist`.
