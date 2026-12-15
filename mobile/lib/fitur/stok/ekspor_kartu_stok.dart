import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../inti/konversi.dart';

String _csvSel(String teks) {
  final bersih = teks.replaceAll('\r\n', ' ').replaceAll('\n', ' ');
  if (bersih.contains(',') || bersih.contains('"')) {
    return '"${bersih.replaceAll('"', '""')}"';
  }
  return bersih;
}

/// Menghasilkan konten CSV Kartu Stok yang 100% identik dengan isi layar.
String buatCsvKartuStok(Map<String, dynamic> dataKartu) {
  final brg = (dataKartu['barang'] as Map?)?.cast<String, dynamic>() ?? const {};
  final periode = (dataKartu['periode'] as Map?)?.cast<String, dynamic>() ?? const {};
  final saldoAwal = bacaInt(dataKartu['saldo_awal_periode']);
  final saldoAkhir = bacaInt(dataKartu['saldo_akhir_periode']);
  final baris = (dataKartu['baris'] as List? ?? const [])
      .cast<Map<String, dynamic>>();

  final buf = StringBuffer();
  buf.writeln('KARTU STOK OBAT,${_csvSel('${brg['nama'] ?? '-'}')}');
  buf.writeln('Kode / Golongan,${_csvSel('${brg['kode'] ?? '-'} / ${brg['golongan'] ?? '-'}')}');
  buf.writeln('Satuan / Rak,${_csvSel('${brg['satuan'] ?? '-'} / ${brg['lokasi_rak'] ?? '-'}')}');
  buf.writeln('Periode,${_csvSel('${periode['dari'] ?? 'Awal'} s.d. ${periode['sampai'] ?? 'Sekarang'}')}');
  buf.writeln();
  buf.writeln('Tanggal,No. Dokumen,Keterangan,Batch,ED,Masuk,Keluar,Sisa,Petugas,Status FEFO');
  buf.writeln(',-,Saldo awal periode,-,-,,,$saldoAwal,-,-');

  for (final r in baris) {
    final bt = (r['batch'] as Map?)?.cast<String, dynamic>() ?? const {};
    final sesuai = bacaBool(r['sesuai_fefo'], bawaan: true);
    final alasan = r['alasan_bukan_fefo']?.toString();
    final statusFefo = r['jenis'] == 'penjualan'
        ? (sesuai
            ? 'FEFO'
            : 'Bukan FEFO${alasan != null && alasan.isNotEmpty ? ' ($alasan)' : ''}')
        : '-';
    buf.writeln([
      _csvSel('${r['tanggal'] ?? '-'}'),
      _csvSel('${r['nomor_dokumen'] ?? '-'}'),
      _csvSel('${r['keterangan'] ?? '-'}'),
      _csvSel('${bt['nomor_batch'] ?? '-'}'),
      _csvSel('${bt['tanggal_kedaluwarsa'] ?? '-'}'),
      '${bacaInt(r['masuk'])}',
      '${bacaInt(r['keluar'])}',
      '${bacaInt(r['sisa'])}',
      _csvSel('${r['pengguna'] ?? '-'}'),
      _csvSel(statusFefo),
    ].join(','));
  }

  buf.writeln(',-,Saldo akhir periode,-,-,,,$saldoAkhir,-,-');
  return buf.toString();
}

