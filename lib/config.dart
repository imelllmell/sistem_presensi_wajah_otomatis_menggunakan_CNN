/// Pengaturan aplikasi. Alamat server dapat diubah di aplikasi (Login > ikon gear, atau Profil > Server).
///
/// Emulator Android  : http://10.0.2.2/presensi_admin   (10.0.2.2 = komputer host)
/// HP fisik          : http://IP-LAN-KOMPUTER/presensi_admin   (mis. http://192.168.1.10/presensi_admin)
const String kDefaultServerUrl = 'http://10.0.2.2/presensi_admin';

/// Uji kehidupan (kedip / toleh / senyum) sebelum foto diambil.
/// Berjalan di aplikasi saja; menyulitkan foto/video statis, bukan jaminan mutlak (lihat README).
const bool kLivenessAktif = true;

/// Jumlah foto yang dikirim per percobaan (1-5, sesuai batas server).
const int kJumlahFoto = 3;

/// true = foto diambil dengan menekan tombol kamera di tengah bawah layar scan (tombol aktif setelah wajah memenuhi syarat
/// dan uji kehidupan lulus). false = foto diambil otomatis begitu wajah siap.
const bool kAmbilManual = true;

/// Jumlah foto yang dikirim saat mendaftarkan wajah (server meminta 3-8).
const int kFotoDaftar = 5;

/// Batas waktu tiap tantangan uji kehidupan.
const Duration kBatasTantangan = Duration(seconds: 10);

/// Minimal kehadiran (jumlah pertemuan) per mata kuliah agar dinyatakan memenuhi.
const int kMinimalPertemuan = 16;

/// Unduh rekap absensi baru dibuka setelah mata kuliah mencapai pertemuan ke-N (server juga menegakkan ini).
const int kMinimalUnduh = 14;

/// Wajibkan lokasi (GPS) saat presensi. Bila true dan lokasi tidak bisa diambil, presensi tidak dikirim.
const bool kLokasiWajib = true;

/// Batas waktu mengambil lokasi GPS.
const Duration kBatasLokasi = Duration(seconds: 15);

/// Aktifkan modul AI tambahan (lihat lib/ai/ai_kustom.dart dan lib/ai/PANDUAN_AI.md).
/// Biarkan false sampai model AI Anda siap.
const bool kAiAktif = false;
