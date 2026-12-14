import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'config.dart';
import 'models.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

class ApiException implements Exception {
  final String pesan;

  /// Galat per kolom dari server (mis. {'email': 'Email ini sudah dipakai.'}); kosong bila tidak ada.
  final Map<String, String> galat;

  /// true bila gagal karena jaringan (tidak terhubung / waktu habis), bukan karena isi respons server.
  final bool jaringan;
  ApiException(this.pesan, {this.galat = const {}, this.jaringan = false});
  @override
  String toString() => pesan;
}

class ApiResult {
  final int code;
  final Map<String, dynamic> body;
  ApiResult(this.code, this.body);

  String get status => (body['status'] ?? '').toString();
  String get pesan => (body['pesan'] ?? '').toString();
  bool get ok => code == 200 && status == 'ok';
}

/// UUID v4 sederhana untuk transaction_id (idempotensi pengiriman presensi).
String buatUuid() {
  final r = Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  String h(int i) => b[i].toRadixString(16).padLeft(2, '0');
  return '${h(0)}${h(1)}${h(2)}${h(3)}-${h(4)}${h(5)}-${h(6)}${h(7)}-${h(8)}${h(9)}-${h(10)}${h(11)}${h(12)}${h(13)}${h(14)}${h(15)}';
}

/// Klien HTTP untuk api/mhs/*.php
class ApiClient {
  static String baseUrl = kDefaultServerUrl;
  static String? token;
  static void Function()? onUnauthorized;

  /// Alamat bawaan 10.0.2.2 hanya berlaku di emulator Android; HP fisik tidak bisa memakainya.
  static bool get alamatEmulator => baseUrl.contains('10.0.2.2');

  /// Pesan bila server tidak terjangkau. Selalu menyebut alamat yang dipakai supaya mudah dicek.
  static String pesanTakTerhubung() {
    if (alamatEmulator) {
      return 'Tidak dapat terhubung ke $baseUrl. Alamat ini hanya untuk emulator. '
          'Di HP fisik, buka pengaturan server lalu isi alamat IP komputer, contoh http://192.168.1.10/presensi_admin.';
    }
    return 'Tidak dapat terhubung ke $baseUrl. Pastikan HP dan komputer satu Wi-Fi, Apache di XAMPP menyala, '
        'dan firewall Windows mengizinkan Apache. Periksa juga alamat di pengaturan server.';
  }

  static ApiException galatJaringan([String? pesan]) => ApiException(pesan ?? pesanTakTerhubung(), jaringan: true);

  static Uri _uri(String file, [Map<String, String>? query]) {
    final dasar = baseUrl.replaceAll(RegExp(r'/+$'), '');
    return Uri.parse('$dasar/api/mhs/$file').replace(queryParameters: query);
  }

