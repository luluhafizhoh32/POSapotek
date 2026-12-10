import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:flutter/services.dart';
import 'adapter_lokal_pos.dart';
import 'mesin_lokal_db.dart';

class RingkasanDemoHasil {
  final int jumlahBarang;
  final int jumlahTransaksi;
  final int jumlahResep;
  final int jumlahResepDitolak;
  final int omzetTotal;
  final int labaBulanIni;
  final int jumlahUtangAktif;
  final int jumlahDefekta;
  final int jumlahNearExpired;
  final int durasiMs;

  const RingkasanDemoHasil({
    required this.jumlahBarang,
    required this.jumlahTransaksi,
    required this.jumlahResep,
    required this.jumlahResepDitolak,
    required this.omzetTotal,
    required this.labaBulanIni,
    required this.jumlahUtangAktif,
    required this.jumlahDefekta,
    required this.jumlahNearExpired,
    required this.durasiMs,
  });

  Map<String, dynamic> toJson() => {
        'jumlah_barang': jumlahBarang,
        'jumlah_transaksi': jumlahTransaksi,
        'jumlah_resep': jumlahResep,
        'jumlah_resep_ditolak': jumlahResepDitolak,
        'omzet_total': omzetTotal,
        'laba_bulan_ini': labaBulanIni,
        'jumlah_utang_aktif': jumlahUtangAktif,
        'jumlah_defekta': jumlahDefekta,
        'jumlah_near_expired': jumlahNearExpired,
        'durasi_ms': durasiMs,
      };
}

/// Generator data demo 90 hari yang realistis, deterministik (`Random(2026)`),
/// dan seluruh transaksinya berjalan melalui logika bisnis `AdapterLokalPos`.
class GeneratorDemoLokal {
  final MesinLokalDb db;

  GeneratorDemoLokal(this.db);

  static Future<Map<String, dynamic>> muatSkenarioJson() async {
    try {
      final raw = await rootBundle.loadString('assets/shared/skenario_demo.json');
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      for (final path in const [
        'assets/shared/skenario_demo.json',
        '../shared/skenario_demo.json',
        'shared/skenario_demo.json',
      ]) {
        final f = File(path);
        if (f.existsSync()) {
          return jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
        }
      }
      rethrow;
    }
  }

