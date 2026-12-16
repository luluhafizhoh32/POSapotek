import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Pembangun file PDF Manual Book lengkap (`docs/manual/MANUAL-BOOK-PHARMAPOS.pdf`)
/// dan 4 Kartu Ringkas 1 halaman siap cetak (`docs/manual/kartu-ringkas/*.pdf`).
///
/// Fitur PDF:
/// - Bebas bug "$1" (menggunakan replaceAllMapped)
/// - Daftar Isi, Daftar Gambar, dan rujukan silang bisa diklik (pw.Link -> pw.Anchor)
/// - Render 2 tahap agar nomor halaman otomatis tampil di kanan Daftar Isi
/// - Outline / Bookmark panel samping PDF per bab dan tugas (pw.Outline)
/// - Blok kode monospace (Courier 7,8 pt) bernomor baris untuk Lampiran F
///
/// Jalankan dari folder `mobile/`:
///   flutter test tool/bangun_pdf_manual_test.dart
void main() {
  testWidgets('Bangun PDF Manual Book (2 tahap + Link + Outline) & 4 Kartu Ringkas', (tester) async {
    await tester.runAsync(() async {
      final rootDir = Directory.current.parent.path;
      final manualDir = '$rootDir/docs/manual';
      final kartuDir = Directory('$manualDir/kartu-ringkas');
      if (!kartuDir.existsSync()) {
        kartuDir.createSync(recursive: true);
      }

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
      final fontMono = _muatFont([
        'C:/Windows/Fonts/consola.ttf',
        'C:/Windows/Fonts/cour.ttf',
        '/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf',
      ], fallback: pw.Font.courier());

      final tema = pw.ThemeData.withFont(
        base: fontReg,
        bold: fontBold,
        italic: fontItalic,
      );

      final logoFile = File('$rootDir/mobile/assets/ikon/PharmaPOS-logo-ikon-2048.png');
      final logoImg = logoFile.existsSync()
          ? pw.MemoryImage(await logoFile.readAsBytes())
          : null;

      final mdFile = File('$manualDir/MANUAL-BOOK-PHARMAPOS.md');
      final mdLines = await mdFile.readAsLines();

      // Muat cache gambar sekali agar render 2 tahap cepat
      final cacheGambar = <String, pw.MemoryImage>{};
      for (final ln in mdLines) {
        final m = RegExp(r'^!\[([^\]]*)\]\(([^)]+)\)$').firstMatch(ln.trim());
        if (m != null) {
          final rel = m.group(2)!.trim();
          final f = File('$manualDir/$rel');
          if (f.existsSync() && !cacheGambar.containsKey(rel)) {
            cacheGambar[rel] = pw.MemoryImage(await f.readAsBytes());
          }
        }
      }

      // TAHAP 1: Render bayangan untuk mencatat nomor halaman setiap Anchor
      final halamanAnchor = <String, int>{};
      final docTahap1 = _bangunDokumenPdf(
        mdLines: mdLines,
        tema: tema,
        fontMono: fontMono,
        logoImg: logoImg,
        cacheGambar: cacheGambar,
        halamanAnchor: halamanAnchor,
        rekamHalaman: true,
      );
      await docTahap1.doc.save();

      // TAHAP 2: Render final dengan nomor halaman asli di Daftar Isi & Daftar Gambar
      final hasilFinal = _bangunDokumenPdf(
        mdLines: mdLines,
        tema: tema,
        fontMono: fontMono,
        logoImg: logoImg,
        cacheGambar: cacheGambar,
        halamanAnchor: halamanAnchor,
        rekamHalaman: false,
      );
      final outPdf = File('$manualDir/MANUAL-BOOK-PHARMAPOS.pdf');
      final pdfBytes = await hasilFinal.doc.save();
      await outPdf.writeAsBytes(pdfBytes);
      debugPrint(
        'BERHASIL PDF MANUAL: ${outPdf.path} (${(pdfBytes.length / (1024 * 1024)).toStringAsFixed(2)} MB, '
        '${hasilFinal.jumlahGambar} gambar, ${hasilFinal.jumlahTautan} tautan internal, '
        '${hasilFinal.jumlahOutline} bookmark/outline, ${halamanAnchor.length} anchor terekam)',
      );

      // Bangun 4 Kartu Ringkas 1 Halaman A4 per Peran (tanpa Deklarasi AI)
      await _bangunKartuRingkas(kartuDir, tema);

      expect(outPdf.existsSync(), isTrue);
      expect(outPdf.lengthSync(), greaterThan(100000));
      expect(hasilFinal.jumlahTautan, greaterThanOrEqualTo(20));
      expect(hasilFinal.jumlahOutline, greaterThanOrEqualTo(10));
    });
  });
}

String slugify(String text) {
  final tanpaLink = text.replaceAllMapped(
    RegExp(r'\[([^\]]+)\]\([^)]+\)'),
    (m) => m[1]!,
  );
  return tanpaLink
      .toLowerCase()
      .replaceAll(RegExp(r'[`*_~]'), '')
      .replaceAll(RegExp(r'[^a-z0-9\s-]'), '')
      .trim()
      .replaceAll(RegExp(r'\s+'), '-');
}

