import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pharmapos_mobile/data/lokal/adapter_lokal_pos.dart';
import 'package:pharmapos_mobile/data/lokal/mesin_lokal_db.dart';

void main() {
  late MesinLokalDb db;
  late Dio dio;

  Future<String> masuk(String username, String sandi) async {
    final res = await dio.post('/auth/masuk', data: {
      'username': username,
      'kata_sandi': sandi,
    });
    return (res.data['data'] as Map<String, dynamic>)['token_akses'] as String;
  }

  setUp(() async {
    db = MesinLokalDb.memori();
    await db.periksaDanLengkapiSkema();
    await db.setupApotekLokal(
      namaApotek: 'Apotek Uji Resep',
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
    final tokOwner = await masuk('pemilik1', 'Pemilik123!');
    await dio.post('/pengguna',
        data: {
          'username': 'kasir1',
          'nama_lengkap': 'Siti Kasir',
          'peran': 'kasir',
          'kata_sandi_awal': 'Kasir123!',
        },
        options: Options(headers: {'Authorization': 'Bearer $tokOwner'}));
    await dio.post('/pengguna',
        data: {
          'username': 'apoteker1',
          'nama_lengkap': 'apt. Rina',
          'peran': 'apa',
          'kata_sandi_awal': 'Apoteker123!',
        },
        options: Options(headers: {'Authorization': 'Bearer $tokOwner'}));
    await dio.post('/barang',
        data: {
          'kode': 'AMX-500',
          'nama': 'Amoxicillin 500 mg',
          'kategori': 'generik',
          'golongan': 'keras',
          'satuan': 'strip',
          'harga_jual': 12000,
          'stok_minimum': 5,
          'stok_awal': {
            'nomor_batch': 'AMX26A',
            'tanggal_kedaluwarsa': '2028-12-31',
            'jumlah': 20,
            'harga_beli': 8500,
          },
        },
        options: Options(headers: {'Authorization': 'Bearer $tokOwner'}));
  });

  tearDown(() async {
    await db.close();
  });

  test('Bagian A: Kasir dilarang menjual Amoxicillin tanpa resep terverifikasi Apoteker, dan alur Terima -> Verifikasi -> Tebus berhasil', () async {
    final tokenKasir = await masuk('kasir1', 'Kasir123!');
    final tokenApa = await masuk('apoteker1', 'Apoteker123!');

    // Cari Amoxicillin (obat keras)
    final brgRes = await dio.get(
      '/barang',
      queryParameters: {'q': 'Amoxicillin'},
      options: Options(headers: {'Authorization': 'Bearer $tokenKasir'}),
    );
    final daftar = (brgRes.data['data'] as List).cast<Map<String, dynamic>>();
    expect(daftar, isNotEmpty);
    final amox = daftar.first;
    final amoxId = (amox['id'] as num).toInt();

    // 1. Kasir mencoba menjual Amoxicillin tanpa resep_terverifikasi_id -> HARUS DITOLAK 422
    final gagalTanpaResep = await dio.post(
      '/penjualan',
      data: {
        'baris': [
          {'barang_id': amoxId, 'jumlah': 1},
        ],
        'cara_bayar': 'tunai',
        'uang_diterima': 50000,
      },
      options: Options(headers: {'Authorization': 'Bearer $tokenKasir'}),
    );
    expect(gagalTanpaResep.statusCode, 422);
    expect(gagalTanpaResep.data['galat']['kode'], 'RESEP_BELUM_DIVERIFIKASI');
    expect(
      gagalTanpaResep.data['galat']['pesan'],
      'Obat keras hanya bisa dijual dari resep yang sudah diverifikasi Apoteker.',
    );

    // 2. Kasir menerima resep kertas (unggah foto resep + kirim ke Apoteker)
    final pngMinimal = Uint8List.fromList([
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
      0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
    ]);
    final upRes = await dio.post(
      '/lampiran',
      data: FormData.fromMap({
        'jenis': 'resep',
        'berkas': MultipartFile.fromBytes(pngMinimal, filename: 'resep_ibu_sari.png'),
      }),
      options: Options(headers: {'Authorization': 'Bearer $tokenKasir'}),
    );
    expect(upRes.statusCode, 201);
    final lampiranId = upRes.data['data']['id'] as String;

    final terimaRes = await dio.post(
      '/resep-terverifikasi/terima',
      data: {
        'nama_pasien': 'Ibu Sari',
        'telepon_pasien': '081234567890',
        'lampiran_id': lampiranId,
        'catatan_kasir': 'Pasien menunggu di kursi depan',
      },
      options: Options(headers: {'Authorization': 'Bearer $tokenKasir'}),
    );
    expect(terimaRes.statusCode, 201);
    expect(terimaRes.data['data']['status'], 'menunggu_verifikasi');
    final resepMasukId = (terimaRes.data['data']['id'] as num).toInt();

    // 3. Apoteker melihat Resep Masuk dan memverifikasi
    final masukList = await dio.get(
      '/resep-terverifikasi',
      queryParameters: {'status': 'menunggu_verifikasi'},
      options: Options(headers: {'Authorization': 'Bearer $tokenApa'}),
    );
    expect(masukList.statusCode, 200);
    expect((masukList.data['data'] as List).any((r) => r['id'] == resepMasukId), isTrue);

    final verifRes = await dio.post(
      '/resep-terverifikasi',
      data: {
        'resep_masuk_id': resepMasukId,
        'nama_dokter': 'dr. Hendra Wijaya',
        'sip_dokter': '503/SIP/2026/001',
        'tanggal_resep': '2026-12-16',
        'nama_pasien': 'Ibu Sari',
        'daftar_obat': [
          {
            'barang_id': amoxId,
            'nama': amox['nama'],
            'dosis': '3x1 sesudah makan',
            'jumlah': '2 strip',
          },
        ],
        'peringatan_ai': [],
      },
      options: Options(headers: {'Authorization': 'Bearer $tokenApa'}),
    );
    expect(verifRes.statusCode, 201);
    expect(verifRes.data['data']['status'], 'siap_ditebus');

    // 4. Kasir mencoba menebus jumlah MELEBIHI resep (3 > 2) -> HARUS DITOLAK
    final gagalLebih = await dio.post(
      '/penjualan',
      data: {
        'baris': [
          {'barang_id': amoxId, 'jumlah': 3},
        ],
        'cara_bayar': 'tunai',
        'uang_diterima': 100000,
        'resep_terverifikasi_id': resepMasukId,
      },
      options: Options(headers: {'Authorization': 'Bearer $tokenKasir'}),
    );
    expect(gagalLebih.statusCode, 422);
    expect(gagalLebih.data['galat']['kode'], 'RESEP_BELUM_DIVERIFIKASI');

    // 5. Kasir menebus sesuai resep (jumlah 2) -> BERHASIL
    final okRes = await dio.post(
      '/penjualan',
      data: {
        'baris': [
          {'barang_id': amoxId, 'jumlah': 2},
        ],
        'cara_bayar': 'tunai',
        'uang_diterima': 100000,
        'resep_terverifikasi_id': resepMasukId,
      },
      options: Options(headers: {'Authorization': 'Bearer $tokenKasir'}),
    );
    expect(okRes.statusCode, 201);

    // 6. Mencoba memakai ulang resep yang sudah ditebus -> DITOLAK
    final gagalUlang = await dio.post(
      '/penjualan',
      data: {
        'baris': [
          {'barang_id': amoxId, 'jumlah': 1},
        ],
        'cara_bayar': 'tunai',
        'uang_diterima': 50000,
        'resep_terverifikasi_id': resepMasukId,
      },
      options: Options(headers: {'Authorization': 'Bearer $tokenKasir'}),
    );
    expect(gagalUlang.statusCode, 422);
    expect(gagalUlang.data['galat']['kode'], 'RESEP_BELUM_DIVERIFIKASI');
  });

  test('KF-125: Resep 5 strip ditebus bertahap (jual 2 -> sisa 3 siap_ditebus, jual 4 ditolak, jual 3 -> ditebus)', () async {
    final tokenKasir = await masuk('kasir1', 'Kasir123!');
    final tokenApa = await masuk('apoteker1', 'Apoteker123!');

    final brgRes = await dio.get(
      '/barang',
      queryParameters: {'q': 'Amoxicillin'},
      options: Options(headers: {'Authorization': 'Bearer $tokenKasir'}),
    );
    final amox = (brgRes.data['data'] as List).cast<Map<String, dynamic>>().first;
    final amoxId = (amox['id'] as num).toInt();

    // Apoteker verifikasi resep 5 strip Amoxicillin
    final verifRes = await dio.post(
      '/resep-terverifikasi',
      data: {
        'nama_dokter': 'dr. Lestari',
        'sip_dokter': '503/SIP/2026/009',
        'tanggal_resep': '2026-12-25',
        'nama_pasien': 'Bapak Budi',
        'daftar_obat': [
          {
            'barang_id': amoxId,
            'nama': amox['nama'],
            'dosis': '3x1 sesudah makan',
            'jumlah': '5 strip',
          },
        ],
        'peringatan_ai': [],
      },
      options: Options(headers: {'Authorization': 'Bearer $tokenApa'}),
    );
    expect(verifRes.statusCode, 201);
    final resepId = (verifRes.data['data']['id'] as num).toInt();

    Future<Map<String, dynamic>> ambilResep() async {
      final listRes = await dio.get(
        '/resep-terverifikasi',
        options: Options(headers: {'Authorization': 'Bearer $tokenApa'}),
      );
      expect(listRes.statusCode, 200);
      return (listRes.data['data'] as List)
          .cast<Map<String, dynamic>>()
          .firstWhere((r) => (r['id'] as num).toInt() == resepId);
    }

    // 1. Jual 2 strip -> berhasil, status tetap siap_ditebus dan sisa 3
    final jual2 = await dio.post(
      '/penjualan',
      data: {
        'baris': [
          {'barang_id': amoxId, 'jumlah': 2},
        ],
        'cara_bayar': 'tunai',
        'uang_diterima': 50000,
        'resep_terverifikasi_id': resepId,
      },
      options: Options(headers: {'Authorization': 'Bearer $tokenKasir'}),
    );
    expect(jual2.statusCode, 201);

    final setelah2 = await ambilResep();
    expect(setelah2['status'], 'siap_ditebus');
    final obatSetelah2 = (setelah2['daftar_obat'] as List).cast<Map<String, dynamic>>();
    expect((obatSetelah2.first['sisa'] as num).toInt(), 3);

    // 2. Menjual 4 strip (melebihi sisa 3) -> ditolak 422
    final jual4 = await dio.post(
      '/penjualan',
      data: {
        'baris': [
          {'barang_id': amoxId, 'jumlah': 4},
        ],
        'cara_bayar': 'tunai',
        'uang_diterima': 100000,
        'resep_terverifikasi_id': resepId,
      },
      options: Options(headers: {'Authorization': 'Bearer $tokenKasir'}),
    );
    expect(jual4.statusCode, 422);
    expect(jual4.data['galat']['kode'], 'RESEP_BELUM_DIVERIFIKASI');

    // 3. Menjual 3 strip (menghabiskan sisa) -> berhasil dan status menjadi ditebus
    final jual3 = await dio.post(
      '/penjualan',
      data: {
        'baris': [
          {'barang_id': amoxId, 'jumlah': 3},
        ],
        'cara_bayar': 'tunai',
        'uang_diterima': 100000,
        'resep_terverifikasi_id': resepId,
      },
      options: Options(headers: {'Authorization': 'Bearer $tokenKasir'}),
    );
    expect(jual3.statusCode, 201);

    final setelah3 = await ambilResep();
    expect(setelah3['status'], 'ditebus');
    final obatSetelah3 = (setelah3['daftar_obat'] as List).cast<Map<String, dynamic>>();
    expect((obatSetelah3.first['sisa'] as num).toInt(), 0);
  });
}
