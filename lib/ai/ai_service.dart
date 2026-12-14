import '../models.dart';

/// Hasil pemeriksaan oleh modul AI.
class AiHasil {
  /// true = foto boleh dikirim ke server; false = presensi dihentikan di HP.
  final bool lolos;

  /// Skor keyakinan 0..1 (opsional). Bila diisi, ikut dikirim ke server sebagai `ai_skor`.
  final double? skor;

  /// Pesan untuk mahasiswa bila tidak lolos.
  final String? pesan;

  const AiHasil({required this.lolos, this.skor, this.pesan});

  static const lolosSaja = AiHasil(lolos: true);
}

/// Kontrak modul AI. Aplikasi hanya bergantung pada kelas ini, sehingga model AI apa pun
/// (TFLite di HP, ONNX, atau API server lain) cukup diimplementasikan di `ai_kustom.dart`.
abstract class AiService {
  /// Dipanggil sekali saat aplikasi mulai (muat model, dsb).
  Future<void> inisialisasi();

  /// Dipanggil setelah foto diambil dan SEBELUM dikirim ke server.
  /// [pathFoto]: berkas JPEG sementara (akan dihapus aplikasi setelah dikirim).
  Future<AiHasil> periksaWajah({required List<String> pathFoto, required Mahasiswa mahasiswa});

  /// Lepaskan sumber daya (model, memori). Belum dipanggil otomatis oleh aplikasi; panggil sendiri bila perlu.
  Future<void> bebaskan();
}

/// Bawaan: AI nonaktif, semua foto diteruskan ke server.
class AiNonaktif implements AiService {
  const AiNonaktif();

  @override
  Future<void> inisialisasi() async {}

  @override
  Future<AiHasil> periksaWajah({required List<String> pathFoto, required Mahasiswa mahasiswa}) async => AiHasil.lolosSaja;

  @override
  Future<void> bebaskan() async {}
}

/// Tempat satu-satunya aplikasi mengambil modul AI yang sedang dipakai.
class AiRegistry {
  AiRegistry._();
  static AiService layanan = const AiNonaktif();
}
