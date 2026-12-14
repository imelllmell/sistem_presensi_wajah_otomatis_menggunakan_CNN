import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_commons/google_mlkit_commons.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../ai/ai_service.dart';
import '../api.dart';
import '../config.dart';
import '../location_service.dart';
import '../models.dart';
import '../theme.dart';
import 'hasil.dart';

enum Fase { menyiapkan, posisi, tantangan, mengambil, mengirim, hasil, galatKamera }

/// Buka layar pendaftaran wajah, lalu segarkan profil. true bila wajah berhasil didaftarkan.
Future<bool> bukaDaftarWajah(BuildContext context) async {
  final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const ScanScreen(daftarWajah: true)));
  if (ok == true) {
    try {
      await Session.instance.segarkanProfil();
    } catch (_) {}
  }
  return ok == true;
}

/// Layar scan wajah. Dua mode:
///  - presensi (bawaan): foto dikirim ke api/mhs/presensi.php dan dicocokkan dengan wajah terdaftar.
///  - daftarWajah: [kFotoDaftar] foto dikirim ke api/mhs/wajah.php sebagai data wajah acuan (sekali saja).
/// Tahapan:
///  1. ML Kit (mode accurate) menilai kualitas: satu wajah, ukuran, posisi tengah, menghadap lurus, mata terbuka.
///  2. Uji kehidupan acak (kedip / toleh / senyum) bila kLivenessAktif.
///  3. Ambil kJumlahFoto foto, kirim ke server (verifikasi 1:1 oleh server).
class ScanScreen extends StatefulWidget {
  final Sesi? sesi;

  /// Mata kuliah yang dipilih mahasiswa. Bila null, dipakai data mata kuliah dari [sesi].
  final MataKuliah? matakuliah;

  /// true = mode pendaftaran wajah (tanpa sesi, tanpa lokasi).
  final bool daftarWajah;

  /// Bila diisi (bersama [daftarWajah]): foto wajah ikut dikirim sebagai bagian pendaftaran AKUN BARU
  /// (nim, nama, kelas, email, password) ke api/mhs/daftar.php, bukan ke wajah.php.
  final Map<String, String>? dataDaftar;
  const ScanScreen({super.key, this.sesi, this.matakuliah, this.daftarWajah = false, this.dataDaftar});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> with WidgetsBindingObserver {
  static const int _bingkaiStabil = 6;

  CameraController? _cam;
  CameraDescription? _desk;
  final FaceDetector _detektor = FaceDetector(
    options: FaceDetectorOptions(
      performanceMode: FaceDetectorMode.accurate,
      enableClassification: true,
      minFaceSize: 0.3,
    ),
  );

  final String _trx = buatUuid();
  final Random _acak = Random();

  Fase _fase = Fase.menyiapkan;
  String _petunjuk = 'Menyiapkan kamera…';
  String? _galatKamera;
  bool _sibuk = false;
  bool _berhenti = false;
  bool _siap = false; // wajah memenuhi syarat saat ini (untuk warna bingkai)
  bool _bolehTangkap = false; // tombol kamera aktif (mode manual)
  DateTime _terakhir = DateTime.fromMillisecondsSinceEpoch(0);
  int _stabil = 0;

  String _jenis = '';
  int _langkah = 0;
  bool _lulusLiveness = false;
  DateTime? _mulaiTantangan;
  String _tantanganDipakai = '';

  ApiResult? _hasil;
  String? _galatJaringan;
  String _judulGalat = 'Gagal mengirim';

  // Lokasi & waktu presensi
  Future<LokasiAbsen?>? _lokasiFuture;
  String? _galatLokasi;
  DateTime? _lokasiWaktu;
  LokasiAbsen? _lokasiDipakai;
  DateTime? _waktuKirim;

  String get _namaMatkul => widget.daftarWajah ? (widget.dataDaftar != null ? 'Foto wajah pendaftaran' : 'Daftarkan wajah') : (widget.matakuliah?.nama ?? widget.sesi?.matakuliah ?? '');
  int? get _idMatkul => widget.matakuliah?.id ?? widget.sesi?.matakuliahId;

  static const Map<DeviceOrientation, int> _orientasi = {
    DeviceOrientation.portraitUp: 0,
    DeviceOrientation.landscapeLeft: 90,
    DeviceOrientation.portraitDown: 180,
    DeviceOrientation.landscapeRight: 270,
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!widget.daftarWajah) _lokasiFuture = _muatLokasi(); // dimulai lebih awal agar GPS sudah siap saat foto selesai
    _mulaiKamera();
  }

