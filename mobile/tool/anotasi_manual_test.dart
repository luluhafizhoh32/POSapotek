import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// Skrip anotasi gambar otomatis untuk Manual Book PharmaPOS.
/// Membaca `docs/manual/gambar/langkah.json` dan PNG mentah di
/// `docs/manual/gambar/mentah/`, lalu menghasilkan PNG beranotasi di
/// `docs/manual/gambar/anotasi/`.
///
/// Jalankan dari folder `mobile/`:
///   flutter test tool/anotasi_manual_test.dart
void main() {
  testWidgets('Anotasi seluruh screenshot Manual Book PharmaPOS', (tester) async {
    await tester.runAsync(() async {
      // Muat font TrueType asli (Segoe UI Bold / Roboto) agar angka & label tidak jadi kotak Ahem
      for (final fontPath in const [
        'C:/Windows/Fonts/segoeuib.ttf',
        'C:/Windows/Fonts/arialbd.ttf',
        '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',
      ]) {
        final f = File(fontPath);
        if (f.existsSync()) {
          await ui.loadFontFromList(await f.readAsBytes(), fontFamily: 'AnotasiFont');
          break;
        }
      }

      final rootRepo = Directory.current.parent.path;
      final berkasJson = File('$rootRepo/docs/manual/gambar/langkah.json');
      if (!berkasJson.existsSync()) {
        fail('File langkah.json tidak ditemukan di ${berkasJson.path}. '
            'Jalankan dulu integration_test/manual_book/manual_book_capture_test.dart');
      }

      final data = jsonDecode(await berkasJson.readAsString()) as Map<String, dynamic>;
      final daftarLangkah = (data['langkah'] as List<dynamic>).cast<Map<String, dynamic>>();

      final dirMentah = Directory('$rootRepo/docs/manual/gambar/mentah');
      final dirAnotasi = Directory('$rootRepo/docs/manual/gambar/anotasi');
      if (dirAnotasi.existsSync()) {
        for (final f in dirAnotasi.listSync().whereType<File>()) {
          if (f.path.endsWith('.png')) f.deleteSync();
        }
      } else {
        dirAnotasi.createSync(recursive: true);
      }

      var jumlahBerhasil = 0;
      for (final item in daftarLangkah) {
        final id = item['id'] as String;
        final berkasMentah = File('${dirMentah.path}/$id.png');
        if (!berkasMentah.existsSync()) {
          debugPrint('LEWATI: ${berkasMentah.path} tidak ditemukan');
          continue;
        }

        final bytesMentah = await berkasMentah.readAsBytes();
        final codec = await ui.instantiateImageCodec(bytesMentah);
        final frame = await codec.getNextFrame();
        final img = frame.image;
        final w = img.width.toDouble();
        final h = img.height.toDouble();

        final rasioPx = (item['rasio_px'] as num?)?.toDouble() ?? 2.0;
        final adalahHasil = item['hasil'] == true;
        final daftarSorotan = ((item['sorotan'] as List<dynamic>?) ?? const [])
            .cast<Map<String, dynamic>>();
        final gelapkanLuar = item['gelapkan_luar'] == true ||
            daftarSorotan.any((s) => s['gelapkan_luar'] == true);
        final zoomData = item['zoom'] as Map<String, dynamic>?;

        final recorder = ui.PictureRecorder();
        final canvas = ui.Canvas(recorder, Rect.fromLTWH(0, 0, w, h));

        // 1. Gambar dasar screenshot mentah
        canvas.drawImage(img, Offset.zero, Paint()..filterQuality = FilterQuality.high);

        // Kumpulkan semua kotak sorotan dalam piksel
        final rects = <Rect>[];
        for (final s in daftarSorotan) {
          final r = _parseRectPx(s['rect'], rasioPx, w, h);
          if (r != null) rects.add(r);
        }

        // 2. Penggelapan area luar dengan lubang membulat di kotak sorotan
        if (gelapkanLuar && rects.isNotEmpty) {
          var pathLuar = Path()..addRect(Rect.fromLTWH(0, 0, w, h));
          for (final r in rects) {
            final lubang = Path()
              ..addRRect(RRect.fromRectAndRadius(r.inflate(6), const Radius.circular(18)));
            pathLuar = Path.combine(PathOperation.difference, pathLuar, lubang);
          }
          canvas.drawPath(
            pathLuar,
            Paint()..color = const Color(0x3D000000), // ~24% gelap lembut
          );
        }

        // 3. Gambar setiap sorotan (kotak oranye membulat, panah, nomor bulat)
        for (final s in daftarSorotan) {
          final r = _parseRectPx(s['rect'], rasioPx, w, h);
          if (r == null) continue;
          final rKotak = r.inflate(6);
          final rrect = RRect.fromRectAndRadius(rKotak, const Radius.circular(18));

          // Halo putih tipis agar kontras di latar gelap/teal
          canvas.drawRRect(
            rrect,
            Paint()
              ..color = const Color(0xE6FFFFFF)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 9.0,
          );

          // Garis sorotan utama oranye tegas
          canvas.drawRRect(
            rrect,
            Paint()
              ..color = const Color(0xFFEA580C)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 5.0,
          );

          // Panah penunjuk untuk tombol/ikon kecil
          if (s['panah'] == true) {
            _gambarPanah(canvas, rKotak, w, h);
          }

          // Lingkaran bernomor (1, 2, 3, 4) untuk Mengenal Layar
          final nomor = s['nomor'] as int?;
          if (nomor != null) {
            _gambarLencanaNomor(canvas, rKotak, nomor, w, h);
          }
        }

        // 4. Panel perbesaran (zoom-in) jika diminta
        if (zoomData != null) {
          final zRect = _parseRectPx(zoomData['rect'], rasioPx, w, h);
          if (zRect != null) {
            final labelZoom = (zoomData['keterangan'] as String?) ??
                (zoomData['label'] as String?) ??
                'Detail Bagian Penting';
            _gambarZoomInset(canvas, img, zRect, labelZoom, w, h);
          }
        }

        // 5. Lencana "HASIL" di pojok kanan atas untuk gambar bukti hasil langkah
        if (adalahHasil) {
          _gambarLencanaHasil(canvas, w);
        }

        final picture = recorder.endRecording();
        final imgHasil = await picture.toImage(img.width, img.height);
        final byteData = await imgHasil.toByteData(format: ui.ImageByteFormat.png);
        if (byteData == null) {
          fail('Gagal mengekspor PNG beranotasi untuk $id');
        }

        final berkasKeluar = File('${dirAnotasi.path}/$id.png');
        await berkasKeluar.writeAsBytes(byteData.buffer.asUint8List());
        jumlahBerhasil++;

        img.dispose();
        imgHasil.dispose();
      }

      debugPrint('=== ANOTASI SELESAI: $jumlahBerhasil gambar di ${dirAnotasi.path} ===');
      expect(jumlahBerhasil, greaterThanOrEqualTo(30));
    });
  });
}

