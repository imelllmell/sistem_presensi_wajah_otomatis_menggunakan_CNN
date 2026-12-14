import 'package:flutter/foundation.dart';

import 'api.dart';
import 'config.dart';
import 'models.dart';

/// Dinaikkan setiap kali data kehadiran berubah (mis. presensi berhasil) agar tab lain memuat ulang.
final ValueNotifier<int> penandaSegar = ValueNotifier<int>(0);

/// Ambil daftar mata kuliah + rekap kehadiran. Melempar [ApiException] bila gagal.
Future<List<MataKuliah>> ambilMatakuliah() async {
  final r = await ApiClient.get('matakuliah.php');
  if (!r.ok) {
    throw ApiException(r.pesan.isNotEmpty ? r.pesan : 'Gagal memuat mata kuliah (${r.status}).');
  }
  final daftar = (r.body['matakuliah'] as List? ?? const [])
      .map((e) => MataKuliah.fromJson(e as Map<String, dynamic>, minimalBawaan: kMinimalPertemuan, minUnduhBawaan: kMinimalUnduh))
      .toList();
  return daftar;
}

/// Ambil sesi presensi untuk satu mata kuliah.
Future<List<Sesi>> ambilSesiMatakuliah(int matakuliahId) async {
  final r = await ApiClient.get('sesi.php', query: {'matakuliah_id': '$matakuliahId'});
  if (!r.ok) {
    throw ApiException(r.pesan.isNotEmpty ? r.pesan : 'Gagal memuat sesi (${r.status}).');
  }
  return (r.body['sesi'] as List? ?? const []).map((e) => Sesi.fromJson(e as Map<String, dynamic>)).toList();
}

/// Ambil rincian per pertemuan untuk diunduh. Server menolak (403) bila pertemuan belum mencapai [kMinimalUnduh].
Future<RekapDetail> ambilRekapDetail(int matakuliahId) async {
  final r = await ApiClient.get('rekap_detail.php', query: {'matakuliah_id': '$matakuliahId'});
  if (!r.ok) {
    throw ApiException(r.pesan.isNotEmpty ? r.pesan : 'Gagal memuat rekap (${r.status}).');
  }
  return RekapDetail.fromJson(r.body);
}
