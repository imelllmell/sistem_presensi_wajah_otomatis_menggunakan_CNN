import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../repo.dart';
import '../theme.dart';
import '../widgets.dart';
import 'kartu_sesi.dart';
import 'scan.dart';

/// Langkah presensi: 1) pilih mata kuliah  2) pilih sesi yang dibuka  3) scan wajah (lokasi & waktu ikut tercatat).
class PresensiTab extends StatefulWidget {
  const PresensiTab({super.key});

  @override
  State<PresensiTab> createState() => _PresensiTabState();
}

class _PresensiTabState extends State<PresensiTab> {
  List<MataKuliah>? _mk;
  MataKuliah? _pilih;
  List<Sesi>? _sesi;
  String? _galat;
  String? _galatSesi;
  bool _muat = true;
  bool _muatSesi = false;

  @override
  void initState() {
    super.initState();
    penandaSegar.addListener(_ambil);
    _ambil();
  }

  @override
  void dispose() {
    penandaSegar.removeListener(_ambil);
    super.dispose();
  }

  Future<void> _ambil() async {
    setState(() {
      _muat = true;
      _galat = null;
    });
    try {
      final daftar = await ambilMatakuliah();
      if (!mounted) return;
      _mk = daftar;
      if (_pilih != null) {
        final lama = _pilih!.id;
        MataKuliah? baru;
        for (final m in daftar) {
          if (m.id == lama) baru = m;
        }
        _pilih = baru;
      }
    } on ApiException catch (e) {
      _galat = e.pesan;
    }
    if (mounted) setState(() => _muat = false);
    if (_pilih != null) _ambilSesi();
  }

  Future<void> _pilihMk(MataKuliah m) async {
    setState(() {
      _pilih = m;
      _sesi = null;
    });
    await _ambilSesi();
  }

  Future<void> _ambilSesi() async {
    final m = _pilih;
    if (m == null) return;
    setState(() {
      _muatSesi = true;
      _galatSesi = null;
    });
    try {
      final daftar = await ambilSesiMatakuliah(m.id);
      if (mounted && _pilih?.id == m.id) _sesi = daftar;
    } on ApiException catch (e) {
      if (mounted && _pilih?.id == m.id) _galatSesi = e.pesan;
    }
    if (mounted) setState(() => _muatSesi = false);
  }

  Future<void> _absen(Sesi s) async {
    final berhasil = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => ScanScreen(sesi: s, matakuliah: _pilih)),
    );
    if (berhasil == true) penandaSegar.value++;
  }

  @override
  Widget build(BuildContext context) {
    final wajah = !(Session.instance.profil?.perluDaftarWajah ?? true);
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _ambil,
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 120), // ruang untuk tombol kamera di tengah bawah
          physics: AlwaysScrollableScrollPhysics(),
          children: [
            Text('Presensi', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            SizedBox(height: 4),
            Text('Pilih mata kuliah, lalu pilih sesi yang sedang dibuka.', style: TextStyle(color: context.redup)),
            SizedBox(height: 16),
            if (!wajah) BannerDaftarWajah(onDaftar: () async {
              if (await bukaDaftarWajah(context) && mounted) setState(() {});
            }),
            _langkah(1, 'Pilih mata kuliah'),
            SizedBox(height: 8),
            if (_muat && _mk == null)
              Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))
            else if (_galat != null)
              Column(children: [
                PesanKosong(Icons.cloud_off, _galat!),
                OutlinedButton(onPressed: _ambil, child: Text('Coba lagi')),
              ])
            else if (_mk!.isEmpty)
              PesanKosong(Icons.menu_book_outlined, 'Belum ada mata kuliah untuk kelas Anda.')
            else
              ..._mk!.map((m) => Padding(padding: EdgeInsets.only(bottom: 10), child: _kartuMk(m))),
            if (_pilih != null) ...[
              SizedBox(height: 12),
              _langkah(2, 'Sesi ${_pilih!.nama}'),
              SizedBox(height: 8),
              if (_muatSesi && _sesi == null)
                Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
              else if (_galatSesi != null)
                Column(children: [
                  PesanKosong(Icons.cloud_off, _galatSesi!),
                  OutlinedButton(onPressed: _ambilSesi, child: Text('Coba lagi')),
                ])
              else if (_sesi == null || _sesi!.isEmpty)
                PesanKosong(Icons.event_busy, 'Belum ada sesi presensi untuk mata kuliah ini.')
              else
                ..._sesi!.map((s) => Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: KartuSesi(sesi: s, wajahTerdaftar: wajah, onAbsen: () => _absen(s)),
                    )),
            ],
          ],
        ),
      ),
    );
  }

  Widget _langkah(int n, String teks) => Row(children: [
        CircleAvatar(radius: 12, backgroundColor: Warna.biru, child: Text('$n', style: TextStyle(color: Colors.white, fontSize: 13))),
        SizedBox(width: 10),
        Expanded(child: Text(teks, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
      ]);

  Widget _kartuMk(MataKuliah m) {
    final dipilih = _pilih?.id == m.id;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => _pilihMk(m),
      child: Container(
        padding: EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: dipilih ? Warna.biru.withAlpha(24) : context.kartu,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: dipilih ? Warna.biru : context.garis, width: dipilih ? 2 : 1),
        ),
        child: Row(children: [
          Icon(dipilih ? Icons.radio_button_checked : Icons.radio_button_unchecked, color: dipilih ? Warna.biru : context.redup),
          SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(m.nama, style: TextStyle(fontWeight: FontWeight.w700)),
              SizedBox(height: 2),
              Text(
                [if (m.kode.isNotEmpty) m.kode, if (m.sks > 0) '${m.sks} SKS', if (m.dosen.isNotEmpty) m.dosen].join(' · '),
                style: TextStyle(color: context.redup, fontSize: 13),
              ),
            ]),
          ),
          SizedBox(width: 8),
          Text('${m.hadir}/${m.minimal}',
              style: TextStyle(fontWeight: FontWeight.w700, color: m.memenuhi ? Warna.hijau : Warna.oranye)),
        ]),
      ),
    );
  }
}
