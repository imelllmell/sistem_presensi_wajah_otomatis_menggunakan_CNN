import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'ai/ai_kustom.dart';
import 'ai/ai_service.dart';
import 'api.dart';
import 'config.dart';
import 'jaringan.dart';
import 'screens/home.dart';
import 'screens/login.dart';
import 'screens/splash.dart';
import 'tema_controller.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await initializeDateFormatting('id_ID');
  await TemaController.instance.muat();
  if (kAiAktif) {
    AiRegistry.layanan = AiKustom();
    try {
      await AiRegistry.layanan.inisialisasi();
    } catch (_) {
      AiRegistry.layanan = const AiNonaktif();
    }
  }
  runApp(const PresensiApp());
  // Dijalankan setelah runApp agar splash tampil; galat apa pun tetap berujung ke layar login.
  Session.instance.mulai().catchError((Object _) => Session.instance.tandaiSiap()).whenComplete(() {
    // Setelah siap: bila server tak terjangkau di tengah pemakaian, aplikasi mencari ulang servernya sendiri.
    ApiClient.pulihkanServer = Jaringan.pulihkan;
  });
}

class PresensiApp extends StatelessWidget {
  const PresensiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: TemaController.instance,
      builder: (context, _) => _aplikasi(),
    );
  }

  Widget _aplikasi() {
    return MaterialApp(
      title: 'Presensi ITH',
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,
      theme: buatTema(Brightness.light),
      darkTheme: buatTema(Brightness.dark),
      themeMode: TemaController.instance.mode,
      locale: const Locale('id', 'ID'),
      supportedLocales: const [Locale('id', 'ID'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      // Batasi pembesaran font sistem agar tata letak tidak pecah di HP dengan font sangat besar.
      builder: (context, child) {
        final skala = MediaQuery.textScalerOf(context).scale(1.0).clamp(0.85, 1.3).toDouble();
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(skala)),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: ListenableBuilder(
        listenable: Session.instance,
        builder: (context, _) {
          final s = Session.instance;
          if (!s.siap) return const SplashScreen();
          return s.login ? const HomeShell() : const LoginScreen();
        },
      ),
    );
  }
}
