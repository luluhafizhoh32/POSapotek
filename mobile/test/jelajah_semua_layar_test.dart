import 'dart:io';
import 'dart:typed_data';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_localizations/flutter_localizations.dart' as fl;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart' as mui;
import 'package:material_ui/material_ui.dart';
import 'package:pharmapos_mobile/app/tema.dart';
import 'package:pharmapos_mobile/data/logika/sandi_lokal.dart';
import 'package:pharmapos_mobile/data/lokal/adapter_lokal_pos.dart';
import 'package:pharmapos_mobile/data/lokal/generator_demo_lokal.dart';
import 'package:pharmapos_mobile/data/lokal/mesin_lokal_db.dart';
import 'package:pharmapos_mobile/fitur/ai/tampilan/layar_ai_insight.dart';
import 'package:pharmapos_mobile/fitur/ai/tampilan/layar_cek_interaksi_ai.dart';
import 'package:pharmapos_mobile/fitur/keuangan/tampilan/layar_aset_anggaran.dart';
import 'package:pharmapos_mobile/fitur/keuangan/tampilan/layar_keuangan.dart';
import 'package:pharmapos_mobile/fitur/keuangan/tampilan/layar_laporan_pajak.dart';
import 'package:pharmapos_mobile/fitur/keuangan/tampilan/layar_utang_buku_besar.dart';
import 'package:pharmapos_mobile/fitur/laporan/tampilan/layar_laporan.dart';
import 'package:pharmapos_mobile/fitur/near_expired/tampilan/layar_near_expired.dart';
import 'package:pharmapos_mobile/fitur/notifikasi/tampilan/layar_notifikasi.dart';
import 'package:pharmapos_mobile/fitur/opname/tampilan/layar_opname.dart';
import 'package:pharmapos_mobile/fitur/penerimaan/tampilan/layar_penerimaan.dart';
import 'package:pharmapos_mobile/fitur/pengajuan/tampilan/layar_pengajuan.dart';
import 'package:pharmapos_mobile/fitur/pengaturan/tampilan/layar_pengaturan.dart';
import 'package:pharmapos_mobile/fitur/pengaturan/tampilan/layar_tarif_pajak.dart';
import 'package:pharmapos_mobile/fitur/pengguna/tampilan/layar_pengguna.dart';
import 'package:pharmapos_mobile/fitur/penjualan/tampilan/layar_ditahan.dart';
import 'package:pharmapos_mobile/fitur/penjualan/tampilan/layar_penjualan.dart';
import 'package:pharmapos_mobile/inti/drift_db.dart';
import 'package:pharmapos_mobile/inti/klien_api.dart';
import 'package:pharmapos_mobile/inti/mode_aplikasi.dart';
import 'package:pharmapos_mobile/inti/sesi.dart';
// ignore: depend_on_referenced_packages
import 'package:sqlite3/sqlite3.dart' as sq;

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

/// Wrapper AdapterLokalPos yang mencatat setiap status HTTP 4xx/5xx agar uji jelajah langsung gagal jika ada endpoint error.
class _AdapterAuditHttp implements HttpClientAdapter {
  final AdapterLokalPos inner;
  final List<String> galatHttp = [];

  _AdapterAuditHttp(this.inner);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final res = await inner.fetch(options, requestStream, cancelFuture);
    if (res.statusCode >= 400) {
      galatHttp.add('${options.method} ${options.uri.path} -> HTTP ${res.statusCode}');
    }
    return res;
  }

  @override
  void close({bool force = false}) => inner.close(force: force);
}