  static Map<String, String> _header({bool json = false}) => {
        'Accept': 'application/json',
        if (json) 'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  /// Dipasang setelah aplikasi siap (main.dart): mencari ulang server di Wi-Fi. true bila server ditemukan dan alamat sudah diperbarui.
  static Future<bool> Function()? pulihkanServer;
  static bool _memulihkan = false;
  static DateTime? _gagalPulih;

  static Future<bool> _cobaPulih() async {
    final f = pulihkanServer;
    if (f == null || _memulihkan) return false;
    final t = _gagalPulih;
    if (t != null && DateTime.now().difference(t) < const Duration(seconds: 45)) return false; // jangan memindai terus-menerus
    _memulihkan = true;
    try {
      final ok = await f();
      if (!ok) _gagalPulih = DateTime.now();
      return ok;
    } catch (_) {
      _gagalPulih = DateTime.now();
      return false;
    } finally {
      _memulihkan = false;
    }
  }

  /// Kirim permintaan. Bila gagal karena jaringan, coba sambungkan ulang ke server secara otomatis lalu ulangi sekali.
  static Future<ApiResult> _kirim(Future<http.Response> Function() aksi, {bool auth = true}) async {
    try {
      return await _kirimSekali(aksi, auth: auth);
    } on ApiException catch (e) {
      if (!e.jaringan) rethrow;
      if (await _cobaPulih()) return _kirimSekali(aksi, auth: auth);
      rethrow;
    }
  }

  static Future<ApiResult> _kirimSekali(Future<http.Response> Function() aksi, {bool auth = true}) async {
    try {
      final res = await aksi().timeout(const Duration(seconds: 20));
      Map<String, dynamic> body;
      try {
        final d = jsonDecode(utf8.decode(res.bodyBytes));
        body = d is Map<String, dynamic> ? d : <String, dynamic>{};
      } catch (_) {
        throw ApiException('Server mengembalikan respons yang tidak dikenali (HTTP ${res.statusCode}). Periksa alamat server.');
      }
      if (res.statusCode == 401 && auth && body['status'] == 'belum_login') {
        onUnauthorized?.call();
      }
      return ApiResult(res.statusCode, body);
    } on TimeoutException {
      throw galatJaringan(alamatEmulator
          ? pesanTakTerhubung()
          : 'Server di $baseUrl tidak merespons. Periksa Wi-Fi HP dan pastikan XAMPP (Apache) menyala di komputer.');
    } on SocketException {
      throw galatJaringan();
    } on http.ClientException {
      throw galatJaringan();
    } on HandshakeException {
      throw ApiException('Koneksi aman (HTTPS) gagal. Periksa alamat server.');
    } on FormatException {
      throw ApiException('Alamat server tidak valid. Periksa pengaturan alamat server.');
    }
  }

  static Uri uriFile(String file) => _uri(file);
  static Map<String, String> headerAuth() => _header();

  static Future<ApiResult> get(String file, {Map<String, String>? query, bool auth = true}) =>
      _kirim(() => http.get(_uri(file, query), headers: _header()), auth: auth);

  static Future<ApiResult> postJson(String file, Map<String, dynamic> body, {bool auth = true}) =>
      _kirim(() => http.post(_uri(file), headers: _header(json: true), body: jsonEncode(body)), auth: auth);

  /// Kirim presensi: multipart dengan 1-3 foto JPEG.
  static Future<ApiResult> presensi({
    required int sesiId,
    required List<String> pathFoto,
    required String transactionId,
    String tantangan = '',
    int? matakuliahId,
    LokasiAbsen? lokasi,
    double? aiSkor,
  }) async {
    try {
      final req = http.MultipartRequest('POST', _uri('presensi.php'))
        ..headers.addAll(_header())
        ..fields['sesi_id'] = sesiId.toString()
        ..fields['transaction_id'] = transactionId
        ..fields['tantangan'] = tantangan;
      if (matakuliahId != null) req.fields['matakuliah_id'] = matakuliahId.toString();
      if (lokasi != null) {
        req.fields['lat'] = lokasi.lat.toString();
        req.fields['lng'] = lokasi.lng.toString();
        if (lokasi.akurasi != null) req.fields['akurasi'] = lokasi.akurasi!.toStringAsFixed(1);
        if (lokasi.alamat != null) req.fields['alamat'] = lokasi.alamat!;
        req.fields['lokasi_palsu'] = lokasi.palsu ? '1' : '0';
      }
      if (aiSkor != null) req.fields['ai_skor'] = aiSkor.toString();
      for (var i = 0; i < pathFoto.length; i++) {
        req.files.add(await http.MultipartFile.fromPath('foto[]', pathFoto[i], filename: 'foto$i.jpg'));
      }
      final streamed = await req.send().timeout(const Duration(seconds: 45));
      final res = await http.Response.fromStream(streamed);
      Map<String, dynamic> body;
      try {
        final d = jsonDecode(utf8.decode(res.bodyBytes));
        body = d is Map<String, dynamic> ? d : <String, dynamic>{};
      } catch (_) {
        throw ApiException('Server mengembalikan respons yang tidak dikenali (HTTP ${res.statusCode}).');
      }
      if (res.statusCode == 401 && body['status'] == 'belum_login') {
        onUnauthorized?.call();
      }
      return ApiResult(res.statusCode, body);
    } on TimeoutException {
      throw ApiException('Pengiriman terlalu lama. Periksa koneksi lalu coba lagi.', jaringan: true);
    } on SocketException {
      throw galatJaringan();
    } on http.ClientException {
      throw galatJaringan();
    }
  }
}

/// Pendaftaran wajah (api/mhs/wajah.php): kirim 3-8 foto, server meneruskannya ke layanan AI.
Future<ApiResult> daftarWajahKeServer(List<String> pathFoto) async {
  try {
    final req = http.MultipartRequest('POST', ApiClient.uriFile('wajah.php'))..headers.addAll(ApiClient.headerAuth());
    for (var i = 0; i < pathFoto.length; i++) {
      req.files.add(await http.MultipartFile.fromPath('foto[]', pathFoto[i], filename: 'wajah$i.jpg'));
    }
    final streamed = await req.send().timeout(const Duration(seconds: 120));
    final res = await http.Response.fromStream(streamed);
    Map<String, dynamic> body;
    try {
      final d = jsonDecode(utf8.decode(res.bodyBytes));
      body = d is Map<String, dynamic> ? d : <String, dynamic>{};
    } catch (_) {
      throw ApiException('Server mengembalikan respons yang tidak dikenali (HTTP ${res.statusCode}).');
    }
    if (res.statusCode == 401 && body['status'] == 'belum_login') ApiClient.onUnauthorized?.call();
    return ApiResult(res.statusCode, body);
  } on TimeoutException {
    throw ApiException('Pendaftaran terlalu lama. Periksa koneksi lalu coba lagi.', jaringan: true);
  } on SocketException {
    throw ApiClient.galatJaringan();
  } on http.ClientException {
    throw ApiClient.galatJaringan();
  }
}

/// Pendaftaran akun dari aplikasi dengan foto wajah (api/mhs/daftar.php, multipart): data diri + 3-8 foto.
Future<ApiResult> kirimDaftarMultipart(Map<String, String> data, List<String> pathFoto) async {
  try {
    final req = http.MultipartRequest('POST', ApiClient.uriFile('daftar.php'))..headers['Accept'] = 'application/json';
    req.fields.addAll(data);
    for (var i = 0; i < pathFoto.length; i++) {
      req.files.add(await http.MultipartFile.fromPath('foto[]', pathFoto[i], filename: 'wajah$i.jpg'));
    }
    final streamed = await req.send().timeout(const Duration(seconds: 120));
    final res = await http.Response.fromStream(streamed);
    Map<String, dynamic> body;
    try {
      final d = jsonDecode(utf8.decode(res.bodyBytes));
      body = d is Map<String, dynamic> ? d : <String, dynamic>{};
    } catch (_) {
      throw ApiException('Server mengembalikan respons yang tidak dikenali (HTTP ${res.statusCode}). Periksa alamat server.');
    }
    return ApiResult(res.statusCode, body);
  } on TimeoutException {
    throw ApiException('Pengiriman pendaftaran terlalu lama. Periksa koneksi lalu coba lagi.', jaringan: true);
  } on SocketException {
    throw ApiClient.galatJaringan();
  } on http.ClientException {
    throw ApiClient.galatJaringan();
  }
}

/// Hasil pendaftaran akun dari aplikasi.
enum HasilDaftar { menunggu, langsungMasuk }

/// Status login & profil. Singleton yang didengarkan UI dengan ListenableBuilder.
class Session extends ChangeNotifier {
  Session._();
  static final Session instance = Session._();

