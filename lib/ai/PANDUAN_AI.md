# Panduan menambahkan AI

Aplikasi sudah punya "colokan" untuk AI. Anda tinggal mengisi satu file.

```
lib/ai/ai_service.dart   kontrak (AiService, AiHasil, AiRegistry) - jangan diubah
lib/ai/ai_kustom.dart    ISI DI SINI dengan model AI Anda
lib/config.dart          kAiAktif = true untuk mengaktifkan
```

## Alur
Foto diambil -> `AiRegistry.layanan.periksaWajah(...)` -> bila `lolos: true` foto dikirim ke server
(beserta `ai_skor` bila diisi) -> bila `lolos: false` presensi berhenti dan `pesan` ditampilkan ke mahasiswa.

## Langkah
1. Taruh model di `assets/ai/` dan daftarkan di `pubspec.yaml` bagian `flutter: assets:`.
2. Tambahkan paket yang dibutuhkan, mis. `tflite_flutter` atau `onnxruntime`.
3. Isi `AiKustom.inisialisasi()` (muat model), `periksaWajah()` (inferensi), `bebaskan()`.
4. Set `kAiAktif = true` di `lib/config.dart`, jalankan ulang aplikasi.

## Contoh kegunaan
- **Anti-spoofing**: tolak foto layar/cetakan -> `AiHasil(lolos: false, pesan: 'Wajah palsu terdeteksi')`.
- **Verifikasi wajah di HP**: bandingkan embedding foto dengan embedding mahasiswa (`mahasiswa.nim`).
- **Panggil API AI sendiri**: kirim `pathFoto` lewat `http` ke server AI Anda dan terjemahkan jawabannya ke `AiHasil`.

## Catatan
- Pemeriksaan di HP dapat dilewati oleh aplikasi yang dimodifikasi; keputusan akhir tetap harus di server.
- Jangan menyimpan foto mahasiswa permanen; aplikasi menghapus berkas sementara setelah dikirim.
- Beri batas waktu pada inferensi yang lama agar layar scan tidak menggantung.
