import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../api.dart';
import '../config.dart';
import '../models.dart';
import '../pdf_rekap.dart';
import '../repo.dart';
import '../theme.dart';
import '../widgets.dart';

enum _Saring { semua, sudah, belum }

/// Rekap kehadiran per mata kuliah: sudah / belum absen dan progres menuju minimal pertemuan (16).
class RekapTab extends StatefulWidget {
  const RekapTab({super.key});

  @override
  State<RekapTab> createState() => _RekapTabState();
}

class _RekapTabState extends State<RekapTab> {
  List<MataKuliah>? _data;
  String? _galat;
  bool _muat = true;
  _Saring _saring = _Saring.semua;
  final Set<int> _mengunduh = {};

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
      final d = await ambilMatakuliah();
      if (mounted) _data = d;
    } on ApiException catch (e) {
      _galat = e.pesan;
    }
    if (mounted) setState(() => _muat = false);
  }

  Future<void> _unduh(MataKuliah m) async {
    setState(() => _mengunduh.add(m.id));
    try {
      final rekap = await ambilRekapDetail(m.id);
      await PdfRekap.bagikan(rekap);
    } on ApiException catch (e) {
      if (mounted) tampilSnack(context, e.pesan, galat: true);
    } catch (_) {
      if (mounted) tampilSnack(context, 'Gagal membuat berkas PDF. Coba lagi.', galat: true);
    }
    if (mounted) setState(() => _mengunduh.remove(m.id));
  }

  @override
  Widget build(BuildContext context) {
    final semua = _data ?? <MataKuliah>[];
    final sudah = semua.where((m) => m.sudahAbsen).toList();
    final belum = semua.where((m) => !m.sudahAbsen).toList();
    final memenuhi = semua.where((m) => m.memenuhi).length;
    final tampil = switch (_saring) {
      _Saring.semua => semua,
      _Saring.sudah => sudah,
      _Saring.belum => belum,
    };

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _ambil,
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 120), // ruang untuk tombol kamera di tengah bawah
          physics: AlwaysScrollableScrollPhysics(),
          children: [
            Text('Rekap kehadiran', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            SizedBox(height: 4),
            Text('Minimal kehadiran tiap mata kuliah: $kMinimalPertemuan pertemuan.', style: TextStyle(color: context.redup)),
            SizedBox(height: 14),
            if (_data != null && _galat == null) ...[
              Row(children: [
                Expanded(child: _ringkas('Sudah absen', sudah.length, Warna.hijau)),
                SizedBox(width: 10),
                Expanded(child: _ringkas('Belum absen', belum.length, Warna.oranye)),
                SizedBox(width: 10),
                Expanded(child: _ringkas('Memenuhi', memenuhi, Warna.biru)),
              ]),
              SizedBox(height: 14),
              Wrap(spacing: 8, children: [
                _chip('Semua (${semua.length})', _Saring.semua),
                _chip('Sudah (${sudah.length})', _Saring.sudah),
                _chip('Belum (${belum.length})', _Saring.belum),
              ]),
              SizedBox(height: 12),
            ],
            if (_muat && _data == null)
              Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
            else if (_galat != null)
              Column(children: [
                PesanKosong(Icons.cloud_off, _galat!),
                OutlinedButton(onPressed: _ambil, child: Text('Coba lagi')),
              ])
            else if (tampil.isEmpty)
              PesanKosong(Icons.menu_book_outlined, semua.isEmpty ? 'Belum ada mata kuliah.' : 'Tidak ada mata kuliah pada kategori ini.')
            else
              ...tampil.map((m) => Padding(padding: EdgeInsets.only(bottom: 10), child: _kartu(m))),
          ],
        ),
      ),
    );
  }

  Widget _chip(String label, _Saring s) => ChoiceChip(
        label: Text(label),
        selected: _saring == s,
        onSelected: (_) => setState(() => _saring = s),
      );

  Widget _ringkas(String label, int n, Color warna) => KartuPutih(
        padding: EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        child: Column(children: [
          Text('$n', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: warna)),
          Text(label, textAlign: TextAlign.center, style: TextStyle(color: context.redup, fontSize: 12)),
        ]),
      );

  Widget _kartu(MataKuliah m) {
    final Color warna = m.memenuhi ? Warna.hijau : (m.sudahAbsen ? Warna.biru : Warna.oranye);
    final String status = m.memenuhi ? 'Memenuhi' : (m.sudahAbsen ? 'Sudah absen' : 'Belum absen');
    return KartuPutih(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(m.nama, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
          Lencana(status, warna),
        ]),
        if (m.kode.isNotEmpty || m.dosen.isNotEmpty) ...[
          SizedBox(height: 2),
          Text([if (m.kode.isNotEmpty) m.kode, if (m.dosen.isNotEmpty) m.dosen].join(' · '),
              style: TextStyle(color: context.redup, fontSize: 13)),
        ],
        SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(value: m.progres, minHeight: 10, color: warna, backgroundColor: warna.withAlpha(35)),
        ),
        SizedBox(height: 6),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('${m.hadir} dari ${m.minimal} pertemuan', style: TextStyle(fontWeight: FontWeight.w600)),
          Text(m.memenuhi ? 'Target tercapai' : 'Kurang ${m.kurang}x', style: TextStyle(color: warna, fontWeight: FontWeight.w600)),
        ]),
        SizedBox(height: 6),
        Row(children: [
          Icon(m.sudahAbsenHariIni ? Icons.check_circle : Icons.radio_button_unchecked,
              size: 16, color: m.sudahAbsenHariIni ? Warna.hijau : context.redup),
          SizedBox(width: 6),
          Text(m.sudahAbsenHariIni ? 'Sudah absen hari ini' : 'Belum absen hari ini',
              style: TextStyle(color: context.redup, fontSize: 13)),
        ]),
        if (m.alpa > 0) ...[
          SizedBox(height: 2),
          Row(children: [
            Icon(Icons.cancel_outlined, size: 16, color: Warna.merah),
            SizedBox(width: 6),
            Text('Alpa: ${m.alpa}x', style: TextStyle(color: Warna.merah, fontSize: 13, fontWeight: FontWeight.w600)),
          ]),
        ],
        if (m.terakhirAbsen != null) ...[
          SizedBox(height: 2),
          Text('Absen terakhir: ${DateFormat('EEE, d MMM y · HH:mm', 'id_ID').format(m.terakhirAbsen!.toLocal())}',
              style: TextStyle(color: context.redup, fontSize: 13)),
        ],
        SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: (m.bisaUnduh && !_mengunduh.contains(m.id)) ? () => _unduh(m) : null,
          icon: _mengunduh.contains(m.id)
              ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : Icon(Icons.download_outlined),
          label: Text('Unduh absensi (PDF)'),
        ),
        if (!m.bisaUnduh)
          Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text(
              'Tersedia setelah pertemuan ke-${m.minUnduh} (sekarang baru ${m.pertemuanTerlaksana} pertemuan).',
              style: TextStyle(color: context.redup, fontSize: 12),
            ),
          ),
      ]),
    );
  }
}
