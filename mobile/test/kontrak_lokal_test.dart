import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pharmapos_mobile/data/logika/akuntansi_logika.dart';
import 'package:pharmapos_mobile/data/lokal/adapter_lokal_pos.dart';
import 'package:pharmapos_mobile/data/lokal/mesin_lokal_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Logika murni hitungNeracaSaldoKumulatif: neto satu sisi & kecualikan saldo 0', () {
    final hasil = hitungNeracaSaldoKumulatif(
      daftarAkun: const [
        (kode: '1110', nama: 'Kas'),
        (kode: '1140', nama: 'Persediaan Obat'),
        (kode: '2110', nama: 'Utang Usaha'),
        (kode: '3110', nama: 'Modal Pemilik'),
      ],
      agregatKumulatif: const {
        '1110': (debit: 5000000, kredit: 1000000, adaSaldoAwal: true),
        '1140': (debit: 2000000, kredit: 2000000, adaSaldoAwal: false), // neto 0 -> dikecualikan
        '2110': (debit: 0, kredit: 1000000, adaSaldoAwal: false),
        '3110': (debit: 0, kredit: 3000000, adaSaldoAwal: true),
      },
    );

    expect(hasil.seimbang, isTrue);
    expect(hasil.totalDebit, 4000000);
    expect(hasil.totalKredit, 4000000);
    expect(hasil.baris.length, 3);
    expect(hasil.baris.any((b) => b.akunKode == '1140'), isFalse);
    final kas = hasil.baris.firstWhere((b) => b.akunKode == '1110');
    expect(kas.debit, 4000000);
    expect(kas.kredit, 0);
    expect(kas.termasukSaldoAwal, isTrue);
  });

  group('Kontrak Endpoint & Konsistensi Mode Lokal', () {
    late MesinLokalDb db;
    late Dio dio;
    late String tokenOwner;

    setUpAll(() async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = MesinLokalDb.memori();
      await db.setupApotekLokal(
        namaApotek: 'Apotek Kontrak Test',
        alamat: 'Jl. Sehat No. 1',
        ownerUsername: 'owner',
        ownerNama: 'Pemilik Uji',
        ownerSandi: 'Owner1234!',
        isiDataDemo: true,
      );
      dio = Dio(BaseOptions(baseUrl: 'http://lokal/api/v1'));
      dio.httpClientAdapter = AdapterLokalPos(db);
      final res = await dio.post('/auth/masuk', data: {
        'username': 'owner',
        'kata_sandi': 'Owner1234!',
      });
      tokenOwner = (res.data['data'] as Map)['token_akses'] as String;
      dio.options.headers['Authorization'] = 'Bearer $tokenOwner';
    });

    tearDownAll(() async {
      await db.close();
    });

    test('Neraca Saldo kumulatif lintas bulan tetap seimbang & terbawa ke bulan berikutnya', () async {
      final now = DateTime.now();
      final bulanDepan = DateTime(now.year, now.month + 1, 1);
      final periodeDepan =
          '${bulanDepan.year}-${bulanDepan.month.toString().padLeft(2, '0')}';

      final res = await dio.get(
        '/laporan-keuangan/neraca-saldo',
        queryParameters: {'periode': periodeDepan},
      );
      final data = res.data['data'] as Map<String, dynamic>;
      expect(data['seimbang'], isTrue);
      expect((data['baris'] as List).isNotEmpty, isTrue);
      expect(data['total_debit'], greaterThan(0));
      expect(data['total_debit'], equals(data['total_kredit']));
    });

    test('Defekta kartu ringkasan == daftar /laporan/defekta (termasuk stok 0 min 0)', () async {
      // Tambah 1 barang stok 0 & min 0 -> harus masuk defekta dengan status 'habis'
      await dio.post('/barang', data: {
        'kode': 'TEST-HABIS-01',
        'nama': 'Obat Test Habis',
        'kategori': 'generik',
        'golongan': 'bebas',
        'satuan': 'strip',
        'harga_beli_referensi': 5000,
        'harga_jual': 7500,
        'stok_minimum': 0,
      });

      final ringkasan = (await dio.get('/ringkasan')).data['data'] as Map<String, dynamic>;
      final defekta = (await dio.get('/laporan/defekta')).data['data'] as List;

      expect(ringkasan['defekta_barang'], equals(defekta.length));
      final itemHabis = defekta.cast<Map<String, dynamic>>().firstWhere(
        (d) => d['kode'] == 'TEST-HABIS-01',
      );
      expect(itemHabis['status'], equals('habis'));
      expect(itemHabis['stok_total'], equals(0));
    });

    test('Laba Rugi == Laba Bulan Ini di Owner & tidak kosong setelah ada penjualan', () async {
      // Ambil 1 barang bebas yang ada stok lalu jual
      final brgList = ((await dio.get('/barang')).data['data'] as List).cast<Map<String, dynamic>>();
      final brgBebas = brgList.firstWhere(
        (b) => b['golongan'] == 'bebas' && ((b['stok_total'] as num?)?.toInt() ?? 0) > 2,
      );
      await dio.post('/penjualan', data: {
        'cara_bayar': 'tunai',
        'uang_diterima': 100000,
        'baris': [
          {'barang_id': brgBebas['id'], 'jumlah': 2},
        ],
      });

      final now = DateTime.now();
      final periode = '${now.year}-${now.month.toString().padLeft(2, '0')}';
      final lr = (await dio.get('/laporan-keuangan/laba-rugi', queryParameters: {'periode': periode}))
          .data['data'] as Map<String, dynamic>;
      final insight = (await dio.get('/ai/insight')).data['data'] as Map<String, dynamic>;

      expect(lr['pendapatan'], isA<List>());
      expect((lr['pendapatan'] as List).isNotEmpty, isTrue);
      expect(lr['beban'], isA<List>());
      expect(lr['total_pendapatan'], greaterThan(0));
      expect(
        (insight['ringkasan'] as Map)['laba_bulan_ini'],
        equals(lr['laba_bersih']),
      );
      expect((insight['tren_7_hari'] as List).length, equals(7));
      expect((insight['distribusi_pembayaran'] as List).isNotEmpty, isTrue);
    });

    test('Near-expired di /ringkasan menghitung batch nyata (bukan hardcoded 0)', () async {
      final brgList = ((await dio.get('/barang')).data['data'] as List).cast<Map<String, dynamic>>();
      final brgId = brgList.first['id'] as int;
      final tglDekat = DateTime.now().add(const Duration(days: 20)).toIso8601String().substring(0, 10);
      await db.customInsert(
        "INSERT INTO batch_barang (uuid, apotek_id, barang_id, nomor_batch, tanggal_kedaluwarsa, stok, harga_beli) VALUES ('uuid-test-ne', 1, ?, ?, ?, 10, 5000)",
        variables: [
          Variable.withInt(brgId),
          Variable.withString('ED-DEKAT-TEST'),
          Variable.withString(tglDekat),
        ],
      );

      final ringkasan = (await dio.get('/ringkasan')).data['data'] as Map<String, dynamic>;
      expect((ringkasan['near_expired_batch'] as num).toInt(), greaterThan(0));
    });

    test('Seluruh endpoint GET Mode Lokal terdaftar & mengembalikan 200', () async {
      final now = DateTime.now();
      final periode = '${now.year}-${now.month.toString().padLeft(2, '0')}';
      final endpoints = [
        '/ringkasan',
        '/barang',
        '/pemasok',
        '/batch/fefo',
        '/near-expired',
        '/laporan/defekta',
        '/laporan/omzet?periode=$periode',
        '/laporan/margin-kategori?periode=$periode',
        '/laporan/fast-slow?periode=$periode',
        '/laporan/golongan-khusus?periode=$periode&format=json',
        '/laporan-keuangan/neraca-saldo?periode=$periode',
        '/laporan-keuangan/laba-rugi?periode=$periode',
        '/laporan-keuangan/buku-besar-akun?akun_kode=1110',
        '/penjualan',
        '/penerimaan',
        '/opname',
        '/pengajuan-pengurangan',
        '/resep-terverifikasi',
        '/ai/insight',
        '/pengaturan',
        '/pengguna',
        '/notifikasi',
        '/jejak-audit',
        '/periode',
        '/surat-pesanan',
        '/utang-pemasok',
        '/aset-tetap',
        '/pantau/apotek',
        '/laporan-bulanan',
      ];

      for (final ep in endpoints) {
        final res = await dio.get(ep);
        expect(res.statusCode, equals(200), reason: 'Endpoint $ep gagal');
        expect(res.data.toString().contains('Endpoint lokal belum tersedia'), isFalse,
            reason: 'Endpoint $ep jatuh ke fallback 404');
      }
    });
  });
}