  Future<LokasiAbsen?> _muatLokasi() async {
    try {
      final l = await LokasiService.ambil();
      _galatLokasi = null;
      _lokasiWaktu = DateTime.now();
      return l;
    } on LokasiException catch (e) {
      _galatLokasi = e.pesan;
    } catch (_) {
      _galatLokasi = 'Lokasi tidak dapat dibaca. Periksa GPS lalu coba lagi.';
    }
    return null;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _berhenti = true;
    _bebaskanKamera();
    _detektor.close();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Hanya `paused`: dialog izin (kamera/lokasi) memicu `inactive` sesaat dan tidak boleh mematikan kamera.
    if (state == AppLifecycleState.paused) {
      if (_fase != Fase.hasil && _fase != Fase.mengirim) {
        _bebaskanKamera();
        if (mounted) setState(() => _fase = Fase.menyiapkan);
      }
    } else if (state == AppLifecycleState.resumed) {
      if (_cam == null && _fase != Fase.hasil && _fase != Fase.mengirim && mounted) {
        _mulaiKamera();
      }
    }
  }

  Future<void> _bebaskanKamera() async {
    final c = _cam;
    _cam = null;
    if (c == null) return;
    try {
      if (c.value.isStreamingImages) await c.stopImageStream();
    } catch (_) {}
    try {
      await c.dispose();
    } catch (_) {}
  }

  Future<void> _mulaiKamera() async {
    if (!mounted) return;
    setState(() {
      _fase = Fase.menyiapkan;
      _petunjuk = 'Menyiapkan kamera…';
      _galatKamera = null;
    });
    try {
      final daftar = await availableCameras();
      if (daftar.isEmpty) throw CameraException('NoCamera', 'Tidak ada kamera pada perangkat ini.');
      _desk = daftar.firstWhere((c) => c.lensDirection == CameraLensDirection.front, orElse: () => daftar.first);
      final c = CameraController(
        _desk!,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: Platform.isAndroid ? ImageFormatGroup.nv21 : ImageFormatGroup.bgra8888,
      );
      await c.initialize();
      await c.lockCaptureOrientation(DeviceOrientation.portraitUp);
      if (!mounted) {
        await c.dispose();
        return;
      }
      _cam = c;
      _berhenti = false;
      _atur();
      await c.startImageStream(_prosesBingkai);
      if (mounted) setState(() {});
    } on CameraException catch (e) {
      if (!mounted) return;
      setState(() {
        _fase = Fase.galatKamera;
        _galatKamera = (e.code == 'CameraAccessDenied' || e.code == 'CameraAccessDeniedWithoutPrompt' || e.code == 'CameraAccessRestricted')
            ? 'Izin kamera ditolak. Aktifkan izin kamera untuk aplikasi ini di Pengaturan HP.'
            : 'Kamera tidak dapat dibuka (${e.description ?? e.code}).';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _fase = Fase.galatKamera;
        _galatKamera = 'Kamera tidak dapat dibuka. Tutup aplikasi lain yang memakai kamera lalu coba lagi.';
      });
    }
  }

  /// Kembali ke tahap awal (posisi wajah). Dipakai saat mulai & saat mengulang.
  void _atur() {
    _stabil = 0;
    _langkah = 0;
    _jenis = '';
    _lulusLiveness = !kLivenessAktif;
    _mulaiTantangan = null;
    _siap = false;
    _bolehTangkap = false;
    _fase = Fase.posisi;
    _petunjuk = 'Arahkan wajah ke dalam bingkai';
  }

