import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pharmapos_mobile/data/logika/import_barang_csv.dart';
import 'package:pharmapos_mobile/data/lokal/adapter_lokal_pos.dart';
import 'package:pharmapos_mobile/data/lokal/mesin_lokal_db.dart';

void main() {
  late MesinLokalDb db;
  late Dio dio;
  late String token;

  setUp(() async {
    db = MesinLokalDb.memori();
    await db.periksaDanLengkapiSkema();
    await db.setupApotekLokal(
      namaApotek: 'Apotek Uji Kode',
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
    final res = await dio.post('/auth/masuk', data: {
      'username': 'pemilik1',
      'kata_sandi': 'Pemilik123!',
    });
    token = res.data['data']['token_akses'] as String;
  });

  tearDown(() async => db.close());

  test('Bagian B: Kode barang otomatis BRG-0001.. tanpa bentrok & CSV kode kosong valid', () async {
    final opt = Options(headers: {'Authorization': 'Bearer $token'});

    final r1 = await dio.post('/barang',
        data: {
          'nama': 'Vitamin C 500 mg',
          'kategori': 'generik',
          'golongan': 'bebas',
          'satuan': 'strip',
          'harga_jual': 15000,
          'stok_minimum': 10,
        },
        options: opt);
    expect(r1.statusCode, 201);
    expect(r1.data['data']['kode'], 'BRG-0001');

    // Nonaktifkan barang pertama lalu buat barang baru -> kode HARUS tetap naik (BRG-0002), tidak bentrok
    final id1 = r1.data['data']['id'];
    await dio.put('/barang/$id1', data: {'aktif': false}, options: opt);

    final r2 = await dio.post('/barang',
        data: {
          'nama': 'Antasida Doen',
          'kategori': 'generik',
          'golongan': 'bebas',
          'satuan': 'strip',
          'harga_jual': 6000,
          'stok_minimum': 5,
        },
        options: opt);
    expect(r2.statusCode, 201);
    expect(r2.data['data']['kode'], 'BRG-0002');

    // CSV tanpa kolom kode tetap valid dan payload tidak mengirim 'kode'
    const csv = 'nama,kode,barcode,kategori,golongan,satuan,harga_jual,harga_beli,stok_minimum,nomor_batch,tanggal_kedaluwarsa,jumlah_stok\n'
        'Paracetamol Sirup,,8991001000999,generik,bebas,botol,18000,12000,5,PCT26Z,2028-06-30,10\n';
    final baris = parseDanValidasiCsvBarang(csv);
    expect(baris.length, 1);
    expect(baris.first.valid, isTrue);
    final payload = baris.first.kePayloadBarang();
    expect(payload.containsKey('kode'), isFalse);

    final r3 = await dio.post('/barang', data: payload, options: opt);
    expect(r3.statusCode, 201);
    expect(r3.data['data']['kode'], 'BRG-0003');
  });
}
