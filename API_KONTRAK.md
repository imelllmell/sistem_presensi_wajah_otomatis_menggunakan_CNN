# Kontrak API (`presensi_admin/api/mhs/`)

> Semua endpoint di bawah **sudah diimplementasikan** di folder `presensi_admin/` (diuji: `python3 presensi_admin/tests/jalankan.py`, 49 skenario). Dokumen ini dipakai bila Anda memindahkannya ke web admin sendiri.

**Tambahan:** `GET rekap_detail.php?matakuliah_id=N` (rincian per pertemuan untuk PDF; 403 `belum_bisa_unduh` bila pertemuan berakhir < 14), status presensi `alpa` (dibuat server otomatis saat sesi berakhir), dan field `alpa`, `pertemuan_terlaksana`, `min_unduh`, `bisa_unduh` pada `matakuliah.php`.

Aplikasi sudah memanggil endpoint di bawah. Endpoint yang bertanda **BARU** belum ada di server PHP Anda dan harus dibuat;
yang bertanda **UBAH** sudah ada tetapi perlu field tambahan. Semua respons JSON, format `{ "status": "ok" | <kode>, "pesan": "..." }`.
Autentikasi: header `Authorization: Bearer <token>` (seperti endpoint yang sudah ada).

## 1. Data diri (nama, NIM, kelas)
### `POST daftar_cek.php` (tanpa token, JSON) — periksa isian sebelum kamera dibuka
Body: `{ "nim", "nama", "kelas", "email", "password" }`. Tidak menyimpan apa pun. `200 { "status":"ok", "perlu_foto":bool, "foto_min":3, "foto_maks":8 }`
atau galat yang sama dengan `daftar.php` (`422 data_tidak_valid` + `galat` per kolom, `409 nim_sudah_terdaftar` / `pendaftaran_menunggu` / `email_sudah_dipakai`).
`perlu_foto` benar bila "Wajib verifikasi wajah" dan "Pendaftar wajib foto wajah" aktif di Konfigurasi.

### `POST daftar.php` (tanpa token) — pendaftaran dengan persetujuan admin
Body: `multipart/form-data` dengan `nim, nama, kelas, email, password, perangkat` dan `foto[]` (3-8 JPEG/PNG wajah dari kamera depan; wajib bila `perlu_foto`).
JSON tanpa foto tetap diterima bila foto tidak wajib. Foto diperiksa layanan AI (wajah terdeteksi dan asli): `422 foto_kurang | tidak_ada_wajah | spoof_terdeteksi | foto_tidak_valid`,
`503 layanan_pengenalan_tidak_tersedia`. Foto disimpan sementara, dilihat admin, lalu wajah didaftarkan otomatis saat disetujui dan foto dihapus. Semua kolom divalidasi server (`includes/validator.php`):
NIM 5-20 digit; nama 3-100 huruf; kelas harus ada di master; email format valid, bukan email sekali-pakai, sesuai domain kampus bila diatur;
password 8-72 karakter, huruf + angka, tidak sama dengan NIM / bagian depan email. Kelas, NIM, dan email tidak boleh dobel.

- Mode persetujuan (bawaan): `200 { "status":"menunggu_persetujuan", "email":"...", "pesan":"..." }`. **Tidak ada token.**
  Admin/Super Admin menyetujui atau menolak di panel (menu *Pendaftaran*); hasilnya dikirim ke email pendaftar.
- Mode langsung (Super Admin mematikan persetujuan): `200 { "status":"ok", "token":"...", "mahasiswa":{...} }` seperti sebelumnya.
- Galat: `422 data_tidak_valid` / `kelas_tidak_ditemukan` (keduanya memuat `"galat": { "kolom": "pesan" }`), `409 nim_sudah_terdaftar` |
  `pendaftaran_menunggu` | `email_sudah_dipakai`, `429 terlalu_banyak_pendaftaran` (5 per IP per jam), `403 pendaftaran_ditutup`.
- `login.php` untuk NIM yang belum disetujui: `403 pendaftaran_menunggu`, atau `403 pendaftaran_ditolak` (memuat alasan);
  status hanya dibuka bila password cocok, selain itu tetap `401 login_gagal`.

### `POST data_diri.php` — BARU (token)
Body: `{ "nama", "kelas" }` (NIM tidak bisa diubah dari aplikasi). Sukses: `{ "status":"ok", "mahasiswa": {...} }`.

## 2. Mata kuliah + rekap kehadiran
### `GET matakuliah.php` — BARU (token)
```json
{ "status":"ok", "matakuliah":[
  { "id":3, "kode":"IF301", "nama":"Pemrograman Mobile", "dosen":"Budi, M.Kom", "sks":3,
    "hadir":12, "minimal":16,
    "sudah_absen_hari_ini":false, "terakhir_absen":"2026-11-12 08:03:21" } ] }
```
`hadir` = jumlah sesi mata kuliah itu yang dihadiri mahasiswa (status `hadir` atau `manual`). `minimal` boleh dihilangkan (bawaan aplikasi 16).

### `GET sesi.php?matakuliah_id=3` — UBAH
Tanpa parameter: sesi hari ini (seperti sekarang). Dengan `matakuliah_id`: sesi mata kuliah itu (mis. 10 terbaru/akan datang). Tambahkan ke tiap item:
`"matakuliah_id":3, "matakuliah":"Pemrograman Mobile", "pertemuan_ke":13, "tanggal":"2026-11-18"`.

