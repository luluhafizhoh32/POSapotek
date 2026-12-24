import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:pharmapos_mobile/data/logika/sandi_lokal.dart';
import 'package:pharmapos_mobile/data/lokal/adapter_lokal_pos.dart';
import 'package:pharmapos_mobile/data/lokal/mesin_lokal_db.dart';

Dio _buatDioLokal(MesinLokalDb db, {String? token}) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'http://lokal.pharmapos/api/v1',
      headers: {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
      validateStatus: (_) => true,
    ),
  )..httpClientAdapter = AdapterLokalPos(db);
  return dio;
}

Future<String> _masuk(MesinLokalDb db, String username, String sandi) async {
  final dio = _buatDioLokal(db);
  final res = await dio.post('/auth/masuk', data: {
    'username': username,
    'kata_sandi': sandi,
  });
  expect(res.statusCode, 200, reason: 'Login $username gagal: ${res.data}');
  return res.data['data']['token_akses'] as String;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('1. Setup apotek lokal, login 4 peran (PBKDF2), dan penegakan RBAC', () async {
    final db = MesinLokalDb.memori();
    addTearDown(db.close);

    final aId = await db.setupApotekLokal(
      namaApotek: 'Apotek Uji Bengkalis',
      alamat: 'Jl. Ahmad Yani No. 1',
      ownerUsername: 'owner',
      ownerNama: 'Budi Pemilik',
      ownerSandi: 'Owner1234!',
      isiDataDemo: false,
    );
    await db.pastikanAkunDemoTersedia(aId);

    final tokenOwner = await _masuk(db, 'owner', 'Owner1234!');
    final tokenApa = await _masuk(db, 'apoteker1', 'Demo12345');
    final tokenGudang = await _masuk(db, 'gudang1', 'Demo12345');
    final tokenKasir = await _masuk(db, 'kasir1', 'Demo12345');

    // Verifikasi /auth/saya
    final sayaOwner = await _buatDioLokal(db, token: tokenOwner).get('/auth/saya');
    expect(sayaOwner.statusCode, 200);
    expect(sayaOwner.data['data']['peran'], 'pemilik');

    // Password salah ditolak
    final salah = await _buatDioLokal(db).post('/auth/masuk', data: {
      'username': 'kasir1',
      'kata_sandi': 'SalahBanget1!',
    });
    expect(salah.statusCode, 401);

    // RBAC: Kasir tidak boleh menambah barang
    final kasirBuatBarang = await _buatDioLokal(db, token: tokenKasir).post('/barang', data: {
      'kode': 'TEST1',
      'nama': 'Barang Terlarang',
      'satuan': 'strip',
      'harga_jual': 10000,
    });
    expect(kasirBuatBarang.statusCode, 403);

    // RBAC: Gudang boleh menambah barang, tapi tidak boleh buka /pengguna
    final gudangPengguna = await _buatDioLokal(db, token: tokenGudang).get('/pengguna');
    expect(gudangPengguna.statusCode, 403);

    // RBAC: Apoteker tidak boleh akses /pengguna
    final apaPengguna = await _buatDioLokal(db, token: tokenApa).get('/pengguna');
    expect(apaPengguna.statusCode, 403);
  });

  test('2. Skenario Kesetaraan: Penerimaan 2 batch -> Penjualan FEFO 15 strip -> Opname -2 -> Pengesahan APA -> Laba Rugi & Neraca Saldo', () async {
    final db = MesinLokalDb.memori();
    addTearDown(db.close);

    final aId = await db.setupApotekLokal(
      namaApotek: 'Apotek Kesetaraan',
      ownerUsername: 'owner',
      ownerNama: 'Owner Uji',
      ownerSandi: 'Owner1234!',
      isiDataDemo: false,
    );
    await db.pastikanAkunDemoTersedia(aId);

    final dioOwner = _buatDioLokal(db, token: await _masuk(db, 'owner', 'Owner1234!'));
    final dioGudang = _buatDioLokal(db, token: await _masuk(db, 'gudang1', 'Demo12345'));
    final dioKasir = _buatDioLokal(db, token: await _masuk(db, 'kasir1', 'Demo12345'));
    final dioApa = _buatDioLokal(db, token: await _masuk(db, 'apoteker1', 'Demo12345'));

    // Buat pemasok & barang baru khusus skenario kesetaraan
    final resPemasok = await dioGudang.post('/pemasok', data: {
      'kode': 'PBF-EQ',
      'nama': 'PT Distribusi Kesetaraan',
      'telepon': '081234567890',
      'status_pkp': false,
    });
    expect(resPemasok.statusCode, 201);
    final pemasokId = resPemasok.data['data']['id'] as int;

    final resBarang = await dioGudang.post('/barang', data: {
      'kode': 'EQ-PCT',
      'nama': 'Parasetamol Uji 500mg',
      'satuan': 'strip',
      'golongan': 'bebas',
      'harga_jual': 5000,
      'stok_minimum': 5,
    });
    expect(resBarang.statusCode, 201);
    final barangId = resBarang.data['data']['id'] as int;

    // 1. Terima 2 batch (A: 10 @ 2500 exp 2027-01-31, B: 20 @ 3000 exp 2027-06-30)
    final resTerima = await dioGudang.post('/penerimaan', data: {
      'pemasok_id': pemasokId,
      'nomor_faktur': 'FAK-EQ-001',
      'tanggal_faktur': '2026-12-10',
      'cara_bayar': 'tunai',
      'baris': [
        {
          'barang_id': barangId,
          'nomor_batch': 'EQ-A',
          'tanggal_kedaluwarsa': '2027-01-31',
          'jumlah': 10,
          'harga_beli': 2500,
        },
        {
          'barang_id': barangId,
          'nomor_batch': 'EQ-B',
          'tanggal_kedaluwarsa': '2027-06-30',
          'jumlah': 20,
          'harga_beli': 3000,
        },
      ],
    });
    expect(resTerima.statusCode, 201);

    // 2. Jual 15 strip -> FEFO harus ambil 10 dari EQ-A dan 5 dari EQ-B
    final resJual = await dioKasir.post('/penjualan', data: {
      'cara_bayar': 'tunai',
      'uang_diterima': 80000,
      'baris': [
        {'barang_id': barangId, 'jumlah': 15},
      ],
    });
    expect(resJual.statusCode, 201);
    expect(resJual.data['data']['total'], 75000);
    expect(resJual.data['data']['kembalian'], 5000);

    // Cek sisa stok batch setelah penjualan (EQ-A habis sehingga tidak tampil di batch aktif, EQ-B tersisa 15)
    final resBatch1 = await dioGudang.get('/barang/$barangId/batch');
    final batches1 = (resBatch1.data['data'] as List).cast<Map<String, dynamic>>();
    expect(batches1.any((b) => b['nomor_batch'] == 'EQ-A'), isFalse);
    final batchB = batches1.firstWhere((b) => b['nomor_batch'] == 'EQ-B');
    expect(batchB['stok'], 15);

    // 3. Opname Batch B fisik = 13 (selisih -2) -> buat pengajuan pengurangan
    final resOpname = await dioGudang.post('/opname', data: {
      'baris': [
        {
          'batch_id': batchB['id'],
          'stok_fisik': 13,
          'alasan': 'rusak',
          'catatan': '2 strip rusak kemasan',
        },
      ],
    });
    expect(resOpname.statusCode, 201);
    final pengajuanMap = resOpname.data['data']['pengajuan_pengurangan'] as Map?;
    final pengajuanId = pengajuanMap?['id'] as int?;
    expect(pengajuanId, isNotNull);

    // Sebelum disahkan Apoteker, stok Batch B masih 15
    final resBatchSebelum = await dioGudang.get('/barang/$barangId/batch');
    final batchBSebelum = (resBatchSebelum.data['data'] as List)
        .cast<Map<String, dynamic>>()
        .firstWhere((b) => b['nomor_batch'] == 'EQ-B');
    expect(batchBSebelum['stok'], 15);

    // Kasir/Gudang tidak boleh mengesahkan pengajuan
    final ditolakGudang = await dioGudang.post(
      '/pengajuan-pengurangan/$pengajuanId/putuskan',
      data: {'keputusan': 'disetujui'},
    );
    expect(ditolakGudang.statusCode, 403);

    // 4. Apoteker mengesahkan pengurangan -> stok Batch B menjadi 13
    final resSah = await dioApa.post(
      '/pengajuan-pengurangan/$pengajuanId/putuskan',
      data: {'keputusan': 'setuju', 'alasan': 'Disetujui APA'},
    );
    expect(resSah.statusCode, 200);

    final resBatchAkhir = await dioGudang.get('/barang/$barangId/batch');
    final batchBAkhir = (resBatchAkhir.data['data'] as List)
        .cast<Map<String, dynamic>>()
        .firstWhere((b) => b['nomor_batch'] == 'EQ-B');
    expect(batchBAkhir['stok'], 13);

    // 5. Cek Laba Rugi & Neraca Saldo (periode bulan ini)
    final periode = DateTime.now().toIso8601String().substring(0, 7);
    final resLabaRugi = await dioOwner.get(
      '/laporan-keuangan/laba-rugi',
      queryParameters: {'periode': periode},
    );
    expect(resLabaRugi.statusCode, 200);
    final lr = resLabaRugi.data['data'] as Map<String, dynamic>;
    expect(lr['total_pendapatan'], 75000);
    expect(lr['total_hpp'], 40000); // 10*2500 + 5*3000
    expect(lr['laba_kotor'], 35000);
    expect(lr['total_beban_operasional'], 6000); // 2*3000 kerugian stok rusak
    expect(lr['laba_bersih'], 29000);
    expect(lr['pendapatan'], isA<List>());
    expect(lr['beban'], isA<List>());

    final resNeraca = await dioOwner.get(
      '/laporan-keuangan/neraca-saldo',
      queryParameters: {'periode': periode},
    );
    expect(resNeraca.statusCode, 200);
    final ns = resNeraca.data['data'] as Map<String, dynamic>;
    expect((ns['total_debit'] as int) > 0, isTrue);
    expect(ns['total_debit'], ns['total_kredit']);

    // 6. Tutup periode
    final resTutup = await dioOwner.post('/tutup-periode', data: {'periode': periode});
    expect(resTutup.statusCode, 200);
    expect(resTutup.data['data']['status'], 'ditutup');
  });

  test('3. Apoteker Cek Interaksi AI, Verifikasi/Tolak Resep, dan Asisten AI Lokal', () async {
    final db = MesinLokalDb.memori();
    addTearDown(db.close);

    final aId = await db.setupApotekLokal(
      namaApotek: 'Apotek Klinik Lokal',
      ownerUsername: 'owner',
      ownerNama: 'Owner Klinik',
      ownerSandi: 'Owner1234!',
      isiDataDemo: false,
    );
    await db.pastikanAkunDemoTersedia(aId);

    final dioApa = _buatDioLokal(db, token: await _masuk(db, 'apoteker1', 'Demo12345'));
    final dioOwner = _buatDioLokal(db, token: await _masuk(db, 'owner', 'Owner1234!'));

    // Cek interaksi tinggi dari shared/aturan_interaksi.json
    final resCek = await dioApa.post('/ai/cek-interaksi', data: {
      'daftar_obat': ['Warfarin 2mg', 'Aspirin 80mg'],
    });
    expect(resCek.statusCode, 200);
    expect(resCek.data['data']['status_keamanan'], 'tinggi');

    // Verifikasi resep
    final resResep = await dioApa.post('/resep-terverifikasi', data: {
      'nomor_resep': 'RSP-LOKAL-001',
      'nama_pasien': 'Siti Rahma',
      'nama_dokter': 'dr. Hendra',
      'daftar_obat': [
        {'nama': 'Parasetamol 500mg', 'jumlah': 2, 'aturan_pakai': '3x1'},
      ],
      'tingkat_risiko': 'aman',
    });
    expect(resResep.statusCode, 201);
    final resepId = resResep.data['data']['id'] as int;

    // Rute /tebus tidak tersedia (404); penebusan hanya lewat penjualan sah
    final resTebus = await dioApa.post('/resep-terverifikasi/$resepId/tebus', data: {
      'penjualan_id': 1,
    });
    expect(resTebus.statusCode, 404);
    final resDaftarResep = await dioApa.get('/resep-terverifikasi');
    final resepRow = (resDaftarResep.data['data'] as List)
        .cast<Map<String, dynamic>>()
        .firstWhere((r) => (r['id'] as num).toInt() == resepId);
    expect(resepRow['status'], 'siap_ditebus');

    // Asisten AI Lokal (tanpa Gemini API key)
    final resTanya = await dioOwner.post('/ai/tanya', data: {
      'pertanyaan': 'Bagaimana omzet penjualan hari ini?',
    });
    expect(resTanya.statusCode, 200);
    expect(resTanya.data['data']['sumber'], 'analitik-lokal');
    expect((resTanya.data['data']['jawaban'] as String).isNotEmpty, isTrue);
  });

  test('4. Cadangkan (.pharmapos) & Pulihkan lintas perangkat + tolak versi skema lebih baru', () async {
    final db1 = MesinLokalDb.memori();
    addTearDown(db1.close);

    final aId = await db1.setupApotekLokal(
      namaApotek: 'Apotek Sumber',
      ownerUsername: 'owner',
      ownerNama: 'Pemilik Asli',
      ownerSandi: 'Owner1234!',
      isiDataDemo: false,
    );
    await db1.pastikanAkunDemoTersedia(aId);
    final dio1 = _buatDioLokal(db1, token: await _masuk(db1, 'owner', 'Owner1234!'));
    await dio1.post('/barang', data: {
      'kode': 'BKP-01',
      'nama': 'Paracetamol Backup',
      'kategori': 'generik',
      'golongan': 'bebas',
      'satuan': 'strip',
      'harga_beli_referensi': 3000,
      'harga_jual': 5000,
      'stok_minimum': 10,
    });

    final cadanganJson = await db1.eksporPaketCadangan();
    expect(cadanganJson.contains('pharmapos_backup'), isTrue);

    // Pulihkan ke DB baru (simulasi HP baru)
    final db2 = MesinLokalDb.memori();
    addTearDown(db2.close);
    final ringkasan = await db2.pulihkanPaketCadangan(cadanganJson);
    expect(ringkasan['apotek'], 1);
    expect((ringkasan['barang'] ?? 0) > 0, isTrue);

    // Login di HP baru memakai sandi lama harus berhasil
    final tokenBaru = await _masuk(db2, 'owner', 'Owner1234!');
    final sayaBaru = await _buatDioLokal(db2, token: tokenBaru).get('/auth/saya');
    expect(sayaBaru.data['data']['apotek']['nama'], 'Apotek Sumber');

    // Uji penolakan versi skema lebih baru
    final decoded = jsonDecode(cadanganJson) as Map<String, dynamic>;
    final paket = Map<String, dynamic>.from(decoded['paket'] as Map);
    paket['versi_skema'] = 999;
    final paketBaru = jsonEncode({
      'checksum_sha256': SandiLokal.sha256Hex(utf8.encode(jsonEncode(paket))),
      'paket': paket,
    });

    expect(
      () => db2.pulihkanPaketCadangan(paketBaru),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('Perbarui aplikasi terlebih dahulu'),
        ),
      ),
    );
  });

  test('5. Akuntansi PPN Pembelian: Apotek Non-PKP kapitalisasi PPN ke Persediaan & HPP, Utang PBF == Total Faktur', () async {
    final db = MesinLokalDb.memori();
    addTearDown(db.close);

    final aId = await db.setupApotekLokal(
      namaApotek: 'Apotek Non-PKP Uji',
      ownerUsername: 'owner',
      ownerNama: 'Owner Non-PKP',
      ownerSandi: 'Owner1234!',
      isiDataDemo: false,
    );
    await db.pastikanAkunDemoTersedia(aId);
    final dioGudang = _buatDioLokal(db, token: await _masuk(db, 'gudang1', 'Demo12345'));
    final dioOwner = _buatDioLokal(db, token: await _masuk(db, 'owner', 'Owner1234!'));

    // Pemasok PBF berstatus PKP (default true)
    final pmkPkp = await dioGudang.post('/pemasok', data: {
      'kode': 'PBF-PKP',
      'nama': 'PT PBF PKP Utama',
      'status_pkp': true,
    });
    final pmkPkpId = pmkPkp.data['data']['id'] as int;

    final brg = await dioGudang.post('/barang', data: {
      'kode': 'OBT-NPKP',
      'nama': 'Vitamin Uji Non-PKP',
      'satuan': 'strip',
      'golongan': 'bebas',
      'harga_jual': 15000,
      'stok_minimum': 5,
    });
    final brgId = brg.data['data']['id'] as int;

    // 1) Apotek Non-PKP beli 10 strip @ Rp 10.000 (ex-PPN) -> Subtotal 100.000, PPN 11.000, Total Faktur 111.000
    final poNonPkp = await dioGudang.post('/penerimaan', data: {
      'pemasok_id': pmkPkpId,
      'nomor_faktur': 'FAK-NPKP-01',
      'tanggal_faktur': '2026-12-13',
      'baris': [
        {
          'barang_id': brgId,
          'nomor_batch': 'B-NPKP1',
          'tanggal_kedaluwarsa': '2028-12-31',
          'jumlah': 10,
          'harga_beli': 10000,
        },
      ],
    });
    expect(poNonPkp.statusCode, 201);
    final dNonPkp = poNonPkp.data['data'] as Map<String, dynamic>;
    expect(dNonPkp['total'], 111000);
    expect(dNonPkp['ppn_masukan'], 0);
    expect(dNonPkp['ppn_dikapitalisasi'], 11000);

    // Cek harga_beli batch terkapitalisasi = 11.100 & Utang PBF == 111.000
    final batches = (await dioGudang.get('/barang/$brgId/batch')).data['data'] as List;
    expect((batches.first as Map)['harga_beli'], 11100);
    final utangData = (await dioOwner.get('/utang-pemasok')).data['data'] as Map<String, dynamic>;
    final utangList = utangData['daftar'] as List;
    expect((utangList.first as Map)['total'], 111000);

    // 2) Ubah apotek jadi PKP -> beli lagi 10 strip @ 10.000 -> PPN Masukan 11.000, batch harga_beli 10.000, Utang PBF 111.000
    await dioOwner.put('/pengaturan', data: {'status_pkp': true});
    final poPkp = await dioGudang.post('/penerimaan', data: {
      'pemasok_id': pmkPkpId,
      'nomor_faktur': 'FAK-PKP-02',
      'tanggal_faktur': '2026-12-13',
      'baris': [
        {
          'barang_id': brgId,
          'nomor_batch': 'B-PKP2',
          'tanggal_kedaluwarsa': '2028-12-31',
          'jumlah': 10,
          'harga_beli': 10000,
        },
      ],
    });
    expect(poPkp.statusCode, 201);
    final dPkp = poPkp.data['data'] as Map<String, dynamic>;
    expect(dPkp['total'], 111000);
    expect(dPkp['ppn_masukan'], 11000);
    expect(dPkp['ppn_dikapitalisasi'], 0);
  });
}