  /// Menghapus data demo lama (jika ada) lalu mengisi skenario 90 hari sampai hari ini.
  Future<RingkasanDemoHasil> jalankan({
    required int apotekId,
    DateTime? tanggalAcuan,
    void Function(String pesan, double progres)? onProgres,
  }) async {
    final sw = Stopwatch()..start();
    final acuan = tanggalAcuan ?? DateTime.now();
    final hariAkhir = DateTime(acuan.year, acuan.month, acuan.day, 18, 0);
    final hariAwal = hariAkhir.subtract(const Duration(days: 89));

    final skenario = await muatSkenarioJson();
    final seed = (skenario['seed_acak'] as num?)?.toInt() ?? 2026;
    final rng = Random(seed);

    onProgres?.call('Menyiapkan akun dan saldo awal...', 0.05);

    // Pastikan akun demo tersedia (tanpa mengubah akun pemilik asli)
    await db.pastikanAkunDemoTersedia(apotekId);

    // Clock yang bisa disuntikkan ke AdapterLokalPos
    DateTime waktuSimulasi = DateTime(hariAwal.year, hariAwal.month, hariAwal.day, 8, 30);
    final adapter = AdapterLokalPos(db, jam: () => waktuSimulasi);

    Future<Dio> buatDioPeran(String peran) async {
      final rows = await db.customSelect(
        'SELECT id FROM pengguna WHERE apotek_id = ? AND peran = ? AND aktif = 1 ORDER BY id ASC LIMIT 1',
        variables: [Variable.withInt(apotekId), Variable.withString(peran)],
      ).get();
      final uid = rows.first.read<int>('id');
      return Dio(BaseOptions(
        baseUrl: 'http://lokal/api/v1',
        headers: {'Authorization': 'Bearer lokal.$uid.$apotekId'},
        validateStatus: (_) => true,
      ))
        ..httpClientAdapter = adapter;
    }

    final dioOwner = await buatDioPeran('pemilik');
    final dioGudang = await buatDioPeran('staf_gudang');
    final dioApa = await buatDioPeran('apa');
    final dioKasir = await buatDioPeran('kasir');

    // 1. Saldo awal kas & bank
    await _cekOk(
      await dioOwner.post('/saldo-awal', data: {
        'kas': 45000000,
        'bank': 75000000,
        'utang': 0,
      }),
      'saldo-awal',
    );

    // 2. Pemasok PBF fiktif
    final pemasokByKode = <String, int>{};
    for (final raw in (skenario['pemasok'] as List)) {
      final p = raw as Map<String, dynamic>;
      final res = await _cekOk(await dioGudang.post('/pemasok', data: p), 'pemasok');
      pemasokByKode[p['kode'] as String] = (res['id'] as num).toInt();
    }

    onProgres?.call('Membuat katalog 30 obat & stok awal...', 0.12);

    // 3. Katalog obat + stok awal
    final obatList = (skenario['obat'] as List).cast<Map<String, dynamic>>();
    final obatByKode = <String, Map<String, dynamic>>{};
    final obatIdByKode = <String, int>{};
    final edAwal = DateTime(hariAkhir.year + 2, hariAkhir.month, 15).toIso8601String().substring(0, 10);

    for (final o in obatList) {
      final kode = o['kode'] as String;
      final res = await _cekOk(
        await dioGudang.post('/barang', data: {
          'kode': kode,
          'barcode': o['barcode'],
          'nama': o['nama'],
          'kategori': o['kategori'],
          'golongan': o['golongan'],
          'satuan': o['satuan'],
          'harga_beli_referensi': o['harga_beli'],
          'harga_jual': o['harga_jual'],
          'stok_minimum': o['stok_minimum'],
          'lokasi_rak': o['rak'],
          'pemasok_utama_id': pemasokByKode[o['pemasok_kode']],
          'stok_awal': {
            'nomor_batch': '${kode.replaceAll('-', '')}25A',
            'tanggal_kedaluwarsa': edAwal,
            'jumlah': o['stok_awal'],
            'harga_beli': o['harga_beli'],
          },
        }),
        'barang $kode',
      );
      final id = (res['id'] as num).toInt();
      obatIdByKode[kode] = id;
      obatByKode[kode] = {...o, 'id': id};
    }

    // Pisahkan obat OTC vs obat wajib resep
    final otcFast = obatList.where((o) => (o['golongan'] == 'bebas' || o['golongan'] == 'bebas_terbatas') && o['kecepatan'] == 'fast').toList();
    final otcSedang = obatList.where((o) => (o['golongan'] == 'bebas' || o['golongan'] == 'bebas_terbatas') && o['kecepatan'] != 'fast').toList();
    final dokterList = (skenario['dokter'] as List).cast<String>();
    final pasienKronis = (skenario['pasien_kronis'] as List).cast<Map<String, dynamic>>();
    final bebanBulanan = (skenario['beban_bulanan'] as List).cast<Map<String, dynamic>>();

    // Tambah 2 batch near-expired (ED 35-65 hari dari hariAkhir) lewat PO hari ke-3
    final nearExpEd1 = hariAkhir.add(const Duration(days: 35)).toIso8601String().substring(0, 10);
    final nearExpEd2 = hariAkhir.add(const Duration(days: 60)).toIso8601String().substring(0, 10);
    // Tambah 1 batch yang akan kedaluwarsa di hari ke-60 lalu diajukan pengurangan
    final expiredEd = hariAwal.add(const Duration(days: 55)).toIso8601String().substring(0, 10);

    int totalTrx = 0;
    int totalResep = 0;
    int totalResepDitolak = 0;
    int totalOmzet = 0;
    int poCounter = 1;
    final utangTertundaIds = <({int id, DateTime jatuhTempo})>[];

    // Helper ambil stok saat ini untuk barang tertentu yang belum ED pada tanggal simulasi
    Future<int> stokTersedia(int barangId, String hariIso) async {
      final r = (await db.customSelect(
        'SELECT COALESCE(SUM(stok), 0) AS s FROM batch_barang WHERE apotek_id = ? AND barang_id = ? AND stok > 0 AND tanggal_kedaluwarsa >= ?',
        variables: [Variable.withInt(apotekId), Variable.withInt(barangId), Variable.withString(hariIso)],
      ).get()).first;
      return r.read<int>('s');
    }

    // 4. Loop simulasi 90 hari (hari 0 .. 89)
    for (int d = 0; d < 90; d++) {
      final tgl = hariAwal.add(Duration(days: d));
      final tglIso = _isoTanggal(tgl);
      if (d % 9 == 0) {
        final pct = 0.15 + (d / 90.0) * 0.75;
        onProgres?.call('Membuat riwayat transaksi 90 hari... ${(pct * 100).round()}%', pct);
      }

      // 4a. PO Penerimaan (2x seminggu, + PO khusus hari ke-2 untuk batch exp, + hari ke-82 untuk near-expired)
      if (d == 2) {
        waktuSimulasi = DateTime(tgl.year, tgl.month, tgl.day, 9, 15);
        await _cekOk(
          await dioGudang.post('/penerimaan', data: {
            'pemasok_id': pemasokByKode['PBF-SMD'],
            'nomor_faktur': 'FAK-SMD-${poCounter++}',
            'tanggal_faktur': tglIso,
            'baris': [
              {
                'barang_id': obatIdByKode['BTD-30'],
                'nomor_batch': 'BTD24EXP',
                'tanggal_kedaluwarsa': expiredEd,
                'jumlah': 3,
                'harga_beli': 21000,
              },
            ],
          }),
          'penerimaan batch exp',
        );
      } else if (d == 82) {
        waktuSimulasi = DateTime(tgl.year, tgl.month, tgl.day, 9, 20);
        await _cekOk(
          await dioGudang.post('/penerimaan', data: {
            'pemasok_id': pemasokByKode['PBF-SAO'],
            'nomor_faktur': 'FAK-SAO-${poCounter++}',
            'tanggal_faktur': tglIso,
            'baris': [
              {
                'barang_id': obatIdByKode['DXM-05'],
                'nomor_batch': 'DXM25NE1',
                'tanggal_kedaluwarsa': nearExpEd1,
                'jumlah': 10,
                'harga_beli': 2500,
              },
              {
                'barang_id': obatIdByKode['CIP-500'],
                'nomor_batch': 'CIP25NE2',
                'tanggal_kedaluwarsa': nearExpEd2,
                'jumlah': 8,
                'harga_beli': 9500,
              },
            ],
          }),
          'penerimaan near-exp',
        );
      } else if (d > 5 && d < 85 && (d % 4 == 0)) {
        waktuSimulasi = DateTime(tgl.year, tgl.month, tgl.day, 9, 30);
        // Restock 4-6 obat yang stoknya mulai turun (kecuali 2 obat yang dibiarkan defekta di akhir)
        const biarDefekta = {'ALP-100', 'BTD-30', 'KLR-500'};
        final barisPo = <Map<String, dynamic>>[];
        final edBaru = DateTime(tgl.year + 2, ((tgl.month + (d % 6)) % 12) + 1, 20)
            .toIso8601String()
            .substring(0, 10);
        for (final o in obatList) {
          final kode = o['kode'] as String;
          if (d >= 70 && biarDefekta.contains(kode)) continue;
          final bid = obatIdByKode[kode]!;
          final s = await stokTersedia(bid, tglIso);
          final minS = (o['stok_minimum'] as num).toInt();
          if (s < minS * 3 && barisPo.length < 8) {
            final qtyPesan = (minS * 3) - s + 30;
            barisPo.add({
              'barang_id': bid,
              'nomor_batch': '${kode.replaceAll('-', '')}${tgl.month.toString().padLeft(2, '0')}B$poCounter',
              'tanggal_kedaluwarsa': edBaru,
              'jumlah': qtyPesan,
              'harga_beli': o['harga_beli'],
            });
          }
        }
        if (barisPo.isNotEmpty) {
          final pbfKeys = pemasokByKode.keys.toList();
          final pbfKode = pbfKeys[poCounter % pbfKeys.length];
          await _cekOk(
            await dioGudang.post('/penerimaan', data: {
              'pemasok_id': pemasokByKode[pbfKode],
              'nomor_faktur': 'FAK-${pbfKode.split('-').last}-${poCounter++}',
              'tanggal_faktur': tglIso,
              'baris': barisPo,
            }),
            'penerimaan rutin',
          );
          final uRows = await db.customSelect(
            'SELECT id FROM utang_pemasok WHERE apotek_id = ? ORDER BY id DESC LIMIT 1',
            variables: [Variable.withInt(apotekId)],
          ).get();
          if (uRows.isNotEmpty) {
            utangTertundaIds.add((
              id: uRows.first.read<int>('id'),
              jatuhTempo: tgl.add(const Duration(days: 30)),
            ));
          }
        }
      }

      // 4b. Lunasi utang PBF yang jatuh tempo (sisakan 2-3 utang terbaru belum lunas)
      for (final u in List.of(utangTertundaIds)) {
        if (!u.jatuhTempo.isAfter(tgl) && d < 82) {
          waktuSimulasi = DateTime(tgl.year, tgl.month, tgl.day, 10, 15);
          await _cekOk(
            await dioOwner.post('/utang-pemasok/${u.id}/bayar', data: {
              'cara_bayar': 'transfer',
            }),
            'bayar utang ${u.id}',
          );
          utangTertundaIds.remove(u);
        }
      }

      // 4c. Resep Dokter (~4x seminggu, termasuk kronis bulanan, antibiotik, prekursor, dan 2 ditolak)
      if (d == 15 || d == 45 || d == 75) {
        // Pasien kronis bulanan (Amlodipin + Simvastatin / Metformin / Captopril)
        for (int idx = 0; idx < pasienKronis.length; idx++) {
          final pk = pasienKronis[idx];
          final obatKodes = (pk['obat'] as List).cast<String>();
          final jmls = (pk['jumlah'] as List).cast<int>();
          waktuSimulasi = DateTime(tgl.year, tgl.month, tgl.day, 10 + idx, 20);
          final barisJual = <Map<String, dynamic>>[];
          final namaObatResep = <String>[];
          bool cukup = true;
          for (int i = 0; i < obatKodes.length; i++) {
            final bid = obatIdByKode[obatKodes[i]]!;
            if (await stokTersedia(bid, tglIso) < jmls[i]) {
              cukup = false;
              break;
            }
            barisJual.add({'barang_id': bid, 'jumlah': jmls[i]});
            namaObatResep.add(obatByKode[obatKodes[i]]!['nama'] as String);
          }
          if (!cukup) continue;

          final resRsp = await _cekOk(
            await dioApa.post('/resep-terverifikasi', data: {
              'nama_dokter': dokterList[idx % dokterList.length],
              'nama_pasien': pk['nama'],
              'usia_pasien': pk['usia'],
              'satuan_usia': 'tahun',
              'daftar_obat': namaObatResep,
              'peringatan_ai': obatKodes.contains('SMV-20') && obatKodes.contains('AML-5')
                  ? ['Simvastatin + Amlodipin (sedang): pantau nyeri otot']
                  : const <String>[],
              'catatan_klinis': pk['catatan'],
            }),
            'resep kronis',
          );
          totalResep++;
          final noRsp = resRsp['nomor_resep'] as String;
          final rspId = (resRsp['id'] as num).toInt();

          final pj = await _cekOk(
            await dioKasir.post('/penjualan', data: {
              'cara_bayar': idx == 0 ? 'qris' : 'tunai',
              'resep_nomor': noRsp,
              'resep_pasien': pk['nama'],
              'baris': barisJual,
            }),
            'tebus resep kronis',
          );
          await dioKasir.post('/resep-terverifikasi/$rspId/tebus', data: {'penjualan_id': pj['id']});
          totalTrx++;
          totalOmzet += (pj['total'] as num).toInt();
        }
      } else if (d % 4 == 1) {
        // Resep akut (antibiotik 2 strip + obat pendukung, atau prekursor flu 1 strip)
        waktuSimulasi = DateTime(tgl.year, tgl.month, tgl.day, 14, 10);
        final pakaiPrekursor = d % 12 == 1;
        final kodeUtama = pakaiPrekursor ? 'DMC-PSE' : (d % 8 == 1 ? 'AMX-500' : 'CFD-500');
        final qtyUtama = pakaiPrekursor ? 1 : 2;
        final bidUtama = obatIdByKode[kodeUtama]!;
        if (await stokTersedia(bidUtama, tglIso) >= qtyUtama) {
          final namaPasien = 'Pasien Fiktif ${d + 1}';
          final resRsp = await _cekOk(
            await dioApa.post('/resep-terverifikasi', data: {
              'nama_dokter': dokterList[d % dokterList.length],
              'nama_pasien': namaPasien,
              'usia_pasien': 24 + (d % 30),
              'satuan_usia': 'tahun',
              'daftar_obat': [obatByKode[kodeUtama]!['nama']],
              'catatan_klinis': pakaiPrekursor
                  ? 'Resep flu dengan prekursor, diminum 3x1 setelah makan.'
                  : 'Antibiotik 3x1 selama 5 hari, wajib dihabiskan.',
            }),
            'resep akut',
          );
          totalResep++;
          final pj = await _cekOk(
            await dioKasir.post('/penjualan', data: {
              'cara_bayar': d % 3 == 0 ? 'qris' : 'tunai',
              'resep_nomor': resRsp['nomor_resep'],
              'resep_pasien': namaPasien,
              'baris': [
                {'barang_id': bidUtama, 'jumlah': qtyUtama},
              ],
            }),
            'tebus resep akut',
          );
          await dioKasir.post('/resep-terverifikasi/${resRsp['id']}/tebus',
              data: {'penjualan_id': pj['id']});
          totalTrx++;
          totalOmzet += (pj['total'] as num).toInt();
        }
      }

      // 2 Resep DITOLAK karena interaksi risiko tinggi (Simvastatin + Klaritromisin)
      if (d == 32 || d == 78) {
        waktuSimulasi = DateTime(tgl.year, tgl.month, tgl.day, 15, 45);
        await _cekOk(
          await dioApa.post('/resep-terverifikasi/tolak', data: {
            'nama_dokter': dokterList[1],
            'nama_pasien': d == 32 ? 'Tn. Rahmat Hidayat' : 'Ny. Kartini',
            'usia_pasien': 61,
            'satuan_usia': 'tahun',
            'daftar_obat': ['Simvastatin 20 mg', 'Klaritromisin 500 mg'],
            'peringatan_ai': ['Simvastatin + Klaritromisin (tinggi): risiko miopati/rabdomiolisis'],
            'alasan_penolakan':
                'Interaksi obat berisiko tinggi (Simvastatin + Klaritromisin), perlu konfirmasi dokter untuk penggantian antibiotik.',
          }),
          'resep ditolak',
        );
        totalResep++;
        totalResepDitolak++;
      }

      // 4d. Penjualan harian OTC (8-16 transaksi/hari, lebih ramai akhir pekan & awal bulan)
      final isWeekend = tgl.weekday == DateTime.saturday || tgl.weekday == DateTime.sunday;
      final isAwalBulan = tgl.day <= 5;
      final jumlahTrxHari = (isWeekend || isAwalBulan) ? (11 + rng.nextInt(5)) : (7 + rng.nextInt(5));

      for (int t = 0; t < jumlahTrxHari; t++) {
        final jam = 8 + ((t * 13) ~/ jumlahTrxHari).clamp(0, 12);
        final menit = rng.nextInt(55);
        waktuSimulasi = DateTime(tgl.year, tgl.month, tgl.day, jam, menit);

        final jumlahItem = 2 + rng.nextInt(3); // 2-4 item
        final dipilih = <int, int>{};
        for (int k = 0; k < jumlahItem; k++) {
          final pool = rng.nextDouble() < 0.72 ? otcFast : otcSedang;
          final o = pool[rng.nextInt(pool.length)];
          final bid = obatIdByKode[o['kode'] as String]!;
          final s = await stokTersedia(bid, tglIso);
          final sudah = dipilih[bid] ?? 0;
          final qty = 2 + rng.nextInt(4);
          if (s - sudah >= qty) {
            dipilih[bid] = sudah + qty;
          }
        }
        if (dipilih.isEmpty) continue;

        final rBayar = rng.nextDouble();
        final caraBayar = rBayar < 0.60 ? 'tunai' : (rBayar < 0.85 ? 'qris' : 'transfer');
        final pj = await _cekOk(
          await dioKasir.post('/penjualan', data: {
            'cara_bayar': caraBayar,
            'baris': dipilih.entries
                .map((e) => {'barang_id': e.key, 'jumlah': e.value})
                .toList(),
          }),
          'penjualan harian',
        );
        totalTrx++;
        totalOmzet += (pj['total'] as num).toInt();
      }

      // 4e. Opname bulanan (setiap 30 hari) & Pengajuan pengurangan barang kedaluwarsa
      if (d == 28 || d == 58 || d == 85) {
        waktuSimulasi = DateTime(tgl.year, tgl.month, tgl.day, 19, 0);
        final targetKode = d == 28 ? 'PCT-500' : (d == 58 ? 'VITC-500' : 'ANT-DOEN');
        final bRows = await db.customSelect(
          'SELECT id, stok FROM batch_barang WHERE apotek_id = ? AND barang_id = ? AND stok >= 5 ORDER BY tanggal_kedaluwarsa ASC LIMIT 1',
          variables: [Variable.withInt(apotekId), Variable.withInt(obatIdByKode[targetKode]!)],
        ).get();
        if (bRows.isNotEmpty) {
          final batchId = bRows.first.read<int>('id');
          final stokSis = bRows.first.read<int>('stok');
          final opRes = await _cekOk(
            await dioGudang.post('/opname', data: {
              'baris': [
                {
                  'batch_id': batchId,
                  'stok_fisik': stokSis - 2,
                  'keterangan': 'Kemasan rusak saat penyimpanan',
                }
              ],
            }),
            'opname bulanan',
          );
          final pgj = opRes['pengajuan_pengurangan'] as Map<String, dynamic>?;
          // Bulan 1 & 2 disahkan Apoteker; yang terakhir (d == 85) dibiarkan MENUNGGU!
          if (pgj != null && d < 85) {
            waktuSimulasi = DateTime(tgl.year, tgl.month, tgl.day, 19, 30);
            await _cekOk(
              await dioApa.post('/pengajuan-pengurangan/${pgj['id']}/putuskan', data: {
                'keputusan': 'setuju',
                'alasan': 'Terverifikasi fisik oleh Apoteker',
              }),
              'sah opname',
            );
          }
        }
      }

      // Pengajuan pengurangan batch yang sudah kedaluwarsa (hari ke-60)
      if (d == 60) {
        final expBatch = await db.customSelect(
          "SELECT id, stok FROM batch_barang WHERE apotek_id = ? AND nomor_batch = 'BTD24EXP' AND stok > 0 LIMIT 1",
          variables: [Variable.withInt(apotekId)],
        ).get();
        if (expBatch.isNotEmpty) {
          waktuSimulasi = DateTime(tgl.year, tgl.month, tgl.day, 16, 0);
          final pgj = await _cekOk(
            await dioGudang.post('/pengajuan-pengurangan', data: {
              'alasan': 'kedaluwarsa',
              'baris': [
                {
                  'batch_id': expBatch.first.read<int>('id'),
                  'jumlah': expBatch.first.read<int>('stok'),
                  'keterangan': 'Batch melewati tanggal kedaluwarsa, dimusnahkan sesuai SOP',
                }
              ],
            }),
            'pengajuan exp',
          );
          await _cekOk(
            await dioApa.post('/pengajuan-pengurangan/${pgj['id']}/putuskan', data: {
              'keputusan': 'setuju',
              'alasan': 'Berita acara pemusnahan obat kedaluwarsa telah dibuat',
            }),
            'sah pengajuan exp',
          );
        }
      }

      // 4f. Beban operasional bulanan (tanggal 27 setiap bulan) & tutup periode 2 bulan pertama
      final besok = tgl.add(const Duration(days: 1));
      final akhirBulanIni = besok.month != tgl.month;
      if (tgl.day == 27 || (d == 89 && tgl.day < 27)) {
        waktuSimulasi = DateTime(tgl.year, tgl.month, tgl.day, 17, 0);
        for (final beb in bebanBulanan) {
          final jml = (beb['jumlah'] as num).toInt();
          await _cekOk(
            await dioOwner.post('/jurnal-manual', data: {
              'jenis': 'beban',
              'keterangan': '${beb['keterangan']} (${_isoBulan(tgl)})',
              'baris': [
                {'akun_kode': beb['akun_kode'], 'debit': jml, 'kredit': 0},
                {'akun_kode': '1120', 'debit': 0, 'kredit': jml},
              ],
            }),
            'beban bulanan',
          );
        }
      }
      if (akhirBulanIni && _isoBulan(tgl) != _isoBulan(hariAkhir)) {
        waktuSimulasi = DateTime(tgl.year, tgl.month, tgl.day, 22, 0);
        await _cekOk(
          await dioOwner.post('/periode/${_isoBulan(tgl)}/tutup'),
          'tutup periode',
        );
      }
    }

    onProgres?.call('Menyiapkan defekta, surat pesanan, dan validasi...', 0.92);

    // 5. Pastikan ada 2 barang defekta (menipis/habis) lewat pengajuan sah & buat 1 Surat Pesanan
    waktuSimulasi = hariAkhir;
    for (final kodeDef in const ['ALP-100', 'KLR-500']) {
      final bid = obatIdByKode[kodeDef]!;
      final bRows = await db.customSelect(
        'SELECT id, stok FROM batch_barang WHERE apotek_id = ? AND barang_id = ? AND stok > 3 ORDER BY tanggal_kedaluwarsa ASC LIMIT 1',
        variables: [Variable.withInt(apotekId), Variable.withInt(bid)],
      ).get();
      if (bRows.isNotEmpty) {
        final s = bRows.first.read<int>('stok');
        final kurangi = s - 3; // sisakan 3 strip (di bawah stok_minimum 8-10)
        if (kurangi > 0) {
          final pgj = await _cekOk(
            await dioGudang.post('/pengajuan-pengurangan', data: {
              'alasan': 'retur_pemasok',
              'baris': [
                {
                  'batch_id': bRows.first.read<int>('id'),
                  'jumlah': kurangi,
                  'keterangan': 'Retur kemasan penyok ke PBF',
                }
              ],
            }),
            'retur $kodeDef',
          );
          await _cekOk(
            await dioApa.post('/pengajuan-pengurangan/${pgj['id']}/putuskan', data: {
              'keputusan': 'setuju',
              'alasan': 'Disetujui untuk retur ke PBF',
            }),
            'sah retur $kodeDef',
          );
        }
      }
    }

    // Buat 2 Surat Pesanan dari defekta
    await _cekOk(
      await dioGudang.post('/surat-pesanan', data: {
        'pemasok_id': pemasokByKode['PBF-NSF'],
        'jenis': 'reguler',
        'catatan': 'Restock defekta Allopurinol 100 mg',
      }),
      'sp 1',
    );
    await _cekOk(
      await dioGudang.post('/surat-pesanan', data: {
        'pemasok_id': pemasokByKode['PBF-PRH'],
        'jenis': 'reguler',
        'catatan': 'Restock defekta Klaritromisin 500 mg',
      }),
      'sp 2',
    );

    // 6. VALIDASI OTOMATIS WAJIB (gagal keras jika ada pelanggaran!)
    final ringkasan = await validasiDataDemo(
      apotekId: apotekId,
      dioOwner: dioOwner,
      periodeKini: _isoBulan(hariAkhir),
    );

    sw.stop();
    onProgres?.call('Selesai!', 1.0);

    return RingkasanDemoHasil(
      jumlahBarang: obatList.length,
      jumlahTransaksi: totalTrx,
      jumlahResep: totalResep,
      jumlahResepDitolak: totalResepDitolak,
      omzetTotal: totalOmzet,
      labaBulanIni: ringkasan.labaBulanIni,
      jumlahUtangAktif: ringkasan.utangAktif,
      jumlahDefekta: ringkasan.defekta,
      jumlahNearExpired: ringkasan.nearExpired,
      durasiMs: sw.elapsedMilliseconds,
    );
  }