  // ---------------------------------------------------------------- deteksi

  InputImage? _inputImage(CameraImage img) {
    final desk = _desk;
    final cam = _cam;
    if (desk == null || cam == null) return null;
    final sensor = desk.sensorOrientation;
    InputImageRotation? rotasi;
    if (Platform.isIOS) {
      rotasi = InputImageRotationValue.fromRawValue(sensor);
    } else if (Platform.isAndroid) {
      var komp = _orientasi[cam.value.deviceOrientation];
      if (komp == null) return null;
      if (desk.lensDirection == CameraLensDirection.front) {
        komp = (sensor + komp) % 360;
      } else {
        komp = (sensor - komp + 360) % 360;
      }
      rotasi = InputImageRotationValue.fromRawValue(komp);
    }
    if (rotasi == null) return null;
    final format = InputImageFormatValue.fromRawValue(img.format.raw);
    if (format == null ||
        (Platform.isAndroid && format != InputImageFormat.nv21) ||
        (Platform.isIOS && format != InputImageFormat.bgra8888)) {
      return null;
    }
    if (img.planes.length != 1) return null;
    final plane = img.planes.first;
    return InputImage.fromBytes(
      bytes: plane.bytes,
      metadata: InputImageMetadata(
        size: Size(img.width.toDouble(), img.height.toDouble()),
        rotation: rotasi,
        format: format,
        bytesPerRow: plane.bytesPerRow,
      ),
    );
  }

  Future<void> _prosesBingkai(CameraImage img) async {
    if (_sibuk || _berhenti || !mounted) return;
    final sekarang = DateTime.now();
    if (sekarang.difference(_terakhir).inMilliseconds < 120) return;
    _terakhir = sekarang;
    _sibuk = true;
    try {
      final input = _inputImage(img);
      if (input == null) return;
      final wajah = await _detektor.processImage(input);
      if (!mounted || _berhenti) return;
      final rot = input.metadata!.rotation;
      final miring = rot == InputImageRotation.rotation90deg || rot == InputImageRotation.rotation270deg;
      final lebar = (miring ? img.height : img.width).toDouble();
      final tinggi = (miring ? img.width : img.height).toDouble();
      _evaluasi(wajah, lebar, tinggi);
    } catch (e) {
      if (kDebugMode) debugPrint('Deteksi gagal: $e');
    } finally {
      _sibuk = false;
    }
  }

  /// Syarat kualitas wajah untuk foto presensi. Mengembalikan pesan perbaikan, atau null bila memenuhi.
  String? _masalah(Face f, double w, double h) {
    final b = f.boundingBox;
    final rasio = b.width / w;
    if (rasio < 0.34) return 'Dekatkan wajah ke kamera';
    if (rasio > 0.80) return 'Jauhkan sedikit wajah dari kamera';
    final cx = (b.center.dx / w) - 0.5;
    final cy = (b.center.dy / h) - 0.5;
    if (cx.abs() > 0.14 || cy.abs() > 0.18) return 'Posisikan wajah di tengah bingkai';
    final y = f.headEulerAngleY ?? 0;
    final x = f.headEulerAngleX ?? 0;
    final z = f.headEulerAngleZ ?? 0;
    if (y.abs() > 12 || x.abs() > 15 || z.abs() > 12) return 'Hadap lurus ke kamera';
    final kiri = f.leftEyeOpenProbability;
    final kanan = f.rightEyeOpenProbability;
    if ((kiri != null && kiri < 0.5) || (kanan != null && kanan < 0.5)) return 'Buka mata lebar-lebar';
    return null;
  }

