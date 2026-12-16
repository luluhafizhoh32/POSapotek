import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart' as fl;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart' as mui;
import 'package:material_ui/material_ui.dart';
import 'package:pharmapos_mobile/app/router.dart';
import 'package:pharmapos_mobile/app/tema.dart';
import 'package:pharmapos_mobile/data/lokal/adapter_lokal_pos.dart';
import 'package:pharmapos_mobile/data/lokal/generator_demo_lokal.dart';
import 'package:pharmapos_mobile/data/lokal/mesin_lokal_db.dart';
import 'package:pharmapos_mobile/fitur/auth/tampilan/layar_auth.dart';
import 'package:pharmapos_mobile/fitur/auth/tampilan/layar_mulai_mode.dart';
import 'package:pharmapos_mobile/fitur/keuangan/tampilan/layar_laporan_pajak.dart';
import 'package:pharmapos_mobile/fitur/laporan/tampilan/layar_kepatuhan_fefo.dart';
import 'package:pharmapos_mobile/fitur/pengaturan/tampilan/layar_pengaturan.dart';
import 'package:pharmapos_mobile/fitur/pengaturan/tampilan/layar_tarif_pajak.dart';
import 'package:pharmapos_mobile/fitur/stok/tampilan/layar_kartu_stok.dart';
import 'package:pharmapos_mobile/inti/drift_db.dart';
import 'package:pharmapos_mobile/inti/klien_api.dart';
import 'package:pharmapos_mobile/inti/mode_aplikasi.dart';
import 'package:pharmapos_mobile/inti/sesi.dart';

class _PenyimpanMemori implements PenyimpanAman {
  final Map<String, String> data;
  _PenyimpanMemori([Map<String, String>? awal]) : data = Map.of(awal ?? {});
  @override
  Future<String?> read({required String key}) async => data[key];
  @override
  Future<void> write({required String key, required String value}) async =>
      data[key] = value;
  @override
  Future<void> delete({required String key}) async => data.remove(key);
}

Future<void> _muatFontAsli() async {
  try {
    final manifestRaw = await rootBundle.loadString('FontManifest.json');
    final manifest = jsonDecode(manifestRaw) as List<dynamic>;
    for (final entry in manifest) {
      final m = entry as Map<String, dynamic>;
      final family = m['family'] as String;
      final fonts = (m['fonts'] as List).cast<Map<String, dynamic>>();
      final loader = FontLoader(family);
      for (final f in fonts) {
        loader.addFont(rootBundle.load(f['asset'] as String));
      }
      await loader.load();
    }
  } catch (e) {
    debugPrint('Catatan FontManifest: $e');
  }

  for (final pair in const [
    ('C:/Windows/Fonts/segoeui.ttf', 'C:/Windows/Fonts/segoeuib.ttf'),
    ('C:/Windows/Fonts/arial.ttf', 'C:/Windows/Fonts/arialbd.ttf'),
  ]) {
    final reg = File(pair.$1);
    final bold = File(pair.$2);
    if (reg.existsSync()) {
      final regBytes = reg.readAsBytesSync();
      final boldBytes = bold.existsSync() ? bold.readAsBytesSync() : regBytes;
      for (final fam in const [
        'Plus Jakarta Sans',
        'Inter',
        'Roboto',
        'sans-serif'
      ]) {
        final loader = FontLoader(fam)
          ..addFont(Future.value(ByteData.sublistView(regBytes)))
          ..addFont(Future.value(ByteData.sublistView(boldBytes)));
        await loader.load();
      }
      break;
    }
  }
}

Map<String, double> _rectJson(Rect r) => {
      'left': double.parse(r.left.toStringAsFixed(1)),
      'top': double.parse(r.top.toStringAsFixed(1)),
      'width': double.parse(r.width.toStringAsFixed(1)),
      'height': double.parse(r.height.toStringAsFixed(1)),
    };

