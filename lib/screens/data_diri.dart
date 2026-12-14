import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../theme.dart';
import '../validator.dart';
import '../widgets.dart';
import 'daftar_terkirim.dart';
import 'scan.dart';

/// Form data diri (nama, NIM, kelas) yang disimpan ke website admin.
///  - [mode] daftar : akun baru (NIM + password ikut diisi), setelah berhasil langsung masuk.
///  - [mode] ubah   : mahasiswa yang sudah login mengubah nama & kelas (NIM terkunci).
enum ModeDataDiri { daftar, ubah }

class DataDiriScreen extends StatefulWidget {
  final ModeDataDiri mode;
  const DataDiriScreen({super.key, required this.mode});

  @override
  State<DataDiriScreen> createState() => _DataDiriScreenState();
}

class _DataDiriScreenState extends State<DataDiriScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _nama;
  late final TextEditingController _nim;
  late final TextEditingController _kelas;
  final _email = TextEditingController();
  Map<String, String> _galatServer = {};
  final _pw = TextEditingController();
  final _pw2 = TextEditingController();
  bool _sembunyi = true;
  bool _proses = false;
  String? _galat;

  bool get _daftar => widget.mode == ModeDataDiri.daftar;

  @override
  void initState() {
    super.initState();
    final p = _daftar ? null : Session.instance.profil;
    _nama = TextEditingController(text: p?.nama ?? '');
    _nim = TextEditingController(text: p?.nim ?? '');
    _kelas = TextEditingController(text: p?.kelas ?? '');
  }

  @override
  void dispose() {
    _nama.dispose();
    _nim.dispose();
    _kelas.dispose();
    _email.dispose();
    _pw.dispose();
    _pw2.dispose();
    super.dispose();
  }

  void _hapusGalat(String kolom) {
    if (_galatServer.containsKey(kolom)) setState(() => _galatServer = Map.of(_galatServer)..remove(kolom));
  }

  Future<void> _simpan() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _proses = true;
      _galat = null;
      _galatServer = {};
    });
    try {
      if (_daftar) {
        final email = _email.text.trim();
        // 1) Server memeriksa isian lebih dulu (NIM/email dobel, kelas, format) sebelum kamera dibuka
        final perluFoto = await Session.instance
            .cekDaftar(nim: _nim.text, nama: _nama.text, kelas: _kelas.text, email: email, password: _pw.text);
        if (!mounted) return;
        if (perluFoto) {
          // 2) Kamera: foto wajah dikirim bersama data diri ke server (api/mhs/daftar.php)
          final terkirim = await Navigator.of(context).push<bool>(MaterialPageRoute(
            builder: (_) => ScanScreen(daftarWajah: true, dataDaftar: {
              'nim': _nim.text.trim(),
              'nama': _nama.text.trim(),
              'kelas': _kelas.text.trim(),
              'email': email,
              'password': _pw.text,
            }),
          ));
          if (!mounted) return;
          if (terkirim == true) _selesaiDaftar(email);
          return;
        }
        final hasil = await Session.instance
            .daftar(nim: _nim.text, nama: _nama.text, kelas: _kelas.text, email: email, password: _pw.text);
        if (!mounted) return;
        if (hasil == HasilDaftar.langsungMasuk) {
          Navigator.of(context).popUntil((r) => r.isFirst);
        } else {
          _selesaiDaftar(email);
        }
      } else {
        await Session.instance.ubahDataDiri(nama: _nama.text, kelas: _kelas.text);
        if (!mounted) return;
        Navigator.of(context).pop();
        tampilSnack(context, 'Data diri tersimpan.');
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _galatServer = e.galat;
          // pesan umum hanya ditampilkan bila tidak ada galat per kolom
          _galat = e.galat.isEmpty ? e.pesan : null;
        });
      }
    } finally {
      if (mounted) setState(() => _proses = false);
    }
  }

  /// Setelah pendaftaran terkirim: bila akun langsung aktif (persetujuan dimatikan) kembali ke beranda,
  /// bila tidak tampilkan layar "menunggu persetujuan".
  void _selesaiDaftar(String email) {
    if (Session.instance.login) {
      Navigator.of(context).popUntil((r) => r.isFirst);
    } else {
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => DaftarTerkirimScreen(email: email)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_daftar ? 'Daftar akun' : 'Data diri')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(20),
          child: Form(
            key: _form,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(
                _daftar
                    ? 'Isi data diri Anda. Admin akan memeriksanya, lalu hasilnya dikirim ke email Anda.'
                    : 'Perbarui nama dan kelas Anda. Perubahan langsung tersimpan di website admin.',
                style: TextStyle(color: context.redup),
              ),
              SizedBox(height: 20),
              TextFormField(
                controller: _nama,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                onChanged: (_) => _hapusGalat('nama'),
                decoration: InputDecoration(
                    labelText: 'Nama lengkap', prefixIcon: Icon(Icons.person_outline), errorText: _galatServer['nama']),
                validator: Validator.nama,
              ),
              SizedBox(height: 14),
              TextFormField(
                controller: _nim,
                enabled: _daftar,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                textInputAction: TextInputAction.next,
                onChanged: (_) => _hapusGalat('nim'),
                decoration: InputDecoration(
                  labelText: 'NIM',
                  prefixIcon: Icon(Icons.badge_outlined),
                  helperText: _daftar ? null : 'NIM tidak dapat diubah dari aplikasi. Hubungi admin bila salah.',
                  errorText: _galatServer['nim'],
                ),
                validator: Validator.nim,
              ),
              SizedBox(height: 14),
              TextFormField(
                controller: _kelas,
                textCapitalization: TextCapitalization.characters,
                textInputAction: _daftar ? TextInputAction.next : TextInputAction.done,
                onChanged: (_) => _hapusGalat('kelas'),
                decoration: InputDecoration(
                  labelText: 'Kelas',
                  hintText: 'contoh: IK24-A',
                  prefixIcon: Icon(Icons.groups_outlined),
                  errorText: _galatServer['kelas'],
                ),
                validator: Validator.kelas,
              ),
              if (_daftar) ...[
                SizedBox(height: 14),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => _hapusGalat('email'),
                  decoration: InputDecoration(
                    labelText: 'Email aktif',
                    hintText: 'nama@kampus.ac.id',
                    prefixIcon: Icon(Icons.email_outlined),
                    helperText: 'Hasil pendaftaran dikirim ke email ini.',
                    errorText: _galatServer['email'],
                  ),
                  validator: Validator.email,
                ),
              ],
              if (_daftar) ...[
                SizedBox(height: 14),
                TextFormField(
                  controller: _pw,
                  obscureText: _sembunyi,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => _hapusGalat('password'),
                  decoration: InputDecoration(
                    labelText: 'Password (min. 8, huruf + angka)',
                    errorText: _galatServer['password'],
                    prefixIcon: Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(_sembunyi ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                      onPressed: () => setState(() => _sembunyi = !_sembunyi),
                    ),
                  ),
                  validator: (v) => Validator.password(v, nim: _nim.text, email: _email.text),
                ),
                SizedBox(height: 14),
                TextFormField(
                  controller: _pw2,
                  obscureText: _sembunyi,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _simpan(),
                  decoration: InputDecoration(labelText: 'Ulangi password', prefixIcon: Icon(Icons.lock_outline)),
                  validator: (v) => Validator.ulangiPassword(v, _pw.text),
                ),
              ],
              if (_galat != null) ...[
                SizedBox(height: 14),
                Container(
                  padding: EdgeInsets.all(12),
                  decoration: BoxDecoration(color: Warna.merah.withAlpha(25), borderRadius: BorderRadius.circular(10)),
                  child: Text(_galat!, style: TextStyle(color: Warna.merah)),
                ),
              ],
              SizedBox(height: 24),
              FilledButton(
                onPressed: _proses ? null : _simpan,
                child: _proses
                    ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                    : Text(_daftar ? 'Daftar' : 'Simpan', style: TextStyle(fontSize: 16)),
              ),
              if (_daftar) ...[
                SizedBox(height: 12),
                Text(
                  'Setelah menekan Daftar, kamera terbuka untuk memotret wajah Anda. Admin memeriksa data dan foto, lalu hasilnya dikirim ke email.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: context.redup, fontSize: 12),
                ),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}
