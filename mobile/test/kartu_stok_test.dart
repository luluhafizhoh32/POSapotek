import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pharmapos_mobile/app/tema.dart';
import 'package:pharmapos_mobile/data/lokal/adapter_lokal_pos.dart';
import 'package:pharmapos_mobile/data/lokal/mesin_lokal_db.dart';
import 'package:pharmapos_mobile/fitur/stok/ekspor_kartu_stok.dart';
import 'package:pharmapos_mobile/fitur/stok/tampilan/layar_kartu_stok.dart';
import 'package:pharmapos_mobile/inti/klien_api.dart';
import 'package:pharmapos_mobile/inti/sesi.dart';

class _PenyimpanMemori implements PenyimpanAman {
  final Map<String, String> data = {};
  @override
  Future<String?> read({required String key}) async => data[key];
  @override
  Future<void> write({required String key, required String value}) async =>
      data[key] = value;
  @override
  Future<void> delete({required String key}) async => data.remove(key);
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('Fase 2 — Endpoint GET /kartu-stok, Ekspor PDF/CSV, & LayarKartuStok', () {
    test('GET /kartu-stok per obat & per batch, RBAC (Kasir 403), serta ekspor CSV & PDF', () async {
      final db = MesinLokalDb.memori();
      addTearDown(db.close);

      final apotekId = await db.setupApotekLokal(
        namaApotek: 'Apotek Kartu Stok',
        ownerUsername: 'pemilik1',
        ownerNama: 'Pemilik',
        ownerSandi: 'Demo12345',
      );
      await db.pastikanAkunDemoTersedia(apotekId);

      var waktu = DateTime(2026, 10, 1, 9, 0);
      final adapter = AdapterLokalPos(db, jam: () => waktu);

      Future<Dio> login(String u) async {
        final dio = Dio(BaseOptions(baseUrl: 'http://lokal/api/v1'))
          ..httpClientAdapter = adapter;
        final res = await dio.post('/auth/masuk', data: {'username': u, 'kata_sandi': 'Demo12345'});
        dio.options.headers['Authorization'] = 'Bearer ${res.data['data']['token_akses']}';
        return dio;
      }

      final dioGudang = await login('gudang1');
      final dioKasir = await login('kasir1');
      final dioOwner = await login('pemilik1');

      final pbfId = (await dioGudang.post('/pemasok', data: {'kode': 'PBF1', 'nama': 'PBF Utama'}))
          .data['data']['id'] as int;
      final brgId = (await dioGudang.post('/barang', data: {
        'kode': 'AMX-500',
        'nama': 'Amoxicillin 500mg',
        'kategori': 'generik',
        'golongan': 'bebas',
        'satuan': 'strip',
        'harga_jual': 10000,
        'stok_minimum': 10,
        'stok_awal': {
          'nomor_batch': 'AMX-01',
          'tanggal_kedaluwarsa': '2027-03-15',
          'jumlah': 20,
          'harga_beli': 6000,
        },
      }))
          .data['data']['id'] as int;

      waktu = DateTime(2026, 10, 6, 10, 0);
      await dioGudang.post('/penerimaan', data: {
        'pemasok_id': pbfId,
        'nomor_faktur': 'FAK-10',
        'tanggal_faktur': '2026-10-06',
        'baris': [
          {
            'barang_id': brgId,
            'nomor_batch': 'AMX-02',
            'tanggal_kedaluwarsa': '2027-12-20',
            'jumlah': 30,
            'harga_beli': 6100,
          }
        ],
      });

      waktu = DateTime(2026, 10, 10, 14, 0);
      await dioKasir.post('/penjualan', data: {
        'cara_bayar': 'tunai',
        'uang_diterima': 250000,
        'baris': [
          {'barang_id': brgId, 'jumlah': 25}
        ],
      });

      // Kasir dilarang membuka kartu stok
      final resKasir = await dioKasir.get(
        '/kartu-stok',
        queryParameters: {'barang_id': brgId},
        options: Options(validateStatus: (_) => true),
      );
      expect(resKasir.statusCode, 403);

      // Owner / Gudang membuka kartu stok per obat pada periode 2026-10-05..2026-10-31
      final resOwner = await dioOwner.get(
        '/kartu-stok',
        queryParameters: {
          'barang_id': brgId,
          'dari': '2026-10-05',
          'sampai': '2026-10-31',
        },
        options: Options(validateStatus: (_) => true),
      );
      expect(resOwner.statusCode, 200, reason: 'Body: ${resOwner.data}');
      final data = Map<String, dynamic>.from(resOwner.data['data'] as Map);
      expect(data['saldo_awal_periode'], 20);
      expect(data['saldo_akhir_periode'], 25);
      expect(data['stok_sistem_saat_ini'], 25);
      expect(data['status_integritas'], 'cocok');
      final baris = (data['baris'] as List).cast<Map<String, dynamic>>();
      expect(baris.length, 3);

      // Per batch (AMX-01)
      final batches = (data['batches'] as List).cast<Map<String, dynamic>>();
      final batch1Id = batches.first['id'] as int;
      final resBatch1 = await dioGudang.get(
        '/kartu-stok',
        queryParameters: {'barang_id': brgId, 'batch_id': batch1Id},
      );
      expect(resBatch1.data['data']['saldo_akhir_periode'], 0);

      // Ekspor CSV & PDF
      final csv = buatCsvKartuStok(data);
      expect(csv, contains('Amoxicillin 500mg'));
      expect(csv, contains('Saldo awal periode'));
      expect(csv, contains('Saldo akhir periode'));
      expect(csv, contains('AMX-01'));
      expect(csv, contains('AMX-02'));

      final pdfBytes = await buatPdfKartuStokBytes(
        data,
        namaApotek: 'Apotek Kartu Stok',
        namaApj: 'apt. Siti, S.Farm',
        nomorSipa: 'SIPA-001',
      );
      expect(pdfBytes.length, greaterThan(500));
      expect(String.fromCharCodes(pdfBytes.take(5)), '%PDF-');
    });

    late MesinLokalDb dbUi;
    late Dio dioUi;
    late String tokUi;
    late int brgIdUi;

    setUpAll(() async {
      dbUi = MesinLokalDb.memori();
      await dbUi.setupApotekLokal(
        namaApotek: 'Apotek UI Kartu',
        ownerUsername: 'pemilik1',
        ownerNama: 'Pemilik',
        ownerSandi: 'Demo12345',
      );
      final adapter = AdapterLokalPos(dbUi, jam: () => DateTime(2026, 10, 15, 10, 0));
      dioUi = Dio(BaseOptions(baseUrl: 'http://lokal/api/v1'))..httpClientAdapter = adapter;
      final masuk = await dioUi.post('/auth/masuk', data: {'username': 'pemilik1', 'kata_sandi': 'Demo12345'});
      tokUi = masuk.data['data']['token_akses'] as String;
      dioUi.options.headers['Authorization'] = 'Bearer $tokUi';

      brgIdUi = (await dioUi.post('/barang', data: {
        'kode': 'PCM-500',
        'nama': 'Paracetamol 500mg Kaplet',
        'kategori': 'generik',
        'golongan': 'bebas',
        'satuan': 'strip',
        'harga_jual': 5000,
        'stok_minimum': 10,
        'stok_awal': {
          'nomor_batch': 'PCM-01',
          'tanggal_kedaluwarsa': '2027-08-01',
          'jumlah': 30,
          'harga_beli': 3000,
        },
      }))
          .data['data']['id'] as int;
    });

    tearDownAll(() async {
      await dbUi.close();
    });

    testWidgets(
      'LayarKartuStok bebas overflow di 320px @ skala teks 1.3x dan tampilkan saldo',
      timeout: const Timeout(Duration(seconds: 30)),
      (tester) async {
        final sesi = SesiNotifier(_PenyimpanMemori());
        await tester.runAsync(() => sesi.simpanMasuk(
              tokenAkses: tokUi,
              tokenSegar: 'segar',
              pengguna: const PenggunaSesi(
                id: 1,
                username: 'pemilik1',
                namaLengkap: 'Pemilik',
                peran: 'pemilik',
                wajibGantiSandi: false,
                apotekId: 1,
                apotekKode: 'LOKAL1',
                apotekNama: 'Apotek UI Kartu',
              ),
            ));
        final klien = KlienApi(sesi: sesi, dioOverride: dioUi);

        final errors = <FlutterErrorDetails>[];
        final oldHandler = FlutterError.onError;
        FlutterError.onError = (d) => errors.add(d);

        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        try {
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                sesiProvider.overrideWith((_) => sesi),
                klienApiProvider.overrideWithValue(klien),
              ],
              child: MaterialApp(
                theme: bangunTemaPos(),
                home: MediaQuery(
                  data: const MediaQueryData(
                    size: Size(320, 640),
                    textScaler: TextScaler.linear(1.3),
                    disableAnimations: true,
                  ),
                  child: LayarKartuStok(
                    barangIdAwal: brgIdUi,
                    namaBarangAwal: 'Paracetamol 500mg Kaplet',
                  ),
                ),
              ),
            ),
          );
          for (int i = 0; i < 6; i++) {
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
            await tester.pump(const Duration(milliseconds: 100));
          }
        } finally {
          FlutterError.onError = oldHandler;
        }

        expect(find.text('KARTU STOK'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Saldo awal periode'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Saldo awal periode'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Saldo akhir'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Saldo akhir'), findsOneWidget);
        expect(errors, isEmpty, reason: 'Tidak boleh ada overflow pada 320px @ 1.3x: $errors');
      },
    );
  });
}
