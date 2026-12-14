/// Validator form pendaftaran. Aturan sama dengan server (presensi_admin/includes/validator.php);
/// server tetap penentu akhir, validator ini hanya memberi umpan balik cepat sebelum data dikirim.
/// Setiap fungsi mengembalikan null bila valid, atau pesan galat.
class Validator {
  Validator._();

  static final _emailLokal = RegExp(r"^[A-Za-z0-9.!#$%&'*+/=?^_`{|}~-]+$");
  static final _emailDomain = RegExp(r'^(?:[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?\.)+[A-Za-z]{2,24}$');
  static final _nama = RegExp(r"^[\p{L}][\p{L} .'\-]*$", unicode: true);
  static final _kelas = RegExp(r'^[A-Za-z0-9][A-Za-z0-9 ._\-]*$');

  static const _sekaliPakai = {
    'mailinator.com', 'guerrillamail.com', 'guerrillamail.net', '10minutemail.com', 'tempmail.com', 'temp-mail.org',
    'yopmail.com', 'trashmail.com', 'sharklasers.com', 'getnada.com', 'throwawaymail.com', 'maildrop.cc', 'dispostable.com',
  };

  static String? email(String? v) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return 'Email wajib diisi';
    if (t.length > 120) return 'Email maksimal 120 karakter';
    if (t.contains(' ') || '@'.allMatches(t).length != 1) return 'Format email tidak valid, contoh: nama@kampus.ac.id';
    final bagian = t.split('@');
    final lokal = bagian[0], domain = bagian[1].toLowerCase();
    if (lokal.isEmpty || lokal.length > 64 || lokal.startsWith('.') || lokal.endsWith('.') || lokal.contains('..') || !_emailLokal.hasMatch(lokal)) {
      return 'Bagian sebelum @ pada email tidak valid';
    }
    if (!_emailDomain.hasMatch(domain)) return 'Domain email tidak valid';
    if (_sekaliPakai.contains(domain)) return 'Email sekali-pakai tidak diterima';
    return null;
  }

  static String? nim(String? v) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return 'NIM wajib diisi';
    if (!RegExp(r'^[0-9]{5,20}$').hasMatch(t)) return 'NIM harus angka 5-20 digit';
    return null;
  }

  static String? nama(String? v) {
    final t = (v ?? '').trim().replaceAll(RegExp(r'\s+'), ' ');
    if (t.isEmpty) return 'Nama wajib diisi';
    if (t.length < 3 || t.length > 100) return 'Nama harus 3-100 karakter';
    if (!_nama.hasMatch(t)) return 'Nama hanya boleh huruf, spasi, titik, apostrof, atau tanda hubung';
    return null;
  }

  static String? kelas(String? v) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return 'Kelas wajib diisi';
    if (t.length > 50 || !_kelas.hasMatch(t)) return 'Nama kelas tidak valid, contoh: IK24-A';
    return null;
  }

  /// 8-72 karakter, ada huruf dan angka, tidak sama dengan NIM / bagian depan email.
  static String? password(String? v, {String nim = '', String email = ''}) {
    final p = v ?? '';
    if (p.isEmpty) return 'Password wajib diisi';
    if (p.length < 8) return 'Password minimal 8 karakter';
    if (p.length > 72) return 'Password maksimal 72 karakter';
    if (!RegExp(r'[A-Za-z]').hasMatch(p) || !RegExp(r'\d').hasMatch(p)) return 'Password harus mengandung huruf dan angka';
    if (nim.trim().isNotEmpty && p == nim.trim()) return 'Password tidak boleh sama dengan NIM';
    final depan = email.trim().split('@').first;
    if (depan.isNotEmpty && p.toLowerCase() == depan.toLowerCase()) return 'Password tidak boleh sama dengan bagian depan email';
    return null;
  }

  static String? ulangiPassword(String? v, String asli) => (v ?? '') != asli ? 'Password tidak sama' : null;
}
