import 'package:flutter/material.dart';

import 'theme.dart';

void tampilSnack(BuildContext context, String teks, {bool galat = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(teks),
      backgroundColor: galat ? Warna.merah : context.teks,
      behavior: SnackBarBehavior.floating,
    ));
}

class KartuPutih extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const KartuPutih({super.key, required this.child, this.padding = const EdgeInsets.all(16)});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: context.kartu,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.garis),
      ),
      child: child,
    );
  }
}

class Lencana extends StatelessWidget {
  final String teks;
  final Color warna;
  const Lencana(this.teks, this.warna, {super.key});

  @override
  Widget build(BuildContext context) {
    final teksWarna = context.gelap ? Color.lerp(warna, Colors.white, 0.35)! : warna;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: warna.withAlpha(40), borderRadius: BorderRadius.circular(20)),
      child: Text(teks, style: TextStyle(color: teksWarna, fontWeight: FontWeight.w600, fontSize: 12)),
    );
  }
}

class PesanKosong extends StatelessWidget {
  final IconData ikon;
  final String teks;
  const PesanKosong(this.ikon, this.teks, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(ikon, size: 48, color: context.redup),
          SizedBox(height: 12),
          Text(teks, textAlign: TextAlign.center, style: TextStyle(color: context.redup)),
        ],
      ),
    );
  }
}


/// Peringatan + tombol pendaftaran wajah. Tampil bila wajah wajib diverifikasi tetapi belum terdaftar.
class BannerDaftarWajah extends StatelessWidget {
  final VoidCallback onDaftar;
  const BannerDaftarWajah({super.key, required this.onDaftar});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: KartuPutih(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(children: [
            Icon(Icons.warning_amber_rounded, color: Warna.oranye),
            SizedBox(width: 10),
            Expanded(child: Text('Wajah Anda belum didaftarkan. Daftarkan sekali saja, lalu Anda bisa absen.')),
          ]),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(onPressed: onDaftar, icon: const Icon(Icons.face_retouching_natural), label: const Text('Daftarkan wajah')),
          ),
        ]),
      ),
    );
  }
}
