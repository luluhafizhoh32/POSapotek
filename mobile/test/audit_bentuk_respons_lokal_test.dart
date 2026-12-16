import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pharmapos_mobile/data/lokal/adapter_lokal_pos.dart';
import 'package:pharmapos_mobile/data/lokal/mesin_lokal_db.dart';

/// Audit menyeluruh bentuk respons Mode Lokal vs kontrak Backend
/// untuk seluruh endpoint utama yang dipakai layar aplikasi.
void main() {
  late MesinLokalDb db;
  late Dio dio;
  late Options optOwner;

  setUp(() async {
    db = MesinLokalDb.memori();
    await db.periksaDanLengkapiSkema();
    await db.setupApotekLokal(
      namaApotek: 'Apotek Audit Kontrak',
      ownerUsername: 'pemilik1',
      ownerNama: 'Pemilik Audit',
      ownerSandi: 'Pemilik123!',
      isiDataDemo: false,
    );
    dio = Dio(BaseOptions(
      baseUrl: 'http://lokal.pharmapos/api/v1',
      validateStatus: (_) => true,
    ));
    dio.httpClientAdapter = AdapterLokalPos(db);
    final res = await dio.post('/auth/masuk', data: {
      'username': 'pemilik1',
      'kata_sandi': 'Pemilik123!',
    });
    final token = res.data['data']['token_akses'] as String;
    optOwner = Options(headers: {'Authorization': 'Bearer $token'});
  });

  tearDown(() async => db.close());

  test('Bagian E: Kontrak bentuk respons semua endpoint layar di AdapterLokalPos cocok dengan Backend', () async {
    Future<dynamic> cekGet(String path, {Map<String, dynamic>? query}) async {
      final r = await dio.get(path, queryParameters: query, options: optOwner);
      expect(r.statusCode, 200, reason: 'GET $path gagal (${r.statusCode}): ${r.data}');
      expect(r.data, isA<Map>(), reason: 'GET $path harus mengembalikan JSON object');
      expect((r.data as Map).containsKey('data'), isTrue, reason: 'GET $path wajib punya kunci data');
      return r.data['data'];
    }

    // 1. Auth & Pengaturan & Pengguna
    final saya = await cekGet('/auth/saya');
    expect(saya, isA<Map>());
    expect((saya as Map).keys, containsAll(['id', 'username', 'peran', 'apotek']));

    final pengaturan = await cekGet('/pengaturan');
    expect(pengaturan, isA<Map>());
    expect((pengaturan as Map).keys, containsAll(['apotek', 'status_pkp', 'wajib_pindai_batch']));

    expect(await cekGet('/pengguna'), isA<List>());

    // 2. Barang, Pemasok, Stok, FEFO, Kartu Stok, Near-Expired, Defekta
    final brgBaru = await dio.post('/barang',
        data: {
          'nama': 'Paracetamol Uji',
          'kategori': 'generik',
          'golongan': 'bebas',
          'satuan': 'strip',
          'harga_jual': 5000,
          'stok_minimum': 10,
        },
        options: optOwner);
    final brgId = brgBaru.data['data']['id'] as int;
    expect(await cekGet('/barang'), isA<List>());
    expect(await cekGet('/pemasok'), isA<List>());
    expect(await cekGet('/batch/fefo'), isA<Map>());
    expect(await cekGet('/near-expired'), isA<Map>());
    expect(await cekGet('/laporan/defekta'), isA<List>());
    final ks = await cekGet('/kartu-stok', query: {'barang_id': brgId});
    expect(ks, isA<Map>());
    final intStok = await cekGet('/stok/integritas');
    expect(intStok, isA<Map>());

    // 3. Penjualan, Penerimaan, Opname, Pengajuan, Resep, SP
    expect(await cekGet('/penjualan'), isA<List>());
    expect(await cekGet('/penerimaan'), isA<List>());
    expect(await cekGet('/opname'), isA<List>());
    expect(await cekGet('/pengajuan-pengurangan'), isA<List>());
    expect(await cekGet('/resep-terverifikasi'), isA<List>());
    expect(await cekGet('/surat-pesanan'), isA<List>());

    // 4. Utang Usaha (BUG YANG DIPERBAIKI: wajib Map {total_sisa_utang, daftar})
    final utang = await cekGet('/utang-pemasok');
    expect(utang, isA<Map>());
    expect((utang as Map).keys, containsAll(['total_sisa_utang', 'daftar']));
    expect(utang['daftar'], isA<List>());

    // 5. Ringkasan, Laporan, Keuangan, Pajak, AI Insight, Pengeluaran Lain
    final ring = await cekGet('/ringkasan');
    expect(ring, isA<Map>());
    expect((ring as Map).keys, containsAll(['omzet_hari_ini', 'jumlah_transaksi_hari_ini', 'pengajuan_menunggu']));

    expect(await cekGet('/laporan/omzet'), isA<Map>());
    expect(await cekGet('/laporan/margin-kategori'), isA<List>());
    expect(await cekGet('/laporan/fast-slow'), isA<Map>());
    expect(await cekGet('/laporan/kepatuhan-fefo'), isA<Map>());
    expect(await cekGet('/laporan-keuangan/neraca-saldo'), isA<Map>());
    expect(await cekGet('/laporan-keuangan/laba-rugi'), isA<Map>());
    expect(await cekGet('/laporan-keuangan/buku-besar-akun', query: {'akun_kode': '1110'}), isA<Map>());
    expect(await cekGet('/laporan-pajak'), isA<Map>());
    final tp = await cekGet('/tarif-pajak');
    expect(tp, isA<Map>());
    expect((tp as Map).keys, containsAll(['aktif_ppn', 'aktif_pph_final', 'riwayat']));
    expect(await cekGet('/ai/insight'), isA<Map>());
    expect(await cekGet('/pengeluaran-lain'), isA<List>());
    expect(await cekGet('/aset-tetap'), isA<List>());
    expect(await cekGet('/anggaran'), isA<List>());
    expect(await cekGet('/periode'), isA<List>());
    expect(await cekGet('/notifikasi'), isA<List>());
    expect(await cekGet('/jejak-audit'), isA<List>());
  });
}
