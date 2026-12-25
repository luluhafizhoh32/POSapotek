import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:pharmapos_mobile/data/logika/gs1_parser.dart';
import 'package:pharmapos_mobile/data/lokal/adapter_lokal_pos.dart';
import 'package:pharmapos_mobile/data/lokal/mesin_lokal_db.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('Fase 3 — Parser GS1 DataMatrix / GS1-128', () {
    test('parse format tanda kurung human-readable (01)(17)(10)', () {
      final h = parseGs1Barcode('(01)08991234567890(17)270315(10)AMX2410A');
      expect(h, isNotNull);
      expect(h!.gtin, '08991234567890');
      expect(h.tanggalKedaluwarsa, '2027-03-15');
      expect(h.nomorBatch, 'AMX2410A');
    });

    test('parse format mentah scanner dengan ]d2, FNC1/GS (\\x1D), dan AI variabel (10)+(21)', () {
      final h = parseGs1Barcode(']d2010899123456789010AMX2502B\x1D1727122021SN998877');
      expect(h, isNotNull);
      expect(h!.gtin, '08991234567890');
      expect(h.nomorBatch, 'AMX2502B');
      expect(h.tanggalKedaluwarsa, '2027-12-20');
      expect(h.serial, 'SN998877');
    });

    test('parse tanggal YYMM00 (hari 00 = akhir bulan, termasuk tahun kabisat)', () {
      expect(parseTanggalGs1('270200'), '2027-02-28');
      expect(parseTanggalGs1('280200'), '2028-02-29');
      expect(parseTanggalGs1('270400'), '2027-04-30');
      expect(parseTanggalGs1('271200'), '2027-12-31');
      final h = parseGs1Barcode('(17)280200(10)LOT99');
      expect(h?.tanggalKedaluwarsa, '2028-02-29');
      expect(h?.nomorBatch, 'LOT99');
    });

    test('menolak input tidak valid (kosong, bulan 13, AI tidak dikenal, GTIN salah panjang)', () {
      expect(parseGs1Barcode(''), isNull);
      expect(parseGs1Barcode('BUKAN-GS1'), isNull);
      expect(parseGs1Barcode('(17)271301(10)ABC'), isNull);
      expect(parseGs1Barcode('(01)12345(10)ABC'), isNull);
      expect(parseTanggalGs1('270230'), isNull);
    });
  });

  group('Fase 3 — Pratinjau FEFO, ALOKASI_BERUBAH, Override Terkendali & Kepatuhan FEFO', () {
    test('pratinjau-fefo tidak ubah stok, versi usang ditolak 409 ALOKASI_BERUBAH, override catat audit + notif + perlu_cek_opname', () async {
      final db = MesinLokalDb.memori();
      addTearDown(db.close);

      final apotekId = await db.setupApotekLokal(
        namaApotek: 'Apotek FEFO Uji',
        ownerUsername: 'pemilik1',
        ownerNama: 'Pemilik',
        ownerSandi: 'Demo12345',
      );
      await db.pastikanAkunDemoTersedia(apotekId);

      var waktu = DateTime(2026, 10, 10, 9, 0);
      final adapter = AdapterLokalPos(db, jam: () => waktu);

      Future<Dio> login(String u) async {
        final d = Dio(BaseOptions(baseUrl: 'http://lokal/api/v1'))..httpClientAdapter = adapter;
        final res = await d.post('/auth/masuk', data: {'username': u, 'kata_sandi': 'Demo12345'});
        d.options.headers['Authorization'] = 'Bearer ${res.data['data']['token_akses']}';
        return d;
      }

      final dioGudang = await login('gudang1');
      final dioKasir = await login('kasir1');
      final dioOwner = await login('pemilik1');

      final pbfId = (await dioGudang.post('/pemasok', data: {'kode': 'PBF1', 'nama': 'PBF 1'}))
          .data['data']['id'] as int;
      final brgId = (await dioGudang.post('/barang', data: {
        'kode': 'AMX-500',
        'nama': 'Amoxicillin 500mg',
        'kategori': 'generik',
        'golongan': 'bebas',
        'satuan': 'strip',
        'harga_jual': 10000,
        'stok_minimum': 5,
        'stok_awal': {
          'nomor_batch': 'AMX-A',
          'tanggal_kedaluwarsa': '2027-03-15',
          'jumlah': 10,
          'harga_beli': 6000,
        },
      }))
          .data['data']['id'] as int;

      await dioGudang.post('/penerimaan', data: {
        'pemasok_id': pbfId,
        'nomor_faktur': 'FAK-100',
        'tanggal_faktur': '2026-10-10',
        'baris': [
          {
            'barang_id': brgId,
            'nomor_batch': 'AMX-B',
            'tanggal_kedaluwarsa': '2027-12-20',
            'jumlah': 20,
            'harga_beli': 6200,
          },
        ],
      });

      // Tambah 1 batch kedaluwarsa untuk uji tolak override batch ED
      await db.buatBatchDenganMutasi(
        apotekId: apotekId,
        barangId: brgId,
        nomorBatch: 'AMX-EXP',
        tanggalKedaluwarsa: '2025-01-01',
        hargaBeli: 5000,
        stokAwal: 5,
        jenis: 'saldo_awal',
        waktuIso: waktu.toIso8601String(),
      );

      // 1. Pratinjau FEFO untuk 15 unit (10 dari AMX-A + 5 dari AMX-B), read-only
      final prev = await dioKasir.post('/penjualan/pratinjau-fefo', data: {
        'baris': [
          {'barang_id': brgId, 'jumlah': 15}
        ],
      });
      expect(prev.statusCode, 200);
      final prevData = prev.data['data'] as Map<String, dynamic>;
      final versiLama = prevData['versi_alokasi'] as String;
      final itemPrev = (prevData['item'] as List).first as Map<String, dynamic>;
      final ambilPrev = (itemPrev['pengambilan'] as List).cast<Map<String, dynamic>>();
      expect(ambilPrev.length, 2);
      expect(ambilPrev[0]['nomor_batch'], 'AMX-A');
      expect(ambilPrev[0]['jumlah'], 10);
      expect(ambilPrev[1]['nomor_batch'], 'AMX-B');
      expect(ambilPrev[1]['jumlah'], 5);

      // 2. Transaksi lain menghabiskan 4 unit dari AMX-A -> versiLama jadi usang
      await dioKasir.post('/penjualan', data: {
        'cara_bayar': 'tunai',
        'uang_diterima': 40000,
        'baris': [
          {'barang_id': brgId, 'jumlah': 4}
        ],
      });

      // 3. Simpan dengan versiLama -> wajib ditolak 409 ALOKASI_BERUBAH & stok tidak berubah!
      final stokSebelum = (await db.customSelect(
        "SELECT stok FROM batch_barang WHERE nomor_batch = 'AMX-A'",
      ).get())
          .first
          .read<int>('stok');
      expect(stokSebelum, 6);

      final resBasi = await dioKasir.post(
        '/penjualan',
        data: {
          'cara_bayar': 'tunai',
          'uang_diterima': 150000,
          'versi_alokasi': versiLama,
          'baris': [
            {'barang_id': brgId, 'jumlah': 15}
          ],
        },
        options: Options(validateStatus: (_) => true),
      );
      expect(resBasi.statusCode, 409);
      expect(resBasi.data['galat']['kode'], 'ALOKASI_BERUBAH');

      final stokSesudahTolak = (await db.customSelect(
        "SELECT stok FROM batch_barang WHERE nomor_batch = 'AMX-A'",
      ).get())
          .first
          .read<int>('stok');
      expect(stokSesudahTolak, 6, reason: 'Stok tidak boleh berubah sebelum kasir mengonfirmasi');

      // 4. Uji override batch kedaluwarsa -> ditolak 422 BATCH_KEDALUWARSA
      final expId = (await db.customSelect(
        "SELECT id FROM batch_barang WHERE nomor_batch = 'AMX-EXP'",
      ).get())
          .first
          .read<int>('id');
      final resExp = await dioKasir.post(
        '/penjualan',
        data: {
          'cara_bayar': 'tunai',
          'uang_diterima': 20000,
          'baris': [
            {
              'barang_id': brgId,
              'jumlah': 2,
              'batch_dipilih_id': expId,
              'alasan_bukan_fefo': 'Coba jual ED',
            }
          ],
        },
        options: Options(validateStatus: (_) => true),
      );
      expect(resExp.statusCode, 422);
      expect(resExp.data['galat']['kode'], 'BATCH_KEDALUWARSA');

      // 5. Override sah ke AMX-B dengan alasan "Batch FEFO tidak ditemukan di rak"
      final batchBId = (await db.customSelect(
        "SELECT id FROM batch_barang WHERE nomor_batch = 'AMX-B'",
      ).get())
          .first
          .read<int>('id');
      final resOv = await dioKasir.post('/penjualan', data: {
        'cara_bayar': 'tunai',
        'uang_diterima': 20000,
        'baris': [
          {
            'barang_id': brgId,
            'jumlah': 2,
            'batch_dipilih_id': batchBId,
            'alasan_bukan_fefo': 'Batch FEFO tidak ditemukan di rak',
          }
        ],
      });
      expect(resOv.statusCode, 201);

      // Verifikasi notifikasi Apoteker & penanda perlu_cek_opname pada AMX-A
      final notifApa = await db.customSelect(
        "SELECT * FROM notifikasi WHERE jenis = 'override_fefo'",
      ).get();
      expect(notifApa.length, 1);

      final cekOpnameA = (await db.customSelect(
        "SELECT perlu_cek_opname FROM batch_barang WHERE nomor_batch = 'AMX-A'",
      ).get())
          .first
          .read<int>('perlu_cek_opname');
      expect(cekOpnameA, 1);

      // 6. Laporan Kepatuhan FEFO (Owner 200, Kasir 403)
      final resLapKasir = await dioKasir.get(
        '/laporan/kepatuhan-fefo',
        options: Options(validateStatus: (_) => true),
      );
      expect(resLapKasir.statusCode, 403);

      final resLapOwner = await dioOwner.get('/laporan/kepatuhan-fefo');
      expect(resLapOwner.statusCode, 200);
      final lap = resLapOwner.data['data'] as Map<String, dynamic>;
      expect(lap['total_pengambilan'], 2);
      expect(lap['sesuai_fefo'], 1);
      expect(lap['bukan_fefo'], 1);
      expect(lap['persen_kepatuhan'], 50.0);
      expect((lap['daftar_penyimpangan'] as List).length, 1);
      expect((lap['batch_sering_dilewati'] as List).length, 1);

      // 7. Integritas stok tetap 100% cocok
      expect(await db.periksaIntegritasStokApotek(apotekId), isEmpty);

      // 8. Fase 4: Saran penataan rak (ED lebih dekat -> "DI DEPAN", ED lebih jauh -> "di belakang")
      final resTerimaDepan = await dioGudang.post('/penerimaan', data: {
        'pemasok_id': pbfId,
        'nomor_faktur': 'FAK-DEPAN',
        'tanggal_faktur': '2026-10-10',
        'baris': [
          {
            'barang_id': brgId,
            'nomor_batch': 'AMX-CEPAT',
            'tanggal_kedaluwarsa': '2027-01-10',
            'jumlah': 10,
            'harga_beli': 6000,
          },
        ],
      });
      final saranDepan = (resTerimaDepan.data['data']['saran_penataan'] as List).first as Map<String, dynamic>;
      expect(saranDepan['posisi'], 'depan');
      expect(saranDepan['saran'].toString(), contains('DI DEPAN'));

      final resTerimaBelakang = await dioGudang.post('/penerimaan', data: {
        'pemasok_id': pbfId,
        'nomor_faktur': 'FAK-BELAKANG',
        'tanggal_faktur': '2026-10-10',
        'baris': [
          {
            'barang_id': brgId,
            'nomor_batch': 'AMX-LAMA',
            'tanggal_kedaluwarsa': '2028-06-01',
            'jumlah': 10,
            'harga_beli': 6000,
          },
        ],
      });
      final saranBelakang = (resTerimaBelakang.data['data']['saran_penataan'] as List).first as Map<String, dynamic>;
      expect(saranBelakang['posisi'], 'belakang');
      expect(saranBelakang['saran'].toString(), contains('di belakang'));

      // 9. Fase 4: Opname daftar-batch menandai batch perlu_cek_opname
      final resOpBatch = await dioGudang.get('/opname/daftar-batch', queryParameters: {'dengan_stok': 'true'});
      final opList = (resOpBatch.data['data'] as List).cast<Map<String, dynamic>>();
      final batchADiOp = opList.firstWhere((x) => x['nomor_batch'] == 'AMX-A');
      expect(batchADiOp['perlu_cek_opname'], isTrue);
    });

    test('KF-104: batch kedaluwarsa hari ini ditolak (termasuk batch_dipilih_id), masuk sudah_kedaluwarsa, sedangkan ED besok masih dijual', () async {
      final db = MesinLokalDb.memori();
      addTearDown(db.close);

      final apotekId = await db.setupApotekLokal(
        namaApotek: 'Apotek Uji Batas ED',
        ownerUsername: 'pemilik1',
        ownerNama: 'Pemilik',
        ownerSandi: 'Demo12345',
      );
      await db.pastikanAkunDemoTersedia(apotekId);

      final waktu = DateTime(2026, 10, 10, 9, 0);
      final adapter = AdapterLokalPos(db, jam: () => waktu);

      Future<Dio> login(String u) async {
        final d = Dio(BaseOptions(
          baseUrl: 'http://lokal/api/v1',
          validateStatus: (_) => true,
        ))..httpClientAdapter = adapter;
        final res = await d.post('/auth/masuk', data: {'username': u, 'kata_sandi': 'Demo12345'});
        expect(res.statusCode, 200);
        d.options.headers['Authorization'] = 'Bearer ${res.data['data']['token_akses']}';
        return d;
      }

      final dioGudang = await login('gudang1');
      final dioKasir = await login('kasir1');

      final brgRes = await dioGudang.post('/barang', data: {
        'nama': 'Paracetamol Batas ED',
        'kategori': 'generik',
        'golongan': 'bebas',
        'satuan': 'strip',
        'harga_jual': 6000,
        'stok_minimum': 2,
      });
      expect(brgRes.statusCode, 201);
      final brgId = (brgRes.data['data']['id'] as num).toInt();

      // Batch ED hari ini (2026-10-10) dan batch ED besok (2026-10-11)
      await db.buatBatchDenganMutasi(
        apotekId: apotekId,
        barangId: brgId,
        nomorBatch: 'ED-HARI-INI',
        tanggalKedaluwarsa: '2026-10-10',
        hargaBeli: 4000,
        stokAwal: 10,
        jenis: 'saldo_awal',
        waktuIso: waktu.toIso8601String(),
      );
      await db.buatBatchDenganMutasi(
        apotekId: apotekId,
        barangId: brgId,
        nomorBatch: 'ED-BESOK',
        tanggalKedaluwarsa: '2026-10-11',
        hargaBeli: 4000,
        stokAwal: 10,
        jenis: 'saldo_awal',
        waktuIso: waktu.toIso8601String(),
      );

      final idHariIni = (await db.customSelect(
        "SELECT id FROM batch_barang WHERE nomor_batch = 'ED-HARI-INI'",
      ).get())
          .first
          .read<int>('id');

      // 1a. Penjualan 15 strip gagal (hanya 10 dari ED-BESOK yang layak jual; ED-HARI-INI tidak dihitung)
      final resLebih = await dioKasir.post('/penjualan', data: {
        'cara_bayar': 'tunai',
        'uang_diterima': 100000,
        'baris': [
          {'barang_id': brgId, 'jumlah': 15},
        ],
      });
      expect(resLebih.statusCode, 422);
      expect(resLebih.data['galat']['kode'], 'STOK_TIDAK_CUKUP');

      // 1b. Penjualan langsung memilih batch ED hari ini lewat batch_dipilih_id -> ditolak BATCH_KEDALUWARSA
      final resPilihEdHariIni = await dioKasir.post('/penjualan', data: {
        'cara_bayar': 'tunai',
        'uang_diterima': 20000,
        'baris': [
          {
            'barang_id': brgId,
            'jumlah': 2,
            'batch_dipilih_id': idHariIni,
            'alasan_bukan_fefo': 'Coba jual batch ED hari ini',
          },
        ],
      });
      expect(resPilihEdHariIni.statusCode, 422);
      expect(resPilihEdHariIni.data['galat']['kode'], 'BATCH_KEDALUWARSA');

      // 2. GET /near-expired: ED-HARI-INI masuk sudah_kedaluwarsa, BUKAN mendekati
      final resNear = await dioGudang.get('/near-expired');
      expect(resNear.statusCode, 200);
      final nearData = resNear.data['data'] as Map<String, dynamic>;
      final sudahEd = (nearData['sudah_kedaluwarsa'] as List).cast<Map<String, dynamic>>();
      final mendekati = (nearData['mendekati'] as List).cast<Map<String, dynamic>>();
      expect(sudahEd.any((b) => b['nomor_batch'] == 'ED-HARI-INI'), isTrue);
      expect(mendekati.any((b) => b['nomor_batch'] == 'ED-HARI-INI'), isFalse);
      expect(mendekati.any((b) => b['nomor_batch'] == 'ED-BESOK'), isTrue);

      // 3. Batch ED besok (2026-10-11) masih dapat dijual
      final resJualBesok = await dioKasir.post('/penjualan', data: {
        'cara_bayar': 'tunai',
        'uang_diterima': 50000,
        'baris': [
          {'barang_id': brgId, 'jumlah': 5},
        ],
      });
      expect(resJualBesok.statusCode, 201);

      final stokHariIni = (await db.customSelect(
        "SELECT stok FROM batch_barang WHERE nomor_batch = 'ED-HARI-INI'",
      ).get())
          .first
          .read<int>('stok');
      final stokBesok = (await db.customSelect(
        "SELECT stok FROM batch_barang WHERE nomor_batch = 'ED-BESOK'",
      ).get())
          .first
          .read<int>('stok');
      expect(stokHariIni, 10);
      expect(stokBesok, 5);
    });

    // KF-104
    test('KF-104: penjualan melebihi stok layak jual (6 > 5 strip) ditolak 422 STOK_TIDAK_CUKUP dan stok tetap 5', () async {
      final db = MesinLokalDb.memori();
      addTearDown(db.close);

      final apotekId = await db.setupApotekLokal(
        namaApotek: 'Apotek Uji Stok Kurang',
        ownerUsername: 'pemilik1',
        ownerNama: 'Pemilik',
        ownerSandi: 'Demo12345',
      );
      await db.pastikanAkunDemoTersedia(apotekId);

      final waktu = DateTime(2026, 12, 25, 10, 0);
      final adapter = AdapterLokalPos(db, jam: () => waktu);

      Future<Dio> login(String u) async {
        final d = Dio(BaseOptions(
          baseUrl: 'http://lokal/api/v1',
          validateStatus: (_) => true,
        ))..httpClientAdapter = adapter;
        final res = await d.post('/auth/masuk', data: {'username': u, 'kata_sandi': 'Demo12345'});
        expect(res.statusCode, 200);
        d.options.headers['Authorization'] = 'Bearer ${res.data['data']['token_akses']}';
        return d;
      }

      final dioGudang = await login('gudang1');
      final dioKasir = await login('kasir1');

      // DIBERIKAN stok layak jual 5 strip
      final brgRes = await dioGudang.post('/barang', data: {
        'nama': 'Paracetamol 500mg Uji Stok',
        'kategori': 'generik',
        'golongan': 'bebas',
        'satuan': 'strip',
        'harga_jual': 5000,
        'stok_minimum': 2,
      });
      expect(brgRes.statusCode, 201);
      final brgId = (brgRes.data['data']['id'] as num).toInt();

      await db.buatBatchDenganMutasi(
        apotekId: apotekId,
        barangId: brgId,
        nomorBatch: 'PCT-STOK-5',
        tanggalKedaluwarsa: '2027-06-30',
        hargaBeli: 3000,
        stokAwal: 5,
        jenis: 'saldo_awal',
        waktuIso: waktu.toIso8601String(),
      );

      // KETIKA kasir menjual 6 strip
      final res = await dioKasir.post('/penjualan', data: {
        'cara_bayar': 'tunai',
        'uang_diterima': 50000,
        'baris': [
          {'barang_id': brgId, 'jumlah': 6},
        ],
      });

      // MAKA penjualan ditolak dengan status 422 dan kode STOK_TIDAK_CUKUP
      expect(res.statusCode, 422);
      expect(res.data['galat']['kode'], 'STOK_TIDAK_CUKUP');

      // DAN stok tetap 5 strip serta tidak ada penjualan tersimpan
      final stokAkhir = (await db.customSelect(
        "SELECT stok FROM batch_barang WHERE nomor_batch = 'PCT-STOK-5'",
      ).get())
          .first
          .read<int>('stok');
      expect(stokAkhir, 5);

      final jumlahPenjualan = (await db.customSelect(
        'SELECT COUNT(*) AS cnt FROM penjualan',
      ).get())
          .first
          .read<int>('cnt');
      expect(jumlahPenjualan, 0);
    });
  });
}
