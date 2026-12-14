class Mahasiswa {
  final String nim;
  final String nama;
  final String kelas;
  final bool wajahTerdaftar;
  final int jumlahFoto;

  /// true bila server mewajibkan verifikasi wajah saat absen.
  final bool wajahWajib;

  Mahasiswa({
    required this.nim,
    required this.nama,
    required this.kelas,
    required this.wajahTerdaftar,
    required this.jumlahFoto,
    this.wajahWajib = true,
  });

  /// Wajah wajib diverifikasi tetapi belum didaftarkan: mahasiswa harus mendaftar wajah dulu.
  bool get perluDaftarWajah => wajahWajib && !wajahTerdaftar;

  factory Mahasiswa.fromJson(Map<String, dynamic> j) => Mahasiswa(
        nim: (j['nim'] ?? '').toString(),
        nama: (j['nama'] ?? '').toString(),
        kelas: (j['kelas'] ?? '').toString(),
        wajahTerdaftar: j['wajah_terdaftar'] == true,
        jumlahFoto: (j['jumlah_foto'] as num?)?.toInt() ?? 0,
        wajahWajib: j['wajah_wajib'] != false,
      );

  Map<String, dynamic> toJson() => {
        'nim': nim,
        'nama': nama,
        'kelas': kelas,
        'wajah_terdaftar': wajahTerdaftar,
        'jumlah_foto': jumlahFoto,
        'wajah_wajib': wajahWajib,
      };
}

/// Mata kuliah beserta rekap kehadiran mahasiswa yang login.
class MataKuliah {
  final int id;
  final String kode;
  final String nama;
  final String dosen;
  final int sks;
  final int hadir; // jumlah pertemuan yang sudah dihadiri
  final int alpa; // jumlah pertemuan alpa (otomatis oleh server bila tidak presensi)
  final int minimal; // minimal kehadiran (bawaan 16)
  final int pertemuanTerlaksana; // jumlah pertemuan yang sudah berakhir
  final int minUnduh; // pertemuan ke-N agar rekap bisa diunduh (bawaan 14)
  final bool bisaUnduh;
  final bool sudahAbsenHariIni;
  final DateTime? terakhirAbsen;

  MataKuliah({
    required this.id,
    required this.kode,
    required this.nama,
    required this.dosen,
    required this.sks,
    required this.hadir,
    this.alpa = 0,
    required this.minimal,
    this.pertemuanTerlaksana = 0,
    this.minUnduh = 14,
    this.bisaUnduh = false,
    required this.sudahAbsenHariIni,
    this.terakhirAbsen,
  });

  /// Pernah absen minimal satu kali.
  bool get sudahAbsen => hadir > 0;
  bool get memenuhi => hadir >= minimal;
  int get kurang => memenuhi ? 0 : minimal - hadir;
  double get progres => minimal <= 0 ? 1 : (hadir / minimal).clamp(0.0, 1.0).toDouble();

  factory MataKuliah.fromJson(Map<String, dynamic> j, {int minimalBawaan = 16, int minUnduhBawaan = 14}) {
    final terlaksana = (j['pertemuan_terlaksana'] as num?)?.toInt() ?? 0;
    final minUnduh = (j['min_unduh'] as num?)?.toInt() ?? minUnduhBawaan;
    return MataKuliah(
        id: (j['id'] as num).toInt(),
        kode: (j['kode'] ?? '').toString(),
        nama: (j['nama'] ?? '').toString(),
        dosen: (j['dosen'] ?? '').toString(),
        sks: (j['sks'] as num?)?.toInt() ?? 0,
        hadir: (j['hadir'] as num?)?.toInt() ?? 0,
        alpa: (j['alpa'] as num?)?.toInt() ?? 0,
        minimal: (j['minimal'] as num?)?.toInt() ?? minimalBawaan,
        pertemuanTerlaksana: terlaksana,
        minUnduh: minUnduh,
        bisaUnduh: j['bisa_unduh'] == true || terlaksana >= minUnduh,
        sudahAbsenHariIni: j['sudah_absen_hari_ini'] == true,
        terakhirAbsen: j['terakhir_absen'] == null ? null : DateTime.tryParse(j['terakhir_absen'].toString()),
      );
  }
}

/// Lokasi saat presensi.
class LokasiAbsen {
  final double lat;
  final double lng;
  final double? akurasi; // meter
  final String? alamat;
  final bool palsu; // terdeteksi mock location (hanya Android)

  const LokasiAbsen({required this.lat, required this.lng, this.akurasi, this.alamat, this.palsu = false});

