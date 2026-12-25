import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pharmapos_mobile/data/lokal/adapter_lokal_pos.dart';
import 'package:pharmapos_mobile/data/lokal/mesin_lokal_db.dart';
import 'package:pharmapos_mobile/fitur/ai/tampilan/layar_cek_interaksi_ai.dart';
import 'package:pharmapos_mobile/fitur/keuangan/tampilan/layar_utang_buku_besar.dart';
import 'package:pharmapos_mobile/inti/drift_db.dart';
import 'package:pharmapos_mobile/inti/klien_api.dart';
import 'package:pharmapos_mobile/inti/mode_aplikasi.dart';
import 'package:pharmapos_mobile/inti/sesi.dart';

class _PenyimpanMemori implements PenyimpanAman {
  final Map<String, String> _map;
  _PenyimpanMemori([Map<String, String>? awal])
      : _map = Map<String, String>.from(awal ?? const {});
  @override
  Future<void> write({required String key, required String value}) async =>
      _map[key] = value;
  @override
  Future<String?> read({required String key}) async => _map[key];
  @override
  Future<void> delete({required String key}) async => _map.remove(key);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
    const secStorageChannel =
        MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secStorageChannel, (call) async => null);
  });

  Future<({PenggunaSesi pengguna, String token, Dio dio})> masuk(
    AdapterLokalPos adapter,
    String username,
  ) async {
    final dio = Dio(BaseOptions(
      baseUrl: 'http://lokal/api/v1',
      validateStatus: (_) => true,
    ))
      ..httpClientAdapter = adapter;
    final res = await dio.post('/auth/masuk', data: {
      'username': username,
      'kata_sandi': 'Demo12345',
    });
    expect(res.statusCode, 200, reason: 'Login $username harus berhasil');
    final data = (res.data as Map<String, dynamic>)['data'] as Map<String, dynamic>;
    final token = data['token_akses'] as String;
    dio.options.headers['Authorization'] = 'Bearer $token';
    return (
      pengguna: PenggunaSesi.dariJson(data['pengguna'] as Map<String, dynamic>),
      token: token,
      dio: dio,
    );
  }

  Future<void> pompa(WidgetTester tester, {int kali = 6}) async {
    for (int i = 0; i < kali; i++) {
      await tester
          .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 150));
    }
  }

  testWidgets(
    'KF-136: Buku Besar akun 4110 menampilkan "Debit: Rp0 · Kredit: Rp9.000" tanpa kata Bertambah/Berkurang',
    (tester) async {
      final acuan = DateTime(2026, 12, 25, 10, 30);
      final db = MesinLokalDb.memori();
      final cache = BasisDataLokal.memori();
      addTearDown(() async {
        await db.close();
        await cache.close();
      });

      late ({PenggunaSesi pengguna, String token, Dio dio}) owner;
      await tester.runAsync(() async {
        final apotekId = await db.setupApotekLokal(
          namaApotek: 'Apotek Uji KF-136',
          ownerUsername: 'pemilik1',
          ownerNama: 'Pemilik Apotek',
          ownerSandi: 'Demo12345',
          isiDataDemo: false,
        );
        await db.pastikanAkunDemoTersedia(apotekId);
        final adapter = AdapterLokalPos(db, jam: () => acuan);
        owner = await masuk(adapter, 'pemilik1');
        final gudang = await masuk(adapter, 'gudang1');
        final kasir = await masuk(adapter, 'kasir1');

        await owner.dio.put('/pengaturan', data: {'status_pkp': false});
        final brg = await gudang.dio.post('/barang', data: {
          'nama': 'Paracetamol 500 mg',
          'kategori': 'generik',
          'golongan': 'bebas',
          'satuan': 'strip',
          'harga_jual': 4500,
          'stok_minimum': 2,
        });
        final brgId = (brg.data['data']['id'] as num).toInt();
        await db.buatBatchDenganMutasi(
          apotekId: apotekId,
          barangId: brgId,
          nomorBatch: 'PCT-136',
          tanggalKedaluwarsa: '2027-06-30',
          hargaBeli: 3000,
          stokAwal: 10,
          jenis: 'saldo_awal',
          waktuIso: acuan.toIso8601String(),
        );
        final jual = await kasir.dio.post('/penjualan', data: {
          'cara_bayar': 'tunai',
          'uang_diterima': 10000,
          'baris': [
            {'barang_id': brgId, 'jumlah': 2},
          ],
        });
        expect(jual.statusCode, 201);
      });

      final adapter = AdapterLokalPos(db, jam: () => acuan);
      final sesi = SesiNotifier(_PenyimpanMemori());
      await tester.runAsync(() => sesi.simpanMasuk(
            tokenAkses: owner.token,
            tokenSegar: 'segar',
            pengguna: owner.pengguna,
          ));
      final dioUi = Dio(BaseOptions(baseUrl: 'http://lokal/api/v1'))
        ..httpClientAdapter = adapter;
      final klien = KlienApi(sesi: sesi, dioOverride: dioUi);
      final mode =
          ModeAplikasiNotifier(_PenyimpanMemori({'mode_aplikasi': 'lokal'}));
      await tester.runAsync(() => mode.muatAwal());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sesiProvider.overrideWith((_) => sesi),
            klienApiProvider.overrideWithValue(klien),
            basisDataLokalProvider.overrideWithValue(cache),
            mesinLokalDbProvider.overrideWithValue(db),
            modeAplikasiProvider.overrideWith((_) => mode),
          ],
          child: const MaterialApp(
            home: LayarBukuBesar(
              akunKodeAwal: '4110',
              periodeAwal: '2026-12',
            ),
          ),
        ),
      );
      await pompa(tester, kali: 8);

      expect(find.text('Debit: Rp0 · Kredit: Rp9.000'), findsOneWidget);
      expect(find.textContaining('Bertambah'), findsNothing);
      expect(find.textContaining('Berkurang'), findsNothing);
    },
  );

  testWidgets(
    'KF-124: Detail Riwayat Resep menampilkan nama apoteker ("Diputuskan oleh: ...") dan waktunya',
    (tester) async {
      final acuan = DateTime(2026, 12, 25, 10, 30);
      final db = MesinLokalDb.memori();
      final cache = BasisDataLokal.memori();
      addTearDown(() async {
        await db.close();
        await cache.close();
      });

      late ({PenggunaSesi pengguna, String token, Dio dio}) apa;
      await tester.runAsync(() async {
        final apotekId = await db.setupApotekLokal(
          namaApotek: 'Apotek Uji KF-124',
          ownerUsername: 'pemilik1',
          ownerNama: 'Pemilik Apotek',
          ownerSandi: 'Demo12345',
          isiDataDemo: false,
        );
        await db.pastikanAkunDemoTersedia(apotekId);
        final adapter = AdapterLokalPos(db, jam: () => acuan);
        final gudang = await masuk(adapter, 'gudang1');
        apa = await masuk(adapter, 'apoteker1');

        final brg = await gudang.dio.post('/barang', data: {
          'nama': 'Amoxicillin 500 mg',
          'kategori': 'generik',
          'golongan': 'keras',
          'satuan': 'strip',
          'harga_jual': 12000,
          'stok_minimum': 5,
        });
        final brgId = (brg.data['data']['id'] as num).toInt();

        final verif = await apa.dio.post('/resep-terverifikasi', data: {
          'nama_dokter': 'dr. Hendra Karangan',
          'sip_dokter': '503/SIP/2026/124',
          'tanggal_resep': '2026-12-25',
          'nama_pasien': 'Ibu Sari Karangan',
          'daftar_obat': [
            {
              'barang_id': brgId,
              'nama': 'Amoxicillin 500 mg',
              'dosis': '3x1 sesudah makan',
              'jumlah': '2 strip',
            },
          ],
          'peringatan_ai': [],
          'catatan_klinis': 'Aman diminum sesudah makan.',
        });
        expect(verif.statusCode, 201);
      });

      final adapter = AdapterLokalPos(db, jam: () => acuan);
      final sesi = SesiNotifier(_PenyimpanMemori());
      await tester.runAsync(() => sesi.simpanMasuk(
            tokenAkses: apa.token,
            tokenSegar: 'segar',
            pengguna: apa.pengguna,
          ));
      final dioUi = Dio(BaseOptions(baseUrl: 'http://lokal/api/v1'))
        ..httpClientAdapter = adapter;
      final klien = KlienApi(sesi: sesi, dioOverride: dioUi);
      final mode =
          ModeAplikasiNotifier(_PenyimpanMemori({'mode_aplikasi': 'lokal'}));
      await tester.runAsync(() => mode.muatAwal());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sesiProvider.overrideWith((_) => sesi),
            klienApiProvider.overrideWithValue(klien),
            basisDataLokalProvider.overrideWithValue(cache),
            mesinLokalDbProvider.overrideWithValue(db),
            modeAplikasiProvider.overrideWith((_) => mode),
          ],
          child: const MaterialApp(
            home: LayarCekInteraksiAi(),
          ),
        ),
      );
      await pompa(tester, kali: 8);

      await tester.tap(find.textContaining('Riwayat').first);
      await pompa(tester, kali: 6);

      await tester.tap(find.textContaining('Ibu Sari').first);
      await pompa(tester, kali: 6);

      expect(
        find.text('Diputuskan oleh: ${apa.pengguna.namaLengkap}'),
        findsOneWidget,
      );
      expect(find.textContaining('Waktu: '), findsOneWidget);
    },
  );
}