({pw.Document doc, int jumlahGambar, int jumlahTautan, int jumlahOutline}) _bangunDokumenPdf({
  required List<String> mdLines,
  required pw.ThemeData tema,
  required pw.Font fontMono,
  required pw.MemoryImage? logoImg,
  required Map<String, pw.MemoryImage> cacheGambar,
  required Map<String, int> halamanAnchor,
  required bool rekamHalaman,
}) {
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
            pw.Image(logoImg, width: 84, height: 84),
            pw.SizedBox(height: 20),
          ],
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.symmetric(vertical: 26, horizontal: 24),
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
                  style: pw.TextStyle(color: hijauMuda, fontSize: 13),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 26),
          pw.Text(
            'Panduan Bergambar Langkah demi Langkah untuk Pengguna Awam',
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(color: teksUtama, fontSize: 13.5, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 20),
          _buatTabelPdf(
            [
              ['Informasi Dokumen', 'Keterangan'],
              ['Versi Aplikasi', 'PharmaPOS v1.0.0'],
              ['Tanggal Pembaruan', '16 Desember 2026'],
              ['Peran Pengguna', 'Kasir · Apoteker (APA) · Staf Gudang · Pemilik (Owner)'],
              ['Kelengkapan', 'Daftar Isi & Gambar Berhyperlink, Tangkapan Layar Beranotasi, Lampiran Kode Inti'],
            ],
            hijauUtama,
            teksUtama,
            garis,
          ),
          pw.Spacer(),
          pw.Text(
            'Siap Cetak A4 · Disusun untuk Pelatihan & Operasional Harian Apotek',
            style: pw.TextStyle(color: teksRedup, fontSize: 9.5, fontStyle: pw.FontStyle.italic),
          ),
        ],
      ),
    ),
  );

  final widgets = <pw.Widget>[];
  var i = 0;
  var skipMeta = true;
  var jumlahGambar = 0;
  var jumlahTautan = 0;
  var jumlahOutline = 0;
  var dalamDaftarIsi = false;

  pw.Widget catatAnchor(String anchorName, pw.Widget child) {
    return pw.Anchor(
      name: anchorName,
      child: pw.Builder(
        builder: (ctx) {
          if (rekamHalaman && !halamanAnchor.containsKey(anchorName)) {
            halamanAnchor[anchorName] = ctx.pageNumber + 1; // +1 karena halaman 1 adalah Sampul
          }
          return child;
        },
      ),
    );
  }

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

    // Blok kode fenced (```dart / ```sql / ```typescript) untuk Lampiran F
    if (trimmed.startsWith('```')) {
      final codeLines = <String>[];
      i++;
      while (i < mdLines.length && !mdLines[i].trim().startsWith('```')) {
        codeLines.add(mdLines[i]);
        i++;
      }
      i++;
      if (codeLines.isNotEmpty) {
        // Pecah blok kode sangat panjang per 36 baris agar tidak meluber dari 1 halaman A4
        const maksBarisPerKotak = 36;
        for (var start = 0; start < codeLines.length; start += maksBarisPerKotak) {
          final end = (start + maksBarisPerKotak < codeLines.length)
              ? start + maksBarisPerKotak
              : codeLines.length;
          final potongan = codeLines.sublist(start, end);
          widgets.add(
            pw.Container(
              width: double.infinity,
              margin: const pw.EdgeInsets.symmetric(vertical: 4),
              padding: const pw.EdgeInsets.all(8),
              decoration: pw.BoxDecoration(
                color: PdfColor.fromHex('#F8FAFC'),
                border: pw.Border(
                  left: pw.BorderSide(color: hijauUtama, width: 2.5),
                  top: pw.BorderSide(color: garis, width: 0.5),
                  right: pw.BorderSide(color: garis, width: 0.5),
                  bottom: pw.BorderSide(color: garis, width: 0.5),
                ),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  if (start > 0)
                    pw.Padding(
                      padding: const pw.EdgeInsets.only(bottom: 4),
                      child: pw.Text(
                        '(lanjutan)',
                        style: pw.TextStyle(
                          fontSize: 7.5,
                          fontStyle: pw.FontStyle.italic,
                          color: teksRedup,
                        ),
                      ),
                    ),
                  ...potongan.map(
                    (ln) => pw.Text(
                      ln,
                      style: pw.TextStyle(
                        font: fontMono,
                        fontSize: 7.6,
                        color: PdfColor.fromHex('#0F172A'),
                        lineSpacing: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }
      }
      continue;
    }

    // Gambar Markdown
    final imgMatch = RegExp(r'^!\[([^\]]*)\]\(([^)]+)\)$').firstMatch(trimmed);
    if (imgMatch != null) {
      final alt = imgMatch.group(1)!.trim();
      final rel = imgMatch.group(2)!.trim();
      String caption = alt;
      if (i + 1 < mdLines.length && mdLines[i + 1].trim().startsWith('*Gambar ')) {
        i++;
        caption = mdLines[i].trim().replaceAll(RegExp(r'^\*|\*$'), '');
      }
      final mem = cacheGambar[rel];
      if (mem != null) {
        jumlahGambar++;
        final gNum = RegExp(r'^Gambar\s+(\d+)', caseSensitive: false).firstMatch(caption);
        final imgAnchor = gNum != null ? 'gambar-${gNum.group(1)}' : 'gambar-$jumlahGambar';
        widgets.add(
          catatAnchor(
            imgAnchor,
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 6, bottom: 10),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Container(
                    decoration: pw.BoxDecoration(border: pw.Border.all(color: garis, width: 0.7)),
                    child: pw.Image(mem, width: 188, fit: pw.BoxFit.contain),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    _bersihkanTeks(caption),
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(fontSize: 8.6, color: teksRedup, fontStyle: pw.FontStyle.italic),
                  ),
                ],
              ),
            ),
          ),
        );
      }
      i++;
      continue;
    }

    // Heading 2 -> Anchor + Outline level 0
    if (trimmed.startsWith('## ')) {
      final judulAsli = trimmed.substring(3).trim();
      final judul = _bersihkanTeks(judulAsli);
      final slug = slugify(judulAsli);
      dalamDaftarIsi = (judul == 'Daftar Isi');

      if (widgets.isNotEmpty &&
          (judul.startsWith('Bab ') ||
              judul == 'Daftar Gambar' ||
              judul == 'Cara Membaca Panduan Ini' ||
              judul == 'Mengenal PharmaPOS dalam 1 Halaman' ||
              judul.startsWith('Lampiran A') ||
              judul.startsWith('Lampiran F'))) {
        widgets.add(pw.NewPage());
      }
      jumlahOutline++;
      widgets.add(
        pw.Outline(
          name: slug,
          title: judul,
          level: 0,
          child: catatAnchor(
            slug,
            pw.Container(
              width: double.infinity,
              margin: const pw.EdgeInsets.only(top: 8, bottom: 8),
              padding: const pw.EdgeInsets.only(bottom: 4),
              decoration: pw.BoxDecoration(
                border: pw.Border(
                  bottom: pw.BorderSide(color: PdfColor.fromHex('#A7F3D0'), width: 1.5),
                ),
              ),
              child: pw.Text(
                judul,
                style: pw.TextStyle(fontSize: 14.5, fontWeight: pw.FontWeight.bold, color: hijauUtama),
              ),
            ),
          ),
        ),
      );
      i++;
      continue;
    }

    // Heading 3 -> Anchor + Outline level 1
    if (trimmed.startsWith('### ')) {
      final judulAsli = trimmed.substring(4).trim();
      final judul = _bersihkanTeks(judulAsli);
      final slug = slugify(judulAsli);
      jumlahOutline++;
      widgets.add(
        pw.Outline(
          name: slug,
          title: judul,
          level: 1,
          child: catatAnchor(
            slug,
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 9, bottom: 4),
              child: pw.Text(
                judul,
                style: pw.TextStyle(
                  fontSize: 11.8,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColor.fromHex('#0F172A'),
                ),
              ),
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
      final resRich = _bangunParagrafBertautan(teks, warnaTeks, hijauUtama, 9.4);
      jumlahTautan += resRich.jumlahTautan;
      widgets.add(
        pw.Container(
          width: double.infinity,
          margin: const pw.EdgeInsets.symmetric(vertical: 5),
          padding: const pw.EdgeInsets.all(8.5),
          decoration: pw.BoxDecoration(
            color: latar,
            border: pw.Border(
              left: pw.BorderSide(color: aksen, width: 3.5),
              top: pw.BorderSide(color: aksen, width: 0.4),
              right: pw.BorderSide(color: aksen, width: 0.4),
              bottom: pw.BorderSide(color: aksen, width: 0.4),
            ),
          ),
          child: resRich.widget,
        ),
      );
      continue;
    }

    // Tabel Markdown (termasuk Daftar Gambar yang punya tautan [Gambar N](#gambar-N))
    if (trimmed.startsWith('|')) {
      final rows = <List<String>>[];
      while (i < mdLines.length && mdLines[i].trim().startsWith('|')) {
        final rLine = mdLines[i].trim();
        if (!RegExp(r'^\|[\s\-:|]+\|$').hasMatch(rLine)) {
          rows.add(
            rLine.replaceAll(RegExp(r'^\||\|$'), '').split('|').map((c) => c.trim()).toList(),
          );
        }
        i++;
      }
      if (rows.isNotEmpty) {
        final tblRes = _buatTabelPdfBertautan(rows, hijauUtama, teksUtama, garis, halamanAnchor);
        jumlahTautan += tblRes.jumlahTautan;
        widgets.add(pw.Padding(padding: const pw.EdgeInsets.symmetric(vertical: 5), child: tblRes.widget));
      }
      continue;
    }

    // Baris Daftar Isi bernomor dengan tautan klik + nomor halaman titik-titik
    final numMatch = RegExp(r'^(\d+)\.\s+(.*)$').firstMatch(trimmed);
    if (numMatch != null) {
      final no = numMatch.group(1)!;
      final isi = numMatch.group(2)!;
      final linkOnly = RegExp(r'^\[([^\]]+)\]\(#([^)]+)\)$').firstMatch(isi.trim());
      if (dalamDaftarIsi && linkOnly != null) {
        final label = _bersihkanTeks(linkOnly.group(1)!);
        final dest = linkOnly.group(2)!;
        final hal = halamanAnchor[dest];
        jumlahTautan++;
        widgets.add(
          pw.Link(
            destination: dest,
            child: pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 2.5, horizontal: 4),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.SizedBox(
                    width: 22,
                    child: pw.Text(
                      '$no.',
                      style: pw.TextStyle(fontSize: 9.8, fontWeight: pw.FontWeight.bold, color: hijauUtama),
                    ),
                  ),
                  pw.Text(
                    label,
                    style: pw.TextStyle(
                      fontSize: 9.8,
                      color: hijauUtama,
                      decoration: pw.TextDecoration.underline,
                    ),
                  ),
                  pw.Expanded(
                    child: pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 6),
                      child: pw.Text(
                        '.' * 90,
                        maxLines: 1,
                        overflow: pw.TextOverflow.clip,
                        style: pw.TextStyle(fontSize: 8, color: garis),
                      ),
                    ),
                  ),
                  pw.Text(
                    hal != null ? '$hal' : '',
                    style: pw.TextStyle(fontSize: 9.8, fontWeight: pw.FontWeight.bold, color: teksUtama),
                  ),
                ],
              ),
            ),
          ),
        );
      } else {
        final resRich = _bangunParagrafBertautan(isi, teksUtama, hijauUtama, 9.8);
        jumlahTautan += resRich.jumlahTautan;
        widgets.add(
          pw.Padding(
            padding: const pw.EdgeInsets.only(left: 8, top: 2.5, bottom: 2.5),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.SizedBox(
                  width: 20,
                  child: pw.Text(
                    '$no.',
                    style: pw.TextStyle(fontSize: 9.8, fontWeight: pw.FontWeight.bold, color: hijauUtama),
                  ),
                ),
                pw.Expanded(child: resRich.widget),
              ],
            ),
          ),
        );
      }
      i++;
      continue;
    }

    // Bullet list (termasuk sub-item Daftar Isi)
    final bulMatch = RegExp(r'^(\s*)-\s+(.*)$').firstMatch(raw);
    if (bulMatch != null) {
      final isSub = (bulMatch.group(1)?.length ?? 0) >= 2;
      final isi = bulMatch.group(2)!.trim();
      final linkOnly = RegExp(r'^\[([^\]]+)\]\(#([^)]+)\)$').firstMatch(isi);
      if (dalamDaftarIsi && linkOnly != null) {
        final label = _bersihkanTeks(linkOnly.group(1)!);
        final dest = linkOnly.group(2)!;
        final hal = halamanAnchor[dest];
        jumlahTautan++;
        widgets.add(
          pw.Link(
            destination: dest,
            child: pw.Padding(
              padding: pw.EdgeInsets.only(left: isSub ? 28 : 16, top: 1.5, bottom: 1.5, right: 4),
              child: pw.Row(
                children: [
                  pw.Text('• ', style: pw.TextStyle(fontSize: 9, color: hijauUtama)),
                  pw.Text(
                    label,
                    style: pw.TextStyle(
                      fontSize: 9,
                      color: hijauUtama,
                      decoration: pw.TextDecoration.underline,
                    ),
                  ),
                  pw.Expanded(
                    child: pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 5),
                      child: pw.Text(
                        '.' * 80,
                        maxLines: 1,
                        overflow: pw.TextOverflow.clip,
                        style: pw.TextStyle(fontSize: 7.5, color: garis),
                      ),
                    ),
                  ),
                  pw.Text(
                    hal != null ? '$hal' : '',
                    style: pw.TextStyle(fontSize: 9, color: teksRedup),
                  ),
                ],
              ),
            ),
          ),
        );
      } else {
        final resRich = _bangunParagrafBertautan(isi, teksUtama, hijauUtama, 9.6);
        jumlahTautan += resRich.jumlahTautan;
        widgets.add(
          pw.Padding(
            padding: pw.EdgeInsets.only(left: isSub ? 26 : 12, top: 2, bottom: 2),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.SizedBox(
                  width: 12,
                  child: pw.Text(
                    isSub ? 'o' : '•',
                    style: pw.TextStyle(fontSize: 9.6, fontWeight: pw.FontWeight.bold, color: hijauUtama),
                  ),
                ),
                pw.Expanded(child: resRich.widget),
              ],
            ),
          ),
        );
      }
      i++;
      continue;
    }

    // Paragraf biasa (mendukung tautan klik seperti "[↑ Kembali ke Daftar Isi](#daftar-isi)")
    final linkSingle = RegExp(r'^\[([^\]]+)\]\(#([^)]+)\)$').firstMatch(trimmed);
    if (linkSingle != null) {
      jumlahTautan++;
      widgets.add(
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 6, bottom: 4),
          child: pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Link(
              destination: linkSingle.group(2)!,
              child: pw.Text(
                _bersihkanTeks(linkSingle.group(1)!),
                style: pw.TextStyle(
                  fontSize: 8.8,
                  fontWeight: pw.FontWeight.bold,
                  color: hijauUtama,
                  decoration: pw.TextDecoration.underline,
                ),
              ),
            ),
          ),
        ),
      );
      i++;
      continue;
    }

    final resRich = _bangunParagrafBertautan(trimmed, teksUtama, hijauUtama, 9.8);
    jumlahTautan += resRich.jumlahTautan;
    widgets.add(pw.Padding(padding: const pw.EdgeInsets.symmetric(vertical: 2.5), child: resRich.widget));
    i++;
  }

  pdfManual.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(40, 44, 40, 44),
      maxPages: 180,
      header: (ctx) => pw.Container(
        alignment: pw.Alignment.centerRight,
        margin: const pw.EdgeInsets.only(bottom: 8),
        padding: const pw.EdgeInsets.only(bottom: 4),
        decoration: pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: garis, width: 0.6))),
        child: pw.Text('Buku Panduan Pengguna PharmaPOS · v1.0.0', style: pw.TextStyle(fontSize: 8.5, color: teksRedup)),
      ),
      footer: (ctx) => pw.Container(
        margin: const pw.EdgeInsets.only(top: 8),
        padding: const pw.EdgeInsets.only(top: 4),
        decoration: pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: garis, width: 0.6))),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text('PharmaPOS — Aplikasi Kasir & Manajemen Apotek', style: pw.TextStyle(fontSize: 8.5, color: teksRedup)),
            pw.Text(
              'Halaman ${ctx.pageNumber + 1} dari ${ctx.pagesCount + 1}',
              style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: teksUtama),
            ),
          ],
        ),
      ),
      build: (ctx) => widgets,
    ),
  );

  return (
    doc: pdfManual,
    jumlahGambar: jumlahGambar,
    jumlahTautan: jumlahTautan,
    jumlahOutline: jumlahOutline,
  );
}

