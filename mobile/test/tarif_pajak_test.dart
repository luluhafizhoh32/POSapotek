import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show Variable, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pharmapos_mobile/data/logika/pajak_logika.dart';
import 'package:pharmapos_mobile/data/lokal/adapter_lokal_pos.dart';
import 'package:pharmapos_mobile/data/lokal/mesin_lokal_db.dart';

void main() {
  late MesinLokalDb db;
  late DateTime jamSimulasi;
  late Dio dio;
  late String tokenOwner;
  late String tokenKasir;
  late int barangId;

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    jamSimulasi = DateTime(2026, 3, 15, 10, 0);
    db = MesinLokalDb(NativeDatabase.memory());
    final apotekId = await db.setupApotekLokal(
      namaApotek: 'Apotek Uji Tarif Pajak',
      ownerUsername: 'owner1',
      ownerNama: 'Pemilik Uji',
      ownerSandi: 'Owner12345',
      isiDataDemo: false,
    );
    await db.pastikanAkunDemoTersedia(apotekId);

    // Tambah 1 barang & batch untuk transaksi penjualan
    barangId = await db.customInsert(
      '''INSERT INTO barang (uuid, apotek_id, kode, barcode, nama, kategori, golongan, satuan, harga_jual, stok_minimum, aktif)
         VALUES ('b-tarif-1', ?, 'OBT-T1', '899000111222', 'Paracetamol 500mg', 'generik', 'bebas', 'strip', 100000, 5, 1)''',
      variables: [Variable.withInt(apotekId)],
    );
    await db.customInsert(
      '''INSERT INTO batch_barang (uuid, apotek_id, barang_id, nomor_batch, tanggal_kedaluwarsa, harga_beli, stok)
         VALUES ('bt-tarif-1', ?, ?, 'B-T01', '2028-12-31', 60000, 100)''',
      variables: [Variable.withInt(apotekId), Variable.withInt(barangId)],
    );

    dio = Dio(BaseOptions(baseUrl: 'http://lokal.pharmapos/api/v1'));
    dio.httpClientAdapter = AdapterLokalPos(db, jam: () => jamSimulasi);

    final loginOwner = await dio.post(
      '/auth/masuk',
      data: {'username': 'owner1', 'kata_sandi': 'Owner12345'},
    );
    tokenOwner = loginOwner.data['data']['token_akses'] as String;

    final loginKasir = await dio.post(
      '/auth/masuk',
      data: {'username': 'kasir1', 'kata_sandi': 'Demo12345'},
    );
    tokenKasir = loginKasir.data['data']['token_akses'] as String;

    // Aktifkan PKP (harga belum termasuk PPN agar angka mudah diverifikasi eksak)
    await dio.put(
      '/pengaturan',
      data: {
        'status_pkp': true,
        'npwp': '9999000012340000',
        'nama_pkp': 'PT Apotek Uji Tarif',
        'harga_termasuk_ppn': false,
      },
      options: Options(headers: {'Authorization': 'Bearer $tokenOwner'}),
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('Perubahan tarif PPN tengah tahun (11/12 -> 12% penuh): transaksi baru ikut tarif baru, struk lama tetap utuh', () async {
    // 1. Transaksi Maret 2026: pakai tarif bawaan 12% x 11/12 = 11% (PPN Rp 11.000)
    final resTrx1 = await dio.post(
      '/penjualan',
      data: {
        'kunci_idempoten': 'kunci-trx-mar',
        'cara_bayar': 'tunai',
        'uang_diterima': 120000,
        'baris': [
          {'barang_id': barangId, 'jumlah': 1}
        ],
      },
      options: Options(headers: {'Authorization': 'Bearer $tokenKasir'}),
    );
    expect(resTrx1.statusCode, 201);
    final idLama = (resTrx1.data['data']['id'] as num).toInt();

    final strukLamaSebelum = await dio.get(
      '/penjualan/$idLama/struk',
      options: Options(headers: {'Authorization': 'Bearer $tokenKasir'}),
    );
    expect(strukLamaSebelum.data['data']['ppn_nominal'], 11000);
    expect(strukLamaSebelum.data['data']['apotek']['dpp_pembilang'], 11);
    expect(strukLamaSebelum.data['data']['apotek']['dpp_penyebut'], 12);
    expect(strukLamaSebelum.data['data']['apotek']['dasar_hukum_ppn'], 'PMK 131/2024');

    // 2. Owner tambah tarif PPN baru: 12% DPP penuh (1/1) berlaku mulai 2026-07-01
    final resTarif = await dio.post(
      '/tarif-pajak',
      data: {
        'jenis': 'ppn',
        'tarif_persen': 12,
        'dpp_pembilang': 1,
        'dpp_penyebut': 1,
        'berlaku_mulai': '2026-07-01',
        'dasar_hukum': 'UU HPP Penuh 2026',
      },
      options: Options(headers: {'Authorization': 'Bearer $tokenOwner'}),
    );
    expect(resTarif.statusCode, 201);

    // 3. Maju ke 15 Juli 2026 -> transaksi baru pakai tarif baru (12% penuh = Rp 12.000)
    jamSimulasi = DateTime(2026, 7, 15, 11, 0);
    final resTrx2 = await dio.post(
      '/penjualan',
      data: {
        'kunci_idempoten': 'kunci-trx-jul',
        'cara_bayar': 'tunai',
        'uang_diterima': 120000,
        'baris': [
          {'barang_id': barangId, 'jumlah': 1}
        ],
      },
      options: Options(headers: {'Authorization': 'Bearer $tokenKasir'}),
    );
    expect(resTrx2.statusCode, 201);
    final idBaru = (resTrx2.data['data']['id'] as num).toInt();

    final strukBaru = await dio.get(
      '/penjualan/$idBaru/struk',
      options: Options(headers: {'Authorization': 'Bearer $tokenKasir'}),
    );
    expect(strukBaru.data['data']['ppn_nominal'], 12000);
    expect(strukBaru.data['data']['apotek']['dpp_pembilang'], 1);
    expect(strukBaru.data['data']['apotek']['dpp_penyebut'], 1);
    expect(strukBaru.data['data']['apotek']['dasar_hukum_ppn'], 'UU HPP Penuh 2026');

    // 4. Struk lama (Maret) TIDAK berubah sedikit pun!
    final strukLamaSesudah = await dio.get(
      '/penjualan/$idLama/struk',
      options: Options(headers: {'Authorization': 'Bearer $tokenKasir'}),
    );
    expect(strukLamaSesudah.data['data']['ppn_nominal'], 11000);
    expect(strukLamaSesudah.data['data']['apotek']['dpp_pembilang'], 11);
    expect(strukLamaSesudah.data['data']['apotek']['dpp_penyebut'], 12);
    expect(strukLamaSesudah.data['data']['apotek']['dasar_hukum_ppn'], 'PMK 131/2024');
  });

  test('Perubahan tarif PPh Final tengah tahun & laporan pajak periode berbeda memakai tarif masing-masing', () async {
    // Tambah tarif PPh baru 0,75% berlaku mulai 2026-07-01
    final resPph = await dio.post(
      '/tarif-pajak',
      data: {
        'jenis': 'pph_final',
        'tarif_persen': 0.75,
        'batas_bebas_tahunan_op': 500000000,
        'batas_omzet_umkm': 4800000000,
        'berlaku_mulai': '2026-07-01',
        'dasar_hukum': 'PP Perubahan 2026',
      },
      options: Options(headers: {'Authorization': 'Bearer $tokenOwner'}),
    );
    expect(resPph.statusCode, 201);

    final lapMar = await dio.get(
      '/laporan-pajak',
      queryParameters: {'periode': '2026-03'},
      options: Options(headers: {'Authorization': 'Bearer $tokenOwner'}),
    );
    expect(lapMar.data['data']['pph_final']['tarif_persen'], 0.5);
    expect(lapMar.data['data']['dasar_hukum_pph'], contains('PP 20/2026'));

    final lapJul = await dio.get(
      '/laporan-pajak',
      queryParameters: {'periode': '2026-07'},
      options: Options(headers: {'Authorization': 'Bearer $tokenOwner'}),
    );
    expect(lapJul.data['data']['pph_final']['tarif_persen'], 0.75);
    expect(lapJul.data['data']['dasar_hukum_pph'], contains('PP Perubahan 2026'));
  });

  test('Periode yang sudah ditutup menolak penambahan tarif baru & tarif lampau tidak bisa dihapus', () async {
    // Tutup periode 2026-02
    await dio.post(
      '/tutup-periode',
      data: {'periode': '2026-02'},
      options: Options(headers: {'Authorization': 'Bearer $tokenOwner'}),
    );

    // Tambah tarif untuk 2026-02-15 harus ditolak 409 PERIODE_DITUTUP
    await expectLater(
      dio.post(
        '/tarif-pajak',
        data: {
          'jenis': 'ppn',
          'tarif_persen': 11,
          'dpp_pembilang': 1,
          'dpp_penyebut': 1,
          'berlaku_mulai': '2026-02-15',
          'dasar_hukum': 'Uji Ditutup',
        },
        options: Options(headers: {'Authorization': 'Bearer $tokenOwner'}),
      ),
      throwsA(
        isA<DioException>().having((e) => e.response?.statusCode, 'statusCode', 409),
      ),
    );

    // Tarif bawaan yang sudah berlaku tidak boleh dihapus
    final daftar = await dio.get(
      '/tarif-pajak',
      options: Options(headers: {'Authorization': 'Bearer $tokenOwner'}),
    );
    final riwayat = (daftar.data['data']['riwayat'] as List).cast<Map<String, dynamic>>();
    final tarifLama = riwayat.firstWhere((r) => r['bisa_diubah'] == false);
    await expectLater(
      dio.delete(
        '/tarif-pajak/${tarifLama['id']}',
        options: Options(headers: {'Authorization': 'Bearer $tokenOwner'}),
      ),
      throwsA(
        isA<DioException>().having((e) => e.response?.statusCode, 'statusCode', 400),
      ),
    );

    // Tarif masa depan bisa diubah dan dihapus
    final resMasaDepan = await dio.post(
      '/tarif-pajak',
      data: {
        'jenis': 'ppn',
        'tarif_persen': 10,
        'dpp_pembilang': 1,
        'dpp_penyebut': 1,
        'berlaku_mulai': '2026-09-01',
        'dasar_hukum': 'Rencana Baru',
      },
      options: Options(headers: {'Authorization': 'Bearer $tokenOwner'}),
    );
    final idMasaDepan = (resMasaDepan.data['data']['id'] as num).toInt();

    final resUbah = await dio.put(
      '/tarif-pajak/$idMasaDepan',
      data: {
        'jenis': 'ppn',
        'tarif_persen': 10.5,
        'dpp_pembilang': 1,
        'dpp_penyebut': 1,
        'berlaku_mulai': '2026-09-01',
        'dasar_hukum': 'Rencana Revisi',
      },
      options: Options(headers: {'Authorization': 'Bearer $tokenOwner'}),
    );
    expect(resUbah.statusCode, 200);

    final resHapus = await dio.delete(
      '/tarif-pajak/$idMasaDepan',
      options: Options(headers: {'Authorization': 'Bearer $tokenOwner'}),
    );
    expect(resHapus.statusCode, 200);
  });

  test('Peringatan batas omzet UMKM 80% dan 100% terdeteksi akurat', () {
    final aman = hitungPphFinalBulanan(
      aktif: true,
      bentukUsaha: 'pt_perorangan',
      omzetBulanIni: 100000000,
      omzetKumulatifSebelumBulanIni: 2000000000,
      batasOmzetUmkm: 4800000000,
    );
    expect(aman.peringatanBatasUmkm, 'aman');

    final mendekati = hitungPphFinalBulanan(
      aktif: true,
      bentukUsaha: 'pt_perorangan',
      omzetBulanIni: 100000000,
      omzetKumulatifSebelumBulanIni: 3800000000, // total 3,9 M = 81.25%
      batasOmzetUmkm: 4800000000,
    );
    expect(mendekati.peringatanBatasUmkm, 'mendekati_80');

    final lewat = hitungPphFinalBulanan(
      aktif: true,
      bentukUsaha: 'pt_perorangan',
      omzetBulanIni: 200000000,
      omzetKumulatifSebelumBulanIni: 4700000000, // total 4,9 M >= 4,8 M
      batasOmzetUmkm: 4800000000,
    );
    expect(lewat.peringatanBatasUmkm, 'melewati_100');
  });
}