  void _evaluasi(List<Face> wajah, double w, double h) {
    if (_fase != Fase.posisi && _fase != Fase.tantangan) return;

    if (wajah.isEmpty) {
      _ubah(stabil: 0, siap: false, petunjuk: _fase == Fase.tantangan ? 'Wajah tidak terlihat, tetap di dalam bingkai' : 'Arahkan wajah ke dalam bingkai');
      return;
    }
    if (wajah.length > 1) {
      _ubah(stabil: 0, siap: false, petunjuk: 'Hanya satu wajah yang boleh terlihat');
      return;
    }
    final f = wajah.first;

    if (_fase == Fase.tantangan) {
      _evaluasiTantangan(f);
      return;
    }

    final masalah = _masalah(f, w, h);
    if (masalah != null) {
      _ubah(stabil: 0, siap: false, petunjuk: masalah);
      return;
    }
    final stabilBaru = _stabil + 1;
    if (stabilBaru < _bingkaiStabil) {
      _ubah(stabil: stabilBaru, siap: true, petunjuk: 'Tahan posisi…');
      return;
    }
    // Wajah stabil dan berkualitas
    if (!_lulusLiveness) {
      _mulaiUjiKehidupan();
    } else if (kAmbilManual) {
      // Menunggu pengguna menekan tombol kamera; tetap dievaluasi tiap bingkai agar tombol nonaktif bila wajah bergeser.
      if (!_bolehTangkap || _petunjuk != 'Wajah siap. Tekan tombol kamera.') {
        _bolehTangkap = true;
        _siap = true;
        _petunjuk = 'Wajah siap. Tekan tombol kamera.';
        if (mounted) setState(() {});
      }
    } else {
      _ambilDanKirim();
    }
  }

  void _ubah({required int stabil, required bool siap, required String petunjuk}) {
    final beda = _petunjuk != petunjuk || _siap != siap || _bolehTangkap;
    _bolehTangkap = false;
    _stabil = stabil;
    _siap = siap;
    _petunjuk = petunjuk;
    if (beda && mounted) setState(() {});
  }

  // ------------------------------------------------------- uji kehidupan

  void _mulaiUjiKehidupan() {
    const pilihan = ['kedip', 'toleh', 'senyum'];
    _jenis = pilihan[_acak.nextInt(pilihan.length)];
    _langkah = 0;
    _mulaiTantangan = DateTime.now();
    _fase = Fase.tantangan;
    _petunjuk = _teksTantangan();
    if (mounted) setState(() {});
  }

  String _teksTantangan() {
    switch (_jenis) {
      case 'kedip':
        return 'Kedipkan mata Anda';
      case 'toleh':
        return _langkah == 0 ? 'Tolehkan kepala ke kiri atau kanan' : 'Sekarang hadap lurus kembali';
      default:
        return 'Tersenyumlah';
    }
  }

  void _evaluasiTantangan(Face f) {
    if (_mulaiTantangan != null && DateTime.now().difference(_mulaiTantangan!) > kBatasTantangan) {
      _lulusLiveness = false;
      _stabil = 0;
      _fase = Fase.posisi;
      _petunjuk = 'Waktu habis. Ikuti petunjuk dan coba lagi.';
      if (mounted) setState(() {});
      return;
    }
    final kiri = f.leftEyeOpenProbability;
    final kanan = f.rightEyeOpenProbability;
    final y = f.headEulerAngleY ?? 0;
    var selesai = false;

    switch (_jenis) {
      case 'kedip':
        if (kiri == null || kanan == null) break;
        final buka = kiri > 0.7 && kanan > 0.7;
        final tutup = kiri < 0.25 && kanan < 0.25;
        if (_langkah == 0 && buka) {
          _langkah = 1;
        } else if (_langkah == 1 && tutup) {
          _langkah = 2;
        } else if (_langkah == 2 && buka) {
          selesai = true;
        }
        break;
      case 'toleh':
        if (_langkah == 0 && y.abs() >= 20) {
          _langkah = 1;
          _petunjuk = _teksTantangan();
          if (mounted) setState(() {});
        } else if (_langkah == 1 && y.abs() <= 10) {
          selesai = true;
        }
        break;
      default:
        if ((f.smilingProbability ?? 0) >= 0.8) selesai = true;
    }

    if (selesai) {
      _lulusLiveness = true;
      _tantanganDipakai = _jenis;
      _stabil = 0;
      _fase = Fase.posisi;
      _petunjuk = 'Bagus! Hadap lurus dan tahan posisi…';
      if (mounted) setState(() {});
    }
  }

