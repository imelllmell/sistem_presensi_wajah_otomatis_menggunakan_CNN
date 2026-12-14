import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../api.dart';
import '../models.dart';
import '../repo.dart';
import '../theme.dart';
import '../widgets.dart';

class RiwayatTab extends StatefulWidget {
  const RiwayatTab({super.key});

  @override
  State<RiwayatTab> createState() => _RiwayatTabState();
}

class _RiwayatTabState extends State<RiwayatTab> {
  DateTime _bulan = DateTime(DateTime.now().year, DateTime.now().month);
  List<RiwayatItem>? _data;
  int _hadir = 0, _telat = 0, _manual = 0, _alpa = 0;
  String? _galat;
  bool _muat = true;
  int _permintaan = 0; // mencegah respons lama menimpa bulan yang baru dipilih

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
    if (!mounted) return;
    final no = ++_permintaan;
    setState(() {
      _muat = true;
      _galat = null;
    });
    try {
      final r = await ApiClient.get('riwayat.php', query: {'bulan': DateFormat('yyyy-MM').format(_bulan)});
      if (no != _permintaan) return;
      if (r.ok) {
        _data = (r.body['data'] as List? ?? const []).map((e) => RiwayatItem.fromJson(e as Map<String, dynamic>)).toList();
        final rs = (r.body['ringkasan'] as Map<String, dynamic>?) ?? const <String, dynamic>{};
        _hadir = (rs['hadir'] as num?)?.toInt() ?? 0;
        _telat = (rs['terlambat'] as num?)?.toInt() ?? 0;
        _manual = (rs['manual'] as num?)?.toInt() ?? 0;
        _alpa = (rs['alpa'] as num?)?.toInt() ?? 0;
      } else if (r.code != 401) {
        _galat = r.pesan.isNotEmpty ? r.pesan : 'Gagal memuat riwayat.';
      }
    } on ApiException catch (e) {
      if (no != _permintaan) return;
      _galat = e.pesan;
    } catch (_) {
      if (no != _permintaan) return;
      _galat = 'Data riwayat dari server tidak dapat dibaca. Coba lagi.';
    }
    if (mounted) setState(() => _muat = false);
  }

  void _geser(int d) {
    final sekarang = DateTime(DateTime.now().year, DateTime.now().month);
    final baru = DateTime(_bulan.year, _bulan.month + d);
    if (baru.isAfter(sekarang)) return;
    _bulan = baru;
    _data = null;
    _ambil();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _ambil,
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 120), // ruang untuk tombol kamera di tengah bawah
          physics: AlwaysScrollableScrollPhysics(),
          children: [
            Text('Riwayat presensi', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              IconButton(onPressed: () => _geser(-1), icon: Icon(Icons.chevron_left)),
              Text(DateFormat('MMMM y', 'id_ID').format(_bulan), style: TextStyle(fontWeight: FontWeight.w600)),
              IconButton(onPressed: () => _geser(1), icon: Icon(Icons.chevron_right)),
            ]),
            if (_data != null) ...[
              Row(children: [
                Expanded(child: _ringkas('Hadir', _hadir, Warna.hijau)),
                SizedBox(width: 12),
                Expanded(child: _ringkas('Telat', _telat, Warna.oranye)),
                SizedBox(width: 12),
                Expanded(child: _ringkas('Manual', _manual, Warna.netral)),
                SizedBox(width: 12),
                Expanded(child: _ringkas('Alpa', _alpa, Warna.merah)),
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
            else if (_data == null || _data!.isEmpty)
              PesanKosong(Icons.event_note, 'Belum ada presensi pada bulan ini.')
            else
              ..._data!.map((r) => Padding(padding: EdgeInsets.only(bottom: 10), child: _kartu(r))),
          ],
        ),
      ),
    );
  }

  Widget _kartu(RiwayatItem r) {
    final manual = r.status == 'manual';
    final telat = r.status == 'terlambat';
    final alpa = r.alpa;
    final sub = [
      if (r.pertemuanKe != null) 'Pertemuan ke-${r.pertemuanKe}',
      if (r.matakuliah.isNotEmpty && r.sesi.isNotEmpty) r.sesi,
    ].join(' · ');
    return KartuPutih(
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(r.judul, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
          Lencana(alpa ? 'Alpa' : (telat ? 'Terlambat' : (manual ? 'Manual' : 'Hadir')), alpa ? Warna.merah : ((telat || manual) ? Warna.oranye : Warna.hijau)),
        ]),
        if (sub.isNotEmpty) Text(sub, style: TextStyle(color: context.redup, fontSize: 13)),
        SizedBox(height: 8),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.schedule, size: 16, color: context.redup),
          SizedBox(width: 6),
          Expanded(
            child: Text(DateFormat('EEEE, d MMM y · HH:mm', 'id_ID').format(r.waktu.toLocal()),
                style: TextStyle(color: context.teks, fontSize: 13)),
          ),
        ]),
        SizedBox(height: 4),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.location_on_outlined, size: 16, color: context.redup),
          SizedBox(width: 6),
          Expanded(
            child: Text(
              r.lokasi == null ? 'Lokasi tidak tercatat' : r.lokasi!.teks,
              style: TextStyle(color: r.lokasi == null ? context.redup : context.teks, fontSize: 13),
            ),
          ),
        ]),
        if (r.lokasi != null && r.lokasi!.alamat != null && r.lokasi!.alamat!.isNotEmpty)
          Padding(
            padding: EdgeInsets.only(left: 22, top: 2),
            child: Text(r.lokasi!.koordinat, style: TextStyle(color: context.redup, fontSize: 12)),
          ),
      ]),
    );
  }

  Widget _ringkas(String label, int n, Color warna) => KartuPutih(
        child: Column(children: [
          Text('$n', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: warna)),
          Text(label, style: TextStyle(color: context.redup)),
        ]),
      );
}
