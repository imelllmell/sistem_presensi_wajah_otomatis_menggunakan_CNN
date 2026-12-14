import '../models.dart';
import 'ai_service.dart';

/// ============================================================================
///  TEMPAT MODUL AI ANDA  (file ini sengaja disiapkan kosong)
/// ============================================================================
/// Cara memakai:
///  1. Isi tiga method di bawah dengan model AI Anda (lihat lib/ai/PANDUAN_AI.md untuk contoh).
///  2. Ubah `kAiAktif` di lib/config.dart menjadi `true`.
///  3. Selesai. main.dart otomatis memasang kelas ini ke AiRegistry dan layar scan
///     memanggilnya sebelum foto dikirim ke server.
///
/// Selama belum diisi, kelas ini meloloskan semua foto (perilakunya sama dengan AI nonaktif).
class AiKustom implements AiService {
  // TODO: simpan interpreter/model Anda di sini, mis. `Interpreter? _model;`

  @override
  Future<void> inisialisasi() async {
    // TODO: muat model dari assets atau unduh dari server.
    // contoh: _model = await Interpreter.fromAsset('assets/ai/model.tflite');
  }

  @override
  Future<AiHasil> periksaWajah({required List<String> pathFoto, required Mahasiswa mahasiswa}) async {
    // TODO: jalankan model pada foto di [pathFoto].
    // Kembalikan AiHasil(lolos: false, pesan: '...') bila ditolak (mis. terdeteksi foto layar / wajah palsu).
    // Kembalikan AiHasil(lolos: true, skor: 0.97) bila lolos.
    return AiHasil.lolosSaja;
  }

  @override
  Future<void> bebaskan() async {
    // TODO: tutup interpreter / lepaskan memori.
  }
}
