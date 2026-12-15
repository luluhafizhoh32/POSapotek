import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pharmapos_mobile/data/logika/kartu_stok_logika.dart';
import 'package:pharmapos_mobile/data/lokal/adapter_lokal_pos.dart';
import 'package:pharmapos_mobile/data/lokal/mesin_lokal_db.dart';
// ignore: depend_on_referenced_packages
import 'package:sqlite3/sqlite3.dart' as sq3;

void main() {
  group('Fase 1 — Logika Kartu Stok & Integritas (Fixture Bersama)', () {
    test('periksaIntegritasStok dan bangunKartuStok cocok dengan shared/fixture_kartu_stok.json', () {
      final file = File('assets/shared/fixture_kartu_stok.json');
      expect(file.existsSync(), isTrue);
      final fixture = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;

      for (final kasus in (fixture['integritas'] as List).cast<Map<String, dynamic>>()) {
        final batches = (kasus['batches'] as List)
            .cast<Map<String, dynamic>>()
            .map((b) => BatchIntegritasInput(
                  batchId: b['batch_id'] as int,
                  barangId: b['barang_id'] as int,
                  nomorBatch: b['nomor_batch'] as String,
                  namaBarang: b['nama_barang'] as String,
                  stok: b['stok'] as int,
                ))
            .toList();
        final mutasi = (kasus['mutasi'] as List)
            .cast<Map<String, dynamic>>()
            .map((m) => MutasiIntegritasInput(
                  id: m['id'] as int,
                  batchId: m['batch_id'] as int,
                  jumlah: m['jumlah'] as int,
                  waktu: m['waktu'] as String,
                  sisaBatchSetelah: m['sisa_batch_setelah'] as int?,
                ))
            .toList();
        final hasil = periksaIntegritasStok(batches: batches, mutasi: mutasi);
        expect(hasil.length, kasus['jumlah_tidak_cocok'], reason: 'Kasus: ${kasus['nama']}');
      }

      final ks = fixture['kartu_stok'] as Map<String, dynamic>;
      final semuaMutasi = (ks['mutasi'] as List)
          .cast<Map<String, dynamic>>()
          .map((m) => BarisMutasiKartuInput(
                id: m['id'] as int,
                batchId: m['batch_id'] as int,
                nomorBatch: m['nomor_batch'] as String,
                tanggalKedaluwarsa: m['tanggal_kedaluwarsa'] as String,
                jenis: m['jenis'] as String,
                jumlah: m['jumlah'] as int,
                waktu: m['waktu'] as String,
                nomorDokumen: m['nomor_dokumen'] as String?,
                keterangan: m['keterangan'] as String?,
                pengguna: m['pengguna'] as String?,
              ))
          .toList();

      final hasilKs = bangunKartuStok(
        semuaMutasi: semuaMutasi,
        dari: ks['dari'] as String,
        sampai: ks['sampai'] as String,
        stokSistemSaatIni: ks['stok_sistem_saat_ini'] as int,
        integritasCocok: true,
      );
      final exp = ks['diharapkan'] as Map<String, dynamic>;
      expect(hasilKs.saldoAwalPeriode, exp['saldo_awal_periode']);
      expect(hasilKs.saldoAkhirPeriode, exp['saldo_akhir_periode']);
      expect(hasilKs.baris.map((b) => b.sisa).toList(), exp['sisa_per_baris']);
      expect(hasilKs.statusIntegritas, 'cocok');
    });
  });

  group('Fase 1 — Audit Statis & Append-Only Mode Lokal', () {
    test('tidak ada UPDATE batch_barang SET stok di luar MesinLokalDb.ubahStokBatch', () {
      final libDir = Directory('lib');
      final pelanggaran = <String>[];
      final pola = RegExp(r'UPDATE\s+batch_barang\s+SET\s+stok', caseSensitive: false);

      for (final ent in libDir.listSync(recursive: true)) {
        if (ent is! File || !ent.path.endsWith('.dart')) continue;
        final isi = ent.readAsStringSync();
        final matches = pola.allMatches(isi).toList();
        if (matches.isEmpty) continue;
        final normalized = ent.path.replaceAll('\\', '/');
        if (normalized.endsWith('data/lokal/mesin_lokal_db.dart')) {
          expect(matches.length, 1,
              reason: 'Di mesin_lokal_db.dart hanya boleh ada tepat 1 UPDATE batch_barang SET stok di ubahStokBatch');
        } else {
          pelanggaran.add('${ent.path} (${matches.length} kemunculan)');
        }
      }
      expect(pelanggaran, isEmpty,
          reason: 'Ditemukan UPDATE batch_barang SET stok di luar ubahStokBatch: $pelanggaran');
    });

    test('trigger append-only menolak UPDATE dan DELETE langsung pada mutasi_stok', () async {
      final db = MesinLokalDb.memori();
      addTearDown(db.close);

      final apotekId = await db.setupApotekLokal(
        namaApotek: 'Apotek Uji Trigger',
        ownerUsername: 'owner1',
        ownerNama: 'Pemilik Uji',
        ownerSandi: 'Sandi12345',
      );
      final brgId = await db.customInsert(
        '''INSERT INTO barang (uuid, apotek_id, kode, nama, kategori, golongan, satuan, harga_jual, stok_minimum)
           VALUES ('u-brg-1', ?, 'BRG-01', 'Paracetamol', 'generik', 'bebas', 'strip', 5000, 5)''',
        variables: [Variable.withInt(apotekId)],
      );
      await db.buatBatchDenganMutasi(
        apotekId: apotekId,
        barangId: brgId,
        nomorBatch: 'PCM-01',
        tanggalKedaluwarsa: '2027-12-31',
        hargaBeli: 3000,
        stokAwal: 20,
        jenis: 'saldo_awal',
        waktuIso: '2026-10-01T08:00:00',
        nomorDokumen: 'BRG-01',
        keterangan: 'Stok awal uji',
      );

      await expectLater(
        () => db.customStatement("UPDATE mutasi_stok SET jumlah = 99 WHERE id = 1"),
        throwsA(predicate((e) => e.toString().contains('mutasi_stok hanya boleh ditambah'))),
      );
      await expectLater(
        () => db.customStatement("DELETE FROM mutasi_stok WHERE id = 1"),
        throwsA(predicate((e) => e.toString().contains('mutasi_stok hanya boleh ditambah'))),
      );
    });

    test('migrasi DB lama v1 -> v5 melakukan backfill migrasi_saldo dan integritas 100% cocok', () async {
      final dir = Directory.systemTemp.createTempSync('pharmapos_v1_v5_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final berkas = File('${dir.path}/lama.sqlite');

      // Buat DB SQLite v1 lawas tanpa tabel mutasi_stok
      final raw = sq3.sqlite3.open(berkas.path);
      raw.execute('PRAGMA user_version = 1;');
      raw.execute('''
        CREATE TABLE apotek (id INTEGER PRIMARY KEY AUTOINCREMENT, uuid TEXT NOT NULL UNIQUE, kode TEXT NOT NULL UNIQUE, nama TEXT NOT NULL, alamat TEXT, telepon TEXT, aktif INTEGER NOT NULL DEFAULT 1, dibuat_pada TEXT NOT NULL);
        CREATE TABLE barang (id INTEGER PRIMARY KEY AUTOINCREMENT, uuid TEXT NOT NULL UNIQUE, apotek_id INTEGER NOT NULL, kode TEXT NOT NULL UNIQUE, barcode TEXT UNIQUE, nama TEXT NOT NULL, kategori TEXT NOT NULL DEFAULT 'generik', golongan TEXT NOT NULL DEFAULT 'bebas', satuan TEXT NOT NULL DEFAULT 'strip', harga_jual INTEGER NOT NULL, stok_minimum INTEGER NOT NULL DEFAULT 10, pemasok_utama_id INTEGER, lokasi_rak TEXT, aktif INTEGER NOT NULL DEFAULT 1);
        CREATE TABLE batch_barang (id INTEGER PRIMARY KEY AUTOINCREMENT, uuid TEXT NOT NULL UNIQUE, apotek_id INTEGER NOT NULL, barang_id INTEGER NOT NULL, nomor_batch TEXT NOT NULL, tanggal_kedaluwarsa TEXT NOT NULL, harga_beli INTEGER NOT NULL, stok INTEGER NOT NULL);
        INSERT INTO apotek (id, uuid, kode, nama, dibuat_pada) VALUES (1, 'a-1', 'APT1', 'Apotek Lama', '2026-01-01T00:00:00');
        INSERT INTO barang (id, uuid, apotek_id, kode, nama, harga_jual) VALUES (1, 'b-1', 1, 'AMX-500', 'Amoxicillin 500mg', 10000);
        INSERT INTO batch_barang (id, uuid, apotek_id, barang_id, nomor_batch, tanggal_kedaluwarsa, harga_beli, stok) VALUES (1, 'bt-1', 1, 1, 'AMX-LAMA-1', '2027-06-30', 6000, 25);
        INSERT INTO batch_barang (id, uuid, apotek_id, barang_id, nomor_batch, tanggal_kedaluwarsa, harga_beli, stok) VALUES (2, 'bt-2', 1, 1, 'AMX-LAMA-2', '2027-12-31', 6200, 40);
      ''');
      raw.close();

      final db = MesinLokalDb(NativeDatabase(berkas));
      addTearDown(db.close);

      final mutasiRows = await db.customSelect('SELECT * FROM mutasi_stok ORDER BY batch_id ASC').get();
      expect(mutasiRows.length, 2);
      expect(mutasiRows[0].read<String>('jenis'), 'migrasi_saldo');
      expect(mutasiRows[0].read<int>('jumlah'), 25);
      expect(mutasiRows[0].read<int>('sisa_batch_setelah'), 25);
      expect(mutasiRows[0].read<String>('keterangan'), 'Saldo awal saat kartu stok diaktifkan');
      expect(mutasiRows[1].read<int>('jumlah'), 40);

      final tidakCocok = await db.periksaIntegritasStokApotek(1);
      expect(tidakCocok, isEmpty);
    });

    test('alur lengkap lokal (stok awal, terima, jual, opname, pengajuan, cadangan) & GET /stok/integritas', () async {
      final db = MesinLokalDb.memori();
      addTearDown(db.close);

      final apotekId = await db.setupApotekLokal(
        namaApotek: 'Apotek Integritas',
        ownerUsername: 'pemilik1',
        ownerNama: 'Pemilik',
        ownerSandi: 'Demo12345',
      );
      await db.pastikanAkunDemoTersedia(apotekId);

      var waktu = DateTime(2026, 10, 10, 9, 0);
      final adapter = AdapterLokalPos(db, jam: () => waktu);

      Future<Dio> login(String u) async {
        final dio = Dio(BaseOptions(baseUrl: 'http://lokal/api/v1'))..httpClientAdapter = adapter;
        final res = await dio.post('/auth/masuk', data: {'username': u, 'kata_sandi': 'Demo12345'});
        dio.options.headers['Authorization'] = 'Bearer ${res.data['data']['token_akses']}';
        return dio;
      }

      final dioOwner = await login('pemilik1');
      final dioGudang = await login('gudang1');
      final dioKasir = await login('kasir1');
      final dioApa = await login('apoteker1');

      // 1. Pemasok & barang + stok awal
      final pbfRes = await dioGudang.post('/pemasok', data: {'kode': 'PBF1', 'nama': 'PBF Utama'});
      final pbfId = pbfRes.data['data']['id'] as int;

      final brgRes = await dioGudang.post('/barang', data: {
        'kode': 'PCM-500',
        'nama': 'Paracetamol 500mg',
        'kategori': 'generik',
        'golongan': 'bebas',
        'satuan': 'strip',
        'harga_jual': 6000,
        'stok_minimum': 10,
        'stok_awal': {
          'nomor_batch': 'PCM-A',
          'tanggal_kedaluwarsa': '2027-03-01',
          'jumlah': 15,
          'harga_beli': 3500,
        },
      });
      final brgId = brgRes.data['data']['id'] as int;

      // 2. Penerimaan batch kedua
      waktu = DateTime(2026, 10, 11, 10, 0);
      await dioGudang.post('/penerimaan', data: {
        'pemasok_id': pbfId,
        'nomor_faktur': 'FAK-001',
        'tanggal_faktur': '2026-10-11',
        'baris': [
          {
            'barang_id': brgId,
            'nomor_batch': 'PCM-B',
            'tanggal_kedaluwarsa': '2027-09-01',
            'jumlah': 20,
            'harga_beli': 3600,
          }
        ],
      });

      // 3. Penjualan lintas batch (20 unit: 15 dari PCM-A + 5 dari PCM-B)
      waktu = DateTime(2026, 10, 12, 11, 0);
      await dioKasir.post('/penjualan', data: {
        'cara_bayar': 'tunai',
        'uang_diterima': 150000,
        'baris': [
          {'barang_id': brgId, 'jumlah': 20}
        ],
      });

      // 4. Opname lebih (+2) pada PCM-B -> lalu pengajuan retur_pbf (-3) disetujui APA
      final batchRows = await db.customSelect(
        "SELECT id FROM batch_barang WHERE nomor_batch = 'PCM-B'",
      ).get();
      final batchBId = batchRows.first.read<int>('id');

      waktu = DateTime(2026, 10, 13, 15, 0);
      await dioGudang.post('/opname', data: {
        'baris': [
          {'batch_id': batchBId, 'stok_fisik': 17, 'keterangan': 'Ditemukan 2 strip di rak cadangan'}
        ],
      });

      waktu = DateTime(2026, 10, 14, 16, 0);
      final pgjRes = await dioGudang.post('/pengajuan-pengurangan', data: {
        'alasan': 'retur_pbf',
        'baris': [
          {'batch_id': batchBId, 'jumlah': 3, 'keterangan': 'Retur kemasan penyok'}
        ],
      });
      final pgjId = pgjRes.data['data']['id'] as int;
      await dioApa.post('/pengajuan-pengurangan/$pgjId/putuskan', data: {'keputusan': 'setuju'});

      // 5. Cek GET /stok/integritas (Owner 200 cocok, Kasir 403)
      final intOwner = await dioOwner.get('/stok/integritas');
      expect(intOwner.statusCode, 200);
      expect(intOwner.data['data']['status'], 'cocok');
      expect(intOwner.data['data']['jumlah_tidak_cocok'], 0);

      final intKasir = await dioKasir.get(
        '/stok/integritas',
        options: Options(validateStatus: (_) => true),
      );
      expect(intKasir.statusCode, 403);

      // 6. Cek jenis mutasi yang tercatat
      final jenisList = (await db.customSelect('SELECT jenis FROM mutasi_stok ORDER BY id ASC').get())
          .map((r) => r.read<String>('jenis'))
          .toList();
      expect(jenisList, containsAll(['saldo_awal', 'penerimaan', 'penjualan', 'opname_lebih', 'retur_pbf']));

      // 7. Cadangan & pemulihan menyertakan mutasi_stok dan tetap seimbang
      final backup = await db.eksporPaketCadangan();
      final ringkasan = await db.pulihkanPaketCadangan(backup);
      expect((ringkasan['mutasi_stok'] ?? 0) >= 6, isTrue);
      expect(await db.periksaIntegritasStokApotek(apotekId), isEmpty);
    });
  });
}
