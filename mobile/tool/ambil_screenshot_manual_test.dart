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
        final asset = f['asset'] as String;
        loader.addFont(rootBundle.load(asset));
      }
      await loader.load();
    }
  } catch (e) {
    debugPrint('Catatan FontManifest: $e');
  }

  final kandidatTeks = [
    ('C:/Windows/Fonts/segoeui.ttf', 'C:/Windows/Fonts/segoeuib.ttf'),
    ('C:/Windows/Fonts/arial.ttf', 'C:/Windows/Fonts/arialbd.ttf'),
  ];
  for (final pair in kandidatTeks) {
    final reg = File(pair.$1);
    final bold = File(pair.$2);
    if (reg.existsSync()) {
      final regBytes = reg.readAsBytesSync();
      final boldBytes = bold.existsSync() ? bold.readAsBytesSync() : regBytes;
      for (final fam in const ['Plus Jakarta Sans', 'Inter', 'Roboto', 'sans-serif']) {
        final loader = FontLoader(fam)
          ..addFont(Future.value(ByteData.sublistView(regBytes)))
          ..addFont(Future.value(ByteData.sublistView(boldBytes)));
        await loader.load();
      }
      break;
    }
  }
}

void main() {
  // Pakai tanggal hari ini jam 21:30 (hari operasional penuh sampai tutup) agar Riwayat Penjualan & Beranda langsung menampilkan 50+ transaksi hari ini!
  final kiniSistem = DateTime.now();
  final acuan = DateTime(kiniSistem.year, kiniSistem.month, kiniSistem.day, 21, 30);
  late MesinLokalDb dbLokal;
  late BasisDataLokal dbCache;
  late AdapterLokalPos adapterAsli;
  final outDir = Directory('../docs/gambar');

  setUpAll(() async {
    await initializeDateFormatting('id_ID');
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    await _muatFontAsli();
    if (!outDir.existsSync()) {
      outDir.createSync(recursive: true);
    } else {
      for (final f in outDir.listSync().whereType<File>()) {
        if (f.path.endsWith('.png')) f.deleteSync();
      }
    }

    dbLokal = MesinLokalDb.memori();
    dbCache = BasisDataLokal.memori();
    final apotekId = await dbLokal.setupApotekLokal(
      namaApotek: 'Apotek Sehat Sentosa',
      alamat: 'Jl. Sudirman No. 42',
      telepon: '081275001122',
      ownerUsername: 'pemilik1',
      ownerNama: 'H. Budi Santoso',
      ownerSandi: 'Demo12345',
      isiDataDemo: false,
    );
    await dbLokal.pastikanAkunDemoTersedia(apotekId);
    await GeneratorDemoLokal(dbLokal).jalankan(
      apotekId: apotekId,
      tanggalAcuan: acuan,
    );
    adapterAsli = AdapterLokalPos(dbLokal, jam: () => acuan);

    // Unggah QRIS contoh agar layar Pengaturan & Panel Bayar Kasir menampilkan QRIS aktif
    final dioTmp = Dio(BaseOptions(baseUrl: 'http://lokal/api/v1'))
      ..httpClientAdapter = adapterAsli;
    final loginRes = await dioTmp.post('/auth/masuk', data: {
      'username': 'pemilik1',
      'kata_sandi': 'Demo12345',
    });
    final tok = loginRes.data['data']['token_akses'] as String;
    final pngBytes = await File('test/aset/qris_contoh.png').readAsBytes();
    final upRes = await dioTmp.post(
      '/lampiran',
      data: FormData.fromMap({
        'jenis': 'qris',
        'berkas': MultipartFile.fromBytes(pngBytes, filename: 'qris_contoh.png'),
      }),
      options: Options(headers: {'Authorization': 'Bearer $tok'}),
    );
    final qrisId = upRes.data['data']['id'] as String;
    await dioTmp.put(
      '/pengaturan',
      data: {
        'qris_lampiran_id': qrisId,
        'bank_nama': 'Bank BCA',
        'bank_nomor_rekening': '1042008912',
        'bank_atas_nama': 'Apotek Sehat Sentosa',
      },
      options: Options(headers: {'Authorization': 'Bearer $tok'}),
    );
  });

  tearDownAll(() async {
    await dbCache.close();
    await dbLokal.close();
  });

  Future<({PenggunaSesi pengguna, String tokenAkses, String tokenSegar})> masukSebagai(
      String username) async {
    final dio = Dio(BaseOptions(baseUrl: 'http://lokal/api/v1'))
      ..httpClientAdapter = adapterAsli;
    final res = await dio.post('/auth/masuk', data: {
      'username': username,
      'kata_sandi': 'Demo12345',
    });
    final d = res.data['data'] as Map<String, dynamic>;
    final p = d['pengguna'] as Map<String, dynamic>;
    final a = p['apotek'] as Map<String, dynamic>;
    return (
      pengguna: PenggunaSesi(
        id: (p['id'] as num).toInt(),
        username: p['username'] as String,
        namaLengkap: p['nama_lengkap'] as String,
        peran: p['peran'] as String,
        wajibGantiSandi: p['wajib_ganti_sandi'] == true,
        apotekId: (a['id'] as num).toInt(),
        apotekKode: a['kode'] as String,
        apotekNama: a['nama'] as String,
      ),
      tokenAkses: d['token_akses'] as String,
      tokenSegar: d['token_segar'] as String,
    );
  }

  Future<void> pompaAman(WidgetTester tester, {int kali = 6}) async {
    for (int i = 0; i < kali; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> simpanTangkapan(
    WidgetTester tester,
    GlobalKey boundaryKey,
    String namaFile,
  ) async {
    final bytes = await tester.runAsync(() async {
      final boundary =
          boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    });
    final file = File('${outDir.path}/$namaFile');
    await tester.runAsync(() => file.writeAsBytes(bytes!));
    // ignore: avoid_print
    print('Tersimpan: docs/gambar/$namaFile (${bytes!.length} bytes)');
  }

  Future<void> bukaDanJalankan(
    WidgetTester tester, {
    required Widget layar,
    ({PenggunaSesi pengguna, String tokenAkses, String tokenSegar})? akun,
    required Future<void> Function(WidgetTester tester, GlobalKey boundaryKey) skenario,
  }) async {
    // Abaikan peringatan minor debug-only seperti ListTile ink splash saat capture
    final prevOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exceptionAsString().contains('ListTile background color')) return;
      prevOnError?.call(details);
    };

    tester.view.physicalSize = const Size(412 * 2, 892 * 2);
    tester.view.devicePixelRatio = 2.0;

    final boundaryKey = GlobalKey();
    final sesiBaru = SesiNotifier(_PenyimpanMemori());
    Dio dioAuth;
    if (akun != null) {
      await tester.runAsync(() => sesiBaru.simpanMasuk(
            tokenAkses: akun.tokenAkses,
            tokenSegar: akun.tokenSegar,
            pengguna: akun.pengguna,
          ));
      dioAuth = Dio(BaseOptions(
        baseUrl: 'http://lokal/api/v1',
        headers: {'Authorization': 'Bearer ${akun.tokenAkses}'},
      ))
        ..httpClientAdapter = adapterAsli;
    } else {
      dioAuth = Dio(BaseOptions(baseUrl: 'http://lokal/api/v1'))
        ..httpClientAdapter = adapterAsli;
    }
    final klienBaru = KlienApi(sesi: sesiBaru, dioOverride: dioAuth);
    final modeNotifier = ModeAplikasiNotifier(
      _PenyimpanMemori({'mode_aplikasi': 'lokal'}),
    );
    await tester.runAsync(() => modeNotifier.muatAwal());

    try {
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundaryKey,
          child: ProviderScope(
            overrides: [
              sesiProvider.overrideWith((_) => sesiBaru),
              klienApiProvider.overrideWithValue(klienBaru),
              basisDataLokalProvider.overrideWithValue(dbCache),
              mesinLokalDbProvider.overrideWithValue(dbLokal),
              modeAplikasiProvider.overrideWith((_) => modeNotifier),
            ],
            child: MediaQuery(
              data: const MediaQueryData(
                size: Size(412, 892),
                devicePixelRatio: 2.0,
                disableAnimations: true,
              ),
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: bangunTemaPos(),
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
      await pompaAman(tester);
      await skenario(tester, boundaryKey);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
    } finally {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      FlutterError.onError = prevOnError;
    }
  }

  testWidgets(
    'Ambil 24 screenshot lengkap PharmaPOS dengan navigasi bawah asli (4 peran)',
    (tester) async {
      final kasir = (await tester.runAsync(() => masukSebagai('kasir1')))!;
      final apoteker = (await tester.runAsync(() => masukSebagai('apoteker1')))!;
      final gudang = (await tester.runAsync(() => masukSebagai('gudang1')))!;
      final owner = (await tester.runAsync(() => masukSebagai('pemilik1')))!;

      // 01. Pilih Mode
      await bukaDanJalankan(
        tester,
        layar: const LayarMulaiMode(),
        skenario: (t, key) => simpanTangkapan(t, key, '01_pilih_mode.png'),
      );

      // 02. Masuk (Login)
      await bukaDanJalankan(
        tester,
        layar: const LayarMasuk(),
        skenario: (t, key) => simpanTangkapan(t, key, '02_masuk.png'),
      );

      // ================= KASIR (dalam CangkangUtama -> ada navigasi bawah!) =================
      await bukaDanJalankan(
        tester,
        akun: kasir,
        layar: const CangkangUtama(),
        skenario: (t, key) async {
          // 03. Daftar Barang Kasir + Navigasi Bawah
          await simpanTangkapan(t, key, '03_kasir_daftar_obat.png');

          // 04. Dialog Obat Keras Wajib Resep
          await t.tap(find.text('Obat Keras').first);
          await pompaAman(t, kali: 3);
          final amx = find.textContaining('Amoxicillin');
          if (amx.evaluate().isNotEmpty) {
            await t.tap(amx.first);
            await pompaAman(t, kali: 3);
            await simpanTangkapan(t, key, '04_kasir_dialog_obat_keras.png');
            await t.tap(find.text('Batal'));
            await pompaAman(t, kali: 2);
          }

          // 05. Keranjang Bawah + Pratinjau Struk PKP
          await t.tap(find.text('Obat Bebas').first);
          await pompaAman(t, kali: 3);
          final ant = find.textContaining('Antasida');
          if (ant.evaluate().isNotEmpty) {
            await t.tap(ant.first);
            await pompaAman(t, kali: 6);
            await t.tap(find.text('Lihat Keranjang'));
            await pompaAman(t, kali: 6);
            await simpanTangkapan(t, key, '05_kasir_keranjang_pkp.png');

            // 06. Panel Pembayaran -> QRIS
            final bayarBtn = find.textContaining('Bayar Rp');
            if (bayarBtn.evaluate().isNotEmpty) {
              await t.tap(bayarBtn.first);
              await pompaAman(t, kali: 5);
              final qrisBtn = find.textContaining('QRIS');
              if (qrisBtn.evaluate().isNotEmpty) {
                await t.tap(qrisBtn.first);
                await pompaAman(t, kali: 5);
              }
              await simpanTangkapan(t, key, '06_kasir_panel_bayar_qris.png');
              // Tutup bottom sheet pembayaran
              await t.tapAt(const Offset(20, 20));
              await pompaAman(t, kali: 3);
            }
          }

          // 07. Tab Riwayat Penjualan
          await t.tap(find.text('Riwayat').last);
          await pompaAman(t, kali: 5);
          await simpanTangkapan(t, key, '07_kasir_riwayat.png');

          // 08. Tab Ditahan
          await t.tap(find.text('Ditahan').last);
          await pompaAman(t, kali: 4);
          await simpanTangkapan(t, key, '08_kasir_ditahan.png');

          // 09. Tab Akun Kasir
          await t.tap(find.text('Akun').last);
          await pompaAman(t, kali: 4);
          await simpanTangkapan(t, key, '09_kasir_akun.png');
        },
      );

      // ================= APOTEKER / APA (dalam CangkangUtama) =================
      await bukaDanJalankan(
        tester,
        akun: apoteker,
        layar: const CangkangUtama(),
        skenario: (t, key) async {
          // 10. Tab Pengesahan
          await simpanTangkapan(t, key, '10_apa_pengesahan.png');

          // 11. Tab Cek AI
          await t.tap(find.text('Cek AI').last);
          await pompaAman(t, kali: 5);
          await simpanTangkapan(t, key, '11_apa_cek_ai.png');

          // 12. Tab Near-expired
          await t.tap(find.text('Near-expired').last);
          await pompaAman(t, kali: 5);
          await simpanTangkapan(t, key, '12_apa_near_expired.png');
        },
      );

      // ================= STAF GUDANG (dalam CangkangUtama) =================
      await bukaDanJalankan(
        tester,
        akun: gudang,
        layar: const CangkangUtama(),
        skenario: (t, key) async {
          // 13. Tab Penerimaan
          await simpanTangkapan(t, key, '13_gudang_penerimaan.png');

          // 14. Tab Opname
          await t.tap(find.text('Opname').last);
          await pompaAman(t, kali: 5);
          await simpanTangkapan(t, key, '14_gudang_opname.png');

          // 15. Tab Pengajuan
          await t.tap(find.text('Pengajuan').last);
          await pompaAman(t, kali: 5);
          await simpanTangkapan(t, key, '15_gudang_pengajuan.png');

          // 16. Tab Lainnya (SP, Defekta, Notifikasi, Akun)
          await t.tap(find.text('Lainnya').last);
          await pompaAman(t, kali: 4);
          await simpanTangkapan(t, key, '16_gudang_lainnya.png');
        },
      );

      // ================= PEMILIK / OWNER (dalam CangkangUtama) =================
      await bukaDanJalankan(
        tester,
        akun: owner,
        layar: const CangkangUtama(),
        skenario: (t, key) async {
          // 17. Tab Beranda Pemilik
          await simpanTangkapan(t, key, '17_owner_beranda.png');

          // 18. Tab Laporan
          await t.tap(find.text('Laporan').last);
          await pompaAman(t, kali: 5);
          await simpanTangkapan(t, key, '18_owner_laporan.png');

          // 19. Tab Keuangan -> Laba Rugi
          await t.tap(find.text('Keuangan').last);
          await pompaAman(t, kali: 5);
          final lrTab = find.text('Laba Rugi');
          if (lrTab.evaluate().isNotEmpty) {
            await t.tap(lrTab.first);
            await pompaAman(t, kali: 4);
          }
          await simpanTangkapan(t, key, '19_owner_keuangan.png');

          // 20. Tab AI Insight
          await t.tap(find.text('AI Insight').last);
          await pompaAman(t, kali: 5);
          await simpanTangkapan(t, key, '20_owner_ai_insight.png');

          // 21. Tab Lainnya Owner (Pengguna, Pengaturan, Jejak Audit, Notifikasi, Akun)
          await t.tap(find.text('Lainnya').last);
          await pompaAman(t, kali: 4);
          await simpanTangkapan(t, key, '21_owner_lainnya.png');
        },
      );

      // Sub-layar penuh Owner (memang dibuka via Navigator.push tanpa bottom bar, dilengkapi AppBar & tombol Kembali)
      await bukaDanJalankan(
        tester,
        akun: owner,
        layar: const LayarLaporanPajak(),
        skenario: (t, key) => simpanTangkapan(t, key, '22_owner_laporan_pajak.png'),
      );

      await bukaDanJalankan(
        tester,
        akun: owner,
        layar: const LayarTarifPajak(),
        skenario: (t, key) => simpanTangkapan(t, key, '23_owner_tarif_pajak.png'),
      );

      await bukaDanJalankan(
        tester,
        akun: owner,
        layar: const LayarPengaturan(),
        skenario: (t, key) async {
          await t.drag(find.byType(ListView).first, const Offset(0, -320));
          await pompaAman(t, kali: 3);
          await simpanTangkapan(t, key, '24_owner_pengaturan_qris.png');
          await t.drag(find.byType(ListView).first, const Offset(0, -550));
          await pompaAman(t, kali: 3);
          await simpanTangkapan(t, key, '27_pengaturan_wajib_pindai.png');
        },
      );

      // 25. Kartu Stok Obat (Permenkes 73/2016) — barang #1 (banyak mutasi di bulan berjalan)
      await bukaDanJalankan(
        tester,
        akun: owner,
        layar: const LayarKartuStok(barangIdAwal: 1),
        skenario: (t, key) async {
          await pompaAman(t, kali: 5);
          await simpanTangkapan(t, key, '25_kartu_stok.png');
        },
      );

      // 26. Laporan Kepatuhan FEFO (Owner & Apoteker)
      await bukaDanJalankan(
        tester,
        akun: owner,
        layar: const LayarKepatuhanFefo(),
        skenario: (t, key) async {
          await pompaAman(t, kali: 5);
          await simpanTangkapan(t, key, '26_laporan_kepatuhan_fefo.png');
        },
      );
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );
}