Rect? _parseRectPx(dynamic raw, double rasioPx, double maxW, double maxH) {
  if (raw == null) return null;
  double rx, ry, rw, rh;
  if (raw is Map<String, dynamic>) {
    rx = (raw['left'] as num?)?.toDouble() ?? 0;
    ry = (raw['top'] as num?)?.toDouble() ?? 0;
    rw = (raw['width'] as num?)?.toDouble() ?? 0;
    rh = (raw['height'] as num?)?.toDouble() ?? 0;
  } else if (raw is List<dynamic> && raw.length == 4) {
    rx = (raw[0] as num).toDouble();
    ry = (raw[1] as num).toDouble();
    rw = (raw[2] as num).toDouble();
    rh = (raw[3] as num).toDouble();
  } else {
    return null;
  }
  final x = (rx * rasioPx).clamp(4.0, maxW - 24.0);
  final y = (ry * rasioPx).clamp(4.0, maxH - 24.0);
  final maxRw = math.max(16.0, maxW - x - 4.0);
  final maxRh = math.max(16.0, maxH - y - 4.0);
  final ww = (rw * rasioPx).clamp(16.0, maxRw);
  final hh = (rh * rasioPx).clamp(16.0, maxRh);
  return Rect.fromLTWH(x, y, ww, hh);
}

