import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import '../repo.dart';
import 'kartu_sesi.dart';
import 'presensi.dart';
import 'profil.dart';
import 'rekap.dart';
import 'riwayat.dart';
import 'scan.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;
  bool _sibukJepret = false;

  /// Tombol kamera di tengah bawah: langsung ke scan wajah untuk sesi yang sedang dibuka.
  /// Wajah belum terdaftar -> pendaftaran wajah. Beberapa sesi dibuka -> tab Presensi untuk memilih.
  Future<void> _jepret() async {
    if (_sibukJepret) return;
    setState(() => _sibukJepret = true);
    try {
      final p = Session.instance.profil;
      if (p != null && p.perluDaftarWajah) {
        await bukaDaftarWajah(context);
        return;
      }
      final r = await ApiClient.get('sesi.php');
      if (!mounted) return;
      if (!r.ok) {
        tampilSnack(context, 'Gagal memuat sesi. Periksa koneksi lalu coba lagi.', galat: true);
        return;
      }
      final buka = (r.body['sesi'] as List? ?? const []).map((e) => Sesi.fromJson(e as Map<String, dynamic>)).where((s) => s.bisaAbsen).toList();
      if (buka.isEmpty) {
        tampilSnack(context, 'Tidak ada sesi yang sedang dibuka untuk Anda.');
      } else if (buka.length > 1) {
        setState(() => _tab = 1);
        tampilSnack(context, 'Ada ${buka.length} sesi dibuka. Pilih mata kuliah dulu.');
      } else {
        final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => ScanScreen(sesi: buka.first)));
        if (ok == true) penandaSegar.value++;
      }
    } on ApiException catch (e) {
      if (mounted) tampilSnack(context, e.pesan, galat: true);
    } finally {
      if (mounted) setState(() => _sibukJepret = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 28),
        child: FloatingActionButton.large(
          tooltip: 'Ambil foto presensi',
          shape: const CircleBorder(),
          backgroundColor: Warna.biru,
          foregroundColor: Colors.white,
          onPressed: _sibukJepret ? null : _jepret,
          child: _sibukJepret
              ? const SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white))
              : const Icon(Icons.photo_camera, size: 36),
        ),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 720),
          child: IndexedStack(index: _tab, children: [BerandaTab(), PresensiTab(), RekapTab(), RiwayatTab(), ProfilTab()]),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Beranda'),
          NavigationDestination(icon: Icon(Icons.face_retouching_natural), label: 'Presensi'),
          NavigationDestination(icon: Icon(Icons.fact_check_outlined), selectedIcon: Icon(Icons.fact_check), label: 'Rekap'),
          NavigationDestination(icon: Icon(Icons.history), label: 'Riwayat'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profil'),
        ],
      ),
    );
  }
}

class BerandaTab extends StatefulWidget {
  const BerandaTab({super.key});

  @override
  State<BerandaTab> createState() => _BerandaTabState();
}

class _BerandaTabState extends State<BerandaTab> with WidgetsBindingObserver {
  List<Sesi>? _sesi;
  String? _galat;
  bool _muat = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    penandaSegar.addListener(_ambil);
    _ambil();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    penandaSegar.removeListener(_ambil);
    super.dispose();
  }

  /// Status sesi (dibuka/ditutup) berubah seiring waktu: muat ulang saat aplikasi kembali ke depan.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted && !_muat) _ambil();
  }

  Future<void> _ambil() async {
    if (!mounted) return;
    setState(() {
      _muat = true;
      _galat = null;
    });
    try {
      final r = await ApiClient.get('sesi.php');
      if (r.ok) {
        _sesi = (r.body['sesi'] as List? ?? const []).map((e) => Sesi.fromJson(e as Map<String, dynamic>)).toList();
      } else if (r.code != 401) {
        _galat = r.pesan.isNotEmpty ? r.pesan : 'Gagal memuat sesi (${r.status}).';
      }
      Session.instance.segarkanProfil().catchError((_) {});
    } on ApiException catch (e) {
      _galat = e.pesan;
    } catch (_) {
      _galat = 'Data sesi dari server tidak dapat dibaca. Coba lagi.';
    }
    if (mounted) setState(() => _muat = false);
  }

  Future<void> _absen(Sesi s) async {
    final berhasil = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => ScanScreen(sesi: s)));
    if (berhasil == true) penandaSegar.value++;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(listenable: Session.instance, builder: (context, _) => _isi(context));
  }

  Widget _isi(BuildContext context) {
    final p = Session.instance.profil;
    if (p == null) return SizedBox.shrink();
    final hari = DateFormat('EEEE, d MMMM y', 'id_ID').format(DateTime.now());
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _ambil,
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 120), // ruang untuk tombol kamera di tengah bawah
          physics: AlwaysScrollableScrollPhysics(),
          children: [
            Row(children: [
              Image.asset('assets/images/logo.png', width: 44, height: 44),
              SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Halo, ${p.nama}', maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: context.teks)),
                  Text('${p.nim}${p.kelas.isNotEmpty ? ' · ${p.kelas}' : ''}', style: TextStyle(color: context.redup)),
                ]),
              ),
            ]),
            SizedBox(height: 20),
            Text(hari, style: TextStyle(color: context.redup)),
            SizedBox(height: 4),
            Text('Sesi presensi hari ini', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            SizedBox(height: 12),
            if (p.perluDaftarWajah) BannerDaftarWajah(onDaftar: () async {
              if (await bukaDaftarWajah(context) && mounted) setState(() {});
            }),
            if (_muat && _sesi == null)
              Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
            else if (_galat != null)
              Column(children: [
                PesanKosong(Icons.cloud_off, _galat!),
                OutlinedButton(onPressed: _ambil, child: Text('Coba lagi')),
              ])
            else if (_sesi == null || _sesi!.isEmpty)
              PesanKosong(Icons.event_busy, 'Tidak ada sesi presensi untuk Anda hari ini.')
            else
              ..._sesi!.map((s) => Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: KartuSesi(sesi: s, wajahTerdaftar: !p.perluDaftarWajah, onAbsen: () => _absen(s)),
                  )),
          ],
        ),
      ),
    );
  }
}
