import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Pilihan mode tampilan (Sistem / Terang / Gelap), disimpan di perangkat.
class TemaController extends ChangeNotifier {
  TemaController._();
  static final TemaController instance = TemaController._();

  static const _kunci = 'mode_tema';
  ThemeMode mode = ThemeMode.system;

  Future<void> muat() async {
    try {
      final p = await SharedPreferences.getInstance();
      mode = _dari(p.getString(_kunci));
    } catch (_) {
      mode = ThemeMode.system;
    }
  }

  Future<void> atur(ThemeMode baru) async {
    mode = baru;
    notifyListeners();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_kunci, baru.name);
    } catch (_) {}
  }

  static ThemeMode _dari(String? v) {
    switch (v) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }
}

/// Lembar pilihan mode tampilan. Dipakai di Profil dan layar login.
Future<void> tampilPilihTema(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (c) => SafeArea(
      child: ListenableBuilder(
        listenable: TemaController.instance,
        builder: (c, _) {
          Widget baris(IconData ikon, String teks, ThemeMode m) {
            final dipilih = TemaController.instance.mode == m;
            return ListTile(
              leading: Icon(ikon),
              title: Text(teks),
              trailing: dipilih ? Icon(Icons.check_circle, color: Theme.of(c).colorScheme.primary) : null,
              onTap: () {
                TemaController.instance.atur(m);
                Navigator.pop(c);
              },
            );
          }

          return Column(mainAxisSize: MainAxisSize.min, children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Align(alignment: Alignment.centerLeft, child: Text('Tampilan', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
            ),
            baris(Icons.brightness_auto, 'Ikuti sistem', ThemeMode.system),
            baris(Icons.light_mode_outlined, 'Terang', ThemeMode.light),
            baris(Icons.dark_mode_outlined, 'Gelap', ThemeMode.dark),
            const SizedBox(height: 8),
          ]);
        },
      ),
    ),
  );
}
