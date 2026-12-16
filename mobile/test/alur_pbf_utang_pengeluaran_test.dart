import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pharmapos_mobile/data/lokal/adapter_lokal_pos.dart';
import 'package:pharmapos_mobile/data/lokal/mesin_lokal_db.dart';

void main() {
  late MesinLokalDb db;
  late Dio dio;
  late String tokOwner;
  late String tokApa;

  Future<String> masuk(String username, String sandi) async {
    final res = await dio.post('/auth/masuk', data: {
      'username': username,
      'kata_sandi': sandi,
    });
    return res.data['data']['token_akses'] as String;
  }

  setUp(() async {
    db = MesinLokalDb.memori();
    await db.periksaDanLengkapiSkema();
    await db.setupApotekLokal(
      namaApotek: 'Apotek Uji PBF',
      ownerUsername: 'pemilik1',
      ownerNama: 'Pemilik Uji',
      ownerSandi: 'Pemilik123!',
      isiDataDemo: false,
    );
    dio = Dio(BaseOptions(
      baseUrl: 'http://lokal.pharmapos/api/v1',
      validateStatus: (_) => true,
    ));
    dio.httpClientAdapter = AdapterLokalPos(db);
    tokOwner = await masuk('pemilik1', 'Pemilik123!');
    await dio.post('/pengguna',
        data: {
          'username': 'apoteker1',
          'nama_lengkap': 'apt. Rina',
          'peran': 'apa',
          'kata_sandi_awal': 'Apoteker123!',
        },
        options: Options(headers: {'Authorization': 'Bearer $tokOwner'}));
    tokApa = await masuk('apoteker1', 'Apoteker123!');
  });

  tearDown(() async => db.close());

  test('Bagian C, D, E: SP -> TTD -> Bagikan -> Penerimaan Tempo/Tunai/Transfer -> Utang Usaha Map + Bayar + Pengeluaran Lain', () async {
    final optOwner = Options(headers: {'Authorization': 'Bearer $tokOwner'});
    final optApa = Options(headers: {'Authorization': 'Bearer $tokApa'});

    // Buat pemasok & barang
    final pmk = await dio.post('/pemasok',
        data: {'kode': 'PBF01', 'nama': 'PT Kimia Farma Trading'},
        options: optOwner);
    final pemasokId = pmk.data['data']['id'] as int;

    final brg = await dio.post('/barang',
        data: {
          'nama': 'Paracetamol 500 mg',
          'kategori': 'generik',
          'golongan': 'bebas',
          'satuan': 'strip',
          'harga_jual': 5000,
          'stok_minimum': 20,
        },
        options: optOwner);
    final barangId = brg.data['data']['id'] as int;

    // 1. Buat Surat Pesanan
    final spRes = await dio.post('/surat-pesanan',
        data: {
          'pemasok_id': pemasokId,
          'golongan': 'umum',
          'baris': [
            {'barang_id': barangId, 'jumlah': 20},
          ],
        },
        options: optOwner);
    expect(spRes.statusCode, 201);
    final spId = spRes.data['data']['id'] as int;

    // 2. Apoteker tandatangani -> status 'ditandatangani'
    final ttdRes = await dio.post('/surat-pesanan/$spId/tandatangani', options: optApa);
    expect(ttdRes.statusCode, 200);
    expect(ttdRes.data['data']['status'], 'ditandatangani');

    // 3. Bagikan ke PBF -> status 'dikirim'
    final bagRes = await dio.post('/surat-pesanan/$spId/bagikan', options: optOwner);
    expect(bagRes.statusCode, 200);
    expect(bagRes.data['data']['status'], 'dikirim');

    // 4. Penerimaan SEBAGIAN dari SP (10 dari 20) dengan cara_bayar = TEMPO
    final penTempo = await dio.post('/penerimaan',
        data: {
          'pemasok_id': pemasokId,
          'surat_pesanan_id': spId,
          'nomor_faktur': 'FKT-TEMPO-01',
          'tanggal_faktur': '2026-12-16',
          'cara_bayar': 'tempo',
          'jatuh_tempo': '2027-01-15',
          'baris': [
            {
              'barang_id': barangId,
              'nomor_batch': 'B2601',
              'tanggal_kedaluwarsa': '2028-12-31',
              'jumlah': 10,
              'harga_beli': 3000,
            }
          ],
        },
        options: optOwner);
    expect(penTempo.statusCode, 201);
    expect(penTempo.data['data']['cara_bayar'], 'tempo');

    // Cek status SP menjadi diterima_sebagian
    final spList1 = await dio.get('/surat-pesanan', options: optOwner);
    expect(spList1.data['data'][0]['status'], 'diterima_sebagian');

    // 5. Penerimaan TUNAI (tidak menambah utang!)
    final penTunai = await dio.post('/penerimaan',
        data: {
          'pemasok_id': pemasokId,
          'surat_pesanan_id': spId,
          'nomor_faktur': 'FKT-TUNAI-02',
          'tanggal_faktur': '2026-12-16',
          'cara_bayar': 'tunai',
          'baris': [
            {
              'barang_id': barangId,
              'nomor_batch': 'B2602',
              'tanggal_kedaluwarsa': '2028-12-31',
              'jumlah': 10,
              'harga_beli': 3000,
            }
          ],
        },
        options: optOwner);
    expect(penTunai.statusCode, 201);
    expect(penTunai.data['data']['cara_bayar'], 'tunai');

    // Status SP sekarang selesai!
    final spList2 = await dio.get('/surat-pesanan', options: optOwner);
    expect(spList2.data['data'][0]['status'], 'selesai');

    // 6. Cek GET /utang-pemasok mengembalikan Map { total_sisa_utang, daftar } (Bagian E)
    final utangRes = await dio.get('/utang-pemasok', options: optOwner);
    expect(utangRes.statusCode, 200);
    expect(utangRes.data['data'], isA<Map<String, dynamic>>());
    final utangMap = utangRes.data['data'] as Map<String, dynamic>;
    final daftarUtang = utangMap['daftar'] as List;
    expect(daftarUtang.length, 1); // Hanya yang TEMPO, bukan yang TUNAI!
    final u0 = daftarUtang.first as Map<String, dynamic>;
    final sisaUtang = u0['sisa'] as int;
    expect(sisaUtang, greaterThan(0));
    expect(utangMap['total_sisa_utang'], sisaUtang);

    // 7. Bayar melebihi sisa -> DITOLAK 400
    final bayarLebih = await dio.post('/utang-pemasok/${u0['id']}/bayar',
        data: {'jumlah': sisaUtang + 1000, 'akun_bayar_kode': '1120'},
        options: optOwner);
    expect(bayarLebih.statusCode, 400);

    // 8. Bayar lunas -> status 'lunas', sisa 0
    final bayarOk = await dio.post('/utang-pemasok/${u0['id']}/bayar',
        data: {'jumlah': sisaUtang, 'akun_bayar_kode': '1120'},
        options: optOwner);
    expect(bayarOk.statusCode, 200);
    expect(bayarOk.data['data']['status'], 'lunas');
    expect(bayarOk.data['data']['sisa'], 0);

    // 9. Catat Pengeluaran Lain (plastik/ATK) -> 201 & masuk riwayat (Bagian D.2)
    final plRes = await dio.post('/pengeluaran-lain',
        data: {
          'tanggal': '2026-12-16',
          'kategori_akun_kode': '5240',
          'jumlah': 45000,
          'akun_bayar_kode': '1110',
          'keterangan': 'Beli kantong plastik klip & kertas struk',
        },
        options: optOwner);
    expect(plRes.statusCode, 201);
    final plList = await dio.get('/pengeluaran-lain', options: optOwner);
    expect(plList.statusCode, 200);
    expect((plList.data['data'] as List).length, 1);
  });
}