  static const _kToken = 'token';
  static const _kUrl = 'server_url';
  static const _kProfil = 'profil';

  final _aman = const FlutterSecureStorage();
  bool siap = false;
  Mahasiswa? profil;

  bool get login => ApiClient.token != null && profil != null;

  Future<void> mulai() async {
    ApiClient.onUnauthorized = _paksaKeluar;
    try {
      final p = await SharedPreferences.getInstance();
      ApiClient.baseUrl = p.getString(_kUrl) ?? kDefaultServerUrl;
      final js = p.getString(_kProfil);
      if (js != null) profil = Mahasiswa.fromJson(jsonDecode(js) as Map<String, dynamic>);
    } catch (_) {}
    try {
      ApiClient.token = await _aman.read(key: _kToken);
    } catch (_) {
      ApiClient.token = null;
    }
    if (ApiClient.token != null) {
      try {
        final r = await ApiClient.get('me.php');
        if (r.ok) {
          await _simpanProfil(Mahasiswa.fromJson(r.body['mahasiswa'] as Map<String, dynamic>));
        } else if (r.code == 401) {
          await _bersihkan();
        }
      } on ApiException {
        // offline: tetap masuk dengan profil tersimpan
      } catch (_) {
        // respons tak terduga: tetap pakai profil tersimpan
      }
    }
    if (ApiClient.token == null) profil = null;
    siap = true;
    notifyListeners();
  }

  /// Dipakai main.dart bila inisialisasi gagal total, agar layar splash tidak menggantung.
  void tandaiSiap() {
    siap = true;
    notifyListeners();
  }

  Future<void> setServer(String url) async {
    var u = url.trim().replaceAll(RegExp(r'/+$'), '');
    if (!u.startsWith('http://') && !u.startsWith('https://')) u = 'http://$u';
    ApiClient.baseUrl = u;
    final p = await SharedPreferences.getInstance();
    await p.setString(_kUrl, u);
    notifyListeners();
  }

  Future<void> masuk(String nim, String password) async {
    final r = await ApiClient.postJson(
      'login.php',
      {'nim': nim.trim(), 'password': password, 'perangkat': Platform.operatingSystem},
      auth: false,
    );
    if (!r.ok) {
      throw ApiException(r.pesan.isNotEmpty ? r.pesan : 'Login gagal. Coba lagi.');
    }
    ApiClient.token = r.body['token'].toString();
    await _aman.write(key: _kToken, value: ApiClient.token);
    await _simpanProfil(Mahasiswa.fromJson(r.body['mahasiswa'] as Map<String, dynamic>));
  }

