import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Pembangun file PDF Manual Book lengkap (`docs/manual/MANUAL-BOOK-PHARMAPOS.pdf`)
/// dan 4 Kartu Ringkas 1 halaman siap cetak (`docs/manual/kartu-ringkas/*.pdf`).
///
/// Jalankan dari folder `mobile/`:
///   flutter test tool/bangun_pdf_manual_test.dart
void main() {
  testWidgets('Bangun PDF Manual Book & 4 Kartu Ringkas per Peran', (tester) async {
    await tester.runAsync(() async {
      final rootDir = Directory.current.parent.path;
      final manualDir = '$rootDir/docs/manual';
      final kartuDir = Directory('$manualDir/kartu-ringkas');
      if (!kartuDir.existsSync()) {
        kartuDir.createSync(recursive: true);
      }

      // Muat font TrueType agar huruf Indonesia & simbol rapi tanpa kotak kosong
      final fontReg = _muatFont([
        'C:/Windows/Fonts/segoeui.ttf',
        'C:/Windows/Fonts/arial.ttf',
        '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',
      ]);
      final fontBold = _muatFont([
        'C:/Windows/Fonts/segoeuib.ttf',
        'C:/Windows/Fonts/arialbd.ttf',
        '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',
      ]);
      final fontItalic = _muatFont([
        'C:/Windows/Fonts/segoeuii.ttf',
        'C:/Windows/Fonts/ariali.ttf',
        '/usr/share/fonts/truetype/dejavu/DejaVuSans-Oblique.ttf',
      ]);

      final tema = pw.ThemeData.withFont(
        base: fontReg,
        bold: fontBold,
        italic: fontItalic,
      );

      final logoFile = File('$rootDir/mobile/assets/ikon/PharmaPOS-logo-ikon-2048.png');
      final logoImg = logoFile.existsSync()
          ? pw.MemoryImage(await logoFile.readAsBytes())
          : null;

      // 1. Bangun MANUAL-BOOK-PHARMAPOS.pdf dari MANUAL-BOOK-PHARMAPOS.md
      final mdFile = File('$manualDir/MANUAL-BOOK-PHARMAPOS.md');
      final mdLines = await mdFile.readAsLines();
      final pdfManual = pw.Document(
        title: 'Buku Panduan Pengguna PharmaPOS v1.0.0',
        author: 'Tim PharmaPOS',
        theme: tema,
      );

      final hijauUtama = PdfColor.fromHex('#047857');
      final hijauMuda = PdfColor.fromHex('#ECFDF5');
      final teksUtama = PdfColor.fromHex('#1E293B');
      final teksRedup = PdfColor.fromHex('#64748B');
      final garis = PdfColor.fromHex('#CBD5E1');

      // Halaman Sampul
      pdfManual.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(42),
          build: (ctx) => pw.Column(
            mainAxisAlignment: pw.MainAxisAlignment.center,
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              if (logoImg != null) ...[
                pw.Image(logoImg, width: 88, height: 88),
                pw.SizedBox(height: 22),
              ],
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.symmetric(vertical: 28, horizontal: 24),
                decoration: pw.BoxDecoration(
                  color: hijauUtama,
                  borderRadius: pw.BorderRadius.circular(14),
                ),
                child: pw.Column(
                  children: [
                    pw.Text(
                      'BUKU PANDUAN PENGGUNA (MANUAL BOOK)',
                      style: pw.TextStyle(
                        color: PdfColor.fromHex('#A7F3D0'),
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 10),
                    pw.Text(
                      'PharmaPOS',
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 32,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 8),
                    pw.Text(
                      'Aplikasi Kasir, Stok Obat (FEFO), dan Keuangan Apotek',
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(
                        color: hijauMuda,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 28),
              pw.Text(
                'Panduan Bergambar Langkah demi Langkah untuk Pengguna Awam',
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  color: teksUtama,
                  fontSize: 14,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 22),
              _buatTabelPdf(
                [
                  ['Informasi Dokumen', 'Keterangan'],
                  ['Versi Aplikasi', 'PharmaPOS v1.0.0'],
                  ['Tanggal Pembaruan', '16 Desember 2026'],
                  ['Peran Pengguna', 'Kasir · Apoteker (APA) · Staf Gudang · Pemilik (Owner)'],
                  ['Kelengkapan', '36 Tangkapan Layar Beranotasi & 4 Kartu Ringkas A4'],
                ],
                hijauUtama,
                teksUtama,
                garis,
              ),
              pw.Spacer(),
              pw.Text(
                'Siap Cetak A4 · Disusun untuk Pelatihan & Operasional Harian Apotek',
                style: pw.TextStyle(
                  color: teksRedup,
                  fontSize: 9.5,
                  fontStyle: pw.FontStyle.italic,
                ),
              ),
            ],
          ),
        ),
      );

      // Parse seluruh isi Markdown menjadi daftar widget PDF
      final widgets = <pw.Widget>[];
      var i = 0;
      var skipMeta = true;
      var gambarTertanam = 0;

      while (i < mdLines.length) {
        final raw = mdLines[i];
        final trimmed = raw.trim();

        if (trimmed.isEmpty || trimmed == '---') {
          i++;
          continue;
        }

        if (skipMeta && trimmed.startsWith('# ')) {
          skipMeta = false;
          i++;
          while (i < mdLines.length &&
              (mdLines[i].trim().isEmpty ||
                  mdLines[i].trim().startsWith('**Aplikasi') ||
                  mdLines[i].trim().startsWith('- **Versi') ||
                  mdLines[i].trim().startsWith('- **Tanggal') ||
                  mdLines[i].trim().startsWith('- **Peran') ||
                  mdLines[i].trim().startsWith('- **Format') ||
                  mdLines[i].trim() == '---')) {
            i++;
          }
          continue;
        }

        // Gambar Markdown
        final imgMatch = RegExp(r'^!\[([^\]]*)\]\(([^)]+)\)$').firstMatch(trimmed);
        if (imgMatch != null) {
          final alt = imgMatch.group(1)!.trim();
          final rel = imgMatch.group(2)!.trim();
          final f = File('$manualDir/$rel');
          String caption = alt;
          if (i + 1 < mdLines.length && mdLines[i + 1].trim().startsWith('*Gambar ')) {
            i++;
            caption = mdLines[i].trim().replaceAll(RegExp(r'^\*|\*$'), '');
          }
          if (f.existsSync()) {
            final mem = pw.MemoryImage(await f.readAsBytes());
            gambarTertanam++;
            widgets.add(
              pw.Padding(
                padding: const pw.EdgeInsets.only(top: 8, bottom: 10),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Container(
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(color: garis, width: 0.7),
                      ),
                      child: pw.Image(
                        mem,
                        width: 196, // ~6.9 cm lebar, tinggi ~15.3 cm (muat nyaman di A4)
                        fit: pw.BoxFit.contain,
                      ),
                    ),
                    pw.SizedBox(height: 5),
                    pw.Text(
                      _bersihkanTeks(caption),
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(
                        fontSize: 8.8,
                        color: teksRedup,
                        fontStyle: pw.FontStyle.italic,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }
          i++;
          continue;
        }

        // Heading 2
        if (trimmed.startsWith('## ')) {
          final judul = _bersihkanTeks(trimmed.substring(3).trim());
          if (widgets.isNotEmpty &&
              (judul.startsWith('Bab ') ||
                  judul == 'Daftar Gambar' ||
                  judul == 'Cara Membaca Panduan Ini' ||
                  judul == 'Mengenal PharmaPOS dalam 1 Halaman' ||
                  judul.startsWith('Lampiran A'))) {
            widgets.add(pw.NewPage());
          }
          widgets.add(
            pw.Container(
              width: double.infinity,
              margin: const pw.EdgeInsets.only(top: 10, bottom: 8),
              padding: const pw.EdgeInsets.only(bottom: 4),
              decoration: pw.BoxDecoration(
                border: pw.Border(
                  bottom: pw.BorderSide(color: PdfColor.fromHex('#A7F3D0'), width: 1.5),
                ),
              ),
              child: pw.Text(
                judul,
                style: pw.TextStyle(
                  fontSize: 15,
                  fontWeight: pw.FontWeight.bold,
                  color: hijauUtama,
                ),
              ),
            ),
          );
          i++;
          continue;
        }

        // Heading 3
        if (trimmed.startsWith('### ')) {
          final judul = _bersihkanTeks(trimmed.substring(4).trim());
          widgets.add(
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 10, bottom: 4),
              child: pw.Text(
                judul,
                style: pw.TextStyle(
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColor.fromHex('#0F172A'),
                ),
              ),
            ),
          );
          i++;
          continue;
        }

        // Callout > ...
        if (trimmed.startsWith('> ')) {
          final buf = <String>[];
          while (i < mdLines.length && mdLines[i].trim().startsWith('> ')) {
            buf.add(mdLines[i].trim().substring(2));
            i++;
          }
          final teks = buf.join(' ');
          var latar = PdfColor.fromHex('#EFF6FF');
          var aksen = PdfColor.fromHex('#2563EB');
          var warnaTeks = PdfColor.fromHex('#1E3A8A');
          if (teks.contains('Perhatian')) {
            latar = PdfColor.fromHex('#FEF3C7');
            aksen = PdfColor.fromHex('#D97706');
            warnaTeks = PdfColor.fromHex('#78350F');
          } else if (teks.contains('Tips')) {
            latar = PdfColor.fromHex('#ECFDF5');
            aksen = PdfColor.fromHex('#059669');
            warnaTeks = PdfColor.fromHex('#065F46');
          }
          widgets.add(
            pw.Container(
              width: double.infinity,
              margin: const pw.EdgeInsets.symmetric(vertical: 6),
              padding: const pw.EdgeInsets.all(9),
              decoration: pw.BoxDecoration(
                color: latar,
                border: pw.Border(
                  left: pw.BorderSide(color: aksen, width: 3.5),
                  top: pw.BorderSide(color: aksen, width: 0.4),
                  right: pw.BorderSide(color: aksen, width: 0.4),
                  bottom: pw.BorderSide(color: aksen, width: 0.4),
                ),
              ),
              child: _richTextPdf(teks, warnaTeks, 9.5),
            ),
          );
          continue;
        }

        // Tabel Markdown
        if (trimmed.startsWith('|')) {
          final rows = <List<String>>[];
          while (i < mdLines.length && mdLines[i].trim().startsWith('|')) {
            final rLine = mdLines[i].trim();
            if (!RegExp(r'^\|[\s\-:|]+\|$').hasMatch(rLine)) {
              rows.add(
                rLine
                    .replaceAll(RegExp(r'^\||\|$'), '')
                    .split('|')
                    .map((c) => _bersihkanTeks(c.trim()))
                    .toList(),
              );
            }
            i++;
          }
          if (rows.isNotEmpty) {
            widgets.add(
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 6),
                child: _buatTabelPdf(rows, hijauUtama, teksUtama, garis),
              ),
            );
          }
          continue;
        }

        // Daftar bernomor
        final numMatch = RegExp(r'^(\d+)\.\s+(.*)$').firstMatch(trimmed);
        if (numMatch != null) {
          widgets.add(
            pw.Padding(
              padding: const pw.EdgeInsets.only(left: 8, top: 3, bottom: 3),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.SizedBox(
                    width: 20,
                    child: pw.Text(
                      '${numMatch.group(1)}.',
                      style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                        color: hijauUtama,
                      ),
                    ),
                  ),
                  pw.Expanded(child: _richTextPdf(numMatch.group(2)!, teksUtama, 10)),
                ],
              ),
            ),
          );
          i++;
          continue;
        }

        // Bullet list
        final bulMatch = RegExp(r'^(\s*)-\s+(.*)$').firstMatch(raw);
        if (bulMatch != null) {
          final isSub = (bulMatch.group(1)?.length ?? 0) >= 2;
          widgets.add(
            pw.Padding(
              padding: pw.EdgeInsets.only(left: isSub ? 28 : 14, top: 2, bottom: 2),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.SizedBox(
                    width: 12,
                    child: pw.Text(
                      isSub ? 'o' : '•',
                      style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                        color: hijauUtama,
                      ),
                    ),
                  ),
                  pw.Expanded(child: _richTextPdf(bulMatch.group(2)!.trim(), teksUtama, 9.8)),
                ],
              ),
            ),
          );
          i++;
          continue;
        }

        // Paragraf biasa
        widgets.add(
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 3),
            child: _richTextPdf(trimmed, teksUtama, 10),
          ),
        );
        i++;
      }

      pdfManual.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.fromLTRB(42, 46, 42, 46),
          maxPages: 120,
          header: (ctx) => pw.Container(
            alignment: pw.Alignment.centerRight,
            margin: const pw.EdgeInsets.only(bottom: 10),
            padding: const pw.EdgeInsets.only(bottom: 4),
            decoration: pw.BoxDecoration(
              border: pw.Border(bottom: pw.BorderSide(color: garis, width: 0.6)),
            ),
            child: pw.Text(
              'Buku Panduan Pengguna PharmaPOS · v1.0.0',
              style: pw.TextStyle(fontSize: 8.5, color: teksRedup),
            ),
          ),
          footer: (ctx) => pw.Container(
            margin: const pw.EdgeInsets.only(top: 10),
            padding: const pw.EdgeInsets.only(top: 4),
            decoration: pw.BoxDecoration(
              border: pw.Border(top: pw.BorderSide(color: garis, width: 0.6)),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'PharmaPOS — Aplikasi Kasir & Manajemen Apotek',
                  style: pw.TextStyle(fontSize: 8.5, color: teksRedup),
                ),
                pw.Text(
                  'Halaman ${ctx.pageNumber} dari ${ctx.pagesCount}',
                  style: pw.TextStyle(
                    fontSize: 8.5,
                    fontWeight: pw.FontWeight.bold,
                    color: teksUtama,
                  ),
                ),
              ],
            ),
          ),
          build: (ctx) => widgets,
        ),
      );

      final outPdf = File('$manualDir/MANUAL-BOOK-PHARMAPOS.pdf');
      final pdfBytes = await pdfManual.save();
      await outPdf.writeAsBytes(pdfBytes);
      debugPrint(
        'BERHASIL PDF MANUAL: ${outPdf.path} (${(pdfBytes.length / (1024 * 1024)).toStringAsFixed(2)} MB, $gambarTertanam gambar)',
      );

      // 2. Bangun 4 Kartu Ringkas 1 Halaman A4 per Peran
      final daftarKartu = [
        (
          file: 'kartu-ringkas-kasir.pdf',
          peran: 'KASIR',
          warna: PdfColor.fromHex('#047857'),
          akun: 'kasir1 / Demo12345',
          subjudul: 'Tempel di Meja Kasir · Alur Cepat Layanan & FEFO',
          langkahUtama: [
            ('1. Layani Obat Bebas', 'Ketuk Obat Bebas → ketuk obat → ketuk bilah keranjang hijau di bawah.'),
            ('2. Ikuti Instruksi FEFO', 'Baca kotak hijau "Ambil: ... dari Batch ... · ED ...". Ambil fisik obat sesuai batch tersebut.'),
            ('3. Proses Pembayaran', 'Ketuk Bayar → pilih Tunai / QRIS / Debit / Transfer → ketuk Pembayaran Sudah Diterima.'),
            ('4. Cetak & Transaksi Baru', 'Periksa Lembar Ambil Barang → ketuk Cetak Struk → ketuk Transaksi Baru.'),
            ('5. Obat Keras (Logo K Merah)', 'Wajib resep dokter! Ketuk Pilih Resep Terverifikasi atau Isi Data Resep sebelum Bayar.'),
            ('6. Jeda & Ganti Shift', 'Ketuk Tahan untuk menunda belanja. Saat ganti shift, buka tab Akun lalu keluar akun.'),
          ],
          aturanPenting: [
            'Jangan pernah menjual Obat Keras (lingkaran merah huruf K) tanpa data resep dokter.',
            'Untuk QRIS / Transfer, pastikan uang sudah masuk sebelum mengetuk Pembayaran Sudah Diterima.',
            'Selalu keluarkan obat dengan tanggal kedaluwarsa (ED) terdekat sesuai kotak instruksi hijau.',
          ],
          jikaMasalah: [
            'Tombol Bayar terkunci? Cek apakah ada Obat Keras yang belum diisi data resepnya.',
            'Gambar QRIS kosong? Minta Owner unggah QRIS di Pengaturan Apotek.',
            'Printer tidak mencetak? Pilih printer Bluetooth di tab Akun.',
          ],
        ),
        (
          file: 'kartu-ringkas-apoteker.pdf',
          peran: 'APOTEKER (APA)',
          warna: PdfColor.fromHex('#0369A1'),
          akun: 'apoteker1 / Demo12345',
          subjudul: 'Tempel di Meja Apoteker · Pengesahan Resep & Mutu Obat',
          langkahUtama: [
            ('1. Sahkan Resep Masuk', 'Buka tab Pengesahan → periksa daftar resep pasien → ketuk resep untuk meninjau & mengesahkan.'),
            ('2. Cek Interaksi Obat (AI)', 'Buka tab Cek AI → periksa apakah ada kombinasi obat berisiko tinggi pada resep pasien.'),
            ('3. Pantau Near-Expired', 'Buka tab Near-Expired setiap pagi → tandai batch yang kurang dari 90 hari kedaluwarsa.'),
            ('4. Cek Kartu Stok Audit', 'Buka tab Lainnya → Kartu Stok Obat → saring per obat/batch → Unduh PDF untuk arsip Dinkes.'),
            ('5. Pantau Kepatuhan FEFO', 'Buka tab Lainnya → Laporan Kepatuhan FEFO → tinjau transaksi non-FEFO dan alasan petugas.'),
          ],
          aturanPenting: [
            'Hasil Cek AI adalah alat bantu; keputusan akhir pengesahan resep tetap pada penilaian klinis Apoteker.',
            'Pastikan Nama APJ dan Nomor SIPA terisi benar di Pengaturan Apotek agar tercetak di kop Kartu Stok PDF.',
            'Koordinasikan batch mendekati ED dengan Staf Gudang untuk prioritas rak depan atau retur PBF.',
          ],
          jikaMasalah: [
            'Resep baru belum tampil? Geser layar ke bawah untuk menyegarkan daftar.',
            'Kop Kartu Stok kosong? Minta Owner melengkapi Nama APJ & Nomor SIPA di Pengaturan Apotek.',
          ],
        ),
        (
          file: 'kartu-ringkas-gudang.pdf',
          peran: 'STAF GUDANG',
          warna: PdfColor.fromHex('#B45309'),
          akun: 'gudang1 / Demo12345',
          subjudul: 'Tempel di Rak Gudang · Penerimaan, Penataan FEFO & Opname',
          langkahUtama: [
            ('1. Terima Barang dari PBF', 'Buka tab Terima → pilih pemasok, nomor faktur, nomor batch, dan tanggal ED persis kemasan.'),
            ('2. Tata Rak Ikuti Tab FEFO', 'Buka tab Stok → ketuk tab FEFO → letakkan batch urutan teratas di bagian paling depan rak.'),
            ('3. Lakukan Stok Opname', 'Buka tab Opname → hitung fisik rak → masukkan angka fisik & tulis alasan jika ada selisih.'),
            ('4. Ajukan Pesanan Defekta', 'Buka tab Pesan → cek daftar obat stok menipis → ajukan pemesanan ke pemasok sebelum kosong.'),
            ('5. Cek Riwayat Mutasi', 'Buka tab Lainnya → Kartu Stok Obat untuk melacak keluar-masuk setiap batch.'),
          ],
          aturanPenting: [
            'Stok baru datang (ED lebih lama) WAJIB diletakkan di belakang stok lama di rak.',
            'Nomor batch dan tanggal ED saat penerimaan harus persis sama dengan fisik dus obat.',
            'Segera tindak lanjuti daftar "Perlu Cek Opname" pada Laporan Kepatuhan FEFO.',
          ],
          jikaMasalah: [
            'Kemasan hanya tulis bulan/tahun ED (misal 05/2028)? Masukkan hari terakhir bulan tersebut (31-05-2028).',
            'Stok fisik selisih dengan aplikasi? Catat pada tab Opname dengan keterangan jujur & lapor Owner.',
          ],
        ),
        (
          file: 'kartu-ringkas-owner.pdf',
          peran: 'PEMILIK APOTEK (OWNER)',
          warna: PdfColor.fromHex('#6D28D9'),
          akun: 'pemilik1 / Demo12345',
          subjudul: 'Tempel di Ruang Pemilik · Kontrol Omzet, Pajak & Kepatuhan',
          langkahUtama: [
            ('1. Cek Kesehatan Harian', 'Buka tab Beranda → lihat omzet hari ini, jumlah transaksi, defekta, dan near-expired.'),
            ('2. Tinjau Laporan & Laba', 'Buka tab Laporan (omzet & metode bayar) dan tab Keuangan (laba kotor, beban, laba bersih).'),
            ('3. Prediksi Belanja Stok', 'Buka tab AI Insight untuk melihat saran belanja obat laris beberapa minggu ke depan.'),
            ('4. Rekap Pajak Bulanan', 'Buka tab Lainnya → Laporan Pajak untuk melihat rekap PPN 12% (DPP 11/12) & PPh Final 0,5%.'),
            ('5. Atur QRIS & Wajib Pindai', 'Buka tab Lainnya → Pengaturan Apotek → unggah QRIS, atur Status PKP, & Wajib pindai batch.'),
            ('6. Unduh Bukti Audit', 'Buka tab Lainnya → Kartu Stok Obat (Unduh PDF/CSV) & Laporan Kepatuhan FEFO.'),
          ],
          aturanPenting: [
            'Selalu ketuk Simpan Semua Pengaturan setelah mengubah QRIS, Status PKP, atau sakelar Wajib pindai batch.',
            'Jika aturan tarif pajak berubah, ubah lewat Atur Tarif & Riwayat Pajak tanpa menunggu update aplikasi.',
            'Jaga tingkat kepatuhan FEFO di atas 95% agar kerugian obat kedaluwarsa tetap nol.',
          ],
          jikaMasalah: [
            'Omzet hari ini Rp0? Pastikan sudah ada transaksi hari ini atau ubah filter tanggal ke bulan ini.',
            'PPN muncul padahal Non-PKP? Matikan sakelar Status PKP di Pengaturan Apotek lalu simpan.',
          ],
        ),
      ];

      for (final k in daftarKartu) {
        final doc = pw.Document(title: 'Kartu Ringkas ${k.peran} — PharmaPOS', theme: tema);
        doc.addPage(
          pw.Page(
            pageFormat: PdfPageFormat.a4,
            margin: const pw.EdgeInsets.all(28),
            build: (ctx) => pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                // Header Kartu
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                  decoration: pw.BoxDecoration(
                    color: k.warna,
                    borderRadius: pw.BorderRadius.circular(10),
                  ),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            'KARTU RINGKAS 1 HALAMAN · PHARMAPOS v1.0.0',
                            style: pw.TextStyle(
                              color: PdfColors.white,
                              fontSize: 8.5,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                          pw.SizedBox(height: 3),
                          pw.Text(
                            'PANDUAN CEPAT ${k.peran}',
                            style: pw.TextStyle(
                              color: PdfColors.white,
                              fontSize: 18,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                          pw.SizedBox(height: 2),
                          pw.Text(
                            k.subjudul,
                            style: const pw.TextStyle(color: PdfColors.white, fontSize: 9.5),
                          ),
                        ],
                      ),
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: pw.BoxDecoration(
                          color: PdfColors.white,
                          borderRadius: pw.BorderRadius.circular(6),
                        ),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.end,
                          children: [
                            pw.Text(
                              'Akun Demo:',
                              style: pw.TextStyle(fontSize: 8, color: teksRedup),
                            ),
                            pw.Text(
                              k.akun,
                              style: pw.TextStyle(
                                fontSize: 9.5,
                                fontWeight: pw.FontWeight.bold,
                                color: k.warna,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(height: 14),

                // Tugas Harian
                pw.Text(
                  'LANGKAH KERJA HARIAN',
                  style: pw.TextStyle(
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                    color: k.warna,
                  ),
                ),
                pw.SizedBox(height: 6),
                ...k.langkahUtama.map(
                  (item) => pw.Container(
                    margin: const pw.EdgeInsets.only(bottom: 6),
                    padding: const pw.EdgeInsets.all(8),
                    decoration: pw.BoxDecoration(
                      color: PdfColor.fromHex('#F8FAFC'),
                      borderRadius: pw.BorderRadius.circular(6),
                      border: pw.Border.all(color: garis, width: 0.6),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          item.$1,
                          style: pw.TextStyle(
                            fontSize: 10,
                            fontWeight: pw.FontWeight.bold,
                            color: teksUtama,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          item.$2,
                          style: pw.TextStyle(fontSize: 9.2, color: teksUtama),
                        ),
                      ],
                    ),
                  ),
                ),
                pw.SizedBox(height: 8),

                // Kotak Perhatian
                pw.Container(
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    color: PdfColor.fromHex('#FEF3C7'),
                    borderRadius: pw.BorderRadius.circular(6),
                    border: pw.Border.all(color: PdfColor.fromHex('#D97706'), width: 0.8),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'ATURAN PENTING (WAJIB DIPATUHI)',
                        style: pw.TextStyle(
                          fontSize: 9.5,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColor.fromHex('#92400E'),
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      ...k.aturanPenting.map(
                        (a) => pw.Padding(
                          padding: const pw.EdgeInsets.only(bottom: 2),
                          child: pw.Text(
                            '• $a',
                            style: pw.TextStyle(fontSize: 9, color: PdfColor.fromHex('#78350F')),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(height: 8),

                // Kotak Jika Ada Masalah
                pw.Container(
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    color: PdfColor.fromHex('#EFF6FF'),
                    borderRadius: pw.BorderRadius.circular(6),
                    border: pw.Border.all(color: PdfColor.fromHex('#2563EB'), width: 0.8),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'JIKA ADA MASALAH CEPAT',
                        style: pw.TextStyle(
                          fontSize: 9.5,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColor.fromHex('#1E40AF'),
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      ...k.jikaMasalah.map(
                        (m) => pw.Padding(
                          padding: const pw.EdgeInsets.only(bottom: 2),
                          child: pw.Text(
                            '• $m',
                            style: pw.TextStyle(fontSize: 9, color: PdfColor.fromHex('#1E3A8A')),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                pw.Spacer(),
                pw.Divider(color: garis, thickness: 0.6),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'PharmaPOS · Panduan lengkap lihat MANUAL-BOOK-PHARMAPOS.pdf',
                      style: pw.TextStyle(fontSize: 8, color: teksRedup),
                    ),
                    pw.Text(
                      '16 Desember 2026',
                      style: pw.TextStyle(fontSize: 8, color: teksRedup),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );

        final fKartu = File('${kartuDir.path}/${k.file}');
        await fKartu.writeAsBytes(await doc.save());
        debugPrint('BERHASIL KARTU RINGKAS: ${fKartu.path}');
      }

      expect(outPdf.existsSync(), isTrue);
      expect(outPdf.lengthSync(), greaterThan(100000));
    });
  });
}

pw.Font _muatFont(List<String> kandidat) {
  for (final p in kandidat) {
    final f = File(p);
    if (f.existsSync()) {
      return pw.Font.ttf(f.readAsBytesSync().buffer.asByteData());
    }
  }
  return pw.Font.helvetica();
}

String _bersihkanTeks(String s) {
  return s
      .replaceAll(RegExp(r'\[([^\]]+)\]\([^)]+\)'), r'$1')
      .replaceAll('**', '')
      .replaceAll('`', '')
      .replaceAll('⚠', '[!]')
      .replaceAll('💡', '[Tips]')
      .replaceAll('ℹ', '[Info]');
}

pw.Widget _richTextPdf(String raw, PdfColor warna, double ukuran) {
  final cleaned = raw
      .replaceAll(RegExp(r'\[([^\]]+)\]\([^)]+\)'), r'$1')
      .replaceAll('⚠', 'PERHATIAN -')
      .replaceAll('💡', 'TIPS -')
      .replaceAll('ℹ', 'INFO -');
  final spans = <pw.InlineSpan>[];
  final regex = RegExp(r'(\*\*[^*]+\*\*|\*[^*]+\*|`[^`]+`)');
  var last = 0;
  for (final m in regex.allMatches(cleaned)) {
    if (m.start > last) {
      spans.add(pw.TextSpan(
        text: cleaned.substring(last, m.start),
        style: pw.TextStyle(color: warna, fontSize: ukuran),
      ));
    }
    final tok = m.group(0)!;
    if (tok.startsWith('**')) {
      spans.add(pw.TextSpan(
        text: tok.substring(2, tok.length - 2),
        style: pw.TextStyle(color: warna, fontSize: ukuran, fontWeight: pw.FontWeight.bold),
      ));
    } else if (tok.startsWith('*')) {
      spans.add(pw.TextSpan(
        text: tok.substring(1, tok.length - 1),
        style: pw.TextStyle(color: warna, fontSize: ukuran, fontStyle: pw.FontStyle.italic),
      ));
    } else if (tok.startsWith('`')) {
      spans.add(pw.TextSpan(
        text: tok.substring(1, tok.length - 1),
        style: pw.TextStyle(
          color: PdfColor.fromHex('#047857'),
          fontSize: ukuran - 0.5,
          fontWeight: pw.FontWeight.bold,
        ),
      ));
    }
    last = m.end;
  }
  if (last < cleaned.length) {
    spans.add(pw.TextSpan(
      text: cleaned.substring(last),
      style: pw.TextStyle(color: warna, fontSize: ukuran),
    ));
  }
  return pw.RichText(text: pw.TextSpan(children: spans));
}

pw.Widget _buatTabelPdf(
  List<List<String>> rows,
  PdfColor headerBg,
  PdfColor teksUtama,
  PdfColor garis,
) {
  return pw.TableHelper.fromTextArray(
    headers: rows.first,
    data: rows.skip(1).toList(),
    headerStyle: pw.TextStyle(
      color: PdfColors.white,
      fontSize: 9,
      fontWeight: pw.FontWeight.bold,
    ),
    headerDecoration: pw.BoxDecoration(color: headerBg),
    cellStyle: pw.TextStyle(color: teksUtama, fontSize: 8.8),
    cellPadding: const pw.EdgeInsets.symmetric(horizontal: 7, vertical: 5),
    oddRowDecoration: pw.BoxDecoration(color: PdfColor.fromHex('#F8FAFC')),
    border: pw.TableBorder.all(color: garis, width: 0.5),
  );
}
