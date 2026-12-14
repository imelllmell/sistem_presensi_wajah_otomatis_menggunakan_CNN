# Presensi ITH – Aplikasi Mahasiswa (Flutter)

Login NIM + password → lihat sesi presensi hari ini → absen dengan wajah → lihat riwayat. Terhubung ke database lewat
API PHP sekarang bagian dari panel admin (`presensi_admin.zip`, salin ke `htdocs` XAMPP), bukan langsung ke MySQL.

## Fitur baru (pembaruan)
- **Data diri**: layar *Daftar* (login → "Belum punya akun? Daftar") dan *Profil → Ubah data diri*; nama, NIM, kelas dikirim ke web admin (`daftar.php`, `data_diri.php`).
- **Modul AI**: `lib/ai/ai_kustom.dart` adalah tempat kosong untuk model AI Anda; panduan di `lib/ai/PANDUAN_AI.md`. Aktifkan dengan `kAiAktif = true` di `lib/config.dart`.
- **Presensi per mata kuliah**: tab *Presensi* → pilih mata kuliah → pilih sesi → scan wajah.
- **Rekap**: tab *Rekap* menampilkan mata kuliah yang sudah / belum absen dan progres menuju minimal 16 pertemuan (`kMinimalPertemuan`).
- **Waktu & lokasi**: lokasi GPS (dan alamat bila tersedia) dikirim saat absen, ditampilkan di layar hasil dan tab *Riwayat*. `kLokasiWajib` di config.
- **Server**: endpoint baru/yang diubah ada di `API_KONTRAK.md`. Aplikasi baru berfungsi penuh setelah server mengikuti kontrak itu.
- Setelah menambah paket (`geolocator`, `geocoding`): `flutter pub get`, lalu jalankan ulang `dart run tool/siapkan_platform.dart` untuk izin lokasi.

## Alur absen
0. **Tombol kamera di tengah bawah.** Di Beranda, tombol bulat biru langsung membuka scan untuk sesi yang sedang dibuka (jika wajah belum terdaftar,
   membuka pendaftaran wajah; jika ada beberapa sesi, membuka tab Presensi). Di layar scan, tombol kamera di tengah bawah menjadi hijau
   saat wajah memenuhi syarat dan uji kehidupan lulus; menekannya mengambil foto dan mengirimnya ke server → layanan AI.
   Atur `kAmbilManual` di `lib/config.dart` (`false` = foto otomatis seperti sebelumnya).
0. **Daftarkan wajah sekali** (Beranda, Presensi, atau Profil → *Daftarkan wajah*): 5 foto dikirim ke `api/mhs/wajah.php`, server
   meneruskannya ke layanan AI (`layanan_ai/`). Wajah terdaftar tidak bisa ditimpa dari aplikasi; admin dapat mereset dari panel.
1. **Deteksi di HP (ML Kit, mode akurat)**: harus satu wajah, cukup besar, di tengah bingkai, menghadap lurus, mata terbuka,
   stabil beberapa bingkai berturut-turut.
2. **Uji kehidupan acak** (kedip / toleh / senyum, batas 10 detik). Atur `kLivenessAktif` di `lib/config.dart`.
3. **3 foto** diambil dan dikirim ke `api/mhs/presensi.php` → PHP meneruskan ke layanan AI (`POST /verify`: RetinaFace, anti-spoofing,
   ArcFace) → verifikasi 1:1 (wajah harus milik NIM yang login, dan harus wajah asli bukan foto layar) →
   disimpan ke tabel `presensi` bersama skor kemiripan (satu catatan per mahasiswa per sesi, kirim ulang tidak membuat catatan ganda).
   Bila admin mematikan *Wajib verifikasi wajah* di Konfigurasi, langkah wajah dilewati.

## Pemasangan
Prasyarat: Flutter SDK 3.22+ (Dart 3.3+), Android Studio / Xcode. Web admin sudah berjalan di XAMPP dan `database.sql` sudah diimpor ulang.

```bash
# 1. buat kerangka platform (folder android/ dan ios/)
flutter create --project-name presensi_mahasiswa --org id.ac.ithb .

# 2. WAJIB: tambal izin, minSdk 23, HTTP lokal, dan compileSdk plugin (perbaikan galat checkDebugAarMetadata)
dart run tool/siapkan_platform.dart

# 3. pasang paket, buat ikon dari logo, jalankan
flutter pub get
dart run flutter_launcher_icons
flutter run
```
`flutter create .` tidak menimpa `lib/` dan `pubspec.yaml` Anda; bila ia mengganti `pubspec.yaml`, salin kembali dari ZIP ini lalu `flutter pub get`.