pw.Font _muatFont(List<String> kandidat, {pw.Font? fallback}) {
  for (final p in kandidat) {
    final f = File(p);
    if (f.existsSync()) {
      return pw.Font.ttf(f.readAsBytesSync().buffer.asByteData());
    }
  }
  return fallback ?? pw.Font.helvetica();
}

String _bersihkanTeks(String s) {
  return s
      .replaceAllMapped(RegExp(r'\[([^\]]+)\]\(([^)]+)\)'), (m) => m[1]!)
      .replaceAll('**', '')
      .replaceAll('`', '')
      .replaceAll('⚠', '[!]')
      .replaceAll('💡', '[Tips]')
      .replaceAll('ℹ', '[Info]');
}

/// Membangun paragraf dengan dukungan bold, italic, code, DAN tautan internal [Teks](#anchor) yang bisa diklik!
({pw.Widget widget, int jumlahTautan}) _bangunParagrafBertautan(
  String raw,
  PdfColor warna,
  PdfColor warnaLink,
  double ukuran,
) {
  final cleaned = raw
      .replaceAll('⚠', 'PERHATIAN -')
      .replaceAll('💡', 'TIPS -')
      .replaceAll('ℹ', 'INFO -');
  final linkRe = RegExp(r'\[([^\]]+)\]\(#([^)]+)\)');
  final matches = linkRe.allMatches(cleaned).toList();

  if (matches.isEmpty) {
    return (widget: _richTextPdfTanpaLink(cleaned, warna, ukuran), jumlahTautan: 0);
  }

  final spans = <pw.InlineSpan>[];
  var last = 0;
  for (final m in matches) {
    if (m.start > last) {
      spans.addAll(_parseInlineSpans(cleaned.substring(last, m.start), warna, ukuran));
    }
    final label = _bersihkanTeks(m.group(1)!);
    final dest = m.group(2)!;
    spans.add(
      pw.WidgetSpan(
        baseline: -1.5,
        child: pw.Link(
          destination: dest,
          child: pw.Text(
            label,
            style: pw.TextStyle(
              color: warnaLink,
              fontSize: ukuran,
              fontWeight: pw.FontWeight.bold,
              decoration: pw.TextDecoration.underline,
            ),
          ),
        ),
      ),
    );
    last = m.end;
  }
  if (last < cleaned.length) {
    spans.addAll(_parseInlineSpans(cleaned.substring(last), warna, ukuran));
  }
  return (widget: pw.RichText(text: pw.TextSpan(children: spans)), jumlahTautan: matches.length);
}