void _gambarPanah(ui.Canvas canvas, Rect target, double w, double h) {
  // Pilih posisi awal panah di sisi yang paling lega
  Offset ujung;
  Offset pangkal;
  if (target.top > 130) {
    // Panah dari atas ke bawah
    ujung = Offset(target.center.dx.clamp(60.0, w - 60.0), target.top - 10);
    pangkal = Offset(ujung.dx, (ujung.dy - 78).clamp(24.0, h - 24.0));
  } else if (h - target.bottom > 130) {
    // Panah dari bawah ke atas
    ujung = Offset(target.center.dx.clamp(60.0, w - 60.0), target.bottom + 10);
    pangkal = Offset(ujung.dx, (ujung.dy + 78).clamp(24.0, h - 24.0));
  } else {
    // Panah dari kiri ke kanan
    ujung = Offset(target.left - 10, target.center.dy);
    pangkal = Offset((ujung.dx - 78).clamp(24.0, w - 24.0), ujung.dy);
  }

  // Halo putih batang panah
  canvas.drawLine(
    pangkal,
    ujung,
    Paint()
      ..color = const Color(0xF0FFFFFF)
      ..strokeWidth = 11.0
      ..strokeCap = StrokeCap.round,
  );
  // Batang panah oranye
  canvas.drawLine(
    pangkal,
    ujung,
    Paint()
      ..color = const Color(0xFFEA580C)
      ..strokeWidth = 6.5
      ..strokeCap = StrokeCap.round,
  );

  // Mata panah segitiga
  final sudut = math.atan2(ujung.dy - pangkal.dy, ujung.dx - pangkal.dx);
  const panjangSayap = 24.0;
  const sudutSayap = 0.52;
  final p1 = Offset(
    ujung.dx - panjangSayap * math.cos(sudut - sudutSayap),
    ujung.dy - panjangSayap * math.sin(sudut - sudutSayap),
  );
  final p2 = Offset(
    ujung.dx - panjangSayap * math.cos(sudut + sudutSayap),
    ujung.dy - panjangSayap * math.sin(sudut + sudutSayap),
  );
  final pathMata = Path()
    ..moveTo(ujung.dx, ujung.dy)
    ..lineTo(p1.dx, p1.dy)
    ..lineTo(p2.dx, p2.dy)
    ..close();

  canvas.drawPath(
    pathMata,
    Paint()
      ..color = const Color(0xFFFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0
      ..strokeJoin = StrokeJoin.round,
  );
  canvas.drawPath(
    pathMata,
    Paint()
      ..color = const Color(0xFFEA580C)
      ..style = PaintingStyle.fill,
  );
}

void _gambarLencanaNomor(ui.Canvas canvas, Rect target, int nomor, double w, double h) {
  const radius = 26.0;
  // Letakkan di sudut kiri-atas kotak sorotan, pastikan tidak keluar layar
  final cx = (target.left + 8).clamp(radius + 8, w - radius - 8);
  final cy = (target.top - 8).clamp(radius + 8, h - radius - 8);
  final pusat = Offset(cx, cy);

  // Bayangan lembut
  canvas.drawCircle(
    pusat.translate(0, 3),
    radius + 2,
    Paint()..color = const Color(0x44000000),
  );
  // Lingkaran merah tegas
  canvas.drawCircle(
    pusat,
    radius,
    Paint()..color = const Color(0xFFDC2626),
  );
  // Bingkai putih
  canvas.drawCircle(
    pusat,
    radius,
    Paint()
      ..color = const Color(0xFFFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0,
  );

  // Teks angka tebal putih dengan font TrueType asli
  final pb = ui.ParagraphBuilder(
    ui.ParagraphStyle(
      textAlign: TextAlign.center,
      fontFamily: 'AnotasiFont',
      fontSize: 28,
      fontWeight: FontWeight.w800,
    ),
  )
    ..pushStyle(ui.TextStyle(
      color: const Color(0xFFFFFFFF),
      fontFamily: 'AnotasiFont',
      fontSize: 28,
      fontWeight: FontWeight.w800,
    ))
    ..addText('$nomor');
  final para = pb.build()..layout(const ui.ParagraphConstraints(width: 52));
  canvas.drawParagraph(
    para,
    Offset(pusat.dx - para.width / 2, pusat.dy - para.height / 2),
  );
}

void _gambarZoomInset(
  ui.Canvas canvas,
  ui.Image img,
  Rect srcRect,
  String label,
  double w,
  double h,
) {
  // Perbesar lebar hingga ~84% lebar layar, tinggi proporsional maksimal 280px
  final targetW = (w * 0.86).clamp(320.0, w - 48.0);
  final skala = (targetW / srcRect.width).clamp(1.15, 2.2);
  final isiW = (srcRect.width * skala).clamp(240.0, targetW);
  final isiH = (srcRect.height * skala).clamp(90.0, 260.0);

  const pad = 14.0;
  const tinggiHeader = 40.0;
  final kartuW = isiW + pad * 2;
  final kartuH = isiH + pad * 2 + tinggiHeader;
  final kartuX = (w - kartuW) / 2;

  // Tempatkan dekat sumber (di bawah sumber jika lega di tengah, atau di atas jika sumber di bawah)
  final kartuY = srcRect.bottom + 48 + kartuH < h - 260
      ? srcRect.bottom + 48
      : (srcRect.top - kartuH - 48).clamp(110.0, h - kartuH - 180.0);

  final kartuRect = Rect.fromLTWH(kartuX, kartuY, kartuW, kartuH);
  final kartuRRect = RRect.fromRectAndRadius(kartuRect, const Radius.circular(20));

  // Garis penghubung dari sumber ke kartu perbesaran
  final titikSumber = Offset(
    srcRect.center.dx,
    kartuY > srcRect.center.dy ? srcRect.bottom + 6 : srcRect.top - 6,
  );
  final titikKartu = Offset(
    kartuRect.center.dx,
    kartuY > srcRect.center.dy ? kartuRect.top : kartuRect.bottom,
  );
  canvas.drawLine(
    titikSumber,
    titikKartu,
    Paint()
      ..color = const Color(0xFFFFFFFF)
      ..strokeWidth = 7.0,
  );
  canvas.drawLine(
    titikSumber,
    titikKartu,
    Paint()
      ..color = const Color(0xFFEA580C)
      ..strokeWidth = 3.5,
  );

  // Bayangan & latar putih kartu perbesaran
  canvas.drawRRect(
    kartuRRect.shift(const Offset(0, 6)),
    Paint()..color = const Color(0x4D000000),
  );
  canvas.drawRRect(kartuRRect, Paint()..color = const Color(0xFFFFFFFF));

  // Header oranye lembut
  final headerRect = Rect.fromLTWH(kartuX, kartuY, kartuW, tinggiHeader);
  canvas.save();
  canvas.clipRRect(kartuRRect);
  canvas.drawRect(headerRect, Paint()..color = const Color(0xFFEA580C));

  final pb = ui.ParagraphBuilder(
    ui.ParagraphStyle(
      textAlign: TextAlign.left,
      fontFamily: 'AnotasiFont',
      fontSize: 20,
      fontWeight: FontWeight.w700,
    ),
  )
    ..pushStyle(ui.TextStyle(
      color: const Color(0xFFFFFFFF),
      fontFamily: 'AnotasiFont',
      fontSize: 20,
      fontWeight: FontWeight.w700,
    ))
    ..addText('PERBESARAN: $label');
  final para = pb.build()..layout(ui.ParagraphConstraints(width: kartuW - 28));
  canvas.drawParagraph(para, Offset(kartuX + 14, kartuY + (tinggiHeader - para.height) / 2));

  // Isi potongan gambar yang diperbesar
  final dstRect = Rect.fromLTWH(kartuX + pad, kartuY + tinggiHeader + pad, isiW, isiH);
  canvas.drawImageRect(
    img,
    srcRect,
    dstRect,
    Paint()..filterQuality = FilterQuality.high,
  );
  canvas.restore();

  // Bingkai kartu
  canvas.drawRRect(
    kartuRRect,
    Paint()
      ..color = const Color(0xFFEA580C)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0,
  );
}

void _gambarLencanaHasil(ui.Canvas canvas, double w) {
  const pillW = 132.0;
  const pillH = 44.0;
  final rect = Rect.fromLTWH(w - pillW - 18, 18, pillW, pillH);
  final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(22));

  canvas.drawRRect(
    rrect.shift(const Offset(0, 3)),
    Paint()..color = const Color(0x44000000),
  );
  canvas.drawRRect(rrect, Paint()..color = const Color(0xFF059669));
  canvas.drawRRect(
    rrect,
    Paint()
      ..color = const Color(0xFFFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5,
  );

  final pb = ui.ParagraphBuilder(
    ui.ParagraphStyle(
      textAlign: TextAlign.center,
      fontFamily: 'AnotasiFont',
      fontSize: 22,
      fontWeight: FontWeight.w800,
    ),
  )
    ..pushStyle(ui.TextStyle(
      color: const Color(0xFFFFFFFF),
      fontFamily: 'AnotasiFont',
      fontSize: 22,
      fontWeight: FontWeight.w800,
    ))
    ..addText('HASIL');
  final para = pb.build()..layout(const ui.ParagraphConstraints(width: pillW));
  canvas.drawParagraph(
    para,
    Offset(rect.left, rect.top + (pillH - para.height) / 2),
  );
}