Bila tidak memakai skrip langkah 2, lakukan manual:
- **Android** `android/app/src/main/AndroidManifest.xml`: tambah `<uses-permission android:name="android.permission.CAMERA"/>`,
  `<uses-permission android:name="android.permission.INTERNET"/>`, dan atribut `android:usesCleartextTraffic="true"` pada `<application>`
  (hanya perlu selama server memakai HTTP lokal). Di `android/app/build.gradle(.kts)` set `minSdk = 23`.
- **iOS** `ios/Runner/Info.plist`: tambah `NSCameraUsageDescription`; izinkan HTTP lokal (App Transport Security); di `ios/Podfile` set `platform :ios, '15.5'`.

## Galat `checkDebugAarMetadata` (sudah diatasi)
Paket `geocoding` dihapus (plugin Android-nya memakai compileSdk 33). Alamat kini diambil lewat OpenStreetMap Nominatim memakai paket `http`. Setelah mengganti ZIP: `flutter clean && flutter pub get`.
Penyebabnya plugin `geocoding_android` masih memakai `compileSdk 33`, sedangkan AndroidX terbaru butuh >= 34.
Perbaikan otomatis: `dart run tool/siapkan_platform.dart` (menyisipkan blok `PATCH_COMPILESDK` ke `android/build.gradle(.kts)`),
lalu `flutter clean && flutter pub get && flutter run`. Blok itu harus berada SEBELUM `subprojects { project.evaluationDependsOn(":app") }`.

## Menjalankan server (panel admin) dan login pertama
1. Ekstrak `presensi_admin.zip`, salin folder `presensi_admin` ke `C:\xampp\htdocs\`. Nyalakan **Apache** dan **MySQL** di XAMPP.
2. Buka phpMyAdmin → tab **Impor** → pilih `presensi_admin/database/database.sql` → Kirim. Ini membuat database `presensi_wajah` dan **mengisi 3 mahasiswa dari Data_MHS.pdf**.
3. (Bila MySQL Anda memakai password) ubah `presensi_admin/config/config.php`.
4. **Emulator Android**: alamat bawaan `http://10.0.2.2/presensi_admin`.

**Sambungan server otomatis.** Layar login mengecek alamat tersimpan (`GET api/mhs/ping.php`). Bila tidak menjawab, aplikasi memindai subnet Wi-Fi HP (`Jaringan.sambungkanOtomatis`), menyimpan alamat yang ditemukan, dan menampilkan statusnya. `ApiClient._kirim` melakukan hal yang sama sekali bila sebuah permintaan gagal karena jaringan, lalu mengulang permintaan itu (jeda 45 detik antar pemindaian gagal). Pengaturan manual tetap ada di ikon gear.
   **HP fisik**: HP dan komputer satu Wi-Fi → di layar login buka ikon gear → isi `http://IP-KOMPUTER/presensi_admin` → "Simpan & uji koneksi".
5. Windows Firewall harus mengizinkan Apache (port 80) pada jaringan privat.

### Akun mahasiswa yang sudah tersedia
Password awal = NIM (kolom ke-4 di PDF). Disarankan diganti lewat Profil → Ubah password.

| Nama | NIM (login) | Password awal | Kelas |
|---|---|---|---|
| Syahrul Ramadhan | 241011125 | 241011125 | IK24-A |
| Imelda | 241011127 | 241011127 | IK24-B |
| Riagni | 241011097 | 241011097 | IK24-C |

Mata kuliah contoh (Pemrograman Mobile, Basis Data, Jaringan Komputer) sudah terhubung ke ketiga kelas. **Sesi presensi belum ada**: tambahkan baris di tabel `sesi`
(lihat contoh di `API_KONTRAK.md`) atau lewat web admin Anda.