List<pw.InlineSpan> _parseInlineSpans(String text, PdfColor warna, double ukuran) {
  final spans = <pw.InlineSpan>[];
  final regex = RegExp(r'(\*\*[^*]+\*\*|\*[^*]+\*|`[^`]+`)');
  var last = 0;
  for (final m in regex.allMatches(text)) {
    if (m.start > last) {
      spans.add(pw.TextSpan(
        text: text.substring(last, m.start),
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
  if (last < text.length) {
    spans.add(pw.TextSpan(
      text: text.substring(last),
      style: pw.TextStyle(color: warna, fontSize: ukuran),
    ));
  }
  return spans;
}

pw.Widget _richTextPdfTanpaLink(String cleaned, PdfColor warna, double ukuran) {
  final tanpaLink = cleaned.replaceAllMapped(
    RegExp(r'\[([^\]]+)\]\(([^)]+)\)'),
    (m) => m[1]!,
  );
  return pw.RichText(text: pw.TextSpan(children: _parseInlineSpans(tanpaLink, warna, ukuran)));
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
    headerStyle: pw.TextStyle(color: PdfColors.white, fontSize: 9, fontWeight: pw.FontWeight.bold),
    headerDecoration: pw.BoxDecoration(color: headerBg),
    cellStyle: pw.TextStyle(color: teksUtama, fontSize: 8.6),
    cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4.5),
    oddRowDecoration: pw.BoxDecoration(color: PdfColor.fromHex('#F8FAFC')),
    border: pw.TableBorder.all(color: garis, width: 0.5),
  );
}

({pw.Widget widget, int jumlahTautan}) _buatTabelPdfBertautan(
  List<List<String>> rows,
  PdfColor headerBg,
  PdfColor teksUtama,
  PdfColor garis,
  Map<String, int> halamanAnchor,
) {
  var tautan = 0;
  final tableRows = <pw.TableRow>[];
  for (var rIdx = 0; rIdx < rows.length; rIdx++) {
    final isHeader = rIdx == 0;
    final cells = rows[rIdx];
    tableRows.add(
      pw.TableRow(
        decoration: pw.BoxDecoration(
          color: isHeader
              ? headerBg
              : (rIdx.isEven ? PdfColor.fromHex('#F8FAFC') : PdfColors.white),
        ),
        children: cells.map((cell) {
          if (isHeader) {
            return pw.Padding(
              padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
              child: pw.Text(
                _bersihkanTeks(cell),
                style: pw.TextStyle(color: PdfColors.white, fontSize: 8.8, fontWeight: pw.FontWeight.bold),
              ),
            );
          }
          final linkMatch = RegExp(r'^\[([^\]]+)\]\(#([^)]+)\)$').firstMatch(cell.trim());
          if (linkMatch != null) {
            tautan++;
            final dest = linkMatch.group(2)!;
            final hal = halamanAnchor[dest];
            final label = _bersihkanTeks(linkMatch.group(1)!);
            return pw.Padding(
              padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4.5),
              child: pw.Link(
                destination: dest,
                child: pw.Text(
                  hal != null ? '$label (hal. $hal)' : label,
                  style: pw.TextStyle(
                    color: headerBg,
                    fontSize: 8.5,
                    fontWeight: pw.FontWeight.bold,
                    decoration: pw.TextDecoration.underline,
                  ),
                ),
              ),
            );
          }
          final rich = _bangunParagrafBertautan(cell, teksUtama, headerBg, 8.5);
          tautan += rich.jumlahTautan;
          return pw.Padding(
            padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4.5),
            child: rich.widget,
          );
        }).toList(),
      ),
    );
  }
  return (
    widget: pw.Table(
      border: pw.TableBorder.all(color: garis, width: 0.5),
      children: tableRows,
    ),
    jumlahTautan: tautan,
  );
}