  // ----------------------------------------------------- ambil & kirim

  Future<void> _ambilDanKirim() async {
    final cam = _cam;
    if (cam == null || _fase == Fase.mengambil) return;
    _fase = Fase.mengambil;
    _berhenti = true;
    _petunjuk = 'Jangan bergerak…';
    if (mounted) setState(() {});

    final foto = <String>[];
    try {
      if (cam.value.isStreamingImages) await cam.stopImageStream();
      await Future<void>.delayed(const Duration(milliseconds: 200));
      final jumlah = widget.daftarWajah ? kFotoDaftar : kJumlahFoto;
      for (var i = 0; i < jumlah; i++) {
        final x = await cam.takePicture();
        foto.add(x.path);
        if (i < jumlah - 1) await Future<void>.delayed(Duration(milliseconds: widget.daftarWajah ? 500 : 350));
      }
    } catch (e) {
      _hapusBerkas(foto);
      if (!mounted) return;
      setState(() {
        _fase = Fase.hasil;
        _hasil = null;
        _galatJaringan = 'Gagal mengambil foto. Coba lagi.';
        _judulGalat = 'Gagal mengambil foto';
      });
      return;
    }

    if (!mounted) {
      _hapusBerkas(foto);
      return;
    }
    if (widget.daftarWajah) {
      await _kirimDaftar(foto);
      return;
    }
    setState(() {
      _fase = Fase.mengirim;
      _petunjuk = 'Membaca lokasi…';
    });

    // 1) Lokasi (ambil ulang bila belum ada atau sudah lebih dari 3 menit)
    var lokasi = await _lokasiFuture;
    final basi = _lokasiWaktu == null || DateTime.now().difference(_lokasiWaktu!) > const Duration(minutes: 3);
    if (lokasi == null || basi) {
      _lokasiFuture = _muatLokasi();
      lokasi = await _lokasiFuture;
    }
    if (!mounted) {
      _hapusBerkas(foto);
      return;
    }
    if (lokasi != null && lokasi.palsu) {
      _hapusBerkas(foto);
      _gagalLokal('Lokasi tidak valid', 'Lokasi palsu (mock location) terdeteksi. Matikan aplikasi lokasi palsu lalu coba lagi.');
      return;
    }
    if (lokasi == null && (kLokasiWajib || widget.sesi?.wilayah != null)) {
      _hapusBerkas(foto);
      _gagalLokal('Lokasi tidak tersedia', _galatLokasi ?? 'Lokasi tidak dapat dibaca.');
      return;
    }
    // Sesi dengan wilayah absen: periksa lebih dulu di HP agar pesannya cepat; server tetap memeriksa ulang.
    final wil = widget.sesi?.wilayah;
    if (wil != null && lokasi != null) {
      final j = LokasiService.jarakMeter(lokasi.lat, lokasi.lng, wil.lat, wil.lng);
      if (j > wil.radiusM) {
        _hapusBerkas(foto);
        _gagalLokal('Di luar wilayah absen',
            'Anda berada ${j.round()} m dari "${wil.nama}" (batas ${wil.radiusM} m). Datanglah ke lokasi kelas lalu coba lagi.');
        return;
      }
    }

    // 2) Modul AI tambahan (opsional, lihat lib/ai/PANDUAN_AI.md)
    double? aiSkor;
    if (kAiAktif) {
      setState(() => _petunjuk = 'Memeriksa foto…');
      try {
        final h = await AiRegistry.layanan.periksaWajah(pathFoto: foto, mahasiswa: Session.instance.profil!);
        if (!h.lolos) {
          _hapusBerkas(foto);
          _gagalLokal('Foto ditolak', h.pesan ?? 'Foto tidak lolos pemeriksaan. Coba lagi.');
          return;
        }
        aiSkor = h.skor;
      } catch (e) {
        // Galat pada modul AI tidak memblokir presensi; keputusan akhir ada di server.
        if (kDebugMode) debugPrint('Modul AI gagal: $e');
      }
      if (!mounted) {
        _hapusBerkas(foto);
        return;
      }
    }

    // 3) Kirim ke server
    setState(() => _petunjuk = 'Memverifikasi wajah…');
    _lokasiDipakai = lokasi;
    _waktuKirim = DateTime.now();

    ApiResult? res;
    String? galat;
    try {
      res = await ApiClient.presensi(
        sesiId: widget.sesi!.id,
        pathFoto: foto,
        transactionId: _trx,
        tantangan: _tantanganDipakai,
        matakuliahId: _idMatkul,
        lokasi: lokasi,
        aiSkor: aiSkor,
      );
    } on ApiException catch (e) {
      galat = e.pesan;
    } finally {
      _hapusBerkas(foto);
    }
    if (!mounted) return;
    setState(() {
      _fase = Fase.hasil;
      _hasil = res;
      _galatJaringan = galat;
      _judulGalat = 'Gagal mengirim';
    });
  }