void main() {
  // Ukuran layar HP konsisten 412x915 dp @ 2.0x (824x1830 px)
  const double lebarDp = 412;
  const double tinggiDp = 915;
  const double rasioPx = 2.0;

  // Jam tetap: tanggal hari ini jam 16:00 (banyak transaksi nyata di Riwayat & Beranda)
  final kiniSistem = DateTime.now();
  final acuan = DateTime(kiniSistem.year, kiniSistem.month, kiniSistem.day, 16, 0);

  late MesinLokalDb dbLokal;
  late BasisDataLokal dbCache;
  late AdapterLokalPos adapterAsli;

  final mentahDir = Directory('../docs/manual/gambar/mentah');
  final langkahJsonFile = File('../docs/manual/gambar/langkah.json');
  final daftarLangkah = <Map<String, dynamic>>[];

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // Mock channel connectivity_plus agar test bersih tanpa MissingPluginException
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity'),
      (_) async => ['wifi'],
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
      (_) async => null,
    );

    await initializeDateFormatting('id_ID');
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    await _muatFontAsli();

    mentahDir.createSync(recursive: true);

    dbLokal = MesinLokalDb.memori();
    dbCache = BasisDataLokal.memori();
    final apotekId = await dbLokal.setupApotekLokal(
      namaApotek: 'Apotek Sehat Sentosa',
      alamat: 'Jl. Jenderal Sudirman No. 45',
      telepon: '081234567890',
      ownerUsername: 'pemilik1',
      ownerNama: 'Pemilik Apotek',
      ownerSandi: 'Demo12345',
      isiDataDemo: false,
    );
    await GeneratorDemoLokal(dbLokal).jalankan(apotekId: apotekId, tanggalAcuan: acuan);
    adapterAsli = AdapterLokalPos(dbLokal, jam: () => acuan);

    // Unggah QRIS statis contoh agar layar QRIS & Pengaturan tampil nyata
    final dioTmp = Dio(BaseOptions(baseUrl: 'http://lokal/api/v1'))
      ..httpClientAdapter = adapterAsli;
    final masukTmp = await dioTmp.post('/auth/masuk', data: {
      'username': 'pemilik1',
      'kata_sandi': 'Demo12345',
    });
    final tokTmp = masukTmp.data['data']['token_akses'] as String;
    dioTmp.options.headers['Authorization'] = 'Bearer $tokTmp';

    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 240, 240),
      Paint()..color = const Color(0xFFFFFFFF),
    );
    final dark = Paint()..color = const Color(0xFF0F172A);
    const cell = 12.0;
    for (int r = 0; r < 18; r++) {
      for (int c = 0; c < 18; c++) {
        final inFinder = (r < 6 && c < 6) || (r < 6 && c > 11) || (r > 11 && c < 6);
        final isBorder = inFinder &&
            (r == 0 || r == 5 || c == 0 || c == 5 || c == 12 || c == 17 || r == 12 || r == 17);
        final isCenter = inFinder &&
            ((r >= 2 && r <= 3 && c >= 2 && c <= 3) ||
                (r >= 2 && r <= 3 && c >= 14 && c <= 15) ||
                (r >= 14 && r <= 15 && c >= 2 && c <= 3));
        final pseudo = !inFinder && ((r * 7 + c * 13 + r * c) % 3 == 0);
        if (isBorder || isCenter || pseudo) {
          canvas.drawRect(Rect.fromLTWH(12 + c * cell, 12 + r * cell, cell, cell), dark);
        }
      }
    }
    final img = await rec.endRecording().toImage(240, 240);
    final pngBytes = (await img.toByteData(format: ui.ImageByteFormat.png))!
        .buffer
        .asUint8List();
    img.dispose();

    final form = FormData.fromMap({
      'jenis': 'qris',
      'berkas': MultipartFile.fromBytes(pngBytes, filename: 'qris_apotek.png'),
    });
    final upRes = await dioTmp.post('/lampiran', data: form);
    final qrisId = upRes.data['data']['id'] as String;
    await dioTmp.put('/pengaturan', data: {
      'qris_lampiran_id': qrisId,
      'bank_nama': 'Bank BCA',
      'bank_nomor_rekening': '1234567890',
      'bank_atas_nama': 'Apotek Sehat Sentosa',
    });
  });

  tearDownAll(() async {
    await dbCache.close();
    await dbLokal.close();
  });

  Future<({PenggunaSesi pengguna, String token, Dio dio})> loginPeran(
    String username,
  ) async {
    final d = Dio(BaseOptions(baseUrl: 'http://lokal/api/v1'))
      ..httpClientAdapter = adapterAsli;
    final res = await d.post('/auth/masuk', data: {
      'username': username,
      'kata_sandi': 'Demo12345',
    });
    final data = res.data['data'] as Map<String, dynamic>;
    final pj = data['pengguna'] as Map<String, dynamic>;
    final ap = pj['apotek'] as Map<String, dynamic>;
    final tok = data['token_akses'] as String;
    final dAuth = Dio(BaseOptions(
      baseUrl: 'http://lokal/api/v1',
      headers: {'Authorization': 'Bearer $tok'},
    ))
      ..httpClientAdapter = adapterAsli;
    return (
      pengguna: PenggunaSesi(
        id: (pj['id'] as num).toInt(),
        username: pj['username'] as String,
        namaLengkap: pj['nama_lengkap'] as String,
        peran: pj['peran'] as String,
        wajibGantiSandi: false,
        apotekId: (ap['id'] as num).toInt(),
        apotekKode: ap['kode'] as String,
        apotekNama: ap['nama'] as String,
      ),
      token: tok,
      dio: dAuth,
    );
  }

  Future<void> pompa(WidgetTester t, {int kali = 6}) async {
    for (int i = 0; i < kali; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 55)));
      await t.pump(const Duration(milliseconds: 90));
    }
  }

  Future<void> tangkapMentah(
    WidgetTester t,
    GlobalKey boundaryKey,
    String id, {
    required String judul,
    List<Map<String, dynamic>> sorotan = const [],
    Map<String, dynamic>? zoom,
  }) async {
    await pompa(t, kali: 3);
    final pngPath = '${mentahDir.path}/$id.png';
    await t.runAsync(() async {
      final boundary =
          boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: rasioPx);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final bytes = byteData!.buffer.asUint8List();
      await File(pngPath).writeAsBytes(bytes, flush: true);
    });
    daftarLangkah.add({
      'id': id,
      'judul': judul,
      'lebar_dp': lebarDp,
      'tinggi_dp': tinggiDp,
      'rasio_px': rasioPx,
      'sorotan': sorotan,
      if (zoom != null) 'zoom': zoom,
    });
    debugPrint('Tersimpan mentah: $id.png (${sorotan.length} sorotan)');
  }

  /// Helper utama Bagian 4: cari elemen, simpan rect, ambil screenshot sebelum aksi,
  /// jalankan aksi nyata, lalu verifikasi hasil.
  Future<void> langkah(
    WidgetTester t,
    GlobalKey boundaryKey, {
    required String id,
    required String judul,
    required Finder target,
    String? labelPanah,
    bool gelapkanLuar = true,
    Future<void> Function()? aksi,
    Finder? hasilDiharapkan,
    Map<String, dynamic>? zoom,
  }) async {
    expect(target, findsAtLeastNWidgets(1), reason: 'Target langkah "$id" tidak ditemukan di layar.');
    final rect = t.getRect(target.first);
    await tangkapMentah(
      t,
      boundaryKey,
      id,
      judul: judul,
      sorotan: [
        {
          'rect': _rectJson(rect),
          'gelapkan_luar': gelapkanLuar,
          if (labelPanah != null) 'label': labelPanah,
          'panah': rect.width < 110 || rect.height < 42,
        },
      ],
      zoom: zoom,
    );
    if (aksi != null) {
      await aksi();
      await pompa(t, kali: 5);
    }
    if (hasilDiharapkan != null) {
      expect(hasilDiharapkan, findsAtLeastNWidgets(1),
          reason: 'Hasil langkah "$id" tidak muncul setelah aksi.');
    }
  }

  /// Helper "Mengenal Layar" dengan beberapa label bernomor ①②③④.
  Future<void> mengenalLayar(
    WidgetTester t,
    GlobalKey boundaryKey, {
    required String id,
    required String judul,
    required List<({int nomor, Finder finder, String label})> bagian,
    Map<String, dynamic>? zoom,
  }) async {
    final sorotan = <Map<String, dynamic>>[];
    for (final b in bagian) {
      if (b.finder.evaluate().isNotEmpty) {
        sorotan.add({
          'nomor': b.nomor,
          'rect': _rectJson(t.getRect(b.finder.first)),
          'label': b.label,
          'gelapkan_luar': false,
        });
      }
    }
    await tangkapMentah(
      t,
      boundaryKey,
      id,
      judul: judul,
      sorotan: sorotan,
      zoom: zoom,
    );
  }

  Future<void> bukaLayar(
    WidgetTester t, {
    required ({PenggunaSesi pengguna, String token, Dio dio})? akun,
    required Widget layar,
    required Future<void> Function(WidgetTester t, GlobalKey key) skenario,
  }) async {
    final sesi = SesiNotifier(_PenyimpanMemori());
    late KlienApi klien;
    if (akun != null) {
      await t.runAsync(() => sesi.simpanMasuk(
            tokenAkses: akun.token,
            tokenSegar: 'segar',
            pengguna: akun.pengguna,
          ));
      final dioBaru = Dio(BaseOptions(
        baseUrl: 'http://lokal/api/v1',
        headers: {'Authorization': 'Bearer ${akun.token}'},
      ))..httpClientAdapter = adapterAsli;
      klien = KlienApi(sesi: sesi, dioOverride: dioBaru);
    } else {
      final d = Dio(BaseOptions(baseUrl: 'http://lokal/api/v1'))
        ..httpClientAdapter = adapterAsli;
      klien = KlienApi(sesi: sesi, dioOverride: d);
    }
    final mode = ModeAplikasiNotifier(_PenyimpanMemori({'mode_aplikasi': 'lokal'}));
    await t.runAsync(() => mode.muatAwal());

    final boundaryKey = GlobalKey();
    t.view.physicalSize = const Size(lebarDp * rasioPx, tinggiDp * rasioPx);
    t.view.devicePixelRatio = rasioPx;

    await t.pumpWidget(
      ProviderScope(
        overrides: [
          sesiProvider.overrideWith((_) => sesi),
          klienApiProvider.overrideWithValue(klien),
          basisDataLokalProvider.overrideWithValue(dbCache),
          mesinLokalDbProvider.overrideWithValue(dbLokal),
          modeAplikasiProvider.overrideWith((_) => mode),
        ],
        child: RepaintBoundary(
          key: boundaryKey,
          child: MediaQuery(
            data: const MediaQueryData(
              size: Size(lebarDp, tinggiDp),
              devicePixelRatio: rasioPx,
              disableAnimations: true,
            ),
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: bangunTemaPos(),
              locale: const Locale('id', 'ID'),
              supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
              localizationsDelegates: const [
                mui.GlobalMaterialLocalizations.delegate,
                fl.GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
                mui.DefaultMaterialLocalizations.delegate,
              ],
              home: layar,
            ),
          ),
        ),
      ),
    );
    await pompa(t, kali: 7);
    await skenario(t, boundaryKey);

    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(milliseconds: 100));
  }

  testWidgets(
    'Ambil seluruh screenshot langkah demi langkah Manual Book (Bab 1-7)',
    timeout: const Timeout(Duration(minutes: 5)),
    (tester) async {
      final kasir = await tester.runAsync(() => loginPeran('kasir1'));
      final apoteker = await tester.runAsync(() => loginPeran('apoteker1'));
      final gudang = await tester.runAsync(() => loginPeran('gudang1'));
      final owner = await tester.runAsync(() => loginPeran('pemilik1'));

      // ================= BAB 1: MEMULAI =================
      await bukaLayar(
        tester,
        akun: null,
        layar: const LayarMulaiMode(),
        skenario: (t, key) async {
          await langkah(
            t,
            key,
            id: '01_mulai_coba_demo',
            judul: 'Tombol Coba Demo di layar awal',
            target: find.textContaining('Coba Demo'),
          );
        },
      );

      await bukaLayar(
        tester,
        akun: null,
        layar: const LayarMasuk(),
        skenario: (t, key) async {
          await mengenalLayar(
            t,
            key,
            id: '02_masuk_akun',
            judul: 'Layar Masuk dan tombol Masuk Cepat Demo',
            bagian: [
              (nomor: 1, finder: find.byType(TextField).first, label: 'Kolom Username'),
              (nomor: 2, finder: find.byType(TextField).last, label: 'Kolom Kata Sandi'),
              (nomor: 3, finder: find.text('Kasir'), label: 'Tombol Cepat Demo'),
              (nomor: 4, finder: find.text('Masuk'), label: 'Tombol Masuk'),
            ],
          );
        },
      );

      // ================= BAB 2: KASIR =================
      await bukaLayar(
        tester,
        akun: kasir!,
        layar: const CangkangUtama(),
        skenario: (t, key) async {
          // 03. Mengenal Layar Kasir + zoom logo golongan obat
          final antasidaFinder = find.textContaining('Antasida');
          await mengenalLayar(
            t,
            key,
            id: '03_kasir_mengenal',
            judul: 'Mengenal layar Kasir',
            bagian: [
              (nomor: 1, finder: find.byType(TextField).first, label: 'Cari obat'),
              (nomor: 2, finder: find.text('Pindai'), label: 'Pindai barcode'),
              (nomor: 3, finder: find.text('Obat Bebas'), label: 'Filter golongan'),
              (nomor: 4, finder: find.text('Riwayat').last, label: 'Menu bawah'),
            ],
            zoom: antasidaFinder.evaluate().isNotEmpty
                ? {
                    'rect': _rectJson(Rect.fromLTWH(
                      12,
                      t.getRect(antasidaFinder.first).top - 16,
                      388,
                      84,
                    )),
                    'judul': 'Logo Golongan Obat & Tombol Tambah',
                  }
                : null,
          );

          // 04. Tambah obat bebas ke keranjang
          await t.tap(find.text('Obat Bebas').first);
          await pompa(t, kali: 4);
          await langkah(
            t,
            key,
            id: '04_kasir_pilih_obat_bebas',
            judul: 'Mengetuk obat bebas untuk dimasukkan ke keranjang',
            target: find.textContaining('Antasida'),
            aksi: () => t.tap(find.textContaining('Antasida').first),
            hasilDiharapkan: find.text('Lihat Keranjang'),
          );

          // 05. Bilah keranjang di bawah -> Ketuk Lihat Keranjang
          await langkah(
            t,
            key,
            id: '05_kasir_bilah_keranjang',
            judul: 'Mengetuk tombol Lihat Keranjang di bilah bawah',
            target: find.text('Lihat Keranjang'),
            aksi: () => t.tap(find.text('Lihat Keranjang')),
            hasilDiharapkan: find.textContaining('Bayar Rp'),
          );

          // 06. Keranjang terbuka: sorot instruksi FEFO (zoom) + tombol Bayar
          final fefoFinder = find.textContaining('Ambil:');
          await langkah(
            t,
            key,
            id: '06_kasir_keranjang_fefo_bayar',
            judul: 'Instruksi Ambil Batch FEFO, rincian PPN 12%, dan tombol Bayar',
            target: find.textContaining('Bayar Rp'),
            aksi: () => t.tap(find.textContaining('Bayar Rp').first),
            hasilDiharapkan: find.textContaining('Tunai'),
            zoom: fefoFinder.evaluate().isNotEmpty
                ? {
                    'rect': _rectJson(t.getRect(fefoFinder.first).inflate(10)),
                    'judul': 'Instruksi Ambil Batch (FEFO)',
                  }
                : null,
          );

          // 07. Panel Pembayaran Tunai -> sorot QRIS dulu lalu Tunai
          await langkah(
            t,
            key,
            id: '07_kasir_pilih_qris',
            judul: 'Memilih metode pembayaran QRIS di Panel Pembayaran',
            target: find.textContaining('QRIS'),
            aksi: () => t.tap(find.textContaining('QRIS').first),
          );

          await tangkapMentah(
            t,
            key,
            '08_kasir_panel_qris',
            judul: 'Tampilan QRIS statis apotek siap dipindai pelanggan',
            sorotan: [
              if (find.textContaining('Sudah Diterima').evaluate().isNotEmpty)
                {
                  'rect': _rectJson(t.getRect(find.textContaining('Sudah Diterima').first)),
                  'gelapkan_luar': true,
                },
            ],
          );

          // Konfirmasi pembayaran QRIS -> Struk Digital & Lembar Ambil Barang (FEFO)!
          final selesaiBtn = find.text('Pembayaran Sudah Diterima');
          if (selesaiBtn.evaluate().isNotEmpty) {
            await t.ensureVisible(selesaiBtn.first);
            await pompa(t, kali: 2);
            await langkah(
              t,
              key,
              id: '09_kasir_bayar_tunai',
              judul: 'Mengetuk Pembayaran Sudah Diterima',
              target: selesaiBtn,
              aksi: () => t.tap(selesaiBtn.first),
              hasilDiharapkan: find.text('Transaksi Baru'),
            );

            await tangkapMentah(
              t,
              key,
              '10_kasir_struk_berhasil',
              judul: 'Struk Digital, Cetak Struk, dan Lembar Ambil Barang (FEFO)',
              sorotan: [
                if (find.textContaining('Lembar Ambil Barang').evaluate().isNotEmpty)
                  {
                    'rect': _rectJson(
                        t.getRect(find.textContaining('Lembar Ambil Barang').first)),
                    'gelapkan_luar': false,
                    'nomor': 1,
                  },
                if (find.text('Transaksi Baru').evaluate().isNotEmpty)
                  {
                    'rect': _rectJson(t.getRect(find.text('Transaksi Baru').first)),
                    'gelapkan_luar': false,
                    'nomor': 2,
                  },
              ],
            );

            await t.tap(find.text('Transaksi Baru').first);
            await pompa(t, kali: 4);
          }

          // 11. Obat Keras wajib resep -> dialog + contoh galat Bayar nonaktif (Bab 7)
          await t.tap(find.text('Obat Keras').first);
          await pompa(t, kali: 4);
          final amxFinder = find.textContaining('Amoxicillin');
          if (amxFinder.evaluate().isNotEmpty) {
            await langkah(
              t,
              key,
              id: '11_kasir_ketuk_obat_keras',
              judul: 'Mengetuk obat keras (logo K merah)',
              target: amxFinder,
              aksi: () => t.tap(amxFinder.first),
              hasilDiharapkan: find.text('Obat keras wajib dengan resep dokter'),
            );

            await tangkapMentah(
              t,
              key,
              '12_kasir_dialog_obat_keras',
              judul: 'Dialog Obat Keras Wajib Resep Dokter',
              sorotan: [
                {
                  'rect': _rectJson(t.getRect(find.text('Pilih Resep Terverifikasi').first)),
                  'nomor': 1,
                  'gelapkan_luar': false,
                },
                {
                  'rect': _rectJson(t.getRect(find.text('Isi Data Resep').first)),
                  'nomor': 2,
                  'gelapkan_luar': false,
                },
              ],
            );

            // Tutup dialog
            await t.tap(find.text('Batal').first);
            await pompa(t, kali: 3);
          }

          // 13. Tab Riwayat (penuh transaksi hari ini!)
          await t.tap(find.text('Riwayat').last);
          await pompa(t, kali: 6);
          await tangkapMentah(
            t,
            key,
            '13_kasir_riwayat',
            judul: 'Tab Riwayat Penjualan menampilkan transaksi hari ini',
            sorotan: [
              if (find.textContaining('PJ-').evaluate().isNotEmpty)
                {
                  'rect': _rectJson(t.getRect(find.textContaining('PJ-').first).inflate(12)),
                  'gelapkan_luar': false,
                },
            ],
          );

          // 14. Tab Ditahan
          await t.tap(find.text('Ditahan').last);
          await pompa(t, kali: 4);
          await tangkapMentah(
            t,
            key,
            '14_kasir_ditahan',
            judul: 'Tab Transaksi Ditahan Kasir',
          );

          // 15. Tab Akun Kasir (Printer Bluetooth, Ganti Sandi, Keluar)
          await t.tap(find.text('Akun').last);
          await pompa(t, kali: 4);
          await tangkapMentah(
            t,
            key,
            '15_kasir_akun',
            judul: 'Tab Akun, Printer Bluetooth, Ganti Kata Sandi, dan Keluar',
          );
        },
      );

      // ================= BAB 3: APOTEKER (APA) =================
      await bukaLayar(
        tester,
        akun: apoteker!,
        layar: const CangkangUtama(),
        skenario: (t, key) async {
          await mengenalLayar(
            t,
            key,
            id: '16_apa_mengenal_pengesahan',
            judul: 'Mengenal layar Apoteker dan Tab Pengesahan',
            bagian: [
              (nomor: 1, finder: find.text('Pengesahan').last, label: 'Tab Pengesahan'),
              (nomor: 2, finder: find.text('Cek AI').last, label: 'Tab Cek AI'),
              (nomor: 3, finder: find.text('Near-expired').last, label: 'Tab Near-expired'),
              (nomor: 4, finder: find.text('Lainnya').last, label: 'Menu Lainnya'),
            ],
          );

          await t.tap(find.text('Cek AI').last);
          await pompa(t, kali: 5);
          await tangkapMentah(
            t,
            key,
            '17_apa_cek_ai',
            judul: 'Tab Cek Interaksi AI & Verifikasi Resep',
          );

          await t.tap(find.text('Near-expired').last);
          await pompa(t, kali: 5);
          await tangkapMentah(
            t,
            key,
            '18_apa_near_expired',
            judul: 'Tab Near-expired dengan tombol cepat Kartu Stok',
            sorotan: [
              if (find.text('Kartu Stok').evaluate().isNotEmpty)
                {
                  'rect': _rectJson(t.getRect(find.text('Kartu Stok').first)),
                  'gelapkan_luar': true,
                },
            ],
          );

          await t.tap(find.text('Lainnya').last);
          await pompa(t, kali: 4);
          await mengenalLayar(
            t,
            key,
            id: '19_apa_lainnya',
            judul: 'Menu Lainnya Apoteker (Kartu Stok & Kepatuhan FEFO)',
            bagian: [
              (nomor: 1, finder: find.text('Kartu Stok'), label: 'Kartu Stok'),
              (nomor: 2, finder: find.text('Kepatuhan FEFO'), label: 'Kepatuhan FEFO'),
              (nomor: 3, finder: find.text('Stok & Barang'), label: 'Stok & Barang'),
            ],
          );
        },
      );

      // ================= BAB 4: GUDANG =================
      await bukaLayar(
        tester,
        akun: gudang!,
        layar: const CangkangUtama(),
        skenario: (t, key) async {
          await mengenalLayar(
            t,
            key,
            id: '20_gudang_mengenal_stok',
            judul: 'Mengenal layar Gudang (Stok, FEFO, Penerimaan, + Tambah Barang)',
            bagian: [
              (nomor: 1, finder: find.text('Stok').first, label: 'Sub-tab Stok'),
              (nomor: 2, finder: find.text('FEFO').first, label: 'Sub-tab FEFO'),
              (nomor: 3, finder: find.text('Penerimaan').first, label: 'Sub-tab Penerimaan'),
              (nomor: 4, finder: find.textContaining('Tambah Barang'), label: 'Tambah Barang'),
            ],
          );

          // Sub-tab FEFO
          await t.tap(find.text('FEFO').first);
          await pompa(t, kali: 5);
          await tangkapMentah(
            t,
            key,
            '21_gudang_tab_fefo',
            judul: 'Sub-tab FEFO menunjukkan urutan keluar kasir & tombol Kartu Stok',
            sorotan: [
              if (find.text('Kartu Stok').evaluate().isNotEmpty)
                {
                  'rect': _rectJson(t.getRect(find.text('Kartu Stok').first)),
                  'gelapkan_luar': false,
                },
            ],
          );

          // Sub-tab Penerimaan
          await t.tap(find.text('Penerimaan').first);
          await pompa(t, kali: 5);
          await tangkapMentah(
            t,
            key,
            '22_gudang_penerimaan',
            judul: 'Formulir Penerimaan PO dari PBF',
          );

          // Tab Opname
          await t.tap(find.text('Opname').last);
          await pompa(t, kali: 5);
          await tangkapMentah(
            t,
            key,
            '23_gudang_opname',
            judul: 'Tab Stok Opname terurut FEFO',
          );

          // Tab Pengajuan
          await t.tap(find.text('Pengajuan').last);
          await pompa(t, kali: 5);
          await tangkapMentah(
            t,
            key,
            '24_gudang_pengajuan',
            judul: 'Tab Pengajuan Pengurangan Stok',
          );

          // Tab Lainnya Gudang
          await t.tap(find.text('Lainnya').last);
          await pompa(t, kali: 4);
          await mengenalLayar(
            t,
            key,
            id: '25_gudang_lainnya',
            judul: 'Menu Lainnya Gudang (Kartu Stok, Surat Pesanan, Defekta)',
            bagian: [
              (nomor: 1, finder: find.text('Kartu Stok'), label: 'Kartu Stok'),
              (nomor: 2, finder: find.text('Surat Pesanan (SP)'), label: 'Surat Pesanan'),
              (nomor: 3, finder: find.text('Defekta'), label: 'Defekta'),
            ],
          );
        },
      );

      // ================= BAB 5 & 6: PEMILIK (OWNER) =================
      await bukaLayar(
        tester,
        akun: owner!,
        layar: const CangkangUtama(),
        skenario: (t, key) async {
          await mengenalLayar(
            t,
            key,
            id: '26_owner_beranda',
            judul: 'Mengenal Beranda Pemilik (Omzet, Laba, Grafik, Menu Bawah)',
            bagian: [
              (nomor: 1, finder: find.textContaining('Omzet Hari Ini'), label: 'Omzet Hari Ini'),
              (nomor: 2, finder: find.textContaining('Laba Bulan Ini'), label: 'Laba Bulan Ini'),
              (nomor: 3, finder: find.text('Laporan').last, label: 'Tab Laporan'),
              (nomor: 4, finder: find.text('Keuangan').last, label: 'Tab Keuangan'),
            ],
          );

          await t.tap(find.text('Laporan').last);
          await pompa(t, kali: 5);
          await tangkapMentah(
            t,
            key,
            '27_owner_laporan',
            judul: 'Tab Laporan Operasional Pemilik',
          );

          await t.tap(find.text('Keuangan').last);
          await pompa(t, kali: 5);
          if (find.text('Laba Rugi').evaluate().isNotEmpty) {
            await t.tap(find.text('Laba Rugi').first);
            await pompa(t, kali: 4);
          }
          await tangkapMentah(
            t,
            key,
            '28_owner_keuangan',
            judul: 'Tab Keuangan (Laba Rugi & Neraca Saldo)',
          );

          await t.tap(find.text('AI Insight').last);
          await pompa(t, kali: 5);
          await tangkapMentah(
            t,
            key,
            '29_owner_ai_insight',
            judul: 'Tab AI Insight & Prediksi Kebutuhan Stok',
          );

          await t.tap(find.text('Lainnya').last);
          await pompa(t, kali: 4);
          await mengenalLayar(
            t,
            key,
            id: '30_owner_lainnya',
            judul: 'Menu Lainnya Pemilik',
            bagian: [
              (nomor: 1, finder: find.text('Kartu Stok'), label: 'Kartu Stok'),
              (nomor: 2, finder: find.text('Kepatuhan FEFO'), label: 'Kepatuhan FEFO'),
              (nomor: 3, finder: find.text('Pengguna'), label: 'Pengguna'),
              (nomor: 4, finder: find.text('Pengaturan'), label: 'Pengaturan'),
            ],
          );
        },
      );

      // Sub-layar penuh: Kartu Stok, Kepatuhan FEFO, Laporan Pajak, Tarif Pajak, Pengaturan
      await bukaLayar(
        tester,
        akun: owner,
        layar: const LayarKartuStok(barangIdAwal: 1),
        skenario: (t, key) async {
          await mengenalLayar(
            t,
            key,
            id: '31_kartu_stok',
            judul: 'Layar Kartu Stok Obat (Permenkes 73/2016)',
            bagian: [
              (nomor: 1, finder: find.text('Unduh PDF'), label: 'Unduh PDF'),
              (nomor: 2, finder: find.text('Unduh CSV'), label: 'Unduh CSV'),
              (nomor: 3, finder: find.text('Saldo awal periode'), label: 'Saldo Awal'),
              (nomor: 4, finder: find.text('Sesuai FEFO'), label: 'Bukti FEFO'),
            ],
          );
        },
      );

      await bukaLayar(
        tester,
        akun: owner,
        layar: const LayarKepatuhanFefo(),
        skenario: (t, key) async {
          await tangkapMentah(
            t,
            key,
            '32_kepatuhan_fefo',
            judul: 'Laporan Kepatuhan FEFO & Daftar Batch Perlu Cek Opname',
          );
        },
      );

      await bukaLayar(
        tester,
        akun: owner,
        layar: const LayarLaporanPajak(),
        skenario: (t, key) async {
          await tangkapMentah(
            t,
            key,
            '33_owner_laporan_pajak',
            judul: 'Laporan Pajak Bulanan (PPN & PPh Final UMKM)',
          );
        },
      );

      await bukaLayar(
        tester,
        akun: owner,
        layar: const LayarTarifPajak(),
        skenario: (t, key) async {
          await tangkapMentah(
            t,
            key,
            '34_owner_tarif_pajak',
            judul: 'Pengaturan Tarif & Riwayat Pajak Dinamis',
          );
        },
      );

      await bukaLayar(
        tester,
        akun: owner,
        layar: const LayarPengaturan(),
        skenario: (t, key) async {
          await t.drag(find.byType(ListView).first, const Offset(0, -320));
          await pompa(t, kali: 3);
          await tangkapMentah(
            t,
            key,
            '35_owner_pengaturan_qris',
            judul: 'Pengaturan QRIS Statis & Rekening Bank Apotek',
          );

          await t.drag(find.byType(ListView).first, const Offset(0, -900));
          await pompa(t, kali: 3);
          if (find.text('Wajib pindai batch saat penjualan').evaluate().isNotEmpty) {
            await t.ensureVisible(find.text('Wajib pindai batch saat penjualan').first);
            await pompa(t, kali: 2);
          }
          await tangkapMentah(
            t,
            key,
            '36_owner_pengaturan_wajib_pindai',
            judul: 'Pengaturan Wajib Pindai Batch saat Penjualan',
            sorotan: [
              if (find.text('Wajib pindai batch saat penjualan').evaluate().isNotEmpty)
                {
                  'rect': _rectJson(
                    t.getRect(find.text('Wajib pindai batch saat penjualan').first).inflate(14),
                  ),
                  'gelapkan_luar': true,
                },
            ],
          );
        },
      );

      // Simpan metadata langkah.json untuk skrip anotasi otomatis
      langkahJsonFile.writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert({
          'dibuat_pada': acuan.toIso8601String(),
          'jumlah': daftarLangkah.length,
          'langkah': daftarLangkah,
        }),
      );
      debugPrint('Selesai! ${daftarLangkah.length} screenshot mentah + langkah.json tersimpan.');
    },
  );
}
