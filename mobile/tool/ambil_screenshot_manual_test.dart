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
import 'package:pharmapos_mobile/app/tema.dart';
import 'package:pharmapos_mobile/data/lokal/adapter_lokal_pos.dart';
import 'package:pharmapos_mobile/data/lokal/generator_demo_lokal.dart';
import 'package:pharmapos_mobile/data/lokal/mesin_lokal_db.dart';
import 'package:pharmapos_mobile/fitur/ai/tampilan/layar_cek_interaksi_ai.dart';
import 'package:pharmapos_mobile/fitur/auth/tampilan/layar_auth.dart';
import 'package:pharmapos_mobile/fitur/auth/tampilan/layar_mulai_mode.dart';
import 'package:pharmapos_mobile/fitur/keuangan/tampilan/layar_keuangan.dart';
import 'package:pharmapos_mobile/fitur/keuangan/tampilan/layar_laporan_pajak.dart';
import 'package:pharmapos_mobile/fitur/laporan/tampilan/layar_laporan.dart';
import 'package:pharmapos_mobile/fitur/penerimaan/tampilan/layar_penerimaan.dart';
import 'package:pharmapos_mobile/fitur/pengaturan/tampilan/layar_pengaturan.dart';
import 'package:pharmapos_mobile/fitur/pengaturan/tampilan/layar_tarif_pajak.dart';
import 'package:pharmapos_mobile/fitur/penjualan/tampilan/layar_penjualan.dart';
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
  // 1. Muat font dari FontManifest bundle (termasuk Lucide icons & MaterialIcons)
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

  // 2. Muat font teks Windows (Segoe UI / Arial) ke family aplikasi agar teks terbaca tajam (bukan blok Ahem)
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
  final acuan = DateTime(2026, 12, 14, 14, 0);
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

    // Unggah QRIS contoh agar layar Pengaturan menampilkan pratinjau QRIS aktif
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
      data: {'qris_lampiran_id': qrisId},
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

  Future<void> tangkapLayar(
    WidgetTester tester, {
    required String namaFile,
    required Widget layar,
    ({PenggunaSesi pengguna, String tokenAkses, String tokenSegar})? akun,
    Future<void> Function(WidgetTester tester)? interaksi,
  }) async {
    tester.view.physicalSize = const Size(412 * 2, 892 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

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
    if (interaksi != null) {
      await interaksi(tester);
      await pompaAman(tester, kali: 4);
    }
    await simpanTangkapan(tester, boundaryKey, namaFile);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets(
    'Ambil 12 screenshot asli PharmaPOS untuk Manual Book',
    (tester) async {
      final kasir = (await tester.runAsync(() => masukSebagai('kasir1')))!;
      final apoteker = (await tester.runAsync(() => masukSebagai('apoteker1')))!;
      final gudang = (await tester.runAsync(() => masukSebagai('gudang1')))!;
      final owner = (await tester.runAsync(() => masukSebagai('pemilik1')))!;

      // 1. Pilih Mode
      await tangkapLayar(
        tester,
        namaFile: '01_pilih_mode.png',
        layar: const LayarMulaiMode(),
      );

      // 2. Masuk (Login)
      await tangkapLayar(
        tester,
        namaFile: '02_masuk.png',
        layar: const LayarMasuk(),
      );

      // 3. Kasir Daftar Obat (logo golongan obat)
      await tangkapLayar(
        tester,
        namaFile: '03_kasir_daftar_obat.png',
        akun: kasir,
        layar: const LayarPenjualan(),
      );

      // 4. Kasir Dialog Obat Keras Wajib Resep
      await tangkapLayar(
        tester,
        namaFile: '04_kasir_dialog_obat_keras.png',
        akun: kasir,
        layar: const LayarPenjualan(),
        interaksi: (t) async {
          await t.tap(find.text('Obat Keras').first);
          await pompaAman(t, kali: 3);
          final amx = find.textContaining('Amoxicillin');
          if (amx.evaluate().isNotEmpty) {
            await t.tap(amx.first);
            await pompaAman(t, kali: 3);
          }
        },
      );

      // 5. Kasir Keranjang Bawah + Pratinjau Struk PKP
      await tangkapLayar(
        tester,
        namaFile: '05_kasir_keranjang_pkp.png',
        akun: kasir,
        layar: const LayarPenjualan(),
        interaksi: (t) async {
          final pct = find.textContaining('Paracetamol');
          if (pct.evaluate().isNotEmpty) {
            await t.tap(pct.first);
            await pompaAman(t, kali: 3);
            await t.tap(find.text('Lihat Keranjang'));
            await pompaAman(t, kali: 3);
          }
        },
      );

      // 6. Apoteker Cek Interaksi AI
      await tangkapLayar(
        tester,
        namaFile: '06_apoteker_cek_ai.png',
        akun: apoteker,
        layar: const LayarCekInteraksiAi(),
      );

      // 7. Gudang Penerimaan & Stok
      await tangkapLayar(
        tester,
        namaFile: '07_gudang_penerimaan.png',
        akun: gudang,
        layar: const LayarPenerimaan(),
      );

      // 8. Owner Beranda Pemilik
      await tangkapLayar(
        tester,
        namaFile: '08_owner_beranda.png',
        akun: owner,
        layar: const LayarBerandaPemilik(),
      );

      // 9. Owner Keuangan (Neraca Saldo & Laba Rugi)
      await tangkapLayar(
        tester,
        namaFile: '09_owner_keuangan.png',
        akun: owner,
        layar: const LayarKeuangan(),
        interaksi: (t) async {
          await t.tap(find.text('Laba Rugi'));
          await pompaAman(t, kali: 4);
        },
      );

      // 10. Owner Laporan Pajak Bulanan
      await tangkapLayar(
        tester,
        namaFile: '10_owner_laporan_pajak.png',
        akun: owner,
        layar: const LayarLaporanPajak(),
      );

      // 11. Owner Tarif & Riwayat Pajak
      await tangkapLayar(
        tester,
        namaFile: '11_owner_tarif_pajak.png',
        akun: owner,
        layar: const LayarTarifPajak(),
      );

      // 12. Owner Pengaturan & Pratinjau QRIS Aktif
      await tangkapLayar(
        tester,
        namaFile: '12_owner_pengaturan_qris.png',
        akun: owner,
        layar: const LayarPengaturan(),
        interaksi: (t) async {
          await t.drag(find.byType(ListView).first, const Offset(0, -320));
          await pompaAman(t, kali: 3);
        },
      );
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