## 3. Presensi + waktu + lokasi
### `POST presensi.php` — UBAH (multipart)
Field tambahan dari aplikasi: `matakuliah_id`, `lat`, `lng`, `akurasi` (meter), `alamat` (boleh kosong), `lokasi_palsu` (`1`/`0`), `ai_skor` (opsional).
Server wajib: memeriksa sesi milik `matakuliah_id`; **mencatat waktu dari jam server** (bukan dari HP); menyimpan lat/lng/alamat;
sebaiknya menolak `lokasi_palsu=1` dan lokasi di luar radius kampus (`lokasi_di_luar_area`).
Respons sukses (`status":"hadir"`) disarankan memuat:
```json
{ "status":"hadir", "waktu":"2026-11-18 08:03:21", "sesi":"Pertemuan 13", "matakuliah":"Pemrograman Mobile",
  "confidence":0.93, "lokasi":{ "lat":-6.8934, "lng":107.6100, "akurasi":12.5, "alamat":"Jl. Dipatiukur, Bandung" } }
```

### `GET riwayat.php?bulan=2026-11` — UBAH
Tiap item tambahkan: `"matakuliah":"...", "pertemuan_ke":13, "lokasi":{ "lat","lng","akurasi","alamat" }` (atau `null`).

### `GET|POST wajah.php` — pendaftaran wajah (token)
`GET` → `{ "status":"ok", "terdaftar":bool, "jumlah_foto":int, "wajah_wajib":bool }`.
`POST` multipart `foto[]` (3-8 JPEG/PNG). Status: `terdaftar` (200); `sudah_terdaftar` (409, minta admin reset);
`foto_kurang`, `foto_tidak_valid`, `tidak_ada_wajah`, `spoof_terdeteksi` (422); `layanan_pengenalan_tidak_tersedia` (503).
`me.php`/login memuat `wajah_terdaftar`, `jumlah_foto`, `wajah_wajib`.

### `POST presensi.php` — verifikasi wajah
Bila `wajah_wajib` aktif, `foto[]` (1-5) wajib. Penolakan tambahan: `wajah_belum_terdaftar` (409), `foto_wajah_tidak_ada` (422),
`tidak_ada_wajah` (422), `spoof_terdeteksi` (403), `wajah_tidak_cocok` (403), `layanan_pengenalan_tidak_tersedia` (503).
Respons sukses memuat `confidence` (kemiripan wajah 0..1).

## 4. Skema database yang disarankan (MySQL)
```sql
CREATE TABLE matakuliah (
  id INT AUTO_INCREMENT PRIMARY KEY,
  kode VARCHAR(20) NOT NULL, nama VARCHAR(100) NOT NULL,
  dosen VARCHAR(100), sks TINYINT DEFAULT 0,
  minimal_hadir TINYINT NOT NULL DEFAULT 16
);
-- hubungan mata kuliah dengan kelas (satu mata kuliah dapat dipakai beberapa kelas)
CREATE TABLE matakuliah_kelas (matakuliah_id INT NOT NULL, kelas VARCHAR(20) NOT NULL, PRIMARY KEY (matakuliah_id, kelas));

ALTER TABLE sesi     ADD COLUMN matakuliah_id INT NULL, ADD COLUMN pertemuan_ke TINYINT NULL;
ALTER TABLE presensi ADD COLUMN lat DECIMAL(10,7) NULL, ADD COLUMN lng DECIMAL(10,7) NULL,
                     ADD COLUMN akurasi_m FLOAT NULL, ADD COLUMN alamat VARCHAR(255) NULL,
                     ADD COLUMN lokasi_palsu TINYINT(1) NOT NULL DEFAULT 0, ADD COLUMN ai_skor FLOAT NULL;
-- bila tabel mahasiswa belum menyimpan kelas:
-- ALTER TABLE mahasiswa ADD COLUMN kelas VARCHAR(20) NULL;
```
Rekap: `SELECT matakuliah_id, COUNT(*) hadir FROM presensi p JOIN sesi s ON s.id=p.sesi_id WHERE p.nim=? GROUP BY matakuliah_id`.

## Pembaruan v4
- Status presensi baru: `terlambat` (absen setelah jam mulai + toleransi). Respons `presensi.php` memuat `terlambat_menit`.
- Status riwayat/rekap: `hadir | terlambat | manual | alpa`. `ringkasan` riwayat memuat kunci `terlambat`; `rekap_detail` memuat `terlambat`.
- Server API kini satu dengan panel admin (`/presensi_admin/api/mhs/*`); folder `presensi_api` lama tidak dipakai lagi.

## Pembaruan v6 (wilayah absen)
- `sesi.php`: tiap sesi memuat `wilayah`: `null` atau `{id, nama, lat, lng, radius_m}`. Bila ada, absen hanya sah dari dalam radius itu.
- `presensi.php`: `lokasi_di_luar_area` (403) kini memuat `jarak_m` dan `radius_m`; sesi dengan wilayah juga menolak absen tanpa lokasi (`lokasi_tidak_ada`, 422) walau lokasi tidak diwajibkan secara umum.

## Pembaruan v5
- `sesi.php`: tiap sesi kini memuat `sisa_detik` (sesi berlangsung), `mulai_dalam_detik` (sesi hari ini yang belum mulai), `terkunci` (pertemuan sebelumnya belum selesai) dan `pesan_terkunci`.
- `presensi.php`: status baru `urutan_belum_terpenuhi` (HTTP 409) bila pertemuan sebelumnya belum selesai. Absensi harus diisi berurutan per mata kuliah dan kelas.
- Admin dapat menutup sesi lebih awal; `jam_selesai` yang dikirim server selalu yang terbaru, jadi `sisa_detik` ikut menyusut.