  Future<({int labaBulanIni, int utangAktif, int defekta, int nearExpired})>
      validasiDataDemo({
    required int apotekId,
    required Dio dioOwner,
    required String periodeKini,
  }) async {
    // 1. Tidak ada stok negatif
    final negStok = (await db.customSelect(
      'SELECT COUNT(*) AS c FROM batch_barang WHERE apotek_id = ? AND stok < 0',
      variables: [Variable.withInt(apotekId)],
    ).get()).first.read<int>('c');
    if (negStok > 0) throw StateError('Validasi demo gagal: ditemukan $negStok batch dengan stok negatif.');

    // 2. Harga jual selalu > harga beli di setiap batch
    final hargaSalah = (await db.customSelect(
      '''SELECT COUNT(*) AS c FROM batch_barang bb
         JOIN barang b ON b.id = bb.barang_id
         WHERE bb.apotek_id = ? AND b.harga_jual <= bb.harga_beli''',
      variables: [Variable.withInt(apotekId)],
    ).get()).first.read<int>('c');
    if (hargaSalah > 0) throw StateError('Validasi demo gagal: ada $hargaSalah barang dengan harga jual <= harga beli.');

    // 3. ED tidak lebih awal dari tanggal terima faktur
    final edSalah = (await db.customSelect(
      '''SELECT COUNT(*) AS c FROM baris_penerimaan bp
         JOIN penerimaan p ON p.id = bp.penerimaan_id
         WHERE p.apotek_id = ? AND bp.tanggal_kedaluwarsa < p.tanggal_faktur''',
      variables: [Variable.withInt(apotekId)],
    ).get()).first.read<int>('c');
    if (edSalah > 0) throw StateError('Validasi demo gagal: ada $edSalah batch dengan ED lebih awal dari tanggal faktur.');

    // 4. Obat keras/prekursor/psikotropika/narkotika tidak pernah terjual tanpa resep
    final kerasTanpaResep = (await db.customSelect(
      '''SELECT COUNT(*) AS c FROM baris_penjualan bp
         JOIN penjualan p ON p.id = bp.penjualan_id
         JOIN barang b ON b.id = bp.barang_id
         WHERE p.apotek_id = ?
           AND b.golongan IN ('keras', 'prekursor', 'psikotropika', 'narkotika')
           AND (p.resep_nomor IS NULL OR TRIM(p.resep_nomor) = '')''',
      variables: [Variable.withInt(apotekId)],
    ).get()).first.read<int>('c');
    if (kerasTanpaResep > 0) {
      throw StateError('Validasi demo gagal: ada $kerasTanpaResep baris penjualan obat keras/prekursor tanpa resep.');
    }

    // 5. Neraca saldo seimbang & kas tidak negatif
    final ns = await _cekOk(
      await dioOwner.get('/laporan-keuangan/neraca-saldo', queryParameters: {'periode': periodeKini}),
      'validasi neraca saldo',
    );
    if (ns['seimbang'] != true || ns['total_debit'] != ns['total_kredit']) {
      throw StateError('Validasi demo gagal: neraca saldo tidak seimbang (${ns['total_debit']} vs ${ns['total_kredit']}).');
    }
    final barisNs = (ns['baris'] as List).cast<Map<String, dynamic>>();
    final kasRow = barisNs.where((b) => b['akun_kode'] == '1110').toList();
    if (kasRow.isNotEmpty && ((kasRow.first['kredit'] as num?)?.toInt() ?? 0) > 0) {
      throw StateError('Validasi demo gagal: saldo kas (1110) bersaldo kredit / minus.');
    }

    // 6. Angka kartu beranda == angka di halaman tujuan
    final ringkasan = await _cekOk(await dioOwner.get('/ringkasan'), 'validasi ringkasan');
    final defRes = await dioOwner.get('/laporan/defekta');
    final defList = (defRes.data['data'] as List);
    if (ringkasan['defekta_barang'] != defList.length) {
      throw StateError('Validasi demo gagal: kartu defekta (${ringkasan['defekta_barang']}) != daftar defekta (${defList.length}).');
    }

    final lr = await _cekOk(
      await dioOwner.get('/laporan-keuangan/laba-rugi', queryParameters: {'periode': periodeKini}),
      'validasi laba rugi',
    );
    final insight = await _cekOk(await dioOwner.get('/ai/insight'), 'validasi insight');
    final labaKartu = ((insight['ringkasan'] as Map)['laba_bulan_ini'] as num).toInt();
    final labaLaporan = (lr['laba_bersih'] as num).toInt();
    if (labaKartu != labaLaporan) {
      throw StateError('Validasi demo gagal: kartu Laba Bulan Ini ($labaKartu) != Laba Rugi ($labaLaporan).');
    }

    final utangAktif = (await db.customSelect(
      "SELECT COUNT(*) AS c FROM utang_pemasok WHERE apotek_id = ? AND status <> 'lunas'",
      variables: [Variable.withInt(apotekId)],
    ).get()).first.read<int>('c');

    return (
      labaBulanIni: labaLaporan,
      utangAktif: utangAktif,
      defekta: defList.length,
      nearExpired: (ringkasan['near_expired_batch'] as num).toInt(),
    );
  }

  Future<Map<String, dynamic>> _cekOk(Response res, String label) async {
    if (res.statusCode == null || res.statusCode! >= 400) {
      throw StateError('Demo generator gagal pada $label (${res.statusCode}): ${res.data}');
    }
    final data = (res.data as Map<String, dynamic>)['data'];
    return data is Map<String, dynamic> ? data : <String, dynamic>{};
  }

  String _isoTanggal(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String _isoBulan(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}';
}