/// Menghasilkan berkas PDF Kartu Stok resmi apotek (kop apotek, info obat,
/// tabel mutasi lengkap dengan Saldo Awal & Saldo Akhir, serta tanda tangan petugas & APJ).
Future<Uint8List> buatPdfKartuStokBytes(
  Map<String, dynamic> dataKartu, {
  String namaApotek = 'Apotek PharmaPOS',
  String? alamatApotek,
  String? namaApj,
  String? nomorSipa,
}) async {
  final brg = (dataKartu['barang'] as Map?)?.cast<String, dynamic>() ?? const {};
  final ringkasan = (dataKartu['ringkasan'] as Map?)?.cast<String, dynamic>() ?? const {};
  final periode = (dataKartu['periode'] as Map?)?.cast<String, dynamic>() ?? const {};
  final saldoAwal = bacaInt(dataKartu['saldo_awal_periode']);
  final saldoAkhir = bacaInt(dataKartu['saldo_akhir_periode']);
  final baris = (dataKartu['baris'] as List? ?? const [])
      .cast<Map<String, dynamic>>();

  final doc = pw.Document();

  final rowsData = <List<String>>[
    ['-', '-', 'Saldo awal periode', '-', '-', '-', '$saldoAwal', '-'],
    ...baris.map((r) {
      final bt = (r['batch'] as Map?)?.cast<String, dynamic>() ?? const {};
      final masuk = bacaInt(r['masuk']);
      final keluar = bacaInt(r['keluar']);
      final sisa = bacaInt(r['sisa']);
      final sesuai = bacaBool(r['sesuai_fefo'], bawaan: true);
      final ketBase = '${r['keterangan'] ?? '-'}';
      final ket = (!sesuai && r['jenis'] == 'penjualan')
          ? '$ketBase [Bukan FEFO: ${r['alasan_bukan_fefo'] ?? '-'}]'
          : ketBase;
      return <String>[
        '${r['tanggal'] ?? '-'}',
        '${r['nomor_dokumen'] ?? '-'}',
        ket,
        '${bt['nomor_batch'] ?? '-'}\nED ${bt['tanggal_kedaluwarsa'] ?? '-'}',
        masuk > 0 ? '+$masuk' : '-',
        keluar > 0 ? '-$keluar' : '-',
        '$sisa',
        '${r['pengguna'] ?? '-'}',
      ];
    }),
    ['-', '-', 'Saldo akhir periode', '-', '-', '-', '$saldoAkhir', '-'],
  ];

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4.landscape,
      margin: const pw.EdgeInsets.all(24),
      build: (ctx) => [
        // Kop Apotek
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              namaApotek,
              style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold),
            ),
            if (alamatApotek != null && alamatApotek.trim().isNotEmpty)
              pw.Text(alamatApotek, style: const pw.TextStyle(fontSize: 9)),
            pw.Divider(thickness: 1.2),
            pw.SizedBox(height: 6),
            pw.Center(
              child: pw.Text(
                'KARTU STOK OBAT (PERMENKES 73/2016)',
                style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
              ),
            ),
            pw.SizedBox(height: 8),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('Nama Obat : ${brg['nama'] ?? '-'} (${brg['kode'] ?? '-'})',
                        style: const pw.TextStyle(fontSize: 9.5)),
                    pw.Text(
                        'Golongan / Satuan : ${brg['golongan'] ?? '-'} / ${brg['satuan'] ?? '-'} · Rak: ${brg['lokasi_rak'] ?? '-'}',
                        style: const pw.TextStyle(fontSize: 9.5)),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                        'Periode : ${periode['dari'] ?? 'Awal'} s.d. ${periode['sampai'] ?? 'Sekarang'}',
                        style: const pw.TextStyle(fontSize: 9.5)),
                    pw.Text(
                        'Stok Sistem : ${bacaInt(ringkasan['stok_sistem'])} ${brg['satuan'] ?? ''} · ED Terdekat: ${ringkasan['ed_terdekat'] ?? '-'}',
                        style: const pw.TextStyle(fontSize: 9.5)),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 10),
          ],
        ),
        pw.TableHelper.fromTextArray(
          headerStyle: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold),
          cellStyle: const pw.TextStyle(fontSize: 8),
          headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
          cellAlignment: pw.Alignment.centerLeft,
          headers: const [
            'Tanggal',
            'No. Dokumen',
            'Keterangan',
            'Batch / ED',
            'Masuk',
            'Keluar',
            'Sisa',
            'Petugas',
          ],
          data: rowsData,
        ),
        pw.SizedBox(height: 24),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
          children: [
            pw.Column(
              children: [
                pw.Text('Petugas Gudang,', style: const pw.TextStyle(fontSize: 9)),
                pw.SizedBox(height: 40),
                pw.Text('( ________________________ )', style: const pw.TextStyle(fontSize: 9)),
              ],
            ),
            pw.Column(
              children: [
                pw.Text('Apoteker Penanggung Jawab (APJ),', style: const pw.TextStyle(fontSize: 9)),
                pw.SizedBox(height: 40),
                pw.Text(
                  namaApj != null && namaApj.trim().isNotEmpty
                      ? namaApj
                      : '( ________________________ )',
                  style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
                ),
                if (nomorSipa != null && nomorSipa.trim().isNotEmpty)
                  pw.Text('SIPA: $nomorSipa', style: const pw.TextStyle(fontSize: 8)),
              ],
            ),
          ],
        ),
      ],
    ),
  );

  return doc.save();
}