  /// Mode pendaftaran: kirim foto ke server, tampilkan hasilnya.
  Future<void> _kirimDaftar(List<String> foto) async {
    setState(() {
      _fase = Fase.mengirim;
      _petunjuk = widget.dataDaftar != null ? 'Mengirim pendaftaran…' : 'Mendaftarkan wajah…';
    });
    ApiResult? res;
    String? galat;
    try {
      res = widget.dataDaftar != null
          ? await Session.instance.daftarDenganFoto(data: widget.dataDaftar!, pathFoto: foto)
          : await daftarWajahKeServer(foto);
    } on ApiException catch (e) {
      galat = e.pesan;
    } finally {
      _hapusBerkas(foto);
    }
    if (!mounted) return;
    setState(() {
      _fase = Fase.hasil;
      _hasil = res;
      _galatJaringan = galat;
      _judulGalat = widget.dataDaftar != null ? 'Gagal mengirim pendaftaran' : 'Gagal mendaftarkan wajah';
    });
  }

  void _gagalLokal(String judul, String pesan) {
    if (!mounted) return;
    setState(() {
      _fase = Fase.hasil;
      _hasil = null;
      _galatJaringan = pesan;
      _judulGalat = judul;
    });
  }

  void _hapusBerkas(List<String> path) {
    for (final p in path) {
      try {
        File(p).deleteSync();
      } catch (_) {}
    }
  }

  Future<void> _ulang() async {
    final cam = _cam;
    setState(() {
      _hasil = null;
      _galatJaringan = null;
      _atur();
    });
    if (cam != null && !cam.value.isStreamingImages) {
      try {
        _berhenti = false;
        await cam.startImageStream(_prosesBingkai);
      } catch (_) {
        await _bebaskanKamera();
        await _mulaiKamera();
      }
    } else if (cam == null) {
      await _mulaiKamera();
    }
  }

  void _tutup() {
    if (widget.daftarWajah) {
      const selesai = {'terdaftar', 'sudah_terdaftar', 'menunggu_persetujuan', 'ok'};
      Navigator.of(context).pop(selesai.contains(_hasil?.status));
      return;
    }
    final berhasil = _hasil != null && (_hasil!.status == 'hadir' || _hasil!.status == 'terlambat' || _hasil!.status == 'sudah_presensi');
    Navigator.of(context).pop(berhasil);
  }

  // ------------------------------------------------------------------ UI

