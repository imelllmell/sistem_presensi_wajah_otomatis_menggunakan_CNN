import 'package:flutter/material.dart';

/// Warna merek (sama di mode terang & gelap). Warna yang bergantung mode memakai `context.teks`, `context.redup`, dst.
class Warna {
  static const biru = Color(0xFF0B6FA8);
  static const hijau = Color(0xFF22A63F);
  static const oranye = Color(0xFFF08418);
  static const merah = Color(0xFFD64545);
  static const netral = Color(0xFF7D8A97);
}

extension WarnaKonteks on BuildContext {
  bool get gelap => Theme.of(this).brightness == Brightness.dark;
  Color get teks => gelap ? const Color(0xFFE8EEF3) : const Color(0xFF1B2A38);
  Color get redup => gelap ? const Color(0xFF9FB0BF) : const Color(0xFF5B6B7A);
  Color get kartu => gelap ? const Color(0xFF1B252E) : Colors.white;
  Color get garis => gelap ? const Color(0xFF2E3B47) : const Color(0xFFE3EAF0);
}

ThemeData buatTema(Brightness b) {
  final gelap = b == Brightness.dark;
  final latar = gelap ? const Color(0xFF11181F) : const Color(0xFFF4F7FA);
  final permukaan = gelap ? const Color(0xFF1B252E) : Colors.white;
  final garis = gelap ? const Color(0xFF2E3B47) : const Color(0xFFE3EAF0);
  final skema = ColorScheme.fromSeed(seedColor: Warna.biru, brightness: b).copyWith(
    primary: gelap ? const Color(0xFF4DA8DA) : Warna.biru,
    secondary: Warna.hijau,
    tertiary: Warna.oranye,
    error: Warna.merah,
    surface: permukaan,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: b,
    colorScheme: skema,
    scaffoldBackgroundColor: latar,
    appBarTheme: AppBarTheme(
      backgroundColor: permukaan,
      foregroundColor: gelap ? const Color(0xFFE8EEF3) : const Color(0xFF1B2A38),
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: permukaan,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: garis)),
    ),
    dialogTheme: DialogThemeData(backgroundColor: permukaan),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: permukaan),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
  );
}
