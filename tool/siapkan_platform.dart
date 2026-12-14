// Menambal folder android/ dan ios/ hasil `flutter create` agar siap dipakai aplikasi presensi.
// Jalankan dari folder proyek:   dart run tool/siapkan_platform.dart
// Aman dijalankan berulang (tidak menambah dua kali). Langkah manual setara ada di README_FLUTTER.md.
import 'dart:io';

void main() {
  _android();
  _gradle();
  _gradleRoot();
  _ios();
  stdout.writeln('\nSelesai. Lanjut: flutter pub get && flutter run');
}

void _android() {
  final f = File('android/app/src/main/AndroidManifest.xml');
  if (!f.existsSync()) {
    stdout.writeln('! AndroidManifest.xml tidak ditemukan. Jalankan `flutter create .` dulu.');
    return;
  }
  var s = f.readAsStringSync();
  var ubah = false;
  for (final izin in [
    'android.permission.CAMERA',
    'android.permission.INTERNET',
    'android.permission.ACCESS_FINE_LOCATION',
    'android.permission.ACCESS_COARSE_LOCATION',
  ]) {
    if (!s.contains(izin)) {
      s = s.replaceFirst('<application', '<uses-permission android:name="$izin"/>\n    <application');
      ubah = true;
    }
  }
  for (final fitur in [
    'android.hardware.camera',
    'android.hardware.camera.front',
    'android.hardware.camera.autofocus',
    'android.hardware.location.gps',
    'android.hardware.location',
  ]) {
    if (!s.contains('android:name="$fitur"')) {
      s = s.replaceFirst('<application', '<uses-feature android:name="$fitur" android:required="false"/>\n    <application');
      ubah = true;
    }
  }
  if (!s.contains('usesCleartextTraffic')) {
    s = s.replaceFirst('<application', '<application\n        android:usesCleartextTraffic="true"');
    ubah = true;
  }
  if (ubah) f.writeAsStringSync(s);
  stdout.writeln('✓ AndroidManifest.xml (izin kamera, internet & lokasi, HTTP lokal)');
}

void _gradle() {
  for (final nama in ['android/app/build.gradle.kts', 'android/app/build.gradle']) {
    final f = File(nama);
    if (!f.existsSync()) continue;
    var s = f.readAsStringSync();
    final kts = nama.endsWith('.kts');
    var baru = s.replaceAll(RegExp(r'minSdk(Version)?\s*=?\s*(flutter\.minSdkVersion|\d+)'), kts ? 'minSdk = 23' : 'minSdkVersion 23');
    if (!baru.contains('multiDexEnabled')) {
      baru = baru.replaceFirst(
        RegExp(r'(minSdk(Version)?\s*=?\s*23)'),
        kts ? 'minSdk = 23\n        multiDexEnabled = true' : 'minSdkVersion 23\n        multiDexEnabled true',
      );
    }
    if (baru != s) {
      f.writeAsStringSync(baru);
    }
    stdout.writeln('✓ $nama (minSdk 23 + multidex)');
    return;
  }
  stdout.writeln('! build.gradle tidak ditemukan; set minSdk 23 secara manual.');
}

/// Memaksa semua plugin (mis. geocoding_android yang masih compileSdk 33) memakai compileSdk >= 36.
/// Tanpa ini build gagal di tugas `checkDebugAarMetadata`:
///   "Dependency 'androidx.xxx' requires ... to compile against version 34 or later".
const _kTanda = 'PATCH_COMPILESDK';

void _gradleRoot() {
  for (final nama in ['android/build.gradle.kts', 'android/build.gradle']) {
    final f = File(nama);
    if (!f.existsSync()) continue;
    final s = f.readAsStringSync();
    if (s.contains(_kTanda)) {
      stdout.writeln('✓ $nama (compileSdk plugin sudah ditambal)');
      return;
    }
    final kts = nama.endsWith('.kts');
    final blok = kts ? _blokKts : _blokGroovy;
    // Harus disisipkan SEBELUM blok `subprojects { evaluationDependsOn(":app") }` agar masih sempat mengubah compileSdk.
    final idx = s.indexOf(RegExp(r'^subprojects\s*\{', multiLine: true));
    final baru = idx >= 0 ? s.replaceRange(idx, idx, '$blok\n') : '$s\n$blok\n';
    f.writeAsStringSync(baru);
    stdout.writeln('✓ $nama (compileSdk semua plugin dipaksa >= 36)');
    return;
  }
  stdout.writeln('! android/build.gradle(.kts) tidak ditemukan; lihat README_FLUTTER.md bagian "Galat compileSdk".');
}

const _blokKts = r"""
// PATCH_COMPILESDK: plugin lama (geocoding_android, dll.) memakai compileSdk 33, padahal AndroidX terbaru butuh >= 34.
subprojects {
    fun paksaCompileSdk() {
        if (name == "app") return
        val ext = extensions.findByName("android") ?: return
        try {
            val saatIni = try {
                ext.javaClass.getMethod("getCompileSdk").invoke(ext) as? Int
            } catch (e: Exception) {
                null
            }
            if (saatIni == null || saatIni < 36) {
                ext.javaClass.getMethod("setCompileSdk", Int::class.javaObjectType).invoke(ext, 36)
            }
        } catch (e: Exception) {
            logger.warn("Tidak dapat menaikkan compileSdk untuk $name: ${e.message}")
        }
    }
    if (state.executed) paksaCompileSdk() else afterEvaluate { paksaCompileSdk() }
}
""";

const _blokGroovy = r"""
// PATCH_COMPILESDK: plugin lama (geocoding_android, dll.) memakai compileSdk 33, padahal AndroidX terbaru butuh >= 34.
subprojects {
    def paksaCompileSdk = { p ->
        if (p.name != 'app' && p.hasProperty('android')) {
            def angka = (p.android.compileSdkVersion ?: '').toString().replaceAll('[^0-9]', '')
            if (angka.isEmpty() || angka.toInteger() < 36) {
                p.android.compileSdkVersion 36
            }
        }
    }
    if (state.executed) { paksaCompileSdk(project) } else { afterEvaluate { paksaCompileSdk(it) } }
}
""";

void _ios() {
  final f = File('ios/Runner/Info.plist');
  if (!f.existsSync()) {
    stdout.writeln('- ios/ tidak ada (dilewati).');
    return;
  }
  var s = f.readAsStringSync();
  if (!s.contains('NSCameraUsageDescription')) {
    s = s.replaceFirst('</dict>', '\t<key>NSCameraUsageDescription</key>\n\t<string>Kamera dipakai untuk memverifikasi wajah saat presensi.</string>\n</dict>');
  }
  if (!s.contains('NSLocationWhenInUseUsageDescription')) {
    s = s.replaceFirst('</dict>', '\t<key>NSLocationWhenInUseUsageDescription</key>\n\t<string>Lokasi dicatat saat presensi untuk memastikan Anda berada di kampus/kelas.</string>\n</dict>');
  }
  if (!s.contains('NSAllowsLocalNetworking')) {
    s = s.replaceFirst('</dict>', '\t<key>NSAppTransportSecurity</key>\n\t<dict>\n\t\t<key>NSAllowsArbitraryLoads</key>\n\t\t<true/>\n\t</dict>\n</dict>');
  }
  f.writeAsStringSync(s);
  stdout.writeln('✓ Info.plist (izin kamera & lokasi, HTTP lokal). iOS minimum 15.5 diatur di Podfile: platform :ios, \'15.5\'');
}