  String get koordinat => '${lat.toStringAsFixed(6)}, ${lng.toStringAsFixed(6)}';
  String get teks => (alamat != null && alamat!.isNotEmpty) ? alamat! : koordinat;
  String get urlPeta => 'https://www.google.com/maps?q=$lat,$lng';

  /// Dari respons server. Menerima {lat,lng,alamat,akurasi} atau null bila tidak ada lokasi.
  static LokasiAbsen? dariJson(dynamic j) {
    if (j is! Map) return null;
    final lat = (j['lat'] as num?)?.toDouble() ?? double.tryParse('${j['lat']}');
    final lng = (j['lng'] as num?)?.toDouble() ?? double.tryParse('${j['lng']}');
    if (lat == null || lng == null) return null;
    return LokasiAbsen(
      lat: lat,
      lng: lng,
      akurasi: (j['akurasi'] as num?)?.toDouble(),
      alamat: j['alamat']?.toString(),
    );
  }
}

/// Wilayah absen sebuah sesi: titik pusat GPS + radius (meter).
class WilayahAbsen {
  final int id;
  final String nama;
  final double lat;
  final double lng;
  final int radiusM;
  const WilayahAbsen({required this.id, required this.nama, required this.lat, required this.lng, required this.radiusM});

  static WilayahAbsen? dari(dynamic j) {
    if (j is! Map<String, dynamic>) return null;
    final lat = (j['lat'] as num?)?.toDouble();
    final lng = (j['lng'] as num?)?.toDouble();
    if (lat == null || lng == null) return null;
    return WilayahAbsen(
      id: (j['id'] as num?)?.toInt() ?? 0,
      nama: (j['nama'] ?? '').toString(),
      lat: lat,
      lng: lng,
      radiusM: (j['radius_m'] as num?)?.toInt() ?? 100,
    );
  }
}

class Sesi {
  final int id;
  final int? matakuliahId;
  final String matakuliah; // nama mata kuliah (boleh kosong)
  final int? pertemuanKe;
  final String nama;
  final String tanggal;
  final String jamMulai;
  final String jamSelesai;
  final String kelas;
  final String status; // akan_datang | belum_mulai | berlangsung | selesai
  final bool sudahPresensi;
  final String? statusPresensi; // hadir | terlambat | manual | alpa | null
  final DateTime? waktuPresensi;
  final int? sisaDetik; // sisa waktu sesi berlangsung (dari server)
  final int? mulaiDalamDetik; // menuju sesi dimulai
  final bool terkunci; // pertemuan sebelumnya belum selesai
  final String? pesanTerkunci;

  /// Bila tidak null, absen hanya sah dari dalam radius wilayah ini (diperiksa juga oleh server).
  final WilayahAbsen? wilayah;

  Sesi({
    required this.id,
    this.matakuliahId,
    this.matakuliah = '',
    this.pertemuanKe,
    required this.nama,
    required this.tanggal,
    required this.jamMulai,
    required this.jamSelesai,
    required this.kelas,
    required this.status,
    required this.sudahPresensi,
    this.statusPresensi,
    this.waktuPresensi,
    this.sisaDetik,
    this.mulaiDalamDetik,
    this.terkunci = false,
    this.pesanTerkunci,
    this.wilayah,
  });

  bool get alpa => statusPresensi == 'alpa';
  bool get bisaAbsen => status == 'berlangsung' && !sudahPresensi && !terkunci;

  /// Judul yang ditampilkan: nama mata kuliah bila ada, jika tidak nama sesi.
  String get judul => matakuliah.isNotEmpty ? matakuliah : nama;

  factory Sesi.fromJson(Map<String, dynamic> j) => Sesi(
        id: (j['id'] as num).toInt(),
        matakuliahId: (j['matakuliah_id'] as num?)?.toInt(),
        matakuliah: (j['matakuliah'] ?? '').toString(),
        pertemuanKe: (j['pertemuan_ke'] as num?)?.toInt(),
        nama: (j['nama'] ?? '').toString(),
        tanggal: (j['tanggal'] ?? '').toString(),
        jamMulai: (j['jam_mulai'] ?? '').toString(),
        jamSelesai: (j['jam_selesai'] ?? '').toString(),
        kelas: (j['kelas'] ?? '').toString(),
        status: (j['status'] ?? '').toString(),
        sudahPresensi: j['sudah_presensi'] == true,
        statusPresensi: j['status_presensi']?.toString(),
        waktuPresensi: j['waktu_presensi'] == null ? null : DateTime.tryParse(j['waktu_presensi'].toString()),
        sisaDetik: (j['sisa_detik'] as num?)?.toInt(),
        mulaiDalamDetik: (j['mulai_dalam_detik'] as num?)?.toInt(),
        terkunci: j['terkunci'] == true,
        pesanTerkunci: j['pesan_terkunci']?.toString(),
        wilayah: WilayahAbsen.dari(j['wilayah']),
      );
}