### Daftar akun
Layar login → "Belum punya akun? Daftar" → isi nama, NIM, kelas, **email**, password. Setiap kolom divalidasi (`lib/validator.dart`, aturan sama dengan server) dan diperiksa server lebih dulu (`daftar_cek.php`: NIM/email dobel, kelas). Lalu **kamera terbuka** (uji kedip/toleh/senyum, 5 foto) dan foto dikirim bersama data diri ke `daftar.php`; layar *Pendaftaran terkirim* tampil. Admin melihat foto itu sebelum menyetujui, dan wajah didaftarkan otomatis saat disetujui. Pendaftaran masuk antrean admin dan layar *Pendaftaran terkirim* tampil; mahasiswa **baru bisa masuk setelah disetujui**, hasilnya dikirim ke email. Bila Super Admin mematikan persetujuan, pendaftar langsung masuk seperti sebelumnya.

### Alpa otomatis
Server menandai **alpa** setiap mahasiswa kelas itu yang belum presensi saat `jam_selesai` sesi lewat. Berjalan otomatis setiap ada permintaan dari aplikasi (tanpa cron), aman dijalankan berulang, dan
mahasiswa yang mendaftar setelah sesi berakhir tidak dialpakan untuk sesi itu. Batas waktunya adalah jam selesai sesi.

### Unduh absensi
Tab *Rekap* → tombol **Unduh absensi (PDF)** aktif setelah mata kuliah mencapai **14 pertemuan yang sudah berakhir** (`kMinimalUnduh` di aplikasi dan `min_unduh` di `config.php`; server yang menegakkan).
PDF dibuka lewat lembar bagikan Android (simpan ke Files/Drive, kirim WhatsApp, atau cetak).

### Mode gelap/terang
Profil → Tampilan: Ikuti sistem / Terang / Gelap (juga tersedia di layar login). Pilihan tersimpan.

### Pengenalan wajah
Wajah diverifikasi oleh layanan AI lewat server PHP (lihat `PANDUAN.md` di paket terpadu). Absen = login + wajah + GPS + waktu server.

### Dukungan perangkat Android
Android 6.0 (API 23) ke atas, termasuk HP tanpa kamera depan/GPS (kamera belakang dipakai bila perlu; GPS wajib selama `kLokasiWajib = true`), ukuran layar kecil-besar, dan font sistem besar (diskalakan maks. 1.3x).
`flutter build apk --split-per-abi` menghasilkan APK per arsitektur (arm64-v8a, armeabi-v7a, x86_64); `flutter build apk` menghasilkan satu APK untuk semuanya.

## Struktur
```
lib/main.dart            titik masuk, tema, pengalihan login/beranda
lib/config.dart          alamat server bawaan, liveness, jumlah foto
lib/api.dart             klien HTTP, Session (token di secure storage), UUID transaksi
lib/models.dart          Mahasiswa, Sesi, RiwayatItem
lib/theme.dart           warna dari logo ITH
lib/screens/             splash, login, data_diri, home, presensi, rekap, riwayat, profil, scan, hasil, server_settings
lib/ai/                  ai_service (kontrak), ai_kustom (isi model AI Anda), PANDUAN_AI.md
lib/location_service.dart  GPS + alamat
lib/repo.dart            pengambilan data mata kuliah/sesi, penanda muat-ulang
tool/siapkan_platform.dart   penambal izin Android/iOS
```

## Keterbatasan yang jujur
- Kode Dart ini ditulis dan diperiksa tanpa Flutter SDK (tidak bisa dikompilasi di lingkungan pembuatnya). Logika server (PHP) diuji
  penuh; sisi Flutter **belum pernah dijalankan**. Bila `flutter run` menampilkan galat versi paket, jalankan `flutter pub upgrade`
  dan kirimkan pesan galatnya agar diperbaiki. API ML Kit (`InputImageMetadata`) mengikuti `google_mlkit_face_detection` 0.11.x.
- Uji kehidupan berjalan di aplikasi; klien yang dimodifikasi dapat melewatinya. Server tidak dapat memverifikasinya.
- Akurasi pengenalan ditentukan model di `layanan_ai` (RetinaFace + ArcFace) dan ambang `VERIFY_THRESHOLD`. Aplikasi memfilter kualitas
  foto di HP (hadap lurus, cukup besar, terang) agar layanan AI menerima gambar yang baik.
- Layanan AI belum pernah dijalankan oleh pembuat paket ini (tanpa DeepFace di lingkungannya); logikanya diuji dengan data tiruan.
- Foto depan (selfie) disimpan tidak dibalik oleh plugin kamera; ini tidak mempengaruhi pengenalan wajah tetapi dapat berbeda dari pratinjau.
- Gunakan HTTPS dan hapus `usesCleartextTraffic` untuk penggunaan di luar jaringan lokal.