void main() {
  final acuan = DateTime(2026, 12, 13, 14, 0);
  late MesinLokalDb dbLokal;
  late BasisDataLokal dbCache;
  late AdapterLokalPos adapterAsli;
  final logKunjungan = <({String peran, String layar, String status})>[];

  setUpAll(() async {
    await initializeDateFormatting('id_ID');
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    dbLokal = MesinLokalDb.memori();
    dbCache = BasisDataLokal.memori();

    final apotekId = await dbLokal.setupApotekLokal(
      namaApotek: 'Apotek Sehat Sentosa',
      alamat: 'Jl. Sudirman No. 42, Bengkalis',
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
  });

  tearDownAll(() async {
    await dbCache.close();
    await dbLokal.close();
    // ignore: avoid_print
    print('\n=== RINGKASAN UJI JELAJAH SEMUA LAYAR (4 PERAN) ===');
    // ignore: avoid_print
    print('Peran      | Layar / Alur Detail                                | Status');
    // ignore: avoid_print
    print('-----------|----------------------------------------------------|-------');
    for (final k in logKunjungan) {
      // ignore: avoid_print
      print('${k.peran.padRight(10)} | ${k.layar.padRight(50)} | ${k.status}');
    }
  });

  Future<({PenggunaSesi pengguna, String tokenAkses, String tokenSegar, _AdapterAuditHttp audit})>
      masukSebagai(String username) async {
    final audit = _AdapterAuditHttp(adapterAsli);
    final dio = Dio(BaseOptions(baseUrl: 'http://lokal/api/v1'))
      ..httpClientAdapter = audit;
    final res = await dio.post('/auth/masuk', data: {
      'username': username,
      'kata_sandi': 'Demo12345',
    });
    expect(res.statusCode, 200, reason: 'Login $username gagal');
    final d = res.data['data'] as Map<String, dynamic>;
    final p = d['pengguna'] as Map<String, dynamic>;
    final a = p['apotek'] as Map<String, dynamic>;

    final pengguna = PenggunaSesi(
      id: (p['id'] as num).toInt(),
      username: p['username'] as String,
      namaLengkap: p['nama_lengkap'] as String,
      peran: p['peran'] as String,
      wajibGantiSandi: p['wajib_ganti_sandi'] == true,
      apotekId: (a['id'] as num).toInt(),
      apotekKode: a['kode'] as String,
      apotekNama: a['nama'] as String,
    );
    return (
      pengguna: pengguna,
      tokenAkses: d['token_akses'] as String,
      tokenSegar: d['token_segar'] as String,
      audit: audit,
    );
  }

  Dio buatDioAuth(String tokenAkses, _AdapterAuditHttp audit) => Dio(BaseOptions(
        baseUrl: 'http://lokal/api/v1',
        headers: {'Authorization': 'Bearer $tokenAkses'},
      ))
        ..httpClientAdapter = audit;

  Future<void> pompaAman(WidgetTester tester, {int kali = 6}) async {
    for (int i = 0; i < kali; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> kunjungiLayar(
    WidgetTester tester, {
    required String peran,
    required String namaLayar,
    required ({PenggunaSesi pengguna, String tokenAkses, String tokenSegar, _AdapterAuditHttp audit}) akun,
    required Widget layar,
    Future<void> Function(WidgetTester tester)? interaksi,
  }) async {
    final flutterErrors = <FlutterErrorDetails>[];
    final prevOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      flutterErrors.add(details);
    };

    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final sesiBaru = SesiNotifier(_PenyimpanMemori());
    await tester.runAsync(() => sesiBaru.simpanMasuk(
          tokenAkses: akun.tokenAkses,
          tokenSegar: akun.tokenSegar,
          pengguna: akun.pengguna,
        ));
    final klienBaru = KlienApi(
      sesi: sesiBaru,
      dioOverride: buatDioAuth(akun.tokenAkses, akun.audit),
    );
    final modeNotifier = ModeAplikasiNotifier(
      _PenyimpanMemori({'mode_aplikasi': 'lokal'}),
    );
    await tester.runAsync(() => modeNotifier.muatAwal());

    akun.audit.galatHttp.clear();
    try {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sesiProvider.overrideWith((_) => sesiBaru),
            klienApiProvider.overrideWithValue(klienBaru),
            basisDataLokalProvider.overrideWithValue(dbCache),
            modeAplikasiProvider.overrideWith((_) => modeNotifier),
          ],
          child: MediaQuery(
            data: const MediaQueryData(
              size: Size(412, 892),
              disableAnimations: true,
            ),
            child: MaterialApp(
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
      );
      await pompaAman(tester);
      if (interaksi != null) {
        await interaksi(tester);
        await pompaAman(tester, kali: 4);
      }

      // Unmount bersih sebelum pindah layar
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
    } finally {
      FlutterError.onError = prevOnError;
    }

    expect(
      flutterErrors,
      isEmpty,
      reason: 'FlutterError pada [$peran] $namaLayar: ${flutterErrors.map((e) => e.exceptionAsString()).join('; ')}',
    );
    expect(
      akun.audit.galatHttp,
      isEmpty,
      reason: 'HTTP 4xx/5xx pada [$peran] $namaLayar: ${akun.audit.galatHttp.join(', ')}',
    );
    logKunjungan.add((peran: peran, layar: namaLayar, status: 'OK'));
  }

  testWidgets(
    'Jelajah otomatis semua layar 4 peran + detail riwayat resep + keranjang bawah PKP + prekursor dengan resep',
    (tester) async {
      // ================= 1. KASIR =================
      final kasir = (await tester.runAsync(() => masukSebagai('kasir1')))!;
      await kunjungiLayar(
        tester,
        peran: 'Kasir',
        namaLayar: 'Kasir POS + Keranjang Bawah + Pratinjau Struk PKP',
        akun: kasir,
        layar: const LayarPenjualan(),
        interaksi: (t) async {
          // Verifikasi label golongan obat di Kasir (minimal 1 Obat Bebas & 1 Obat Keras tampil)
          expect(find.text('Obat Bebas'), findsAtLeastNWidgets(2));
          expect(find.text('Obat Keras'), findsAtLeastNWidgets(2));
          // Ketuk produk pertama (Paracetamol) -> bilah keranjang bawah muncul
          final itemFinder = find.textContaining('Paracetamol');
          if (itemFinder.evaluate().isNotEmpty) {
            await t.tap(itemFinder.first);
            await pompaAman(t, kali: 3);
            expect(find.text('Lihat Keranjang'), findsOneWidget);
            await t.tap(find.text('Lihat Keranjang'));
            await pompaAman(t, kali: 3);
            // Verifikasi pratinjau struk PKP menampilkan DPP Nilai Lain & PPN 12%
            expect(find.textContaining('DPP Nilai Lain'), findsOneWidget);
            expect(find.textContaining('PPN 12%'), findsOneWidget);
            expect(find.textContaining('Bayar Rp'), findsOneWidget);
            // Tutup sheet keranjang
            await t.tap(find.byTooltip('Tutup'));
            await pompaAman(t, kali: 2);
          }
        },
      );
      await kunjungiLayar(
        tester,
        peran: 'Kasir',
        namaLayar: 'Riwayat Penjualan',
        akun: kasir,
        layar: const LayarRiwayatPenjualan(),
      );
      await kunjungiLayar(
        tester,
        peran: 'Kasir',
        namaLayar: 'Transaksi Ditahan',
        akun: kasir,
        layar: const LayarDitahan(),
      );

      // Verifikasi alur API penjualan obat prekursor DENGAN resep terverifikasi Apoteker + struk PKP
      final (pseId, _) = (await tester.runAsync(() async {
        final apaAwal = await masukSebagai('apoteker1');
        final dioApaAwal = buatDioAuth(apaAwal.tokenAkses, apaAwal.audit);
        final dioKasir = buatDioAuth(kasir.tokenAkses, kasir.audit);
        final brgPse = (await dioKasir.get('/barang', queryParameters: {'q': 'Demacolin'}))
            .data['data'] as List;
        expect(brgPse.isNotEmpty, isTrue);
        final idBrg = (brgPse.first['id'] as num).toInt();
        final rspPse = await dioApaAwal.post('/resep-terverifikasi', data: {
          'nama_dokter': 'dr. Hendra Wijaya',
          'nama_pasien': 'Tn. Budi Jelajah',
          'daftar_obat': [
            {'barang_id': idBrg, 'nama': 'Demacolin', 'dosis': '3x1', 'jumlah': '1 strip'},
          ],
          'peringatan_ai': const [],
        });
        expect(rspPse.statusCode, 201);
        final rspPseData = rspPse.data['data'] as Map<String, dynamic>;
        final rspPseId = (rspPseData['id'] as num).toInt();
        final nomorResepPse = rspPseData['nomor_resep'] as String;

        final resPse = await dioKasir.post('/penjualan', data: {
          'cara_bayar': 'tunai',
          'uang_diterima': 50000,
          'resep_terverifikasi_id': rspPseId,
          'baris': [
            {'barang_id': idBrg, 'jumlah': 1},
          ],
        });
        expect(resPse.statusCode, 201);
        final idPj = (resPse.data['data']['id'] as num).toInt();
        final strukPse = (await dioKasir.get('/penjualan/$idPj/struk')).data['data']
            as Map<String, dynamic>;
        expect((strukPse['ppn_nominal'] as num).toInt(), greaterThan(0));
        expect((strukPse['apotek'] as Map)['status_pkp'], isTrue);
        expect((strukPse['resep'] as Map)['nomor_resep'], nomorResepPse);
        return (idBrg, idPj);
      }))!;
      logKunjungan.add((
        peran: 'Kasir',
        layar: 'Alur Prekursor dgn Resep -> Struk PKP 1:1',
        status: 'OK',
      ));

      // ================= 2. GUDANG =================
      final gudang = (await tester.runAsync(() => masukSebagai('gudang1')))!;
      await kunjungiLayar(
        tester,
        peran: 'Gudang',
        namaLayar: 'Penerimaan PO',
        akun: gudang,
        layar: const LayarPenerimaan(),
      );
      await kunjungiLayar(
        tester,
        peran: 'Gudang',
        namaLayar: 'Stok Opname',
        akun: gudang,
        layar: const LayarOpname(),
      );
      await kunjungiLayar(
        tester,
        peran: 'Gudang',
        namaLayar: 'Pengajuan Pengurangan',
        akun: gudang,
        layar: const LayarDaftarPengajuan(),
      );
      await kunjungiLayar(
        tester,
        peran: 'Gudang',
        namaLayar: 'Near-Expired & Defekta',
        akun: gudang,
        layar: const LayarNearExpired(),
      );

      // ================= 3. APOTEKER =================
      final apa = (await tester.runAsync(() => masukSebagai('apoteker1')))!;
      await kunjungiLayar(
        tester,
        peran: 'Apoteker',
        namaLayar: 'Cek Interaksi AI + Riwayat Resep + Detail Resep',
        akun: apa,
        layar: const LayarCekInteraksiAi(),
        interaksi: (t) async {
          // Pindah ke tab Riwayat Resep dan ketuk kartu resep pertama untuk membuka _bukaDetailRiwayat
          final tabRiwayat = find.textContaining('Riwayat');
          if (tabRiwayat.evaluate().isNotEmpty) {
            await t.tap(tabRiwayat.first);
            await pompaAman(t, kali: 4);
            final kartuResep = find.textContaining('RSP-');
            expect(kartuResep.evaluate().isNotEmpty, isTrue,
                reason: 'Riwayat resep demo harus terisi');
            await t.tap(kartuResep.first);
            await pompaAman(t, kali: 3);
            // Pastikan detail resep tampil (tidak layar kosong!)
            expect(find.textContaining('Daftar Obat'), findsOneWidget);
            await t.tapAt(const Offset(10, 10));
            await pompaAman(t, kali: 2);
          }
        },
      );
      await kunjungiLayar(
        tester,
        peran: 'Apoteker',
        namaLayar: 'Pengesahan Pengurangan (APA)',
        akun: apa,
        layar: const LayarDaftarPengajuan(),
      );

      // Verifikasi alur resep baru -> ditebus lewat penjualan Kasir -> status ditebus
      await tester.runAsync(() async {
        final dioApa = buatDioAuth(apa.tokenAkses, apa.audit);
        final dioKasir = buatDioAuth(kasir.tokenAkses, kasir.audit);
        final newRsp = await dioApa.post('/resep-terverifikasi', data: {
          'nama_dokter': 'dr. Rina Kusuma',
          'nama_pasien': 'Ny. Sari Jelajah',
          'usia_pasien': 45,
          'satuan_usia': 'tahun',
          'daftar_obat': [
            {'barang_id': pseId, 'nama': 'Demacolin', 'dosis': '3x1', 'jumlah': '1 strip'},
          ],
          'peringatan_ai': const [],
          'catatan_klinis': 'Verifikasi jelajah otomatis',
        });
        expect(newRsp.statusCode, 201);
        final rspId = (newRsp.data['data']['id'] as num).toInt();
        final jualResep = await dioKasir.post('/penjualan', data: {
          'cara_bayar': 'tunai',
          'uang_diterima': 50000,
          'resep_terverifikasi_id': rspId,
          'baris': [
            {'barang_id': pseId, 'jumlah': 1},
          ],
        });
        expect(jualResep.statusCode, 201);
        final cekDaftar = (await dioApa.get('/resep-terverifikasi')).data['data'] as List;
        final row = cekDaftar
            .cast<Map<String, dynamic>>()
            .firstWhere((r) => (r['id'] as num).toInt() == rspId);
        expect(row['status'], 'ditebus');
      });
      logKunjungan.add((
        peran: 'Apoteker',
        layar: 'Alur Resep Baru -> Tebus -> Detail Terstruktur',
        status: 'OK',
      ));

      // ================= 4. OWNER =================
      final owner = (await tester.runAsync(() => masukSebagai('pemilik1')))!;
      await kunjungiLayar(
        tester,
        peran: 'Owner',
        namaLayar: 'Beranda Pemilik',
        akun: owner,
        layar: const LayarBerandaPemilik(),
      );
      await kunjungiLayar(
        tester,
        peran: 'Owner',
        namaLayar: 'Laporan Penjualan & Operasional',
        akun: owner,
        layar: const LayarLaporanOperasional(),
      );
      await kunjungiLayar(
        tester,
        peran: 'Owner',
        namaLayar: 'Keuangan (Neraca Saldo & Laba Rugi)',
        akun: owner,
        layar: const LayarKeuangan(),
        interaksi: (t) async {
          await t.tap(find.text('Laba Rugi'));
          await pompaAman(t, kali: 4);
          await t.tap(find.text('Lanjutan'));
          await pompaAman(t, kali: 3);
        },
      );
      await kunjungiLayar(
        tester,
        peran: 'Owner',
        namaLayar: 'Laporan Pajak Bulanan (PPN & PPh Final)',
        akun: owner,
        layar: const LayarLaporanPajak(),
        interaksi: (t) async {
          expect(find.textContaining('PMK 131/2024'), findsAtLeastNWidgets(1));
          expect(find.textContaining('PPh Final UMKM 0,5%'), findsAtLeastNWidgets(1));
        },
      );
      await kunjungiLayar(
        tester,
        peran: 'Owner',
        namaLayar: 'Utang Pemasok PBF',
        akun: owner,
        layar: const LayarUtangPemasok(),
      );
      await kunjungiLayar(
        tester,
        peran: 'Owner',
        namaLayar: 'Buku Besar',
        akun: owner,
        layar: const LayarBukuBesar(),
      );
      await kunjungiLayar(
        tester,
        peran: 'Owner',
        namaLayar: 'Aset Tetap & Anggaran',
        akun: owner,
        layar: const LayarAsetAnggaran(),
      );
      await kunjungiLayar(
        tester,
        peran: 'Owner',
        namaLayar: 'AI Insight & Forecast',
        akun: owner,
        layar: const LayarAiInsight(),
      );
      await kunjungiLayar(
        tester,
        peran: 'Owner',
        namaLayar: 'Pengaturan Apotek & Pajak',
        akun: owner,
        layar: const LayarPengaturan(),
      );
      await kunjungiLayar(
        tester,
        peran: 'Owner',
        namaLayar: 'Tarif & Riwayat Pajak (Dinamis)',
        akun: owner,
        layar: const LayarTarifPajak(),
        interaksi: (t) async {
          expect(find.text('PPN Aktif Saat Ini'), findsOneWidget);
          expect(find.text('PPh Final UMKM Aktif'), findsOneWidget);
        },
      );
      // Verifikasi alur unggah QRIS (PNG aset) di Owner -> terbaca di Kasir
      await tester.runAsync(() async {
        final dioOwner = buatDioAuth(owner.tokenAkses, owner.audit);
        final pngBytes = await File('test/aset/qris_contoh.png').readAsBytes();
        final up = await dioOwner.post(
          '/lampiran',
          data: FormData.fromMap({
            'jenis': 'qris',
            'berkas': MultipartFile.fromBytes(pngBytes, filename: 'qris_contoh.png'),
          }),
        );
        expect(up.statusCode, 201);
        final qrisId = up.data['data']['id'] as String;
        final putRes = await dioOwner.put('/pengaturan', data: {'qris_lampiran_id': qrisId});
        expect(putRes.statusCode, 200);

        final dioKasir = buatDioAuth(kasir.tokenAkses, kasir.audit);
        final setKasir = await dioKasir.get('/pengaturan');
        expect(setKasir.data['data']['qris_lampiran_id'], qrisId);
        final imgKasir = await dioKasir.get<List<int>>(
          '/lampiran/$qrisId',
          options: Options(responseType: ResponseType.bytes),
        );
        expect(imgKasir.data, equals(pngBytes));
      });
      logKunjungan.add((
        peran: 'Owner->Kasir',
        layar: 'Unggah QRIS (qris_contoh.png) -> Tampil di Kasir',
        status: 'OK',
      ));
      await kunjungiLayar(
        tester,
        peran: 'Owner',
        namaLayar: 'Manajemen Pengguna',
        akun: owner,
        layar: const LayarPengguna(),
      );
      await kunjungiLayar(
        tester,
        peran: 'Owner',
        namaLayar: 'Notifikasi',
        akun: owner,
        layar: const LayarNotifikasi(),
      );
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  testWidgets(
    'Uji jelajah kedua (DB lama v1 hasil migrasi otomatis -> v4): Pengaturan, Unggah QRIS, Tarif Pajak, Laporan Pajak & Kasir tanpa galat',
    (tester) async {
      final tmpDir = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('pharmapos_jelajah_mig_'),
      ))!;
      final dbFile = File('${tmpDir.path}/lama_v1.sqlite');
      addTearDown(() async {
        if (tmpDir.existsSync()) await tmpDir.delete(recursive: true);
      });

      // Buat DB v1 lawas tanpa qris_lampiran_id, tanpa kolom pajak, lampiran CHECK tanpa 'qris'
      await tester.runAsync(() async {
        final raw = sq.sqlite3.open(dbFile.path);
        raw.execute('PRAGMA user_version = 1;');
        raw.execute('''
          CREATE TABLE apotek (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            uuid TEXT NOT NULL UNIQUE, kode TEXT NOT NULL UNIQUE,
            nama TEXT NOT NULL, alamat TEXT, telepon TEXT,
            aktif INTEGER NOT NULL DEFAULT 1, dibuat_pada TEXT NOT NULL
          );
          CREATE TABLE pengaturan_apotek (
            apotek_id INTEGER PRIMARY KEY,
            batas_near_expired_hari INTEGER NOT NULL DEFAULT 90,
            laporan_bulanan_tanggal INTEGER NOT NULL DEFAULT 3,
            kepala_struk TEXT NOT NULL DEFAULT 'Apotek Migrasi',
            kaki_struk TEXT NOT NULL DEFAULT 'Terima kasih'
          );
          CREATE TABLE pengguna (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            uuid TEXT NOT NULL UNIQUE, apotek_id INTEGER NOT NULL,
            username TEXT NOT NULL UNIQUE, nama_lengkap TEXT NOT NULL,
            kata_sandi_hash TEXT NOT NULL, peran TEXT NOT NULL,
            aktif INTEGER NOT NULL DEFAULT 1, wajib_ganti_sandi INTEGER NOT NULL DEFAULT 0,
            dibuat_pada TEXT NOT NULL
          );
          CREATE TABLE lampiran (
            id TEXT PRIMARY KEY, apotek_id INTEGER NOT NULL,
            jenis TEXT NOT NULL CHECK (jenis IN ('faktur','bukti_pengurangan')),
            nama_berkas TEXT NOT NULL, tipe_mime TEXT NOT NULL,
            data_base64 TEXT NOT NULL, dibuat_pada TEXT NOT NULL
          );
        ''');
        final hash = SandiLokal.hashKataSandi('Demo12345');
        raw.execute(
          "INSERT INTO apotek (uuid, kode, nama, dibuat_pada) VALUES ('ap-mig', 'MIG01', 'Apotek Lama Migrasi', '2025-01-01T00:00:00Z')",
        );
        raw.execute('INSERT INTO pengaturan_apotek (apotek_id) VALUES (1)');
        raw.execute(
          "INSERT INTO pengguna (uuid, apotek_id, username, nama_lengkap, kata_sandi_hash, peran, dibuat_pada) VALUES ('u-ow', 1, 'pemilik1', 'Owner Migrasi', '$hash', 'pemilik', '2025-01-01T00:00:00Z')",
        );
        raw.execute(
          "INSERT INTO pengguna (uuid, apotek_id, username, nama_lengkap, kata_sandi_hash, peran, dibuat_pada) VALUES ('u-ks', 1, 'kasir1', 'Kasir Migrasi', '$hash', 'kasir', '2025-01-01T00:00:00Z')",
        );
        raw.close();
      });

      final dbMig = MesinLokalDb(NativeDatabase(dbFile));
      addTearDown(() async => dbMig.close());
      final adapterMig = AdapterLokalPos(dbMig, jam: () => acuan);

      // Login pada DB hasil migrasi -> otomatis memicu onUpgrade v1 -> v4 + self-check
      final auditOw = _AdapterAuditHttp(adapterMig);
      final dioOw = Dio(BaseOptions(baseUrl: 'http://lokal/api/v1'))..httpClientAdapter = auditOw;
      final resLogin = (await tester.runAsync(
        () => dioOw.post('/auth/masuk', data: {'username': 'pemilik1', 'kata_sandi': 'Demo12345'}),
      ))!;
      expect(resLogin.statusCode, 200);
      final d = resLogin.data['data'] as Map<String, dynamic>;
      final p = d['pengguna'] as Map<String, dynamic>;
      final a = p['apotek'] as Map<String, dynamic>;
      final akunOw = (
        pengguna: PenggunaSesi(
          id: (p['id'] as num).toInt(),
          username: p['username'] as String,
          namaLengkap: p['nama_lengkap'] as String,
          peran: p['peran'] as String,
          wajibGantiSandi: false,
          apotekId: (a['id'] as num).toInt(),
          apotekKode: a['kode'] as String,
          apotekNama: a['nama'] as String,
        ),
        tokenAkses: d['token_akses'] as String,
        tokenSegar: d['token_segar'] as String,
        audit: auditOw,
      );

      // Unggah QRIS pada DB hasil migrasi (menguji rebuild CHECK lampiran + kolom qris_lampiran_id)
      await tester.runAsync(() async {
        final dioAuth = buatDioAuth(akunOw.tokenAkses, auditOw);
        final pngBytes = await File('test/aset/qris_contoh.png').readAsBytes();
        final up = await dioAuth.post(
          '/lampiran',
          data: FormData.fromMap({
            'jenis': 'qris',
            'berkas': MultipartFile.fromBytes(pngBytes, filename: 'qris_contoh.png'),
          }),
        );
        expect(up.statusCode, 201);
        final qrisId = up.data['data']['id'] as String;
        final put = await dioAuth.put('/pengaturan', data: {'qris_lampiran_id': qrisId});
        expect(put.statusCode, 200);
      });

      await kunjungiLayar(
        tester,
        peran: 'Migrasi v1->v4',
        namaLayar: 'Pengaturan Apotek (setelah migrasi + QRIS)',
        akun: akunOw,
        layar: const LayarPengaturan(),
      );
      await kunjungiLayar(
        tester,
        peran: 'Migrasi v1->v4',
        namaLayar: 'Tarif & Riwayat Pajak (setelah migrasi)',
        akun: akunOw,
        layar: const LayarTarifPajak(),
      );
      await kunjungiLayar(
        tester,
        peran: 'Migrasi v1->v4',
        namaLayar: 'Laporan Pajak Bulanan (setelah migrasi)',
        akun: akunOw,
        layar: const LayarLaporanPajak(),
      );
      await kunjungiLayar(
        tester,
        peran: 'Migrasi v1->v4',
        namaLayar: 'Apotek Pantau & Laporan Bulanan',
        akun: akunOw,
        layar: const LayarPantauBulanan(),
      );
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