  @override
  Widget build(BuildContext context) {
    if (_fase == Fase.hasil && widget.daftarWajah) {
      return Scaffold(body: _HasilDaftar(hasil: _hasil, galat: _galatJaringan, onSelesai: _tutup, onUlang: _ulang));
    }
    if (_fase == Fase.hasil) {
      return Scaffold(
        body: HasilView(
          hasil: _hasil,
          galatJaringan: _galatJaringan,
          judulGalat: _judulGalat,
          matakuliah: _namaMatkul,
          lokasi: _lokasiDipakai,
          waktuKirim: _waktuKirim,
          onSelesai: _tutup,
          onUlang: _ulang,
        ),
      );
    }
    return PopScope(
      canPop: _fase != Fase.mengambil && _fase != Fase.mengirim,
      child: Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(_namaMatkul.isNotEmpty ? _namaMatkul : (widget.sesi?.nama ?? ''), overflow: TextOverflow.ellipsis),
      ),
      body: SafeArea(child: _badan()),
    ));
  }

  Widget _badan() {
    if (_fase == Fase.galatKamera) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.no_photography_outlined, color: Colors.white70, size: 56),
            const SizedBox(height: 16),
            Text(_galatKamera ?? 'Kamera tidak tersedia.', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)),
            const SizedBox(height: 20),
            FilledButton(onPressed: _mulaiKamera, child: const Text('Coba lagi')),
          ]),
        ),
      );
    }
    final cam = _cam;
    if (cam == null || !cam.value.isInitialized) {
      return const Center(child: CircularProgressIndicator(color: Colors.white));
    }
    final sedangProses = _fase == Fase.mengambil || _fase == Fase.mengirim;
    final warna = sedangProses ? Warna.biru : (_siap ? Warna.hijau : Colors.white);
    return Column(children: [
      Expanded(
        child: Center(
          child: AspectRatio(
            aspectRatio: 1 / cam.value.aspectRatio,
            child: Stack(fit: StackFit.expand, children: [
              CameraPreview(cam),
              CustomPaint(painter: _BingkaiPainter(warna)),
              if (sedangProses)
                Container(
                  color: Colors.black45,
                  child: const Center(child: CircularProgressIndicator(color: Colors.white)),
                ),
            ]),
          ),
        ),
      ),
      Container(
        width: double.infinity,
        color: Colors.black,
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (_fase == Fase.tantangan)
            const Padding(
              padding: EdgeInsets.only(bottom: 6),
              child: Text('UJI KEHIDUPAN', style: TextStyle(color: Warna.oranye, fontWeight: FontWeight.w700, letterSpacing: 1.2, fontSize: 12)),
            ),
          Text(_petunjuk, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600)),
          if (kAmbilManual) ...[
            const SizedBox(height: 14),
            _TombolJepret(aktif: _bolehTangkap && !sedangProses, onTekan: _ambilDanKirim),
          ],
          const SizedBox(height: 6),
          Text(
              widget.daftarWajah
                  ? 'Wajah ini jadi acuan setiap kali Anda absen. Lepas masker, topi, dan kacamata gelap.'
                  : 'Pastikan wajah terang, tanpa masker/topi, dan hanya Anda yang terlihat.',
              textAlign: TextAlign.center, style: TextStyle(color: Colors.white54, fontSize: 12)),
        ]),
      ),
    ]);
  }
}

/// Tombol kamera bulat di tengah bawah: aktif (hijau) hanya saat wajah memenuhi syarat.
class _TombolJepret extends StatelessWidget {
  final bool aktif;
  final VoidCallback onTekan;
  const _TombolJepret({required this.aktif, required this.onTekan});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: aktif,
      label: 'Ambil foto',
      child: GestureDetector(
        onTap: aktif ? onTekan : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 76,
          height: 76,
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: aktif ? Warna.hijau : Colors.white24, width: 4),
          ),
          child: Container(
            decoration: BoxDecoration(shape: BoxShape.circle, color: aktif ? Warna.hijau : Colors.white24),
            child: Icon(Icons.photo_camera, size: 30, color: aktif ? Colors.white : Colors.white38),
          ),
        ),
      ),
    );
  }
}

/// Hasil pendaftaran wajah.
class _HasilDaftar extends StatelessWidget {
  final ApiResult? hasil;
  final String? galat;
  final VoidCallback onSelesai;
  final VoidCallback onUlang;
  const _HasilDaftar({required this.hasil, required this.galat, required this.onSelesai, required this.onUlang});

