import 'package:flutter/material.dart';

import '../api.dart';
import '../jaringan.dart';
import '../theme.dart';
import '../tema_controller.dart';
import 'data_diri.dart';
import 'server_settings.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _nim = TextEditingController();
  final _pw = TextEditingController();
  bool _sembunyi = true;
  bool _proses = false;
  String? _galat;
  bool _galatJaringan = false;

  // Penyambungan server otomatis
  bool _mencari = false;
  bool? _terhubung; // null = belum dicek
  String? _alasanServer;
  String _progres = 'Menyambungkan ke server…';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _sambungkan());
  }

  Future<void> _sambungkan() async {
    if (_mencari) return;
    setState(() {
      _mencari = true;
      _progres = 'Menyambungkan ke server…';
    });
    HasilSambung h;
    try {
      h = await Jaringan.sambungkanOtomatis(progres: (a, b) {
        if (mounted) setState(() => _progres = 'Mencari server di Wi-Fi… ${a * 100 ~/ b}%');
      });
    } catch (_) {
      h = const HasilSambung(terhubung: false, alasan: 'tidak_ditemukan');
    }
    if (!mounted) return;
    setState(() {
      _mencari = false;
      _terhubung = h.terhubung;
      _alasanServer = h.alasan;
      if (h.terhubung) {
        _galat = null;
        _galatJaringan = false;
      }
    });
  }

  @override
  void dispose() {
    _nim.dispose();
    _pw.dispose();
    super.dispose();
  }

  Future<void> _masuk() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _proses = true;
      _galat = null;
      _galatJaringan = false;
    });
    try {
      await Session.instance.masuk(_nim.text, _pw.text);
    } on ApiException catch (e) {
      final pesan = await Jaringan.jelaskan(e);
      if (mounted) {
        setState(() {
          _galat = pesan;
          _galatJaringan = e.jaringan;
        });
      }
    } finally {
      if (mounted) setState(() => _proses = false);
    }
  }

  Future<void> _bukaPengaturanServer() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ServerSettingsScreen()));
    if (mounted) {
      setState(() {});
      _sambungkan();
    }
  }

  Widget _barisServer() {
    final Color warna;
    final Widget ikon;
    final String teks;
    if (_mencari) {
      warna = context.redup;
      ikon = SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2));
      teks = _progres;
    } else if (_terhubung == true) {
      warna = Warna.hijau;
      ikon = Icon(Icons.check_circle_outline, size: 16, color: Warna.hijau);
      teks = 'Tersambung ke server (${ApiClient.baseUrl})';
    } else if (_terhubung == false) {
      warna = Warna.oranye;
      ikon = Icon(Icons.cloud_off_outlined, size: 16, color: Warna.oranye);
      teks = _alasanServer == 'wifi'
          ? 'HP belum tersambung ke Wi-Fi. Sambungkan ke Wi-Fi yang sama dengan komputer server.'
          : 'Server tidak ditemukan di Wi-Fi ini. Pastikan XAMPP menyala, lalu coba lagi atau atur alamat manual.';
    } else {
      warna = context.redup;
      ikon = Icon(Icons.dns_outlined, size: 16, color: context.redup);
      teks = 'Server: ${ApiClient.baseUrl}';
    }
    return Column(children: [
      InkWell(
        onTap: _mencari ? null : _bukaPengaturanServer,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 6, horizontal: 8),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            ikon,
            SizedBox(width: 6),
            Flexible(child: Text(teks, style: TextStyle(fontSize: 12, color: warna))),
          ]),
        ),
      ),
      if (_terhubung == false && !_mencari)
        TextButton.icon(
          onPressed: _sambungkan,
          icon: Icon(Icons.refresh, size: 18),
          label: Text('Coba sambungkan lagi'),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(horizontal: 24, vertical: 24),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: 420),
                  child: Form(
                    key: _form,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Image.asset('assets/images/logo.png', width: 110, height: 110),
                        SizedBox(height: 16),
                        Text('Presensi Wajah',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: context.teks)),
                        SizedBox(height: 4),
                        Text('Institut Teknologi Bacharuddin Jusuf Habibie',
                            textAlign: TextAlign.center, style: TextStyle(color: context.redup)),
                        SizedBox(height: 32),
                        TextFormField(
                          controller: _nim,
                          keyboardType: TextInputType.text,
                          textInputAction: TextInputAction.next,
                          autocorrect: false,
                          decoration: InputDecoration(labelText: 'NIM', prefixIcon: Icon(Icons.badge_outlined)),
                          validator: (v) => (v == null || v.trim().isEmpty) ? 'NIM wajib diisi' : null,
                        ),
                        SizedBox(height: 14),
                        TextFormField(
                          controller: _pw,
                          obscureText: _sembunyi,
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) => _masuk(),
                          decoration: InputDecoration(
                            labelText: 'Password',
                            prefixIcon: Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              icon: Icon(_sembunyi ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                              onPressed: () => setState(() => _sembunyi = !_sembunyi),
                            ),
                          ),
                          validator: (v) => (v == null || v.isEmpty) ? 'Password wajib diisi' : null,
                        ),
                        if (_galat != null) ...[
                          SizedBox(height: 14),
                          Container(
                            padding: EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Warna.merah.withAlpha(25),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(_galat!, style: TextStyle(color: Warna.merah)),
                              if (_galatJaringan) ...[
                                SizedBox(height: 8),
                                TextButton.icon(
                                  onPressed: _bukaPengaturanServer,
                                  icon: Icon(Icons.settings_outlined, size: 18),
                                  label: Text('Atur alamat server'),
                                ),
                              ],
                            ]),
                          ),
                        ],
                        SizedBox(height: 22),
                        FilledButton(
                          onPressed: _proses ? null : _masuk,
                          child: _proses
                              ? SizedBox(
                                  width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                              : Text('Masuk', style: TextStyle(fontSize: 16)),
                        ),
                        SizedBox(height: 16),
                        OutlinedButton(
                          onPressed: _proses
                              ? null
                              : () => Navigator.of(context)
                                  .push(MaterialPageRoute(builder: (_) => DataDiriScreen(mode: ModeDataDiri.daftar))),
                          child: Text('Belum punya akun? Daftar'),
                        ),
                        SizedBox(height: 12),
                        ListenableBuilder(
                          listenable: Session.instance,
                          builder: (context, _) => _barisServer(),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Lupa password? Hubungi admin akademik.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: context.redup, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 4,
              top: 4,
              child: IconButton(
                tooltip: 'Tampilan',
                icon: Icon(Icons.brightness_6_outlined, color: context.redup),
                onPressed: () => tampilPilihTema(context),
              ),
            ),
            Positioned(
              right: 4,
              top: 4,
              child: IconButton(
                tooltip: 'Alamat server',
                icon: Icon(Icons.settings_outlined, color: context.redup),
                onPressed: _bukaPengaturanServer,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
