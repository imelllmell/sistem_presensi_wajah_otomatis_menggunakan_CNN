import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';
import '../widgets.dart';
import '../tema_controller.dart';
import 'data_diri.dart';
import 'scan.dart';
import 'server_settings.dart';

class ProfilTab extends StatelessWidget {
  const ProfilTab({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(listenable: Session.instance, builder: (context, _) => _isi(context));
  }

  Widget _isi(BuildContext context) {
    final p = Session.instance.profil;
    if (p == null) return SizedBox.shrink();
    return SafeArea(
      child: ListView(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 120), // ruang untuk tombol kamera di tengah bawah
        children: [
          Text('Profil', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          SizedBox(height: 16),
          KartuPutih(
            child: Column(children: [
              CircleAvatar(radius: 32, backgroundColor: Warna.biru, child: Icon(Icons.person, size: 36, color: Colors.white)),
              SizedBox(height: 12),
              Text(p.nama, textAlign: TextAlign.center, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              SizedBox(height: 4),
              Text('NIM ${p.nim}${p.kelas.isNotEmpty ? ' · ${p.kelas}' : ''}', style: TextStyle(color: context.redup)),
              SizedBox(height: 10),
              Lencana(p.wajahTerdaftar ? 'Wajah terdaftar (${p.jumlahFoto} foto)' : 'Wajah belum terdaftar',
                  p.wajahTerdaftar ? Warna.hijau : Warna.oranye),
              if (!p.wajahTerdaftar) ...[
                SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    if (await bukaDaftarWajah(context) && context.mounted) tampilSnack(context, 'Wajah berhasil didaftarkan.');
                  },
                  icon: Icon(Icons.face_retouching_natural),
                  label: Text('Daftarkan wajah'),
                ),
              ] else ...[
                SizedBox(height: 6),
                Text('Untuk mengganti foto wajah, minta admin mereset data wajah Anda.', textAlign: TextAlign.center, style: TextStyle(color: context.redup, fontSize: 12)),
              ],
            ]),
          ),
          SizedBox(height: 16),
          _menu(context, Icons.edit_outlined, 'Ubah data diri', () {
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => DataDiriScreen(mode: ModeDataDiri.ubah)));
          }),
          _menu(context, Icons.lock_reset, 'Ubah password', () => _ubahPassword(context)),
          _menu(context, Icons.brightness_6_outlined, 'Tampilan (terang / gelap)', () => tampilPilihTema(context)),
          _menu(context, Icons.dns_outlined, 'Alamat server', () {
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => ServerSettingsScreen()));
          }),
          _menu(context, Icons.logout, 'Keluar', () async {
            final ya = await showDialog<bool>(
              context: context,
              builder: (c) => AlertDialog(
                title: Text('Keluar?'),
                content: Text('Anda harus login lagi untuk absen.'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(c, false), child: Text('Batal')),
                  TextButton(onPressed: () => Navigator.pop(c, true), child: Text('Keluar')),
                ],
              ),
            );
            if (ya == true) await Session.instance.keluar();
          }, warna: Warna.merah),
        ],
      ),
    );
  }

  Widget _menu(BuildContext c, IconData i, String t, VoidCallback f, {Color? warna}) {
    final w = warna ?? c.teks;
    return Padding(
      padding: EdgeInsets.only(bottom: 10),
      child: Material(
        color: c.kartu,
        borderRadius: BorderRadius.circular(14),
        child: ListTile(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: c.garis)),
          leading: Icon(i, color: w),
          title: Text(t, style: TextStyle(color: w, fontWeight: FontWeight.w600)),
          trailing: Icon(Icons.chevron_right, color: c.redup),
          onTap: f,
        ),
      ),
    );
  }

  Future<void> _ubahPassword(BuildContext context) async {
    final lama = TextEditingController();
    final baru = TextEditingController();
    String? galat;
    bool proses = false;
    await showDialog<void>(
      context: context,
      builder: (c) => StatefulBuilder(builder: (c, setS) {
        return AlertDialog(
          title: Text('Ubah password'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: lama, obscureText: true, decoration: InputDecoration(labelText: 'Password lama')),
            SizedBox(height: 12),
            TextField(controller: baru, obscureText: true, decoration: InputDecoration(labelText: 'Password baru')),
            if (galat != null) Padding(padding: EdgeInsets.only(top: 10), child: Text(galat!, style: TextStyle(color: Warna.merah))),
          ]),
          actions: [
            TextButton(onPressed: proses ? null : () => Navigator.pop(c), child: Text('Batal')),
            TextButton(
              onPressed: proses
                  ? null
                  : () async {
                      if (lama.text.isEmpty || baru.text.length < 6) {
                        setS(() => galat = lama.text.isEmpty ? 'Password lama wajib diisi.' : 'Password baru minimal 6 karakter.');
                        return;
                      }
                      setS(() {
                        proses = true;
                        galat = null;
                      });
                      try {
                        final r = await ApiClient.postJson('password.php', {'lama': lama.text, 'baru': baru.text});
                        if (r.ok) {
                          if (c.mounted) Navigator.pop(c);
                          if (context.mounted) tampilSnack(context, 'Password berhasil diubah.');
                          return;
                        }
                        galat = r.pesan.isNotEmpty ? r.pesan : 'Gagal mengubah password.';
                      } on ApiException catch (e) {
                        galat = e.pesan;
                      }
                      setS(() => proses = false);
                    },
              child: Text('Simpan'),
            ),
          ],
        );
      }),
    );
    lama.dispose();
    baru.dispose();
  }
}
