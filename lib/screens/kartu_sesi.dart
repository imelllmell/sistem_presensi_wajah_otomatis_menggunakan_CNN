import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

/// Kartu satu sesi presensi (dipakai di Beranda dan tab Presensi).
class KartuSesi extends StatefulWidget {
  final Sesi sesi;
  final bool wajahTerdaftar;
  final VoidCallback onAbsen;
  const KartuSesi({super.key, required this.sesi, required this.wajahTerdaftar, required this.onAbsen});

  @override
  State<KartuSesi> createState() => _KartuSesiState();
}

class _KartuSesiState extends State<KartuSesi> {
  Timer? _timer;
  DateTime _t0 = DateTime.now();

  @override
  void initState() {
    super.initState();
    _mulaiTimer();
  }

  @override
  void didUpdateWidget(KartuSesi old) {
    super.didUpdateWidget(old);
    if (old.sesi != widget.sesi) {
      _t0 = DateTime.now(); // data baru dari server: hitung ulang
      if (_timer == null) _mulaiTimer();
    }
  }

  void _mulaiTimer() {
    if (widget.sesi.sisaDetik == null && widget.sesi.mulaiDalamDetik == null) return;
    _timer = Timer.periodic(Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  static String _hms(int d) {
    final h = d ~/ 3600, m = (d % 3600) ~/ 60, s = d % 60;
    String dua(int x) => x.toString().padLeft(2, '0');
    return '${dua(h)}:${dua(m)}:${dua(s)}';
  }

  @override
  Widget build(BuildContext context) {
    final sesi = widget.sesi;
    final wajahTerdaftar = widget.wajahTerdaftar;
    final onAbsen = widget.onAbsen;
    final lewat = DateTime.now().difference(_t0).inSeconds;
    final int? sisa = sesi.sisaDetik == null ? null : max(0, sesi.sisaDetik! - lewat);
    final int? mulai = sesi.mulaiDalamDetik == null ? null : max(0, sesi.mulaiDalamDetik! - lewat);
    final s = sesi;
    late final String label;
    late final Color warna;
    if (s.sudahPresensi) {
      final telat = s.statusPresensi == 'terlambat';
      label = telat ? 'Hadir (terlambat)' : 'Sudah hadir';
      warna = telat ? Warna.oranye : Warna.hijau;
    } else if (s.alpa) {
      label = 'Alpa';
      warna = Warna.merah;
    } else {
      switch (s.status) {
        case 'berlangsung':
          label = 'Dibuka';
          warna = Warna.biru;
          break;
        case 'selesai':
          label = 'Ditutup';
          warna = Warna.netral;
          break;
        default:
          label = 'Belum mulai';
          warna = Warna.oranye;
      }
    }
    final subjudul = [
      if (s.pertemuanKe != null) 'Pertemuan ke-${s.pertemuanKe}',
      if (s.matakuliah.isNotEmpty && s.nama.isNotEmpty) s.nama,
    ].join(' · ');
    return KartuPutih(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(s.judul, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
          Lencana(label, warna),
        ]),
        if (subjudul.isNotEmpty) ...[
          SizedBox(height: 2),
          Text(subjudul, style: TextStyle(color: context.redup, fontSize: 13)),
        ],
        SizedBox(height: 6),
        Wrap(spacing: 12, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          if (s.tanggal.isNotEmpty)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.event, size: 16, color: context.redup),
              SizedBox(width: 4),
              Text(_tanggal(s.tanggal), style: TextStyle(color: context.redup)),
            ]),
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.schedule, size: 16, color: context.redup),
            SizedBox(width: 4),
            Text('${s.jamMulai} – ${s.jamSelesai}', style: TextStyle(color: context.redup)),
          ]),
          if (s.kelas.isNotEmpty)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.groups_outlined, size: 16, color: context.redup),
              SizedBox(width: 4),
              Text(s.kelas, style: TextStyle(color: context.redup)),
            ]),
        ]),
        if (s.wilayah != null) ...[
          SizedBox(height: 4),
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.place_outlined, size: 16, color: context.redup),
            SizedBox(width: 4),
            Flexible(child: Text('Absen di ${s.wilayah!.nama} (radius ${s.wilayah!.radiusM} m)', style: TextStyle(color: context.redup))),
          ]),
        ],
        if (sisa != null && !s.sudahPresensi) ...[
          SizedBox(height: 8),
          Row(children: [
            Icon(Icons.timer_outlined, size: 18, color: sisa <= 300 ? Warna.merah : Warna.hijau),
            SizedBox(width: 6),
            Text('Sisa waktu ${_hms(sisa)}',
                style: TextStyle(fontWeight: FontWeight.w700, color: sisa <= 300 ? Warna.merah : Warna.hijau)),
          ]),
        ],
        if (mulai != null) ...[
          SizedBox(height: 8),
          Row(children: [
            Icon(Icons.hourglass_bottom, size: 18, color: context.redup),
            SizedBox(width: 6),
            Text('Dibuka dalam ${_hms(mulai)}', style: TextStyle(color: context.redup)),
          ]),
        ],
        if (s.terkunci && s.pesanTerkunci != null) ...[
          SizedBox(height: 8),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.lock_outline, size: 18, color: Warna.oranye),
            SizedBox(width: 6),
            Expanded(child: Text(s.pesanTerkunci!, style: TextStyle(color: Warna.oranye))),
          ]),
        ],
        if (s.sudahPresensi && s.waktuPresensi != null) ...[
          SizedBox(height: 6),
          Text('Tercatat pukul ${DateFormat('HH:mm').format(s.waktuPresensi!.toLocal())}',
              style: TextStyle(color: Warna.hijau)),
        ],
        if (s.bisaAbsen) ...[
          SizedBox(height: 14),
          FilledButton.icon(
            onPressed: wajahTerdaftar ? onAbsen : null,
            icon: Icon(Icons.face_retouching_natural),
            label: Text('Absen dengan wajah'),
          ),
        ],
      ]),
    );
  }

  static String _tanggal(String t) {
    final d = DateTime.tryParse(t);
    return d == null ? t : DateFormat('EEE, d MMM', 'id_ID').format(d);
  }
}
