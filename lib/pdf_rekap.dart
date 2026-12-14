import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'models.dart';

/// Membuat PDF rekap absensi satu mata kuliah dan membukanya di lembar bagikan/simpan Android
/// (pengguna bisa "Simpan ke Drive/Files", kirim lewat WhatsApp, atau cetak). Tidak butuh izin penyimpanan.
class PdfRekap {
  static String _status(String s) {
    switch (s) {
      case 'hadir':
        return 'Hadir';
      case 'terlambat':
        return 'Terlambat';
      case 'manual':
        return 'Hadir (manual)';
      case 'alpa':
        return 'Alpa';
      default:
        return '-';
    }
  }

  static Future<Uint8List> buat(RekapDetail r) async {
    final doc = pw.Document(title: 'Rekap Absensi ${r.namaMk}', author: 'Presensi ITH');
    final tgl = DateFormat('EEE, d MMM y', 'id_ID');
    final jamFmt = DateFormat('HH:mm:ss');
    final dibuat = DateFormat('d MMMM y HH:mm', 'id_ID').format((r.dibuat ?? DateTime.now()));
    final memenuhi = r.hadir >= r.minimal;

    String tanggalTeks(String t) {
      final d = DateTime.tryParse(t);
      return d == null ? t : tgl.format(d);
    }

    final data = <List<String>>[
      for (final b in r.baris)
        [
          '${b.pertemuanKe}',
          tanggalTeks(b.tanggal),
          '${b.jamMulai}-${b.jamSelesai}',
          _status(b.status),
          b.waktu == null ? '-' : jamFmt.format(b.waktu!),
          b.lokasi == null ? '-' : (b.lokasi!.alamat?.isNotEmpty == true ? b.lokasi!.alamat! : b.lokasi!.koordinat),
        ],
    ];

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        header: (c) => pw.Text('Institut Teknologi Bacharuddin Jusuf Habibie', style: pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
        footer: (c) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text('Halaman ${c.pageNumber}/${c.pagesCount}', style: pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
        ),
        build: (c) => [
          pw.Text('Rekap Absensi', style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 10),
          _info('Mata kuliah', '${r.kodeMk.isNotEmpty ? '${r.kodeMk} - ' : ''}${r.namaMk}'),
          if (r.dosen.isNotEmpty) _info('Dosen', r.dosen),
          _info('Nama', r.nama),
          _info('NIM', r.nim),
          _info('Kelas', r.kelas),
          _info('Dicetak', dibuat),
          pw.SizedBox(height: 12),
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey500), borderRadius: pw.BorderRadius.circular(6)),
            child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceAround, children: [
              _angka('Pertemuan', '${r.terlaksana}'),
              _angka('Hadir', '${r.hadir}'),
              _angka('Alpa', '${r.alpa}'),
              _angka('Minimal', '${r.minimal}'),
              _angka('Status', memenuhi ? 'Memenuhi' : 'Kurang ${r.minimal - r.hadir}x'),
            ]),
          ),
          pw.SizedBox(height: 14),
          pw.TableHelper.fromTextArray(
            headers: const ['Ke', 'Tanggal', 'Jam sesi', 'Status', 'Waktu absen', 'Lokasi'],
            data: data,
            headerStyle: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.blue800),
            cellStyle: const pw.TextStyle(fontSize: 9),
            cellAlignments: {0: pw.Alignment.center, 3: pw.Alignment.center, 4: pw.Alignment.center},
            columnWidths: {
              0: const pw.FixedColumnWidth(24),
              1: const pw.FlexColumnWidth(2.2),
              2: const pw.FlexColumnWidth(1.6),
              3: const pw.FlexColumnWidth(1.6),
              4: const pw.FlexColumnWidth(1.4),
              5: const pw.FlexColumnWidth(4),
            },
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
            oddRowDecoration: const pw.BoxDecoration(color: PdfColors.grey100),
          ),
        ],
      ),
    );
    return doc.save();
  }

  static pw.Widget _info(String k, String v) => pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 2),
        child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.SizedBox(width: 80, child: pw.Text(k, style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700))),
          pw.Text(': ', style: const pw.TextStyle(fontSize: 10)),
          pw.Expanded(child: pw.Text(v, style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold))),
        ]),
      );

  static pw.Widget _angka(String label, String nilai) => pw.Column(children: [
        pw.Text(nilai, style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
        pw.Text(label, style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
      ]);

  /// Buat PDF lalu bagikan/simpan lewat lembar sistem Android.
  static Future<void> bagikan(RekapDetail r) async {
    final bytes = await buat(r);
    final aman = r.namaMk.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_');
    await Printing.sharePdf(bytes: bytes, filename: 'Rekap_Absensi_${aman}_${r.nim}.pdf');
  }
}
