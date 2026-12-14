import 'dart:async';

import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';

import 'config.dart';
import 'models.dart';

class LokasiException implements Exception {
  final String pesan;
  LokasiException(this.pesan);
  @override
  String toString() => pesan;
}

/// Mengambil posisi GPS + alamat (bila tersedia) untuk dikirim bersama presensi.
class LokasiService {
  /// Alamat dari koordinat lewat OpenStreetMap Nominatim (tanpa plugin Android tambahan). Terbaik-usaha: null bila gagal.
  static Future<String?> _cariAlamat(double lat, double lng) async {
    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
        'format': 'jsonv2',
        'lat': '$lat',
        'lon': '$lng',
        'zoom': '18',
        'accept-language': 'id',
      });
      final res = await http.get(uri, headers: {'User-Agent': 'PresensiITH/1.0 (aplikasi mahasiswa)'}).timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) return null;
      final d = jsonDecode(utf8.decode(res.bodyBytes));
      if (d is! Map) return null;
      final a = d['address'];
      if (a is Map) {
        String? ambil(List<String> kunci) {
          for (final k in kunci) {
            final v = a[k]?.toString() ?? '';
            if (v.isNotEmpty) return v;
          }
          return null;
        }
        final bagian = <String>{
          if (ambil(['road']) != null) ambil(['road'])!,
          if (ambil(['suburb', 'village', 'neighbourhood']) != null) ambil(['suburb', 'village', 'neighbourhood'])!,
          if (ambil(['city', 'town', 'municipality']) != null) ambil(['city', 'town', 'municipality'])!,
          if (ambil(['county', 'state_district']) != null) ambil(['county', 'state_district'])!,
        };
        if (bagian.isNotEmpty) return bagian.join(', ');
      }
      final nama = d['display_name']?.toString() ?? '';
      return nama.isEmpty ? null : nama;
    } catch (_) {
      return null;
    }
  }

  /// Jarak dua titik GPS dalam meter.
  static double jarakMeter(double lat1, double lng1, double lat2, double lng2) => Geolocator.distanceBetween(lat1, lng1, lat2, lng2);

  /// Pastikan layanan lokasi aktif dan izin diberikan. Melempar [LokasiException] bila tidak.
  static Future<void> pastikanIzin() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw LokasiException('GPS belum aktif. Aktifkan lokasi di HP lalu coba lagi.');
    }
    var izin = await Geolocator.checkPermission();
    if (izin == LocationPermission.denied) {
      izin = await Geolocator.requestPermission();
    }
    if (izin == LocationPermission.denied) {
      throw LokasiException('Izin lokasi ditolak. Izinkan lokasi agar presensi dapat dicatat.');
    }
    if (izin == LocationPermission.deniedForever) {
      throw LokasiException('Izin lokasi diblokir. Aktifkan izin lokasi untuk aplikasi ini di Pengaturan HP.');
    }
  }

  /// Ambil lokasi saat ini. Alamat dicari terbaik-usaha (butuh internet); bila gagal, hanya koordinat.
  static Future<LokasiAbsen> ambil() async {
    await pastikanIzin();
    Position pos;
    try {
      pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      ).timeout(kBatasLokasi);
    } on TimeoutException {
      throw LokasiException('Lokasi belum terbaca. Pindah ke tempat terbuka lalu coba lagi.');
    } catch (_) {
      throw LokasiException('Lokasi tidak dapat dibaca. Periksa GPS lalu coba lagi.');
    }

    final alamat = await _cariAlamat(pos.latitude, pos.longitude);

    return LokasiAbsen(
      lat: pos.latitude,
      lng: pos.longitude,
      akurasi: pos.accuracy,
      alamat: alamat,
      palsu: pos.isMocked,
    );
  }
}
