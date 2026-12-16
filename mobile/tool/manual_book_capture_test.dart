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
import 'package:pharmapos_mobile/fitur/keuangan/tampilan/layar_keuangan.dart';
import 'package:pharmapos_mobile/fitur/keuangan/tampilan/layar_laporan_pajak.dart';
import 'package:pharmapos_mobile/fitur/keuangan/tampilan/layar_pengeluaran_lain.dart';
import 'package:pharmapos_mobile/fitur/keuangan/tampilan/layar_utang_buku_besar.dart';
import 'package:pharmapos_mobile/fitur/laporan/tampilan/layar_kepatuhan_fefo.dart';
import 'package:pharmapos_mobile/fitur/master/tampilan/layar_form_barang.dart';
import 'package:pharmapos_mobile/fitur/master/tampilan/layar_master.dart';
import 'package:pharmapos_mobile/fitur/near_expired/tampilan/layar_near_expired.dart';
import 'package:pharmapos_mobile/fitur/penerimaan/tampilan/layar_surat_pesanan.dart';
import 'package:pharmapos_mobile/fitur/pengaturan/tampilan/layar_pengaturan.dart';
import 'package:pharmapos_mobile/fitur/pengaturan/tampilan/layar_tarif_pajak.dart';
import 'package:pharmapos_mobile/fitur/pengguna/tampilan/layar_pengguna.dart';
import 'package:pharmapos_mobile/fitur/stok/tampilan/layar_kartu_stok.dart';
import 'package:pharmapos_mobile/inti/drift_db.dart';
import 'package:pharmapos_mobile/inti/klien_api.dart';
import 'package:pharmapos_mobile/inti/mode_aplikasi.dart';
import 'package:pharmapos_mobile/inti/sesi.dart';

class _PenyimpanMemori implements PenyimpanAman {
  final Map<String, String> _map;
  _PenyimpanMemori([Map<String, String>? awal])
      : _map = Map<String, String>.from(awal ?? const {});
  @override
  Future<void> write({required String key, required String value}) async => _map[key] = value;
  @override
  Future<String?> read({required String key}) async => _map[key];
  @override
  Future<void> delete({required String key}) async => _map.remove(key);
}

Future<void> _muatFontSistem() async {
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

  for (final pair in const [
    ('C:/Windows/Fonts/segoeui.ttf', 'C:/Windows/Fonts/segoeuib.ttf'),
    ('C:/Windows/Fonts/arial.ttf', 'C:/Windows/Fonts/arialbd.ttf'),
  ]) {
    final reg = File(pair.$1);
    final bold = File(pair.$2);
    if (reg.existsSync()) {
      for (final family in const ['Roboto', 'Plus Jakarta Sans', 'Inter', 'Segoe UI']) {
        final loader = FontLoader(family);
        loader.addFont(Future.value(ByteData.sublistView(reg.readAsBytesSync())));
        if (bold.existsSync()) {
          loader.addFont(Future.value(ByteData.sublistView(bold.readAsBytesSync())));
        }
        await loader.load();
      }
      break;
    }
  }
}

/// Mengambil Rect dari tombol/kolom/kartu yang bisa disentuh (bukan hanya Text di dalamnya),
/// dan memastikan koordinat berada 100% di dalam layar (0..lebarDp, 0..tinggiDp).
Rect _rectTombol(WidgetTester t, Finder finder, double lebarDp, double tinggiDp) {
  final target = finder.first;
  Rect r = t.getRect(target);

  // Cari leluhur widget interaktif yang ukurannya wajar (tombol / kolom / chip / tile)
  final kandidatTipe = <Type>[
    ElevatedButton,
    FilledButton,
    OutlinedButton,
    TextButton,
    IconButton,
    FilterChip,
    ChoiceChip,
    InputChip,
    SwitchListTile,
    ListTile,
    TextField,
    TextFormField,
    NavigationDestination,
    InkWell,
  ];
  for (final tipe in kandidatTipe) {
    final anc = find.ancestor(of: target, matching: find.byType(tipe));
    if (anc.evaluate().isNotEmpty) {
      final ra = t.getRect(anc.first);
      if (ra.width >= 32 && ra.height >= 28 && ra.width <= lebarDp - 8 && ra.height <= 180) {
        r = ra;
        break;
      }
    }
  }

  // Beri jarak 4 dp di sekeliling dan pastikan berada di dalam layar
  final pad = r.inflate(4);
  final left = pad.left.clamp(4.0, lebarDp - 24.0);
  final top = pad.top.clamp(4.0, tinggiDp - 24.0);
  final right = pad.right.clamp(left + 20.0, lebarDp - 4.0);
  final bottom = pad.bottom.clamp(top + 20.0, tinggiDp - 4.0);
  return Rect.fromLTRB(left, top, right, bottom);
}