class RiwayatItem {
  final String tanggal;
  final String matakuliah;
  final int? pertemuanKe;
  final String sesi;
  final DateTime waktu;
  final String status; // hadir | terlambat | manual | alpa
  final double? confidence;
  final String? keterangan;
  final LokasiAbsen? lokasi;

  RiwayatItem({
    required this.tanggal,
    this.matakuliah = '',
    this.pertemuanKe,
    required this.sesi,
    required this.waktu,
    required this.status,
    this.confidence,
    this.keterangan,
    this.lokasi,
  });

  String get judul => matakuliah.isNotEmpty ? matakuliah : sesi;
  bool get alpa => status == 'alpa';

  factory RiwayatItem.fromJson(Map<String, dynamic> j) => RiwayatItem(
        tanggal: (j['tanggal'] ?? '').toString(),
        matakuliah: (j['matakuliah'] ?? '').toString(),
        pertemuanKe: (j['pertemuan_ke'] as num?)?.toInt(),
        sesi: (j['sesi'] ?? '').toString(),
        waktu: DateTime.tryParse((j['waktu'] ?? '').toString()) ?? DateTime.now(),
        status: (j['status'] ?? '').toString(),
        confidence: (j['confidence'] as num?)?.toDouble(),
        keterangan: j['keterangan']?.toString(),
        lokasi: LokasiAbsen.dariJson(j['lokasi']),
      );
}

/// Satu baris pertemuan pada rekap yang diunduh.
class BarisRekap {
  final int pertemuanKe;
  final String tanggal;
  final String jamMulai;
  final String jamSelesai;
  final String status; // hadir | terlambat | manual | alpa | tidak_ada
  final DateTime? waktu;
  final LokasiAbsen? lokasi;

  BarisRekap({
    required this.pertemuanKe,
    required this.tanggal,
    required this.jamMulai,
    required this.jamSelesai,
    required this.status,
    this.waktu,
    this.lokasi,
  });

  factory BarisRekap.fromJson(Map<String, dynamic> j) => BarisRekap(
        pertemuanKe: (j['pertemuan_ke'] as num?)?.toInt() ?? 0,
        tanggal: (j['tanggal'] ?? '').toString(),
        jamMulai: (j['jam_mulai'] ?? '').toString(),
        jamSelesai: (j['jam_selesai'] ?? '').toString(),
        status: (j['status'] ?? '').toString(),
        waktu: j['waktu'] == null ? null : DateTime.tryParse(j['waktu'].toString()),
        lokasi: LokasiAbsen.dariJson(j['lokasi']),
      );
}

/// Rekap absensi satu mata kuliah untuk mahasiswa yang login (sumber berkas PDF).
class RekapDetail {
  final String nim;
  final String nama;
  final String kelas;
  final String kodeMk;
  final String namaMk;
  final String dosen;
  final int terlaksana;
  final int hadir;
  final int alpa;
  final int minimal;
  final DateTime? dibuat;
  final List<BarisRekap> baris;

  RekapDetail({
    required this.nim,
    required this.nama,
    required this.kelas,
    required this.kodeMk,
    required this.namaMk,
    required this.dosen,
    required this.terlaksana,
    required this.hadir,
    required this.alpa,
    required this.minimal,
    required this.dibuat,
    required this.baris,
  });

  factory RekapDetail.fromJson(Map<String, dynamic> j) {
    final m = (j['mahasiswa'] as Map?)?.cast<String, dynamic>() ?? const {};
    final k = (j['matakuliah'] as Map?)?.cast<String, dynamic>() ?? const {};
    return RekapDetail(
      nim: (m['nim'] ?? '').toString(),
      nama: (m['nama'] ?? '').toString(),
      kelas: (m['kelas'] ?? '').toString(),
      kodeMk: (k['kode'] ?? '').toString(),
      namaMk: (k['nama'] ?? '').toString(),
      dosen: (k['dosen'] ?? '').toString(),
      terlaksana: (j['pertemuan_terlaksana'] as num?)?.toInt() ?? 0,
      hadir: (j['hadir'] as num?)?.toInt() ?? 0,
      alpa: (j['alpa'] as num?)?.toInt() ?? 0,
      minimal: (j['minimal'] as num?)?.toInt() ?? 16,
      dibuat: DateTime.tryParse((j['dibuat'] ?? '').toString()),
      baris: (j['baris'] as List? ?? const []).map((e) => BarisRekap.fromJson(e as Map<String, dynamic>)).toList(),
    );
  }
}
