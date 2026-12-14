import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';

/// Tampilan hasil pengiriman presensi (dipakai di dalam layar scan).
class HasilView extends StatelessWidget {
  final ApiResult? hasil;
  final String? galatJaringan;
  final String judulGalat;
  final String matakuliah;
  final LokasiAbsen? lokasi; // lokasi yang dikirim dari HP
  final DateTime? waktuKirim; // waktu HP saat mengirim (cadangan bila server tidak mengirim waktu)
  final VoidCallback onSelesai;
  final VoidCallback onUlang;

  const HasilView({
    super.key,
    this.hasil,
    this.galatJaringan,
    this.judulGalat = 'Gagal mengirim',
    this.matakuliah = '',
    this.lokasi,
    this.waktuKirim,
    required this.onSelesai,
    required this.onUlang,
  });

  bool get berhasil => hasil != null && (hasil!.status == 'hadir' || hasil!.status == 'terlambat' || hasil!.status == 'sudah_presensi');

  @override
  Widget build(BuildContext context) {
    final (IconData ikon, Color warna, String judul, String isi) = _tafsir();
    final b = hasil?.body ?? <String, dynamic>{};
    final waktu = DateTime.tryParse((b['waktu'] ?? '').toString()) ?? waktuKirim;
    final lok = LokasiAbsen.dariJson(b['lokasi']) ?? lokasi;
    final namaMk = (b['matakuliah'] ?? matakuliah).toString();
    final conf = (b['confidence'] as num?)?.toDouble();

    return Container(
      color: context.kartu,
      width: double.infinity,
      padding: EdgeInsets.all(24),
      child: SafeArea(
        child: Column(children: [
          Spacer(),
          Container(
            width: 112,
            height: 112,
            decoration: BoxDecoration(color: warna.withAlpha(30), shape: BoxShape.circle),
            child: Icon(ikon, size: 64, color: warna),
          ),
          SizedBox(height: 24),
          Text(judul, textAlign: TextAlign.center, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: context.teks)),
          SizedBox(height: 10),
          Text(isi, textAlign: TextAlign.center, style: TextStyle(color: context.redup, height: 1.5)),
          if (berhasil) ...[
            SizedBox(height: 18),
            if (namaMk.isNotEmpty) Text(namaMk, textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            if (b['sesi'] != null) Text(b['sesi'].toString(), style: TextStyle(fontWeight: FontWeight.w600)),
            SizedBox(height: 10),
            if (waktu != null)
              _baris(context, Icons.schedule, DateFormat('EEEE, d MMMM y · HH:mm:ss', 'id_ID').format(waktu.toLocal())),
            if (lok != null) ...[
              _baris(context, Icons.location_on_outlined, lok.teks),
              if (lok.alamat != null && lok.alamat!.isNotEmpty)
                Text(lok.koordinat, style: TextStyle(color: context.redup, fontSize: 12)),
            ] else
              _baris(context, Icons.location_off_outlined, 'Lokasi tidak tercatat'),
            if (conf != null && berhasil)
              Text('Kemiripan wajah ${(conf * 100).toStringAsFixed(1)}%', style: TextStyle(color: context.redup)),
          ],
          Spacer(),
          if (berhasil)
            FilledButton(onPressed: onSelesai, child: Text('Selesai'))
          else ...[
            FilledButton(onPressed: onUlang, child: Text('Coba lagi')),
            SizedBox(height: 10),
            OutlinedButton(onPressed: onSelesai, child: Text('Kembali')),
          ],
        ]),
      ),
    );
  }

  Widget _baris(BuildContext context, IconData ikon, String teks) => Padding(
        padding: EdgeInsets.only(top: 4),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(ikon, size: 16, color: context.redup),
          SizedBox(width: 6),
          Flexible(child: Text(teks, textAlign: TextAlign.center, style: TextStyle(color: context.redup))),
        ]),
      );

  (IconData, Color, String, String) _tafsir() {
    if (galatJaringan != null) {
      return (Icons.wifi_off, Warna.merah, judulGalat, galatJaringan!);
    }
    final h = hasil!;
    switch (h.status) {
      case 'hadir':
        return (Icons.check_circle, Warna.hijau, 'Presensi berhasil', 'Wajah terverifikasi dan kehadiran Anda sudah tersimpan.');
      case 'terlambat':
        final mnt = (hasil!.body['terlambat_menit'] as num?)?.toInt() ?? 0;
        return (Icons.watch_later_outlined, Warna.oranye, 'Presensi tercatat terlambat',
            mnt > 0 ? 'Anda absen $mnt menit setelah batas tepat waktu.' : 'Anda absen melewati batas tepat waktu.');
      case 'sudah_presensi':
        return (Icons.info, Warna.biru, 'Sudah presensi', 'Anda sudah tercatat hadir pada sesi ini.');
      case 'tidak_dikenal':
        return (Icons.help_outline, Warna.oranye, 'Wajah belum dikenali',
            'Coba lagi di tempat yang lebih terang, hadap lurus ke kamera, dan lepas masker/topi/kacamata gelap.');
      case 'wajah_tidak_cocok':
        return (Icons.person_off, Warna.merah, 'Wajah tidak cocok', 'Wajah yang terdeteksi tidak sesuai dengan akun yang sedang login.');
      case 'tidak_ada_wajah':
        return (Icons.face_retouching_off, Warna.oranye, 'Wajah tidak terbaca', 'Server tidak menemukan wajah pada foto. Ulangi dengan pencahayaan lebih baik.');
      case 'spoof_terdeteksi':
        return (Icons.gpp_bad_outlined, Warna.merah, 'Wajah tidak terverifikasi asli',
            'Foto terindikasi bukan wajah asli. Gunakan kamera langsung, bukan foto atau layar.');
      case 'foto_wajah_tidak_ada':
        return (Icons.no_photography_outlined, Warna.oranye, 'Foto tidak terkirim', h.pesan);
      case 'sesi_belum_mulai':
        return (Icons.schedule, Warna.oranye, 'Sesi belum dibuka', h.pesan);
      case 'urutan_belum_terpenuhi':
        return (Icons.lock_outline, Warna.oranye, 'Pertemuan terkunci', h.pesan);
      case 'sesi_selesai':
        return (Icons.event_busy, Warna.netral, 'Sesi sudah ditutup', 'Waktu presensi untuk sesi ini telah berakhir.');
      case 'lokasi_palsu':
        return (Icons.wrong_location_outlined, Warna.merah, 'Lokasi tidak valid', h.pesan);
      case 'lokasi_di_luar_area':
        return (Icons.location_off_outlined, Warna.merah, 'Di luar area presensi', h.pesan);
      case 'lokasi_tidak_ada':
        return (Icons.location_disabled_outlined, Warna.oranye, 'Lokasi tidak diterima', h.pesan);
      case 'sesi_tidak_ditemukan':
        return (Icons.search_off, Warna.merah, 'Sesi tidak ditemukan', h.pesan);
      case 'wajah_belum_terdaftar':
        return (Icons.how_to_reg, Warna.oranye, 'Wajah belum terdaftar', h.pesan);
      case 'layanan_pengenalan_tidak_tersedia':
        return (Icons.cloud_off, Warna.merah, 'Layanan belum aktif', 'Server pengenalan wajah sedang tidak berjalan. Coba lagi sebentar atau hubungi admin.');
      default:
        return (Icons.error_outline, Warna.merah, 'Terjadi kesalahan', h.pesan.isNotEmpty ? h.pesan : 'Kode ${h.code}. Coba lagi nanti.');
    }
  }
}