Map<String, dynamic> _rectJson(Rect r) => {
      'left': double.parse(r.left.toStringAsFixed(1)),
      'top': double.parse(r.top.toStringAsFixed(1)),
      'width': double.parse(r.width.toStringAsFixed(1)),
      'height': double.parse(r.height.toStringAsFixed(1)),
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  const lebarDp = 412.0;
  const tinggiDp = 915.0;
  const rasioPx = 2.0;

  late MesinLokalDb dbLokal;
  late BasisDataLokal dbCache;
  late AdapterLokalPos adapterAsli;
  final _skrg = DateTime.now();
  final acuan = DateTime(_skrg.year, _skrg.month, _skrg.day, 16, 0);

  final rootDir = Directory.current.parent.path;
  final mentahDir = Directory('$rootDir/docs/manual/gambar/mentah');
  final langkahJsonFile = File('$rootDir/docs/manual/gambar/langkah.json');
  final daftarLangkah = <Map<String, dynamic>>[];

  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
    await _muatFontSistem();

    // Mock connectivity_plus & path_provider agar test berjalan bersih tanpa plugin OS
    const connChannel = MethodChannel('dev.fluttercommunity.plus/connectivity');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(connChannel, (call) async => ['wifi']);
    const connEventChannel = MethodChannel('dev.fluttercommunity.plus/connectivity_status');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(connEventChannel, (call) async => null);

    // Bersihkan gambar mentah lama agar tidak ada sisa file usang
    if (mentahDir.existsSync()) {
      for (final f in mentahDir.listSync().whereType<File>()) {
        if (f.path.endsWith('.png')) f.deleteSync();
      }
    }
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

    // Unggah gambar QRIS contoh agar layar QRIS & Pengaturan tampil nyata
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
    canvas.drawRect(const Rect.fromLTWH(0, 0, 240, 240), Paint()..color = const Color(0xFFFFFFFF));
    final dark = Paint()..color = const Color(0xFF0F172A);
    void finderBox(double x, double y) {
      canvas.drawRect(Rect.fromLTWH(x, y, 60, 60), dark);
      canvas.drawRect(Rect.fromLTWH(x + 10, y + 10, 40, 40), Paint()..color = const Color(0xFFFFFFFF));
      canvas.drawRect(Rect.fromLTWH(x + 20, y + 20, 20, 20), dark);
    }
    finderBox(16, 16);
    finderBox(164, 16);
    finderBox(16, 164);
    for (int r = 0; r < 10; r++) {
      for (int c = 0; c < 10; c++) {
        if ((r * 7 + c * 5) % 3 == 0) {
          canvas.drawRect(Rect.fromLTWH(88 + c * 13, 88 + r * 13, 10, 10), dark);
        }
      }
    }
    final qImg = await rec.endRecording().toImage(240, 240);
    final qBytes = (await qImg.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    final upRes = await dioTmp.post(
      '/lampiran',
      data: FormData.fromMap({
        'file': MultipartFile.fromBytes(qBytes, filename: 'qris_apotek.png'),
      }),
    );
    final qrisId = upRes.data['data']['id'] as String;
    await dioTmp.put('/pengaturan', data: {
      'qris_lampiran_id': qrisId,
      'bank_nama': 'Bank BCA',
      'bank_nomor_rekening': '1234567890',
      'bank_atas_nama': 'Apotek Sehat Sentosa',
      'status_pkp': true,
      'npwp': '9999000001234000',
      'nama_pkp': 'Apotek Sehat Sentosa',
      'nama_apj': 'apt. Siti Rahma, S.Farm',
      'nomor_sipa': '19920512/SIPA-14.03/2024/2018',
    });
  });

  tearDownAll(() async {
    await dbLokal.close();
    await dbCache.close();
    langkahJsonFile.writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert({
        'dibuat_pada': acuan.toIso8601String(),
        'jumlah': daftarLangkah.length,
        'langkah': daftarLangkah,
      }),
    );
  });

  Future<({PenggunaSesi pengguna, String token})> loginPeran(String username) async {
    final dio = Dio(BaseOptions(baseUrl: 'http://lokal/api/v1'))
      ..httpClientAdapter = adapterAsli;
    final res = await dio.post('/auth/masuk', data: {
      'username': username,
      'kata_sandi': 'Demo12345',
    });
    final data = res.data['data'] as Map<String, dynamic>;
    final token = data['token_akses'] as String;
    final p = data['pengguna'] as Map<String, dynamic>;
    return (
      pengguna: PenggunaSesi.dariJson(p),
      token: token,
    );
  }

  Future<void> pompa(WidgetTester t, {int kali = 5}) async {
    for (int i = 0; i < kali; i++) {
      await t.pump(const Duration(milliseconds: 220));
    }
  }

  Future<void> tangkap(
    WidgetTester t,
    GlobalKey boundaryKey,
    String id, {
    required String judul,
    bool hasil = false,
    List<Map<String, dynamic>> sorotan = const [],
    Map<String, dynamic>? zoom,
    List<String> nilaiTerlihat = const [],
  }) async {
    await t.pump(const Duration(milliseconds: 120));
    final bytes = await t.runAsync(() async {
      final ro = boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await ro.toImage(pixelRatio: rasioPx);
      final bd = await img.toByteData(format: ui.ImageByteFormat.png);
      return bd!.buffer.asUint8List();
    });
    File('${mentahDir.path}/$id.png').writeAsBytesSync(bytes!);
    daftarLangkah.add({
      'id': id,
      'judul': judul,
      'lebar_dp': lebarDp,
      'tinggi_dp': tinggiDp,
      'rasio_px': rasioPx,
      'hasil': hasil,
      'sorotan': sorotan,
      if (zoom != null) 'zoom': zoom,
      if (nilaiTerlihat.isNotEmpty) 'nilai_terlihat': nilaiTerlihat,
    });
    debugPrint('Tersimpan: $id.png (${sorotan.length} sorotan${hasil ? ", HASIL" : ""})');
  }

  Future<Map<String, dynamic>?> sorotFinder(
    WidgetTester t,
    Finder f, {
    int? nomor,
    bool gelapkanLuar = false,
    bool panah = false,
    bool gulir = true,
  }) async {
    if (f.evaluate().isEmpty) return null;
    if (gulir) {
      try {
        await t.ensureVisible(f.first);
        await pompa(t, kali: 2);
      } catch (_) {}
    }
    final r = _rectTombol(t, f, lebarDp, tinggiDp);
    return {
      'rect': _rectJson(r),
      if (nomor != null) 'nomor': nomor,
      'gelapkan_luar': gelapkanLuar,
      if (panah) 'panah': true,
    };
  }

  Future<void> bukaLayar(
    WidgetTester t, {
    required ({PenggunaSesi pengguna, String token})? akun,
    required Widget layar,
    required Future<void> Function(WidgetTester t, GlobalKey key) skenario,
    bool simulasiPutusJaringan = false,
  }) async {
    final sesi = SesiNotifier(_PenyimpanMemori());
    final dioBaru = Dio(BaseOptions(
      baseUrl: simulasiPutusJaringan ? 'http://127.0.0.1:1/api/v1' : 'http://lokal/api/v1',
      connectTimeout: const Duration(milliseconds: 400),
      receiveTimeout: const Duration(milliseconds: 400),
      headers: akun != null ? {'Authorization': 'Bearer ${akun.token}'} : null,
    ));
    if (!simulasiPutusJaringan) {
      dioBaru.httpClientAdapter = adapterAsli;
    }
    if (akun != null) {
      await t.runAsync(() => sesi.simpanMasuk(
            tokenAkses: akun.token,
            tokenSegar: 'segar',
            pengguna: akun.pengguna,
          ));
    }
    final klien = KlienApi(sesi: sesi, dioOverride: dioBaru);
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
    await pompa(t, kali: 6);
    await skenario(t, boundaryKey);

    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(milliseconds: 100));
  }

  testWidgets(
    'Ambil seluruh screenshot lengkap & beranotasi Manual Book PharmaPOS (Bab 1-7)',
    timeout: const Timeout(Duration(minutes: 6)),
    (tester) async {
      final kasir = await tester.runAsync(() => loginPeran('kasir1'));
      final apoteker = await tester.runAsync(() => loginPeran('apoteker1'));
      final gudang = await tester.runAsync(() => loginPeran('gudang1'));
      final owner = await tester.runAsync(() => loginPeran('pemilik1'));

      // ==================== BAB 1: MEMULAI ====================
      await bukaLayar(
        tester,
        akun: null,
        layar: const LayarMulaiMode(),
        skenario: (t, key) async {
          final s1 = await sorotFinder(t, find.textContaining('Coba Demo'), gelapkanLuar: true, panah: true);
          await tangkap(t, key, 'b1_01_mulai_coba_demo',
              judul: 'Memilih tombol Coba Demo di layar pertama', sorotan: [if (s1 != null) s1]);

          final sSrv = await sorotFinder(t, find.textContaining('Hubungkan ke Server'), gelapkanLuar: true, panah: true);
          await tangkap(t, key, 'b6_09_hubungkan_server',
              judul: 'Pilihan Hubungkan ke Server Apotek', sorotan: [if (sSrv != null) sSrv]);
        },
      );

      await bukaLayar(
        tester,
        akun: null,
        layar: const LayarMasuk(),
        skenario: (t, key) async {
          final s1 = await sorotFinder(t, find.byType(TextFormField).at(0), nomor: 1, gulir: false);
          final s2 = await sorotFinder(t, find.byType(TextFormField).at(1), nomor: 2, gulir: false);
          final s3 = await sorotFinder(t, find.text('Kasir'), nomor: 3, gulir: false);
          final s4 = await sorotFinder(t, find.text('Masuk').last, nomor: 4, gulir: false);
          await tangkap(t, key, 'b1_02_masuk_akun',
              judul: 'Layar Masuk dengan pengisian manual dan tombol Masuk Cepat',
              sorotan: [if (s1 != null) s1, if (s2 != null) s2, if (s3 != null) s3, if (s4 != null) s4]);

          // Contoh galat salah sandi (Bab 7)
          await t.enterText(find.byType(TextFormField).at(0), 'kasir1');
          await t.enterText(find.byType(TextFormField).at(1), 'SalahSandi99');
          await pompa(t, kali: 2);
          await t.tap(find.text('Masuk').last);
          await pompa(t, kali: 5);
          final sErr = await sorotFinder(t, find.textContaining('salah'), gelapkanLuar: false, gulir: false) ??
              await sorotFinder(t, find.text('Masuk').last, gulir: false);
          await tangkap(t, key, 'b7_01_galat_sandi_salah',
              judul: 'Pesan galat saat username atau kata sandi keliru',
              sorotan: [if (sErr != null) sErr]);
        },
      );

      await bukaLayar(
        tester,
        akun: kasir,
        layar: const LayarGantiSandi(wajib: false),
        skenario: (t, key) async {
          final s1 = await sorotFinder(t, find.byType(TextFormField).first, nomor: 1, gulir: false);
          final s2 = await sorotFinder(t, find.textContaining('Simpan'), nomor: 2, gulir: false) ??
              await sorotFinder(t, find.textContaining('Ganti'), nomor: 2, gulir: false);
          await tangkap(t, key, 'b1_03_ganti_sandi',
              judul: 'Formulir Ganti Kata Sandi',
              sorotan: [if (s1 != null) s1, if (s2 != null) s2]);
        },
      );

      // ==================== BAB 2: KASIR ====================
      await bukaLayar(
        tester,
        akun: kasir,
        layar: const CangkangUtama(),
        skenario: (t, key) async {
          // Mengenal Layar Kasir (4 bagian bernomor)
          final k1 = await sorotFinder(t, find.byType(TextField).first, nomor: 1, gulir: false);
          final k2 = await sorotFinder(t, find.text('Obat Bebas'), nomor: 2, gulir: false);
          final k3 = await sorotFinder(t, find.text('Pindai'), nomor: 3, gulir: false);
          final k4 = await sorotFinder(t, find.text('Riwayat').last, nomor: 4, gulir: false);
          await tangkap(t, key, 'b2_00_kasir_mengenal',
              judul: 'Mengenal 4 bagian utama layar Kasir',
              sorotan: [if (k1 != null) k1, if (k2 != null) k2, if (k3 != null) k3, if (k4 != null) k4]);

          // Tugas 2.1: Jual Obat Bebas (Paracetamol 2 strip) -> Tunai Rp50.000 -> Struk
          await t.enterText(find.byType(TextField).first, 'Paracetamol');
          await pompa(t, kali: 4);
          final pctCard = find.textContaining('Paracetamol 500');
          final pctTarget = pctCard.evaluate().isNotEmpty ? pctCard.first : find.textContaining('Paracetamol').last;
          final sPct = await sorotFinder(t, pctTarget, gelapkanLuar: true, panah: true, gulir: false);
          await tangkap(t, key, 'b2_01_cari_paracetamol',
              judul: 'Mencari Paracetamol 500 mg dan mengetuk kartu obat',
              sorotan: [if (sPct != null) sPct],
              nilaiTerlihat: ['Paracetamol']);

          // Tambah 2 strip
          await t.tap(pctTarget);
          await pompa(t, kali: 3);
          await t.tap(pctTarget);
          await pompa(t, kali: 2);

          final sBilah = await sorotFinder(t, find.text('Lihat Keranjang'), gelapkanLuar: true, panah: true, gulir: false);
          await tangkap(t, key, 'b2_02_bilah_keranjang',
              judul: 'Bilah keranjang hijau dengan tombol Lihat Keranjang di bawah layar',
              sorotan: [if (sBilah != null) sBilah]);

          // Buka Keranjang
          if (find.text('Lihat Keranjang').evaluate().isNotEmpty) {
            await t.tap(find.text('Lihat Keranjang').first);
            await pompa(t, kali: 4);
          }
          final fefoText = find.textContaining('Ambil:');
          Map<String, dynamic>? zoomFefo;
          if (fefoText.evaluate().isNotEmpty) {
            zoomFefo = {
              'rect': _rectJson(t.getRect(fefoText.first).inflate(10)),
              'keterangan': 'Instruksi Ambil Batch (FEFO)',
            };
          }
          final sBayar = await sorotFinder(t, find.textContaining('Bayar Rp'), gelapkanLuar: true, panah: true, gulir: false);
          await tangkap(t, key, 'b2_03_keranjang_fefo_bayar',
              judul: 'Keranjang dengan instruksi ambil batch FEFO, PPN 12%, dan tombol Bayar',
              sorotan: [if (sBayar != null) sBayar],
              zoom: zoomFefo);

          // Buka Panel Pembayaran -> Tunai -> nominal cepat Rp50.000
          if (find.textContaining('Bayar Rp').evaluate().isNotEmpty) {
            await t.tap(find.textContaining('Bayar Rp').first);
            await pompa(t, kali: 4);
          }
          if (find.text('Rp50.000').evaluate().isNotEmpty) {
            await t.tap(find.text('Rp50.000').first);
            await pompa(t, kali: 2);
          }
          final sKonfTunai = await sorotFinder(t, find.text('Simpan Penjualan'), gelapkanLuar: true, panah: true);
          await tangkap(t, key, 'b2_04_bayar_tunai',
              judul: 'Panel Pembayaran Tunai dengan nominal Rp50.000, kembalian otomatis, dan tombol Simpan Penjualan',
              sorotan: [if (sKonfTunai != null) sKonfTunai],
              nilaiTerlihat: ['Rp50.000', 'Kembalian']);

          // Selesaikan pembayaran tunai -> Struk Digital!
          if (find.text('Simpan Penjualan').evaluate().isNotEmpty) {
            await t.tap(find.text('Simpan Penjualan').first);
            await pompa(t, kali: 6);
          }
          // Pastikan DPP tidak tampil pada struk pelanggan (Bagian I)
          expect(find.textContaining('DPP Nilai Lain'), findsNothing);
          final sStruk1 = await sorotFinder(t, find.textContaining('Lembar Ambil Barang'), nomor: 1, gulir: false);
          final sStruk2 = await sorotFinder(t, find.text('Transaksi Baru'), nomor: 2, gulir: false);
          await tangkap(t, key, 'b2_05_struk_tunai_hasil',
              judul: 'Struk Digital Tunai (tanpa DPP) dan Lembar Ambil Barang (FEFO)',
              hasil: true,
              sorotan: [if (sStruk1 != null) sStruk1, if (sStruk2 != null) sStruk2]);
          if (find.text('Transaksi Baru').evaluate().isNotEmpty) {
            await t.tap(find.text('Transaksi Baru').first);
            await pompa(t, kali: 4);
          }

          // Bersihkan pencarian
          await t.enterText(find.byType(TextField).first, '');
          await pompa(t, kali: 3);

          // Tugas 2.4: Menahan transaksi ("Ibu baju merah") lalu melanjutkannya!
          await t.tap(find.text('Obat Bebas').first);
          await pompa(t, kali: 3);
          final antasida = find.textContaining('Antasida');
          if (antasida.evaluate().isNotEmpty) {
            await t.tap(antasida.first);
            await pompa(t, kali: 2);
          }
          final vitC = find.textContaining('Vitamin C');
          if (vitC.evaluate().isNotEmpty) {
            await t.tap(vitC.first);
            await pompa(t, kali: 2);
          }
          if (find.text('Lihat Keranjang').evaluate().isNotEmpty) {
            await t.tap(find.text('Lihat Keranjang').first);
            await pompa(t, kali: 3);
          }
          final sTahan = await sorotFinder(t, find.text('Tahan'), gelapkanLuar: true, panah: true, gulir: false);
          await tangkap(t, key, 'b2_06_keranjang_tahan',
              judul: 'Mengetuk tombol Tahan untuk menjeda transaksi pelanggan',
              sorotan: [if (sTahan != null) sTahan]);

          if (find.text('Tahan').evaluate().isNotEmpty) {
            await t.tap(find.text('Tahan').first);
            await pompa(t, kali: 3);
            final dlgField = find.byType(TextField);
            if (dlgField.evaluate().isNotEmpty) {
              await t.enterText(dlgField.last, 'Ibu baju merah');
              await pompa(t, kali: 2);
            }
            final sSimpanTahan = await sorotFinder(t, find.text('Simpan'), gelapkanLuar: false, panah: true, gulir: false) ??
                await sorotFinder(t, find.text('Tahan').last, gelapkanLuar: false, panah: true, gulir: false);
            await tangkap(t, key, 'b2_07_dialog_tahan_label',
                judul: 'Mengisi label pelanggan Ibu baju merah pada transaksi ditahan',
                sorotan: [if (sSimpanTahan != null) sSimpanTahan],
                nilaiTerlihat: ['Ibu baju merah']);
            final simpanTahanBtn = find.text('Simpan').evaluate().isNotEmpty
                ? find.text('Simpan').last
                : find.text('Tahan').last;
            await t.tap(simpanTahanBtn);
            await pompa(t, kali: 4);
          }

          // Buka tab Ditahan (BERISI kartu "Ibu baju merah"!)
          await t.tap(find.text('Ditahan').last);
          await pompa(t, kali: 4);
          final sLanjut = await sorotFinder(t, find.text('Lanjutkan'), gelapkanLuar: true, panah: true, gulir: false);
          await tangkap(t, key, 'b2_08_tab_ditahan_isi',
              judul: 'Tab Ditahan menampilkan kartu Ibu baju merah siap dilanjutkan',
              hasil: true,
              sorotan: [if (sLanjut != null) sLanjut],
              nilaiTerlihat: ['Ibu baju merah']);

          // Lanjutkan transaksi ditahan -> kembali ke tab Penjualan -> bayar lewat QRIS, Debit, Transfer
          if (find.text('Lanjutkan').evaluate().isNotEmpty) {
            await t.tap(find.text('Lanjutkan').first);
            await pompa(t, kali: 4);
          }
          // Pastikan tab Penjualan aktif dan tidak ada SnackBar yang menutupi bilah keranjang
          final ctxSnack = t.element(find.byType(Scaffold).last);
          ScaffoldMessenger.maybeOf(ctxSnack)?.clearSnackBars();
          await pompa(t, kali: 2);
          if (find.text('Lihat Keranjang').evaluate().isEmpty) {
            if (find.text('Obat Bebas').evaluate().isNotEmpty) {
              final ant = find.textContaining('Antasida');
              if (ant.evaluate().isNotEmpty) {
                await t.tap(ant.first);
                await pompa(t, kali: 2);
                ScaffoldMessenger.maybeOf(t.element(find.byType(Scaffold).last))?.clearSnackBars();
                await pompa(t, kali: 2);
              }
            }
          }
          if (find.text('Lihat Keranjang').evaluate().isNotEmpty) {
            await t.tap(find.text('Lihat Keranjang').first);
            await pompa(t, kali: 4);
          }
          if (find.textContaining('Bayar Rp').evaluate().isNotEmpty) {
            await t.tap(find.textContaining('Bayar Rp').first);
            await pompa(t, kali: 3);
          }
          final sQrisBtn = await sorotFinder(t, find.text('QRIS / E-Wallet'), gelapkanLuar: true, panah: true, gulir: false);
          await tangkap(t, key, 'b2_09_pilih_qris',
              judul: 'Memilih metode pembayaran QRIS / E-Wallet',
              sorotan: [if (sQrisBtn != null) sQrisBtn]);

          if (find.text('QRIS / E-Wallet').evaluate().isNotEmpty) {
            await t.tap(find.text('QRIS / E-Wallet').first);
            await pompa(t, kali: 3);
          }
          final sSudahTerima = await sorotFinder(t, find.text('Pembayaran Sudah Diterima'), gelapkanLuar: true, panah: true);
          await tangkap(t, key, 'b2_10_panel_qris_konfirmasi',
              judul: 'Panel QRIS apotek dan tombol Pembayaran Sudah Diterima',
              sorotan: [if (sSudahTerima != null) sSudahTerima]);

          // Tampilkan juga Debit & Transfer sebelum menyelesaikan QRIS
          if (find.text('Debit').evaluate().isNotEmpty) {
            await t.tap(find.text('Debit').first);
            await pompa(t, kali: 2);
            final sDeb = await sorotFinder(t, find.text('Pembayaran Sudah Diterima'), gelapkanLuar: false, panah: true);
            await tangkap(t, key, 'b2_11_panel_debit',
                judul: 'Panel Pembayaran Debit dengan input bank dan approval EDC',
                sorotan: [if (sDeb != null) sDeb]);
          }
          if (find.text('Transfer').evaluate().isNotEmpty) {
            await t.tap(find.text('Transfer').first);
            await pompa(t, kali: 2);
            final sTrf = await sorotFinder(t, find.text('Pembayaran Sudah Diterima'), gelapkanLuar: false, panah: true);
            await tangkap(t, key, 'b2_12_panel_transfer',
                judul: 'Panel Pembayaran Transfer dengan nomor rekening apotek',
                sorotan: [if (sTrf != null) sTrf]);
          }
          // Kembali ke QRIS & selesaikan
          if (find.text('QRIS / E-Wallet').evaluate().isNotEmpty) {
            await t.tap(find.text('QRIS / E-Wallet').first);
            await pompa(t, kali: 2);
          }
          if (find.text('Pembayaran Sudah Diterima').evaluate().isNotEmpty) {
            await t.tap(find.text('Pembayaran Sudah Diterima').first);
            await pompa(t, kali: 5);
          }
          final sQrisHasil = await sorotFinder(t, find.text('Transaksi Baru'), gelapkanLuar: false, gulir: false);
          await tangkap(t, key, 'b2_13_struk_qris_hasil',
              judul: 'Struk digital berhasil untuk pembayaran QRIS',
              hasil: true,
              sorotan: [if (sQrisHasil != null) sQrisHasil]);
          if (find.text('Transaksi Baru').evaluate().isNotEmpty) {
            await t.tap(find.text('Transaksi Baru').first);
            await pompa(t, kali: 4);
          }

          // Tugas 2.6: Obat Keras wajib resep (Amoxicillin 500 mg)
          if (find.text('Obat Keras').evaluate().isEmpty &&
              find.text('Penjualan').evaluate().isNotEmpty) {
            await t.tap(find.text('Penjualan').last);
            await pompa(t, kali: 4);
          }
          await t.tap(find.text('Obat Keras').first);
          await pompa(t, kali: 3);
          final amx = find.textContaining('Amoxicillin');
          if (amx.evaluate().isNotEmpty) {
            final sAmx = await sorotFinder(t, amx, gelapkanLuar: true, panah: true, gulir: false);
            await tangkap(t, key, 'b2_14_ketuk_obat_keras',
                judul: 'Mengetuk obat keras Amoxicillin 500 mg (logo K merah)',
                sorotan: [if (sAmx != null) sAmx],
                nilaiTerlihat: ['Amoxicillin']);
            await t.tap(amx.first);
            await pompa(t, kali: 3);

            // Bagian A: tidak boleh ada tombol "Isi Data Resep" oleh Kasir
            expect(find.text('Isi Data Resep'), findsNothing);
            final terimaDlg = find.text('Terima Resep dari Pelanggan').last;
            final pilihDlg = find.text('Pilih Resep Terverifikasi').last;
            final sDlg1 = await sorotFinder(t, terimaDlg, nomor: 1, gulir: false);
            final sDlg2 = await sorotFinder(t, pilihDlg, nomor: 2, gulir: false);
            await tangkap(t, key, 'b2_15_dialog_obat_keras',
                judul: 'Dialog obat keras wajib verifikasi Apoteker (Terima Resep / Pilih Resep Terverifikasi)',
                sorotan: [if (sDlg1 != null) sDlg1, if (sDlg2 != null) sDlg2]);

            // Buka Terima Resep dari Pelanggan dan isi contoh nyata!
            await t.tap(terimaDlg);
            await pompa(t, kali: 4);
            final fields = find.byType(TextFormField);
            if (fields.evaluate().isNotEmpty) {
              await t.enterText(fields.at(0), 'Ibu Sari');
              await pompa(t, kali: 2);
            }
            final sKam = await sorotFinder(t, find.text('Kamera'), nomor: 1, gulir: false);
            final sKirim = await sorotFinder(t, find.text('Kirim ke Apoteker'), nomor: 2, gulir: false);
            await tangkap(t, key, 'b2_16_terima_resep_pelanggan',
                judul: 'Formulir Terima Resep dari Pelanggan (nama pasien, foto resep, Kirim ke Apoteker)',
                sorotan: [if (sKam != null) sKam, if (sKirim != null) sKirim],
                nilaiTerlihat: ['Ibu Sari', 'Kirim ke Apoteker']);
            if (find.text('Kirim ke Apoteker').evaluate().isNotEmpty) {
              Navigator.of(t.element(find.text('Kirim ke Apoteker').first)).pop();
              await pompa(t, kali: 3);
            }
          }

          // Tugas 2.13: Tab Riwayat & Detail Transaksi
          await t.tap(find.text('Riwayat').last);
          await pompa(t, kali: 5);
          final pjItem = find.textContaining('PJ-');
          final sPj = await sorotFinder(t, pjItem, gelapkanLuar: true, panah: true, gulir: false);
          await tangkap(t, key, 'b2_17_kasir_riwayat',
              judul: 'Tab Riwayat Penjualan menampilkan transaksi hari ini',
              sorotan: [if (sPj != null) sPj]);
          if (pjItem.evaluate().isNotEmpty) {
            await t.tap(pjItem.first);
            await pompa(t, kali: 4);
            final sDet = await sorotFinder(t, find.textContaining('Cetak'), gelapkanLuar: false, gulir: false) ??
                await sorotFinder(t, find.textContaining('PJ-'), gelapkanLuar: false, gulir: false);
            await tangkap(t, key, 'b2_18_detail_transaksi_hasil',
                judul: 'Detail Transaksi dan tombol cetak ulang struk',
                hasil: true,
                sorotan: [if (sDet != null) sDet]);
            Navigator.of(t.element(find.byType(Scaffold).last)).maybePop();
            await pompa(t, kali: 3);
          }

          // Tugas 1.5: Tab Akun & tombol Keluar
          await t.tap(find.text('Akun').last);
          await pompa(t, kali: 4);
          final sKeluar = await sorotFinder(t, find.textContaining('Keluar'), gelapkanLuar: true, panah: true);
          await tangkap(t, key, 'b1_04_akun_keluar',
              judul: 'Tab Akun dan tombol Keluar untuk pergantian shift',
              sorotan: [if (sKeluar != null) sKeluar]);
        },
      );

      // ==================== BAB 3: APOTEKER (APA) ====================
      await bukaLayar(
        tester,
        akun: apoteker,
        layar: const CangkangUtama(),
        skenario: (t, key) async {
          // Mengenal Layar Apoteker (Tab Pengesahan = pengesahan pengurangan stok dari Gudang!)
          final a1 = await sorotFinder(t, find.text('Pengesahan').last, nomor: 1, gulir: false);
          final a2 = await sorotFinder(t, find.text('Cek AI').last, nomor: 2, gulir: false);
          final a3 = await sorotFinder(t, find.text('Near-expired').last, nomor: 3, gulir: false);
          final a4 = await sorotFinder(t, find.text('Lainnya').last, nomor: 4, gulir: false);
          await tangkap(t, key, 'b3_00_apa_mengenal',
              judul: 'Mengenal 4 tab utama Apoteker: Pengesahan, Cek AI, Near-expired, Lainnya',
              sorotan: [if (a1 != null) a1, if (a2 != null) a2, if (a3 != null) a3, if (a4 != null) a4]);

          // Tugas 3.4: Pengesahan pengurangan stok dari Gudang
          final sMenunggu = await sorotFinder(t, find.text('Menunggu'), gelapkanLuar: false, panah: true, gulir: false);
          await tangkap(t, key, 'b3_04_pengesahan_daftar',
              judul: 'Tab Pengesahan menampilkan daftar pengajuan pengurangan stok dari Gudang',
              sorotan: [if (sMenunggu != null) sMenunggu]);

          // Tugas 3.1 & 3.2: Tab Cek AI (Verifikasi Resep & Cek Interaksi Obat)
          await t.tap(find.text('Cek AI').last);
          await pompa(t, kali: 5);
          final sCekBtn = await sorotFinder(t, find.text('Cek Interaksi AI'), gelapkanLuar: true, panah: true) ??
              await sorotFinder(t, find.text('Tambah Obat'), gelapkanLuar: true, panah: true);
          await tangkap(t, key, 'b3_01_cek_ai_form',
              judul: 'Formulir Verifikasi Resep dan Cek Interaksi AI milik Apoteker',
              sorotan: [if (sCekBtn != null) sCekBtn]);

          // Tab Riwayat Resep di Cek AI (jika ada tab Riwayat)
          if (find.textContaining('Riwayat').evaluate().isNotEmpty) {
            await t.tap(find.textContaining('Riwayat').first);
            await pompa(t, kali: 4);
            final sFilterRsp = await sorotFinder(t, find.text('Siap Ditebus'), nomor: 1, gulir: false);
            final sDitolak = await sorotFinder(t, find.text('Ditolak'), nomor: 2, gulir: false);
            await tangkap(t, key, 'b3_03_riwayat_resep',
                judul: 'Riwayat Resep dengan filter Siap Ditebus, Ditebus, dan Ditolak',
                hasil: true,
                sorotan: [if (sFilterRsp != null) sFilterRsp, if (sDitolak != null) sDitolak]);
          }

          // Tugas 3.6: Tab Near-expired
          await t.tap(find.text('Near-expired').last);
          await pompa(t, kali: 5);
          final sNe = await sorotFinder(t, find.textContaining('hari'), gelapkanLuar: false, gulir: false) ??
              await sorotFinder(t, find.text('Near-expired').last, gulir: false);
          await tangkap(t, key, 'b3_06_near_expired',
              judul: 'Daftar batch obat mendekati tanggal kedaluwarsa (Near-expired)',
              sorotan: [if (sNe != null) sNe]);

          // Tab Lainnya Apoteker
          await t.tap(find.text('Lainnya').last);
          await pompa(t, kali: 3);
          final l1 = await sorotFinder(t, find.text('Kartu Stok'), nomor: 1, gulir: false);
          final l2 = await sorotFinder(t, find.text('Kepatuhan FEFO'), nomor: 2, gulir: false);
          final l3 = await sorotFinder(t, find.text('Stok & Barang'), nomor: 3, gulir: false);
          await tangkap(t, key, 'b3_07_apa_lainnya',
              judul: 'Menu Lainnya Apoteker: Kartu Stok, Kepatuhan FEFO, dan Stok & Barang',
              sorotan: [if (l1 != null) l1, if (l2 != null) l2, if (l3 != null) l3]);
        },
      );

      // ==================== BAB 4: STAF GUDANG ====================
      await bukaLayar(
        tester,
        akun: gudang,
        layar: const CangkangUtama(),
        skenario: (t, key) async {
          // Mengenal Layar Staf Gudang (Tab sebenarnya: Penerimaan, Opname, Pengajuan, Lainnya!)
          final g1 = await sorotFinder(t, find.text('Penerimaan').last, nomor: 1, gulir: false);
          final g2 = await sorotFinder(t, find.text('Opname').last, nomor: 2, gulir: false);
          final g3 = await sorotFinder(t, find.text('Pengajuan').last, nomor: 3, gulir: false);
          final g4 = await sorotFinder(t, find.text('Lainnya').last, nomor: 4, gulir: false);
          await tangkap(t, key, 'b4_00_gudang_mengenal',
              judul: 'Mengenal 4 tab Staf Gudang: Penerimaan, Opname, Pengajuan, dan Lainnya',
              sorotan: [if (g1 != null) g1, if (g2 != null) g2, if (g3 != null) g3, if (g4 != null) g4]);

          // Tugas 4.2: Penerimaan Barang dari PBF (sorot tombol Tambah/Simpan)
          final sTerima = await sorotFinder(t, find.textContaining('Tambah'), gelapkanLuar: true, panah: true) ??
              await sorotFinder(t, find.textContaining('Simpan'), gelapkanLuar: true, panah: true);
          await tangkap(t, key, 'b4_02_penerimaan_form',
              judul: 'Formulir Penerimaan Barang dari Pemasok (PBF)',
              sorotan: [if (sTerima != null) sTerima]);

          // Tugas 4.5: Stok Opname
          await t.tap(find.text('Opname').last);
          await pompa(t, kali: 5);
          final sOpname = await sorotFinder(t, find.text('Tandai Semua Sesuai'), gelapkanLuar: true, panah: true) ??
              await sorotFinder(t, find.text('Sesuai'), gelapkanLuar: true, panah: true) ??
              await sorotFinder(t, find.textContaining('Opname'), gelapkanLuar: false);
          await tangkap(t, key, 'b4_05_opname_isi',
              judul: 'Layar Stok Opname dengan tombol Tandai Semua Sesuai dan pencatatan selisih',
              sorotan: [if (sOpname != null) sOpname]);

          // Tugas 4.6: Pengajuan Pengurangan Stok (BUKAN pemesanan!)
          await t.tap(find.text('Pengajuan').last);
          await pompa(t, kali: 5);
          final sAjukan = await sorotFinder(t, find.text('Ajukan'), gelapkanLuar: true, panah: true);
          await tangkap(t, key, 'b4_06_pengajuan_daftar',
              judul: 'Tab Pengajuan Pengurangan Stok (rusak, kedaluwarsa, hilang, retur) dengan tombol Ajukan',
              sorotan: [if (sAjukan != null) sAjukan]);

          // Buka formulir Ajukan Pengurangan Stok
          if (find.text('Ajukan').evaluate().isNotEmpty) {
            await t.tap(find.text('Ajukan').first);
            await pompa(t, kali: 4);
            final sKirimPeng = await sorotFinder(t, find.text('Kirim Pengajuan ke Apoteker'), gelapkanLuar: false, panah: true) ??
                await sorotFinder(t, find.text('Pilih Obat / Barang'), gelapkanLuar: false, panah: true);
            await tangkap(t, key, 'b4_06b_pengajuan_form',
                judul: 'Formulir Ajukan Pengurangan Stok untuk disahkan Apoteker',
                sorotan: [if (sKirimPeng != null) sKirimPeng]);
            Navigator.of(t.element(find.byType(Scaffold).last)).maybePop();
            await pompa(t, kali: 3);
          }

          // Tab Lainnya Gudang (sekarang sudah ada Stok & Barang, Kartu Stok, Surat Pesanan (SP), Defekta!)
          final navLainnyaGudang = find.descendant(
            of: find.byType(NavigationBar),
            matching: find.text('Lainnya'),
          );
          if (navLainnyaGudang.evaluate().isNotEmpty) {
            await t.tap(navLainnyaGudang.first);
          } else {
            await t.tap(find.text('Lainnya').last);
          }
          await pompa(t, kali: 4);
          final gl1 = await sorotFinder(t, find.text('Stok & Barang'), nomor: 1, gulir: false);
          final gl2 = await sorotFinder(t, find.text('Kartu Stok'), nomor: 2, gulir: false);
          final gl3 = await sorotFinder(t, find.text('Surat Pesanan (SP)'), nomor: 3, gulir: false);
          final gl4 = await sorotFinder(t, find.text('Defekta'), nomor: 4, gulir: false);
          await tangkap(t, key, 'b4_10_gudang_lainnya',
              judul: 'Menu Lainnya Gudang: Stok & Barang, Kartu Stok, Surat Pesanan (SP), dan Defekta',
              sorotan: [if (gl1 != null) gl1, if (gl2 != null) gl2, if (gl3 != null) gl3, if (gl4 != null) gl4]);
        },
      );

      // Layar Master Barang & Tab FEFO + Defekta + Surat Pesanan (Bab 4)
      await bukaLayar(
        tester,
        akun: gudang,
        layar: const LayarMasterBarang(),
        skenario: (t, key) async {
          final sAdd = await sorotFinder(t, find.textContaining('Tambah'), nomor: 1, gulir: false) ??
              await sorotFinder(t, find.byType(FloatingActionButton), nomor: 1, gulir: false) ??
              await sorotFinder(t, find.byType(TextField).first, nomor: 1, gulir: false);
          final sFefoTab = await sorotFinder(t, find.text('FEFO'), nomor: 2, gulir: false) ??
              await sorotFinder(t, find.textContaining('FEFO'), nomor: 2, gulir: false);
          await tangkap(t, key, 'b4_01_master_barang',
              judul: 'Layar Stok & Barang dengan tombol Tambah Barang dan tab FEFO',
              sorotan: [if (sAdd != null) sAdd, if (sFefoTab != null) sFefoTab]);

          if (find.text('FEFO').evaluate().isNotEmpty) {
            await t.tap(find.text('FEFO').first);
            await pompa(t, kali: 4);
            final sRak = await sorotFinder(t, find.textContaining('ED'), gelapkanLuar: false, gulir: false) ??
                await sorotFinder(t, find.text('FEFO'), gulir: false);
            await tangkap(t, key, 'b4_04_tab_fefo_rak',
                judul: 'Tab FEFO menampilkan urutan kedaluwarsa terdekat untuk penataan rak depan',
                hasil: true,
                sorotan: [if (sRak != null) sRak]);
          }
        },
      );

      await bukaLayar(
        tester,
        akun: gudang,
        layar: const LayarDefekta(),
        skenario: (t, key) async {
          final sDef = await sorotFinder(t, find.textContaining('Stok'), gelapkanLuar: false, gulir: false) ??
              await sorotFinder(t, find.textContaining('Defekta'), gulir: false);
          await tangkap(t, key, 'b4_08a_defekta',
              judul: 'Daftar Defekta menampilkan obat stok menipis yang perlu dipesan ke PBF',
              sorotan: [if (sDef != null) sDef]);
        },
      );

      await bukaLayar(
        tester,
        akun: gudang,
        layar: const LayarSuratPesanan(),
        skenario: (t, key) async {
          final sSp = await sorotFinder(t, find.textContaining('Buat'), gelapkanLuar: true, panah: true) ??
              await sorotFinder(t, find.textContaining('Surat Pesanan'), gulir: false);
          await tangkap(t, key, 'b4_08b_surat_pesanan',
              judul: 'Layar Surat Pesanan (SP) untuk pemesanan obat resmi ke PBF',
              hasil: true,
              sorotan: [if (sSp != null) sSp]);
        },
      );

      // ==================== BAB 5: PEMILIK (OWNER) ====================
      await bukaLayar(
        tester,
        akun: owner,
        layar: const CangkangUtama(),
        skenario: (t, key) async {
          // Tugas 5.1: Beranda Owner (4 nomor)
          final o1 = await sorotFinder(t, find.textContaining('Omzet'), nomor: 1, gulir: false);
          final o2 = await sorotFinder(t, find.text('Laporan').last, nomor: 2, gulir: false);
          final o3 = await sorotFinder(t, find.text('Keuangan').last, nomor: 3, gulir: false);
          final o4 = await sorotFinder(t, find.text('Lainnya').last, nomor: 4, gulir: false);
          await tangkap(t, key, 'b5_01_owner_beranda',
              judul: 'Mengenal Beranda Pemilik Apotek dan navigasi bawah',
              sorotan: [if (o1 != null) o1, if (o2 != null) o2, if (o3 != null) o3, if (o4 != null) o4]);

          // Tugas 5.3: Laporan Operasional
          await t.tap(find.text('Laporan').last);
          await pompa(t, kali: 5);
          final sCsv = await sorotFinder(t, find.text('Unduh CSV'), nomor: 1, gulir: false) ??
              await sorotFinder(t, find.textContaining('CSV'), nomor: 1, gulir: false) ??
              await sorotFinder(t, find.textContaining('Omzet'), nomor: 1, gulir: false);
          final sPer = await sorotFinder(t, find.textContaining('Periode'), nomor: 2, gulir: false) ??
              await sorotFinder(t, find.textContaining('Margin'), nomor: 2, gulir: false);
          await tangkap(t, key, 'b5_03_owner_laporan',
              judul: 'Laporan Operasional dengan pilihan periode dan tombol Unduh CSV',
              sorotan: [if (sCsv != null) sCsv, if (sPer != null) sPer]);

          // Tugas 5.4: Keuangan (Laba Rugi & Neraca Saldo)
          await t.tap(find.text('Keuangan').last);
          await pompa(t, kali: 5);
          final sLr = await sorotFinder(t, find.textContaining('Laba'), nomor: 1, gulir: false);
          final sNeracaTab = await sorotFinder(t, find.textContaining('Neraca'), nomor: 2, gulir: false);
          await tangkap(t, key, 'b5_04_keuangan_laba_rugi',
              judul: 'Tab Keuangan menampilkan Laporan Laba Rugi bulan berjalan',
              sorotan: [if (sLr != null) sLr, if (sNeracaTab != null) sNeracaTab]);

          if (find.textContaining('Neraca').evaluate().isNotEmpty) {
            await t.tap(find.textContaining('Neraca').first);
            await pompa(t, kali: 4);
            final sSeimbang = await sorotFinder(t, find.textContaining('Seimbang'), gelapkanLuar: false, gulir: false) ??
                await sorotFinder(t, find.text('Total Debit'), gelapkanLuar: false, gulir: false);
            await tangkap(t, key, 'b5_04b_keuangan_neraca',
                judul: 'Neraca Saldo kumulatif dengan status Seimbang (Debit = Kredit)',
                hasil: true,
                sorotan: [if (sSeimbang != null) sSeimbang]);
          }

          // Tugas 5.9: AI Insight & Asisten AI
          await t.tap(find.text('AI Insight').last);
          await pompa(t, kali: 5);
          final sAsisten = await sorotFinder(t, find.text('Asisten AI'), gelapkanLuar: true, panah: true, gulir: false);
          await tangkap(t, key, 'b5_09_ai_insight',
              judul: 'Layar AI Insight dengan prediksi stok 7 hari dan tombol Asisten AI',
              sorotan: [if (sAsisten != null) sAsisten]);

          // Menu Lainnya Owner
          await t.tap(find.text('Lainnya').last);
          await pompa(t, kali: 3);
          final ol1 = await sorotFinder(t, find.text('Kartu Stok'), nomor: 1, gulir: false);
          final ol2 = await sorotFinder(t, find.text('Kepatuhan FEFO'), nomor: 2, gulir: false);
          final ol3 = await sorotFinder(t, find.text('Pengguna'), nomor: 3, gulir: false);
          final ol4 = await sorotFinder(t, find.text('Pengaturan'), nomor: 4, gulir: false);
          await tangkap(t, key, 'b5_10_owner_lainnya',
              judul: 'Menu Lainnya Pemilik: Kartu Stok, Kepatuhan FEFO, Pengguna, Pengaturan, Jejak Audit',
              sorotan: [if (ol1 != null) ol1, if (ol2 != null) ol2, if (ol3 != null) ol3, if (ol4 != null) ol4]);
        },
      );

      // Tugas 5.10 & 5.11: Pengguna & Jejak Audit
      await bukaLayar(
        tester,
        akun: owner,
        layar: const LayarPengguna(),
        skenario: (t, key) async {
          final sAddUsr = await sorotFinder(t, find.textContaining('Tambah'), gelapkanLuar: true, panah: true) ??
              await sorotFinder(t, find.byType(FloatingActionButton), gelapkanLuar: true, panah: true) ??
              await sorotFinder(t, find.byType(ElevatedButton), gelapkanLuar: true, panah: true) ??
              await sorotFinder(t, find.byType(IconButton), gelapkanLuar: true, panah: true);
          await tangkap(t, key, 'b5_10b_pengguna',
              judul: 'Kelola Pengguna untuk menambah atau menonaktifkan akun pegawai',
              sorotan: [if (sAddUsr != null) sAddUsr]);
        },
      );

      await bukaLayar(
        tester,
        akun: owner,
        layar: const LayarJejakAudit(),
        skenario: (t, key) async {
          final sAud = await sorotFinder(t, find.textContaining('Audit'), gelapkanLuar: false, gulir: false);
          await tangkap(t, key, 'b5_11_jejak_audit',
              judul: 'Jejak Audit mencatat riwayat aktivitas penting seluruh petugas',
              hasil: true,
              sorotan: [if (sAud != null) sAud]);
        },
      );

      // ==================== BAB 6: PENGATURAN, PAJAK & KARTU STOK ====================
      await bukaLayar(
        tester,
        akun: owner,
        layar: const LayarKartuStok(),
        skenario: (t, key) async {
          final ks1 = await sorotFinder(t, find.text('Unduh PDF'), nomor: 1, gulir: false);
          final ks2 = await sorotFinder(t, find.text('Unduh CSV'), nomor: 2, gulir: false);
          final ks3 = await sorotFinder(t, find.text('Saldo awal periode'), nomor: 3, gulir: false);
          final ks4 = await sorotFinder(t, find.text('Sesuai FEFO'), nomor: 4, gulir: false);
          await tangkap(t, key, 'b6_06_kartu_stok',
              judul: 'Kartu Stok Obat lengkap dengan Unduh PDF, Unduh CSV, Saldo Awal, dan bukti FEFO',
              sorotan: [if (ks1 != null) ks1, if (ks2 != null) ks2, if (ks3 != null) ks3, if (ks4 != null) ks4]);
        },
      );

      await bukaLayar(
        tester,
        akun: owner,
        layar: const LayarKepatuhanFefo(),
        skenario: (t, key) async {
          final sFefo = await sorotFinder(t, find.textContaining('%'), gelapkanLuar: false, gulir: false) ??
              await sorotFinder(t, find.textContaining('Kepatuhan'), gulir: false);
          await tangkap(t, key, 'b6_06b_kepatuhan_fefo',
              judul: 'Laporan Kepatuhan FEFO dan daftar batch perlu cek opname',
              hasil: true,
              sorotan: [if (sFefo != null) sFefo]);
        },
      );

      await bukaLayar(
        tester,
        akun: owner,
        layar: const LayarLaporanPajak(),
        skenario: (t, key) async {
          final sPjk = await sorotFinder(t, find.textContaining('PPN'), nomor: 1, gulir: false);
          final sPph = await sorotFinder(t, find.textContaining('PPh'), nomor: 2, gulir: false);
          await tangkap(t, key, 'b5_08_laporan_pajak',
              judul: 'Laporan Pajak Bulanan menampilkan rekap PPN 12% dan PPh Final UMKM 0,5%',
              sorotan: [if (sPjk != null) sPjk, if (sPph != null) sPph]);
        },
      );

      await bukaLayar(
        tester,
        akun: owner,
        layar: const LayarTarifPajak(),
        skenario: (t, key) async {
          final sTarif = await sorotFinder(t, find.textContaining('Tambah'), gelapkanLuar: true, panah: true) ??
              await sorotFinder(t, find.textContaining('PPN'), gelapkanLuar: false, gulir: false);
          await tangkap(t, key, 'b6_03_tarif_pajak',
              judul: 'Pengaturan Tarif & Riwayat Pajak Dinamis',
              sorotan: [if (sTarif != null) sTarif]);
        },
      );

      await bukaLayar(
        tester,
        akun: owner,
        layar: const LayarPengaturan(),
        skenario: (t, key) async {
          // 6.1 Profil apotek
          final sProf = await sorotFinder(t, find.text('Profil & Operasional Apotek'), gulir: false);
          await tangkap(t, key, 'b6_01_pengaturan_profil',
              judul: 'Pengaturan Profil Apotek, batas near-expired, dan teks struk',
              sorotan: [if (sProf != null) sProf]);

          // 6.4 QRIS & Rekening Bank
          await t.drag(find.byType(ListView).first, const Offset(0, -340));
          await pompa(t, kali: 3);
          final sQris = await sorotFinder(t, find.text('Ganti QRIS'), gelapkanLuar: false, panah: true, gulir: false);
          await tangkap(t, key, 'b6_04_pengaturan_qris',
              judul: 'Pengaturan QRIS Statis (Ganti/Hapus) dan Rekening Bank Apotek',
              sorotan: [if (sQris != null) sQris]);

          // 6.5 Wajib Pindai Batch (DIGULIR PENUH ke dalam layar!)
          for (int step = 0; step < 3; step++) {
            await t.drag(find.byType(ListView).first, const Offset(0, -380));
            await pompa(t, kali: 2);
            final fWajib = find.text('Wajib pindai batch saat penjualan');
            if (fWajib.evaluate().isNotEmpty) {
              final r = t.getRect(fWajib.first);
              if (r.top > 120 && r.bottom < tinggiDp - 140) break;
            }
          }
          final sWajib = await sorotFinder(t, find.text('Wajib pindai batch saat penjualan'), gelapkanLuar: true, panah: true, gulir: false);
          await tangkap(t, key, 'b6_05_pengaturan_wajib_pindai',
              judul: 'Sakelar Wajib pindai batch saat penjualan di Pengaturan Apotek',
              sorotan: [if (sWajib != null) sWajib]);

          // Gulir ke tombol Simpan Semua Pengaturan dan tangkap pesan berhasil
          final tombolSimpan = find.text('Simpan Semua Pengaturan');
          for (int i = 0; i < 6 && tombolSimpan.evaluate().isEmpty; i++) {
            await t.drag(find.byType(ListView).first, const Offset(0, -400));
            await pompa(t, kali: 2);
          }
          if (tombolSimpan.evaluate().isNotEmpty) {
            await t.ensureVisible(tombolSimpan);
            await pompa(t, kali: 2);
            await t.tap(tombolSimpan);
            await pompa(t, kali: 4);
            expect(find.text('Pengaturan berhasil disimpan.'), findsWidgets);
            final sSimpanOk = await sorotFinder(t, find.text('Pengaturan berhasil disimpan.'), gelapkanLuar: false, gulir: false);
            await tangkap(t, key, 'b6_04b_pengaturan_simpan_hasil',
                judul: 'Pesan berhasil hijau setelah menekan Simpan Semua Pengaturan',
                hasil: true,
                sorotan: [if (sSimpanOk != null) sSimpanOk],
                nilaiTerlihat: ['Pengaturan berhasil disimpan.']);
          }
        },
      );

      // Layar baru Revisi 3: Form Barang (kode otomatis), Utang Usaha, Pengeluaran Lain, Tutup Periode
      await bukaLayar(
        tester,
        akun: gudang,
        layar: const LayarFormBarang(),
        skenario: (t, key) async {
          expect(find.text('Dibuat otomatis saat disimpan'), findsOneWidget);
          final sKode = await sorotFinder(t, find.text('Dibuat otomatis saat disimpan'), gelapkanLuar: false, panah: true, gulir: false);
          await tangkap(t, key, 'b4_01b_form_barang_kode_otomatis',
              judul: 'Form Tambah Barang baru dengan kolom Kode Barang otomatis hanya-baca',
              sorotan: [if (sKode != null) sKode],
              nilaiTerlihat: ['Dibuat otomatis saat disimpan']);
        },
      );

      await bukaLayar(
        tester,
        akun: owner,
        layar: const LayarUtangPemasok(),
        skenario: (t, key) async {
          expect(find.textContaining('Total Sisa Utang Usaha'), findsOneWidget);
          final sUtg = await sorotFinder(t, find.textContaining('Total Sisa Utang Usaha'), nomor: 1, gulir: false);
          final sByr = await sorotFinder(t, find.text('Bayar'), nomor: 2, gulir: false);
          await tangkap(t, key, 'b5_05_utang_usaha',
              judul: 'Layar Utang Usaha (PBF) menampilkan sisa utang, jatuh tempo, dan tombol Bayar',
              hasil: true,
              sorotan: [if (sUtg != null) sUtg, if (sByr != null) sByr]);
        },
      );

      await bukaLayar(
        tester,
        akun: owner,
        layar: const LayarPengeluaranLain(),
        skenario: (t, key) async {
          final sPl = await sorotFinder(t, find.text('Simpan Pengeluaran'), gelapkanLuar: false, panah: true);
          await tangkap(t, key, 'b5_06_pengeluaran_lain',
              judul: 'Menu Catat Pengeluaran / Pembelian Lain (non-obat) dengan jurnal otomatis',
              sorotan: [if (sPl != null) sPl]);
        },
      );

      await bukaLayar(
        tester,
        akun: owner,
        layar: const LayarTutupPeriode(),
        skenario: (t, key) async {
          expect(find.textContaining('Daftar Periksa Sebelum Tutup Periode'), findsWidgets);
          final sTp = await sorotFinder(t, find.textContaining('Daftar Periksa'), nomor: 1, gulir: false);
          final sBtn = await sorotFinder(t, find.text('Tutup Periode').last, nomor: 2, gulir: false);
          await tangkap(t, key, 'b5_07_tutup_periode',
              judul: 'Layar Tutup Periode dengan penjelasan, daftar periksa, dan tombol Tutup Periode',
              sorotan: [if (sTp != null) sTp, if (sBtn != null) sBtn]);
        },
      );

      // ==================== BAB 7: GALAT KONEKSI + COBA LAGI ====================
      await bukaLayar(
        tester,
        akun: owner,
        layar: const LayarTarifPajak(),
        simulasiPutusJaringan: true,
        skenario: (t, key) async {
          await pompa(t, kali: 5);
          final sCoba = await sorotFinder(t, find.text('Coba Lagi'), gelapkanLuar: true, panah: true, gulir: false) ??
              await sorotFinder(t, find.textContaining('Coba'), gelapkanLuar: true, panah: true, gulir: false) ??
              await sorotFinder(t, find.textContaining('kesalahan'), gelapkanLuar: false, gulir: false) ??
              await sorotFinder(t, find.byType(OutlinedButton), gelapkanLuar: false, gulir: false);
          await tangkap(t, key, 'b7_02_galat_coba_lagi',
              judul: 'Contoh layar gagal memuat data beserta tombol Coba Lagi',
              sorotan: [if (sCoba != null) sCoba]);
        },
      );

      debugPrint('=== SELESAI: ${daftarLangkah.length} screenshot lengkap + langkah.json tersimpan ===');
    },
  );
}
