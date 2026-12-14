import 'package:flutter/material.dart';

import '../api.dart';
import '../jaringan.dart';
import '../theme.dart';
import '../widgets.dart';

class ServerSettingsScreen extends StatefulWidget {
  const ServerSettingsScreen({super.key});

  @override
  State<ServerSettingsScreen> createState() => _ServerSettingsScreenState();
}

class _ServerSettingsScreenState extends State<ServerSettingsScreen> {
  late final TextEditingController _url = TextEditingController(text: ApiClient.baseUrl);
  bool _uji = false;
  bool _cari = false;
  String? _progres;
  String? _hasil;
  bool _berhasil = false;

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _simpanDanUji() async {
    setState(() {
      _uji = true;
      _hasil = null;
    });
    if (_url.text.trim().isEmpty) {
      setState(() {
        _uji = false;
        _berhasil = false;
        _hasil = 'Alamat server tidak boleh kosong.';
      });
      return;
    }
    await Session.instance.setServer(_url.text);
    _url.text = ApiClient.baseUrl;
    try {
      final r = await ApiClient.get('ping.php', auth: false);
      _berhasil = r.ok;
      _hasil = r.ok ? 'Terhubung ke server.' : 'Server merespons, tetapi bukan server presensi.';
    } on ApiException catch (e) {
      _berhasil = false;
      _hasil = await Jaringan.jelaskan(e);
    }
    if (mounted) setState(() => _uji = false);
  }

  /// Cari komputer server di Wi-Fi yang sama, isi alamatnya, lalu uji koneksi.
  Future<void> _cariOtomatis() async {
    setState(() {
      _cari = true;
      _hasil = null;
      _progres = 'Mencari server di Wi-Fi…';
    });
    // Nama folder mengikuti alamat yang sedang diisi (bawaan presensi_admin)
    var folder = 'presensi_admin';
    final seg = Uri.tryParse(_url.text.trim().isEmpty ? ApiClient.baseUrl : (_url.text.contains('://') ? _url.text.trim() : 'http://${_url.text.trim()}'))
        ?.pathSegments
        .where((x) => x.isNotEmpty)
        .toList();
    if (seg != null && seg.isNotEmpty) folder = seg.first;

    String? alamat;
    try {
      alamat = await Jaringan.cariServer(
        folder: folder,
        progres: (a, b) {
          if (mounted) setState(() => _progres = 'Mencari server di Wi-Fi… ${(a * 100 ~/ b)}%');
        },
      );
    } catch (_) {
      alamat = null;
    }
    if (!mounted) return;
    if (alamat == null) {
      final lokal = await Jaringan.alamatLokal();
      setState(() {
        _cari = false;
        _berhasil = false;
        _hasil = lokal.isEmpty
            ? 'HP belum tersambung ke Wi-Fi. Sambungkan HP ke Wi-Fi yang sama dengan komputer server, lalu coba lagi.'
            : 'Server tidak ditemukan di Wi-Fi ini. Pastikan Apache di XAMPP menyala, folder bernama $folder ada di htdocs, '
                'dan firewall Windows mengizinkan Apache (jaringan privat). Atau isi alamat IP komputer secara manual.';
      });
      return;
    }
    _url.text = alamat;
    setState(() => _cari = false);
    await _simpanDanUji();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Alamat server')),
      body: ListView(
        padding: EdgeInsets.all(20),
        children: [
          Text(
            'Isi alamat folder presensi_admin di komputer yang menjalankan XAMPP.\n'
            '• Emulator Android: http://10.0.2.2/presensi_admin\n'
            '• HP fisik: http://IP-KOMPUTER/presensi_admin (contoh http://192.168.1.10/presensi_admin). '
            'HP dan komputer harus di Wi-Fi yang sama. IP komputer: jalankan ipconfig di Command Prompt, lihat "IPv4 Address".\n'
            'Atau tekan "Cari server otomatis" di bawah.',
            style: TextStyle(color: context.redup, height: 1.5),
          ),
          SizedBox(height: 16),
          TextField(
            controller: _url,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: InputDecoration(labelText: 'Alamat server', prefixIcon: Icon(Icons.dns_outlined)),
          ),
          SizedBox(height: 16),
          FilledButton(
            onPressed: (_uji || _cari) ? null : _simpanDanUji,
            child: _uji
                ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                : Text('Simpan & uji koneksi'),
          ),
          SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: (_uji || _cari) ? null : _cariOtomatis,
            icon: _cari
                ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Icon(Icons.wifi_find_outlined),
            label: Text(_cari ? (_progres ?? 'Mencari…') : 'Cari server otomatis di Wi-Fi'),
          ),
          if (_hasil != null) ...[
            SizedBox(height: 16),
            KartuPutih(
              child: Row(children: [
                Icon(_berhasil ? Icons.check_circle : Icons.error_outline, color: _berhasil ? Warna.hijau : Warna.merah),
                SizedBox(width: 10),
                Expanded(child: Text(_hasil!)),
              ]),
            ),
          ],
        ],
      ),
    );
  }
}