  /// Pendaftaran mandiri: nama, NIM, kelas, email, password -> api/mhs/daftar.php.
  /// Mode persetujuan (bawaan): server menyimpan pendaftaran lalu admin menyetujui/menolak, hasil dikirim ke email.
  /// Mengembalikan [HasilDaftar.menunggu]; bila admin mematikan persetujuan, server langsung memberi token
  /// dan fungsi ini masuk otomatis ([HasilDaftar.langsungMasuk]).
  Future<HasilDaftar> daftar({
    required String nim,
    required String nama,
    required String kelas,
    required String email,
    required String password,
  }) async {
    final r = await ApiClient.postJson(
      'daftar.php',
      {
        'nim': nim.trim(),
        'nama': nama.trim(),
        'kelas': kelas.trim(),
        'email': email.trim(),
        'password': password,
        'perangkat': Platform.operatingSystem,
      },
      auth: false,
    );
    if (r.code == 200 && r.status == 'menunggu_persetujuan') return HasilDaftar.menunggu;
    if (!r.ok) {
      final g = r.body['galat'];
      throw ApiException(
        r.pesan.isNotEmpty ? r.pesan : 'Pendaftaran gagal. Coba lagi.',
        galat: g is Map ? g.map((k, v) => MapEntry(k.toString(), v.toString())) : const {},
      );
    }
    ApiClient.token = r.body['token'].toString();
    await _aman.write(key: _kToken, value: ApiClient.token);
    await _simpanProfil(Mahasiswa.fromJson(r.body['mahasiswa'] as Map<String, dynamic>));
    return HasilDaftar.langsungMasuk;
  }

  /// Periksa isian pendaftaran ke server SEBELUM kamera dibuka (galat per kolom, duplikat NIM/email, apakah foto wajib).
  Future<bool> cekDaftar({
    required String nim,
    required String nama,
    required String kelas,
    required String email,
    required String password,
  }) async {
    final r = await ApiClient.postJson(
      'daftar_cek.php',
      {'nim': nim.trim(), 'nama': nama.trim(), 'kelas': kelas.trim(), 'email': email.trim(), 'password': password},
      auth: false,
    );
    if (r.code == 200 && r.status == 'ok') return r.body['perlu_foto'] == true;
    final g = r.body['galat'];
    throw ApiException(
      r.pesan.isNotEmpty ? r.pesan : 'Data pendaftaran belum valid. Periksa isian Anda.',
      galat: g is Map ? g.map((k, v) => MapEntry(k.toString(), v.toString())) : const {},
    );
  }

  /// Kirim pendaftaran beserta foto wajah (dipanggil layar kamera). Bila persetujuan admin dimatikan, server memberi
  /// token dan sesi langsung aktif. Hasilnya dikembalikan apa adanya agar layar kamera menampilkan pesannya.
  Future<ApiResult> daftarDenganFoto({required Map<String, String> data, required List<String> pathFoto}) async {
    final r = await kirimDaftarMultipart({...data, 'perangkat': Platform.operatingSystem}, pathFoto);
    if (r.code == 200 && r.status == 'ok' && r.body['token'] != null) {
      ApiClient.token = r.body['token'].toString();
      await _aman.write(key: _kToken, value: ApiClient.token);
      await _simpanProfil(Mahasiswa.fromJson(r.body['mahasiswa'] as Map<String, dynamic>));
    }
    return r;
  }

  /// Ubah data diri (nama & kelas) yang sudah login. NIM tidak dapat diubah dari aplikasi.
  Future<void> ubahDataDiri({required String nama, required String kelas}) async {
    final r = await ApiClient.postJson('data_diri.php', {'nama': nama.trim(), 'kelas': kelas.trim()});
    if (!r.ok) {
      throw ApiException(r.pesan.isNotEmpty ? r.pesan : 'Data diri gagal disimpan. Coba lagi.');
    }
    await _simpanProfil(Mahasiswa.fromJson(r.body['mahasiswa'] as Map<String, dynamic>));
  }

  Future<void> segarkanProfil() async {
    final r = await ApiClient.get('me.php');
    if (r.ok) await _simpanProfil(Mahasiswa.fromJson(r.body['mahasiswa'] as Map<String, dynamic>));
  }

  Future<void> keluar() async {
    try {
      await ApiClient.postJson('logout.php', {});
    } catch (_) {}
    await _bersihkan();
    notifyListeners();
  }

  Future<void> _simpanProfil(Mahasiswa m) async {
    profil = m;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_kProfil, jsonEncode(m.toJson()));
    } catch (_) {}
    notifyListeners();
  }

  Future<void> _bersihkan() async {
    ApiClient.token = null;
    profil = null;
    try {
      await _aman.delete(key: _kToken);
      final p = await SharedPreferences.getInstance();
      await p.remove(_kProfil);
    } catch (_) {}
  }

  void _paksaKeluar() {
    _bersihkan().then((_) {
      navigatorKey.currentState?.popUntil((r) => r.isFirst);
      notifyListeners();
    });
  }
}
