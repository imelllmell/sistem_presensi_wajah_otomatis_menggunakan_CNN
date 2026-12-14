import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'api.dart';

/// Hasil penyambungan otomatis ke server.
class HasilSambung {
  final bool terhubung;

  /// true bila alamat lama tidak aktif dan alamat baru ditemukan lewat pemindaian Wi-Fi.
  final bool dicari;

  /// Bila gagal: 'wifi' (HP tidak di Wi-Fi) atau 'tidak_ditemukan'.
  final String? alasan;
  const HasilSambung({required this.terhubung, this.dicari = false, this.alasan});
}

/// Alat bantu jaringan: cek Wi-Fi HP dan cari komputer server presensi di Wi-Fi yang sama.
class Jaringan {
  // Antarmuka data seluler / VPN yang tidak dianggap Wi-Fi.
  static final RegExp _bukanWifi = RegExp(r'^(rmnet|ccmni|pdp|v4-|tun|ppp|dummy|lo)', caseSensitive: false);

  static bool _privat(String ip) {
    final p = ip.split('.');
    if (p.length != 4) return false;
    final a = int.tryParse(p[0]) ?? -1;
    final b = int.tryParse(p[1]) ?? -1;
    if (a == 192 && b == 168) return true;
    if (a == 10) return true;
    if (a == 172 && b >= 16 && b <= 31) return true;
    return false;
  }

  /// Alamat IPv4 HP pada jaringan lokal (Wi-Fi / hotspot). Kosong bila HP tidak tersambung ke Wi-Fi.
  static Future<List<String>> alamatLokal() async {
    final hasil = <String>[];
    try {
      final daftar = await NetworkInterface.list(type: InternetAddressType.IPv4, includeLoopback: false);
      for (final n in daftar) {
        if (_bukanWifi.hasMatch(n.name)) continue;
        for (final a in n.addresses) {
          if (_privat(a.address)) hasil.add(a.address);
        }
      }
    } catch (_) {}
    return hasil;
  }

  /// Perjelas penyebab gagal terhubung: bila HP memang tidak tersambung Wi-Fi, katakan itu lebih dulu.
  static Future<String> jelaskan(ApiException e) async {
    if (!e.jaringan) return e.pesan;
    final lokal = await alamatLokal();
    if (lokal.isEmpty) {
      return 'HP belum tersambung ke Wi-Fi (sepertinya memakai data seluler). Sambungkan HP ke Wi-Fi yang sama dengan komputer server, lalu coba lagi.\n\n${e.pesan}';
    }
    return e.pesan;
  }

  /// Cari server presensi di jaringan Wi-Fi yang sama. Mengembalikan alamat lengkap (mis. http://192.168.1.10/presensi_admin) atau null.
  /// [progres] dipanggil dengan (selesai, total) selama pencarian.
  static Future<String?> cariServer({String folder = 'presensi_admin', void Function(int, int)? progres}) async {
    final prefiks = <String>{};
    final milik = <String>{};
    for (final ip in await alamatLokal()) {
      final p = ip.split('.');
      prefiks.add('${p[0]}.${p[1]}.${p[2]}');
      milik.add(ip);
    }
    if (prefiks.isEmpty) return null;

    final kandidat = <String>[];
    for (final pre in prefiks) {
      for (var i = 1; i <= 254; i++) {
        final ip = '$pre.$i';
        if (!milik.contains(ip)) kandidat.add(ip);
      }
    }
    var selesai = 0;
    String? ketemu;
    const serentak = 48;
    for (var mulai = 0; mulai < kandidat.length && ketemu == null; mulai += serentak) {
      final akhir = mulai + serentak > kandidat.length ? kandidat.length : mulai + serentak;
      final hasil = await Future.wait(kandidat.sublist(mulai, akhir).map((ip) => _coba(ip, folder)));
      selesai = akhir;
      progres?.call(selesai, kandidat.length);
      for (final h in hasil) {
        if (h != null) {
          ketemu = h;
          break;
        }
      }
    }
    return ketemu;
  }

  /// true bila [dasar] (mis. http://192.168.1.8/presensi_admin) menjawab ping dari aplikasi presensi.
  static Future<bool> alamatAktif(String dasar, {Duration batas = const Duration(seconds: 3)}) async {
    try {
      final d = dasar.replaceAll(RegExp(r'/+$'), '');
      final res = await http.get(Uri.parse('$d/api/mhs/ping.php')).timeout(batas);
      return res.statusCode == 200 && res.body.contains('"aplikasi"');
    } catch (_) {
      return false;
    }
  }

  /// Pastikan aplikasi tersambung ke server: cek alamat tersimpan, bila tidak aktif cari di Wi-Fi dan simpan alamat baru.
  static Future<HasilSambung> sambungkanOtomatis({void Function(int, int)? progres}) async {
    if (await alamatAktif(ApiClient.baseUrl)) return const HasilSambung(terhubung: true);
    if ((await alamatLokal()).isEmpty) return const HasilSambung(terhubung: false, alasan: 'wifi');
    var folder = 'presensi_admin';
    final seg = Uri.tryParse(ApiClient.baseUrl)?.pathSegments.where((x) => x.isNotEmpty).toList();
    if (seg != null && seg.isNotEmpty) folder = seg.first;
    final ketemu = await cariServer(folder: folder, progres: progres);
    if (ketemu == null) return const HasilSambung(terhubung: false, dicari: true, alasan: 'tidak_ditemukan');
    await Session.instance.setServer(ketemu);
    return const HasilSambung(terhubung: true, dicari: true);
  }

  /// Dipasang ke ApiClient.pulihkanServer.
  static Future<bool> pulihkan() async => (await sambungkanOtomatis()).terhubung;

  static Future<String?> _coba(String ip, String folder) async {
    final dasar = 'http://$ip/$folder';
    try {
      final res = await http.get(Uri.parse('$dasar/api/mhs/ping.php')).timeout(const Duration(milliseconds: 1200));
      if (res.statusCode == 200 && res.body.contains('"aplikasi"')) return dasar;
    } catch (_) {}
    return null;
  }
}