Future<void> _bangunKartuRingkas(Directory kartuDir, pw.ThemeData tema) async {
  final teksUtama = PdfColor.fromHex('#1E293B');
  final teksRedup = PdfColor.fromHex('#64748B');
  final garis = PdfColor.fromHex('#CBD5E1');

  final daftarKartu = [
    (
      file: 'kartu-ringkas-kasir.pdf',
      peran: 'KASIR',
      warna: PdfColor.fromHex('#047857'),
      akun: 'kasir1 / Demo12345',
      subjudul: 'Tempel di Meja Kasir · Alur Cepat Layanan, FEFO & Pembayaran',
      langkahUtama: [
        ('1. Obat Bebas & Bayar Tunai', 'Cari obat → ketuk kartu/tombol + → ketuk Lihat Keranjang → periksa kotak hijau "Ambil: ..." → ketuk Bayar → pilih Tunai → ketuk Rp50.000 / Uang pas → ketuk Simpan Penjualan.'),
        ('2. Tahan & Lanjutkan Transaksi', 'Di Keranjang ketuk Tahan → isi label pelanggan (misal "Ibu baju merah") → ketuk Tahan. Buka tab Ditahan → ketuk Lanjutkan saat pelanggan kembali.'),
        ('3. Pembayaran QRIS / Debit / Transfer', 'Di panel Pembayaran pilih QRIS / E-Wallet, Debit, atau Transfer → pastikan uang masuk → ketuk Pembayaran Sudah Diterima.'),
        ('4. Obat Keras (Logo K Merah)', 'Wajib resep dokter! Ketuk Pilih Resep Terverifikasi atau Isi Data Resep (nomor, dokter, pasien, tanggal) → Simpan Resep → Bayar.'),
        ('5. Struk, Riwayat & Ganti Shift', 'Ketuk Cetak Lembar Ambil Barang (FEFO) / Cetak Struk / Transaksi Baru. Cek tab Riwayat untuk cetak ulang; keluar akun di tab Akun.'),
      ],
      aturanPenting: [
        'Dilarang menjual Obat Keras (lingkaran merah huruf K) tanpa data resep dokter.',
        'Selalu ambil fisik obat dari batch sesuai instruksi hijau FEFO (kedaluwarsa terdekat keluar dulu).',
        'Untuk QRIS/Transfer, pastikan bukti transfer sesuai nominal sebelum mengetuk Pembayaran Sudah Diterima.',
      ],
      jikaMasalah: [
        'Tombol Bayar terkunci? Cek apakah ada Obat Keras yang belum dilengkapi data resepnya.',
        'Gambar QRIS kosong? Minta Owner mengunggah QRIS di menu Pengaturan.',
      ],
    ),
    (
      file: 'kartu-ringkas-apoteker.pdf',
      peran: 'APOTEKER (APA)',
      warna: PdfColor.fromHex('#0369A1'),
      akun: 'apoteker1 / Demo12345',
      subjudul: 'Tempel di Meja Apoteker · Pengesahan Stok, Cek AI Resep & Near-expired',
      langkahUtama: [
        ('1. Sahkan Pengurangan Stok (Tab Pengesahan)', 'Buka tab Pengesahan → pilih pengajuan Menunggu dari Gudang (rusak/kedaluwarsa/selisih opname) → periksa foto & jumlah → ketuk Sahkan / Kembalikan / Tolak.'),
        ('2. Verifikasi Resep & Cek Interaksi (Tab Cek AI)', 'Buka tab Cek AI → isi pasien & dokter → Tambah Obat → ketuk Cek Interaksi AI → jika Aman ketuk Verifikasi & Kirim ke Kasir; jika Tinggi ketuk Tolak Resep.'),
        ('3. Pantau Obat Mendekati ED (Tab Near-expired)', 'Buka tab Near-expired setiap pagi → cek batch kurang dari 90 hari ED → koordinasikan retur PBF atau prioritas rak depan.'),
        ('4. Audit Kartu Stok & Kepatuhan FEFO', 'Buka tab Lainnya → Kartu Stok (Unduh PDF/CSV) atau Kepatuhan FEFO untuk memantau penyimpangan FEFO.'),
      ],
      aturanPenting: [
        'Tab Pengesahan adalah untuk pengesahan pengurangan stok dari Gudang, sedangkan verifikasi resep ada di tab Cek AI.',
        'Hasil Cek Interaksi AI adalah alat bantu klinis; keputusan akhir tetap menjadi tanggung jawab Apoteker.',
      ],
      jikaMasalah: [
        'Kop Kartu Stok PDF belum mencantumkan SIPA? Minta Owner melengkapi Nama APJ & SIPA di Pengaturan.',
      ],
    ),
    (
      file: 'kartu-ringkas-gudang.pdf',
      peran: 'STAF GUDANG',
      warna: PdfColor.fromHex('#B45309'),
      akun: 'gudang1 / Demo12345',
      subjudul: 'Tempel di Rak Gudang · Penerimaan PBF, Opname, Pengajuan & FEFO',
      langkahUtama: [
        ('1. Terima Barang dari PBF (Tab Penerimaan)', 'Pilih pemasok, nomor faktur, tanggal → tambah barang beserta nomor batch & ED persis kemasan → Simpan Penerimaan → ikuti saran penataan rak.'),
        ('2. Stok Opname Fisik (Tab Opname)', 'Hitung fisik rak → ketuk Sesuai atau Tandai Semua Sesuai → isi angka fisik & alasan jika ada selisih → kirim selisih ke Apoteker.'),
        ('3. Ajukan Pengurangan Stok (Tab Pengajuan)', 'Ketuk Ajukan untuk obat rusak, kedaluwarsa, hilang, atau retur PBF → isi alasan & foto → Kirim Pengajuan ke Apoteker.'),
        ('4. Tata Rak FEFO, Defekta & Surat Pesanan', 'Buka tab Lainnya → Stok & Barang (tab FEFO & Tambah Barang), Defekta, Surat Pesanan (SP), dan Kartu Stok.'),
      ],
      aturanPenting: [
        'Tab Pengajuan adalah untuk pengurangan stok (rusak/kedaluwarsa/retur), BUKAN pemesanan ke PBF. Pemesanan ada di Lainnya → Defekta & Surat Pesanan (SP).',
        'Stok baru datang (ED lebih lama) wajib diletakkan di belakang stok lama pada rak.',
      ],
      jikaMasalah: [
        'Pengajuan dikembalikan Apoteker? Buka kartu berstatus Dikembalikan di tab Pengajuan, perbaiki data/foto, lalu kirim ulang.',
      ],
    ),
    (
      file: 'kartu-ringkas-owner.pdf',
      peran: 'PEMILIK APOTEK (OWNER)',
      warna: PdfColor.fromHex('#6D28D9'),
      akun: 'pemilik1 / Demo12345',
      subjudul: 'Tempel di Ruang Pemilik · Beranda, Laporan, Keuangan, Pajak & Pengaturan',
      langkahUtama: [
        ('1. Pantau Beranda & Laporan Operasional', 'Cek omzet hari ini di Beranda; buka tab Laporan untuk Omzet, Margin, Fast/Slow, Gol. Khusus, dan Unduh CSV.'),
        ('2. Tinjau Keuangan & Neraca Saldo', 'Buka tab Keuangan → cek Laba Rugi bulan penuh, Neraca Saldo (pastikan Seimbang), Utang Usaha, Jurnal Manual, dan Tutup Periode.'),
        ('3. AI Insight & Asisten AI', 'Buka tab AI Insight untuk prediksi kebutuhan stok 7 hari dan ketuk Asisten AI untuk menanyakan ringkasan omzet/laba.'),
        ('4. Pajak, QRIS, Wajib Pindai & Pengguna', 'Buka tab Lainnya → Pengaturan (QRIS, Status PKP, Atur Tarif & Riwayat Pajak, Wajib pindai batch), Pengguna, Kartu Stok, Kepatuhan FEFO, dan Jejak Audit.'),
      ],
      aturanPenting: [
        'Selalu ketuk Simpan Semua Pengaturan setelah mengubah QRIS, Status PKP, atau sakelar Wajib pindai batch.',
        'Jaga tingkat kepatuhan FEFO di atas 95% agar kerugian obat kedaluwarsa tetap nol.',
      ],
      jikaMasalah: [
        'PPN muncul di struk padahal Non-PKP? Matikan sakelar Status PKP di Pengaturan lalu simpan.',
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
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(vertical: 14, horizontal: 16),
              decoration: pw.BoxDecoration(color: k.warna, borderRadius: pw.BorderRadius.circular(10)),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('KARTU RINGKAS 1 HALAMAN · PHARMAPOS v1.0.0',
                          style: pw.TextStyle(color: PdfColors.white, fontSize: 8.5, fontWeight: pw.FontWeight.bold)),
                      pw.SizedBox(height: 3),
                      pw.Text('PANDUAN CEPAT ${k.peran}',
                          style: pw.TextStyle(color: PdfColors.white, fontSize: 17.5, fontWeight: pw.FontWeight.bold)),
                      pw.SizedBox(height: 2),
                      pw.Text(k.subjudul, style: const pw.TextStyle(color: PdfColors.white, fontSize: 9.2)),
                    ],
                  ),
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: pw.BoxDecoration(color: PdfColors.white, borderRadius: pw.BorderRadius.circular(6)),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Text('Akun Demo:', style: pw.TextStyle(fontSize: 8, color: teksRedup)),
                        pw.Text(k.akun, style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: k.warna)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 12),
            pw.Text('LANGKAH KERJA HARIAN', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: k.warna)),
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
                    pw.Text(item.$1, style: pw.TextStyle(fontSize: 9.8, fontWeight: pw.FontWeight.bold, color: teksUtama)),
                    pw.SizedBox(height: 2),
                    pw.Text(item.$2, style: pw.TextStyle(fontSize: 9, color: teksUtama)),
                  ],
                ),
              ),
            ),
            pw.SizedBox(height: 8),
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
                  pw.Text('ATURAN PENTING (WAJIB DIPATUHI)',
                      style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('#92400E'))),
                  pw.SizedBox(height: 4),
                  ...k.aturanPenting.map((a) => pw.Padding(
                        padding: const pw.EdgeInsets.only(bottom: 2),
                        child: pw.Text('• $a', style: pw.TextStyle(fontSize: 9, color: PdfColor.fromHex('#78350F'))),
                      )),
                ],
              ),
            ),
            pw.SizedBox(height: 8),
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
                  pw.Text('JIKA ADA MASALAH CEPAT',
                      style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('#1E40AF'))),
                  pw.SizedBox(height: 4),
                  ...k.jikaMasalah.map((m) => pw.Padding(
                        padding: const pw.EdgeInsets.only(bottom: 2),
                        child: pw.Text('• $m', style: pw.TextStyle(fontSize: 9, color: PdfColor.fromHex('#1E3A8A'))),
                      )),
                ],
              ),
            ),
            pw.Spacer(),
            pw.Divider(color: garis, thickness: 0.6),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('PharmaPOS · Panduan lengkap lihat MANUAL-BOOK-PHARMAPOS.pdf',
                    style: pw.TextStyle(fontSize: 8, color: teksRedup)),
                pw.Text('16 Desember 2026', style: pw.TextStyle(fontSize: 8, color: teksRedup)),
              ],
            ),
          ],
        ),
      ),
    );
    await File('${kartuDir.path}/${k.file}').writeAsBytes(await doc.save());
  }
}
