import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pharmapos_mobile/data/logika/akuntansi_logika.dart';
import 'package:pharmapos_mobile/data/logika/pajak_logika.dart';
import 'package:pharmapos_mobile/data/lokal/adapter_lokal_pos.dart';
import 'package:pharmapos_mobile/data/lokal/mesin_lokal_db.dart';

Map<String, dynamic> _muatFixturePajak() {
  for (final p in const ['../shared/fixture_pajak.json', 'shared/fixture_pajak.json']) {
    final f = File(p);
    if (f.existsSync()) {
      return jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
    }
  }
  throw StateError('shared/fixture_pajak.json tidak ditemukan.');
}

void main() {
  final fixture = _muatFixturePajak();

  group('PPN PMK 131/2024 (shared/fixture_pajak.json — identik Mode Lokal & Server)', () {
    for (final raw in (fixture['ppn'] as List)) {
      final kasus = raw as Map<String, dynamic>;
      final inp = kasus['input'] as Map<String, dynamic>;
      final exp = kasus['expected'] as Map<String, dynamic>;
      test(kasus['nama'] as String, () {
        final r = hitungPpn(
          nominal: (inp['nominal'] as num).toInt(),
          statusPkp: inp['status_pkp'] == true,
          hargaTermasukPpn: inp['harga_termasuk_ppn'] == true,
          tarifPpnPersen: (inp['tarif_ppn_persen'] as num).toInt(),
          dppPembilang: (inp['dpp_pembilang'] as num).toInt(),
          dppPenyebut: (inp['dpp_penyebut'] as num).toInt(),
        );
        expect(r.subtotalHargaJual, exp['subtotal_harga_jual']);
        expect(r.dppNilaiLain, exp['dpp_nilai_lain']);
        expect(r.ppn, exp['ppn']);
        expect(r.totalDibayar, exp['total_dibayar']);
        expect(r.subtotalHargaJual + r.ppn, r.totalDibayar);
      });
    }
  });

  group('PPh Final UMKM 0,5% PP 20/2026 (shared/fixture_pajak.json)', () {
    for (final raw in (fixture['pph_final'] as List)) {
      final kasus = raw as Map<String, dynamic>;
      final inp = kasus['input'] as Map<String, dynamic>;
      final exp = kasus['expected'] as Map<String, dynamic>;
      test(kasus['nama'] as String, () {
        final r = hitungPphFinalBulanan(
          aktif: inp['aktif'] == true,
          bentukUsaha: inp['bentuk_usaha'] as String,
          omzetBulanIni: (inp['omzet_bulan_ini'] as num).toInt(),
          omzetKumulatifSebelumBulanIni: (inp['omzet_kumulatif_sebelum'] as num).toInt(),
        );
        expect(r.dasarPengenaan, exp['dasar_pengenaan']);
        expect(r.pphTerutang, exp['pph_terutang']);
      });
    }
  });

  test('Skenario kesetaraan penuh (identik backend/test/unit/pajak.test.ts)', () {
    final beli = hitungPpn(nominal: 100000, statusPkp: true, hargaTermasukPpn: false);
    expect(beli.ppn, 11000);
    expect(beli.totalDibayar, 111000);

    final jual = hitungPpn(nominal: 166500, statusPkp: true, hargaTermasukPpn: true);
    expect(jual.subtotalHargaJual, 150000);
    expect(jual.ppn, 16500);

    final jKomp = buatBarisJurnalKompensasiPpn(ppnKeluaran: jual.ppn, ppnMasukan: beli.ppn);
    expect(apakahJurnalSeimbang(jKomp), isTrue);
    expect(jKomp.map((b) => (b.akunKode, b.debit, b.kredit)).toList(), [
      ('2130', 16500, 0),
      ('1150', 0, 11000),
      ('2131', 0, 5500),
    ]);

    final pph = hitungPphFinalBulanan(
      aktif: true,
      bentukUsaha: 'pt_perorangan',
      omzetBulanIni: jual.subtotalHargaJual,
    );
    expect(pph.pphTerutang, 750);
    final jPph = buatBarisJurnalPphFinal(nominal: pph.pphTerutang);
    expect(apakahJurnalSeimbang(jPph), isTrue);
    expect(jPph.map((b) => (b.akunKode, b.debit, b.kredit)).toList(), [
      ('5310', 750, 0),
      ('2140', 0, 750),
    ]);

    expect(jual.subtotalHargaJual - 100000 - pph.pphTerutang, 49250);
  });

  group('PPN Pembelian 3 kombinasi (PKP / Non-PKP / Pemasok Non-PKP)', () {
    test('1. Apotek PKP + Pemasok PKP: PPN dikreditkan ke 1150, Utang PBF == Total Faktur', () {
      final r = hitungPpnPembelian(
        subtotalSebelumPpn: 100000,
        apotekPkp: true,
        pemasokPkp: true,
      );
      expect(r.nilaiPersediaan, 100000);
      expect(r.ppnMasukanDikreditkan, 11000);
      expect(r.ppnDikapitalisasi, 0);
      expect(r.totalFaktur, 111000);
      expect(r.dikapitalisasiKePersediaan, isFalse);

      final j = buatBarisJurnalPenerimaan(total: r.totalFaktur, ppnMasukan: r.ppnMasukanDikreditkan);
      expect(apakahJurnalSeimbang(j), isTrue);
      expect(j.map((b) => (b.akunKode, b.debit, b.kredit)).toList(), [
        ('1140', 100000, 0),
        ('1150', 11000, 0),
        ('2110', 0, 111000),
      ]);
    });

    test('2. Apotek Non-PKP + Pemasok PKP: PPN dikapitalisasi ke 1140, Utang PBF == Total Faktur', () {
      final r = hitungPpnPembelian(
        subtotalSebelumPpn: 100000,
        apotekPkp: false,
        pemasokPkp: true,
      );
      expect(r.nilaiPersediaan, 111000);
      expect(r.ppnMasukanDikreditkan, 0);
      expect(r.ppnDikapitalisasi, 11000);
      expect(r.totalFaktur, 111000);
      expect(r.dikapitalisasiKePersediaan, isTrue);

      final j = buatBarisJurnalPenerimaan(total: r.totalFaktur, ppnMasukan: r.ppnMasukanDikreditkan);
      expect(apakahJurnalSeimbang(j), isTrue);
      expect(j.map((b) => (b.akunKode, b.debit, b.kredit)).toList(), [
        ('1140', 111000, 0),
        ('2110', 0, 111000),
      ]);
    });

    test('3. Pemasok Non-PKP: tanpa PPN, Utang PBF == Subtotal', () {
      final r = hitungPpnPembelian(
        subtotalSebelumPpn: 100000,
        apotekPkp: true,
        pemasokPkp: false,
      );
      expect(r.nilaiPersediaan, 100000);
      expect(r.ppnMasukanDikreditkan, 0);
      expect(r.ppnFaktur, 0);
      expect(r.totalFaktur, 100000);
    });
  });

  group('KF-136 & AB-15: Selisih pembulatan PPN penerimaan mode lokal ke akun 5140', () {
    test('total 3699630 dan nilaiBatch 3700000 -> 1140 debit 3700000, 5140 kredit 370, 2110 kredit 3699630', () {
      final j = buatBarisJurnalPenerimaan(
        total: 3699630,
        nilaiBatch: 3700000,
      );
      expect(apakahJurnalSeimbang(j), isTrue);
      expect(j.map((b) => (b.akunKode, b.debit, b.kredit)).toList(), [
        ('1140', 3700000, 0),
        ('5140', 0, 370),
        ('2110', 0, 3699630),
      ]);
    });

    test('total 100500 dan nilaiBatch 100000 -> 5140 debit 500 dan jurnal seimbang', () {
      final j = buatBarisJurnalPenerimaan(
        total: 100500,
        nilaiBatch: 100000,
      );
      expect(apakahJurnalSeimbang(j), isTrue);
      expect(j.map((b) => (b.akunKode, b.debit, b.kredit)).toList(), [
        ('1140', 100000, 0),
        ('5140', 500, 0),
        ('2110', 0, 100500),
      ]);
    });

    test('Adapter lokal: apotek non-PKP + pemasok PKP 1.000 unit @ 3.333 -> saldo 1140 == stok * harga_beli batch', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      final db = MesinLokalDb.memori();
      addTearDown(db.close);

      final apotekId = await db.setupApotekLokal(
        namaApotek: 'Apotek Uji Pembulatan',
        ownerUsername: 'owner',
        ownerNama: 'Pemilik',
        ownerSandi: 'Owner1234!',
        isiDataDemo: false,
      );
      await db.pastikanAkunDemoTersedia(apotekId);

      final dio = Dio(BaseOptions(
        baseUrl: 'http://lokal/api/v1',
        validateStatus: (_) => true,
      ))..httpClientAdapter = AdapterLokalPos(db);

      Future<String> masuk(String u, String s) async {
        final res = await dio.post('/auth/masuk', data: {'username': u, 'kata_sandi': s});
        expect(res.statusCode, 200);
        return (res.data['data'] as Map)['token_akses'] as String;
      }

      final tokOwner = await masuk('owner', 'Owner1234!');
      final tokGudang = await masuk('gudang1', 'Demo12345');

      // Pastikan apotek non-PKP
      final putCfg = await dio.put(
        '/pengaturan',
        data: {'status_pkp': false},
        options: Options(headers: {'Authorization': 'Bearer $tokOwner'}),
      );
      expect(putCfg.statusCode, 200);

      // Buat pemasok PKP & barang uji
      final resPmk = await dio.post(
        '/pemasok',
        data: {'kode': 'PBF-BULAT', 'nama': 'PT PBF Pembulatan', 'status_pkp': true},
        options: Options(headers: {'Authorization': 'Bearer $tokOwner'}),
      );
      expect(resPmk.statusCode, 201);
      final pmkId = (resPmk.data['data']['id'] as num).toInt();

      final resBrg = await dio.post(
        '/barang',
        data: {
          'nama': 'Obat Uji Pembulatan',
          'kategori': 'generik',
          'golongan': 'bebas',
          'satuan': 'strip',
          'harga_jual': 5000,
          'stok_minimum': 10,
        },
        options: Options(headers: {'Authorization': 'Bearer $tokOwner'}),
      );
      expect(resBrg.statusCode, 201);
      final brgId = (resBrg.data['data']['id'] as num).toInt();

      // Terima 1.000 unit seharga Rp3.333 dari pemasok PKP (tarif PPN bawaan 12% x 11/12 = 11%)
      final resPo = await dio.post(
        '/penerimaan',
        data: {
          'pemasok_id': pmkId,
          'nomor_faktur': 'FAK-BULAT-01',
          'tanggal_faktur': '2026-12-25',
          'cara_bayar': 'tempo',
          'baris': [
            {
              'barang_id': brgId,
              'nomor_batch': 'B-BULAT-1',
              'tanggal_kedaluwarsa': '2028-12-25',
              'jumlah': 1000,
              'harga_beli': 3333,
            },
          ],
        },
        options: Options(headers: {'Authorization': 'Bearer $tokGudang'}),
      );
      expect(resPo.statusCode, 201);

      // Hitung nilai stok * harga_beli pada batch_barang
      final batchRows = await db.customSelect(
        'SELECT stok, harga_beli FROM batch_barang WHERE barang_id = ?',
        variables: [Variable.withInt(brgId)],
      ).get();
      expect(batchRows.length, 1);
      final nilaiStokBatch =
          batchRows.first.read<int>('stok') * batchRows.first.read<int>('harga_beli');
      expect(nilaiStokBatch, 3700000);

      // Cek saldo akun 1140 di Neraca Saldo == nilaiStokBatch dan Neraca Saldo seimbang
      final now = DateTime.now();
      final periode = '${now.year}-${now.month.toString().padLeft(2, '0')}';
      final nsRes = await dio.get(
        '/laporan-keuangan/neraca-saldo',
        queryParameters: {'periode': periode},
        options: Options(headers: {'Authorization': 'Bearer $tokOwner'}),
      );
      expect(nsRes.statusCode, 200);
      final nsData = nsRes.data['data'] as Map<String, dynamic>;
      expect(nsData['seimbang'], isTrue);
      final barisNs = (nsData['baris'] as List).cast<Map<String, dynamic>>();
      final baris1140 = barisNs.firstWhere((r) => r['akun_kode'] == '1140');
      expect((baris1140['debit'] as num).toInt(), equals(nilaiStokBatch));
      final baris5140 = barisNs.firstWhere((r) => r['akun_kode'] == '5140');
      expect((baris5140['kredit'] as num).toInt(), equals(370));
    });
  });
}