  (IconData, Color, String, String) _tafsir() {
    if (galat != null) return (Icons.wifi_off, Warna.merah, 'Tidak dapat mengirim', galat!);
    final h = hasil!;
    switch (h.status) {
      case 'menunggu_persetujuan':
        return (
          Icons.mark_email_read_outlined,
          Warna.hijau,
          'Pendaftaran terkirim',
          h.pesan.isNotEmpty ? h.pesan : 'Admin akan memeriksa data dan foto Anda. Hasilnya dikirim ke email Anda.'
        );
      case 'ok':
        return (Icons.check_circle, Warna.hijau, 'Pendaftaran berhasil', 'Akun Anda sudah aktif dan wajah Anda sudah terdaftar.');
      case 'foto_tidak_valid':
        return (Icons.image_not_supported_outlined, Warna.oranye, 'Foto tidak dapat dipakai', h.pesan);
      case 'terdaftar':
        return (Icons.check_circle, Warna.hijau, 'Wajah terdaftar', 'Mulai sekarang Anda bisa absen. Wajah Anda dicocokkan setiap kali absen.');
      case 'sudah_terdaftar':
        return (Icons.info, Warna.biru, 'Wajah sudah terdaftar', h.pesan);
      case 'spoof_terdeteksi':
        return (Icons.gpp_bad_outlined, Warna.merah, 'Wajah tidak terverifikasi asli', h.pesan);
      case 'layanan_pengenalan_tidak_tersedia':
        return (Icons.cloud_off, Warna.merah, 'Layanan belum aktif', h.pesan);
      case 'tidak_ada_wajah':
      case 'foto_kurang':
        return (Icons.face_retouching_off, Warna.oranye, 'Wajah belum terbaca jelas', h.pesan);
      default:
        return (Icons.error_outline, Warna.merah, 'Terjadi kesalahan', h.pesan.isNotEmpty ? h.pesan : 'Kode ${h.code}. Coba lagi nanti.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final (ikon, warna, judul, isi) = _tafsir();
    final selesai = hasil != null && const {'terdaftar', 'sudah_terdaftar', 'menunggu_persetujuan', 'ok'}.contains(hasil!.status);
    // Galat isian (bukan foto): mengulang kamera tidak membantu, cukup kembali ke form
    final tanpaUlang = hasil != null &&
        const {
          'data_tidak_valid',
          'nim_sudah_terdaftar',
          'email_sudah_dipakai',
          'kelas_tidak_ditemukan',
          'pendaftaran_menunggu',
          'pendaftaran_ditutup',
          'terlalu_banyak_pendaftaran',
        }.contains(hasil!.status);
    return Container(
      color: context.kartu,
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      child: SafeArea(
        child: Column(children: [
          const Spacer(),
          Container(
            width: 112,
            height: 112,
            decoration: BoxDecoration(color: warna.withAlpha(30), shape: BoxShape.circle),
            child: Icon(ikon, size: 64, color: warna),
          ),
          const SizedBox(height: 24),
          Text(judul, textAlign: TextAlign.center, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: context.teks)),
          const SizedBox(height: 10),
          Text(isi, textAlign: TextAlign.center, style: TextStyle(color: context.redup, height: 1.5)),
          const Spacer(),
          if (selesai)
            FilledButton(onPressed: onSelesai, child: const Text('Selesai'))
          else if (tanpaUlang)
            FilledButton(onPressed: onSelesai, child: const Text('Kembali ke form'))
          else ...[
            FilledButton(onPressed: onUlang, child: const Text('Coba lagi')),
            const SizedBox(height: 10),
            OutlinedButton(onPressed: onSelesai, child: const Text('Kembali')),
          ],
        ]),
      ),
    );
  }
}

/// Gelapkan area luar oval dan gambar garis oval panduan wajah.
class _BingkaiPainter extends CustomPainter {
  final Color warna;
  _BingkaiPainter(this.warna);

  @override
  void paint(Canvas canvas, Size size) {
    final oval = Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2),
      width: size.width * 0.72,
      height: size.width * 0.72 * 1.3,
    );
    final lapis = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addOval(oval);
    canvas.drawPath(lapis, Paint()..color = const Color(0x99000000));
    canvas.drawOval(
      oval,
      Paint()
        ..color = warna
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );
  }

  @override
  bool shouldRepaint(covariant _BingkaiPainter old) => old.warna != warna;
}
