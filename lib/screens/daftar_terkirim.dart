import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets.dart';

/// Ditampilkan setelah pendaftaran terkirim: akun baru aktif setelah admin menyetujui,
/// dan hasilnya (disetujui / ditolak) dikirim ke email pendaftar.
class DaftarTerkirimScreen extends StatelessWidget {
  final String email;
  const DaftarTerkirimScreen({super.key, required this.email});

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).popUntil((r) => r.isFirst);
      },
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Icon(Icons.mark_email_read_outlined, size: 84, color: Warna.hijau),
                  const SizedBox(height: 18),
                  Text('Pendaftaran terkirim',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: context.teks)),
                  const SizedBox(height: 10),
                  Text('Admin akan memeriksa data Anda. Hasilnya (disetujui atau ditolak) dikirim ke:',
                      textAlign: TextAlign.center, style: TextStyle(color: context.redup)),
                  const SizedBox(height: 10),
                  KartuPutih(
                    child: Text(email,
                        textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w600, color: context.teks)),
                  ),
                  const SizedBox(height: 14),
                  Text('Anda baru bisa masuk setelah pendaftaran disetujui. Periksa juga folder spam.',
                      textAlign: TextAlign.center, style: TextStyle(color: context.redup, fontSize: 12)),
                  const SizedBox(height: 26),
                  FilledButton(
                    onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
                    child: const Text('Kembali ke halaman masuk', style: TextStyle(fontSize: 16)),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
