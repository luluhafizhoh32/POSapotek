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
  final int jumlahPasienKronis;
  final int omzetTotal;
  final int omzetHarianMin;
  final int omzetHarianRata;
  final int omzetHarianMaks;
  final int trxHarian30Min;
  final int trxHarian30Rata;
  final int trxHarian30Maks;
  final Map<String, int> komposisiBayar;
  final Map<String, int> labaPerBulan;
  final int labaBulanIni;
  final int jumlahUtangAktif;
  final int totalUtangAktif;
  final int jumlahDefekta;
  final int jumlahNearExpired;
  final int jumlahForecast;
  final int durasiMs;

  const RingkasanDemoHasil({
    required this.jumlahBarang,
    required this.jumlahTransaksi,
    required this.jumlahResep,
    required this.jumlahResepDitolak,
    required this.jumlahPasienKronis,
    required this.omzetTotal,
    required this.omzetHarianMin,
    required this.omzetHarianRata,
    required this.omzetHarianMaks,
    required this.trxHarian30Min,
    required this.trxHarian30Rata,
    required this.trxHarian30Maks,
    required this.komposisiBayar,
    required this.labaPerBulan,
    required this.labaBulanIni,
    required this.jumlahUtangAktif,
    required this.totalUtangAktif,
    required this.jumlahDefekta,
    required this.jumlahNearExpired,
    required this.jumlahForecast,
    required this.durasiMs,
  });

  String ringkasanSingkatUi() {
    final detik = (durasiMs / 1000).toStringAsFixed(1);
    return 'Data demo 90 hari siap dalam $detik detik:\n'
        '• $jumlahBarang obat · $jumlahTransaksi transaksi · $jumlahResep resep ($jumlahPasienKronis pasien kronis)\n'
        '• Omzet harian rata-rata Rp ${_rp(omzetHarianRata)} (total Rp ${_rp(omzetTotal)})\n'
        '• Defekta: $jumlahDefekta · Near-Expired: $jumlahNearExpired · Utang PBF aktif: $jumlahUtangAktif';
  }

  String laporanKualitasTeks() {
    final buf = StringBuffer();
    buf.writeln('=== LAPORAN KUALITAS DATA DEMO 90 HARI ===');
    buf.writeln('Durasi generate        : ${(durasiMs / 1000).toStringAsFixed(2)} detik');
    buf.writeln('Katalog obat           : $jumlahBarang obat');
    buf.writeln('Total transaksi (90h)  : $jumlahTransaksi transaksi');
    buf.writeln('Trx/hari (30h terakhir): min $trxHarian30Min / rata $trxHarian30Rata / maks $trxHarian30Maks');
    buf.writeln('Omzet total (90h)      : Rp ${_rp(omzetTotal)}');
    buf.writeln('Omzet harian           : min Rp ${_rp(omzetHarianMin)} / rata Rp ${_rp(omzetHarianRata)} / maks Rp ${_rp(omzetHarianMaks)}');
    buf.writeln('Resep                  : $jumlahResep total ($jumlahResepDitolak ditolak interaksi tinggi, $jumlahPasienKronis pasien kronis)');
    buf.writeln('Komposisi metode bayar : ${komposisiBayar.entries.map((e) => '${e.key}=${e.value}%').join(', ')}');
    buf.writeln('Laba bersih per bulan  : ${labaPerBulan.entries.map((e) => '${e.key}: Rp ${_rp(e.value)}').join(' | ')}');
    buf.writeln('Utang PBF aktif        : $jumlahUtangAktif faktur (Rp ${_rp(totalUtangAktif)})');
    buf.writeln('Defekta / Near-Expired : $jumlahDefekta barang / $jumlahNearExpired batch');
    buf.writeln('AI Demand Forecast     : $jumlahForecast barang');
    return buf.toString();
  }

  static String _rp(int n) {
    final neg = n < 0;
    final s = n.abs().toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
      buf.write(s[i]);
    }
    return neg ? '-$buf' : '$buf';
  }

  Map<String, dynamic> toJson() => {
        'jumlah_barang': jumlahBarang,
        'jumlah_transaksi': jumlahTransaksi,
        'jumlah_resep': jumlahResep,
        'jumlah_resep_ditolak': jumlahResepDitolak,
        'jumlah_pasien_kronis': jumlahPasienKronis,
        'omzet_total': omzetTotal,
        'omzet_harian_min': omzetHarianMin,
        'omzet_harian_rata': omzetHarianRata,
        'omzet_harian_maks': omzetHarianMaks,
        'trx_harian_30_min': trxHarian30Min,
        'trx_harian_30_rata': trxHarian30Rata,
        'trx_harian_30_maks': trxHarian30Maks,
        'komposisi_bayar': komposisiBayar,
        'laba_per_bulan': labaPerBulan,
        'laba_bulan_ini': labaBulanIni,
        'jumlah_utang_aktif': jumlahUtangAktif,
        'total_utang_aktif': totalUtangAktif,
        'jumlah_defekta': jumlahDefekta,
        'jumlah_near_expired': jumlahNearExpired,
        'jumlah_forecast': jumlahForecast,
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

  /// Menghapus data demo lama (jika ada) lalu mengisi skenario 90 hari sampai saat ini.
  Future<RingkasanDemoHasil> jalankan({
    required int apotekId,
    DateTime? tanggalAcuan,
    void Function(String pesan, double progres)? onProgres,
  }) async {
    final sw = Stopwatch()..start();
    final acuan = tanggalAcuan ?? DateTime.now();
    final hariAkhir = DateTime(acuan.year, acuan.month, acuan.day);
    final hariAwal = hariAkhir.subtract(const Duration(days: 89));

    final skenario = await muatSkenarioJson();
    final seed = (skenario['seed_acak'] as num?)?.toInt() ?? 2026;
    final rng = Random(seed);

    onProgres?.call('Menyiapkan akun, aset tetap, dan saldo awal...', 0.05);

    await db.pastikanAkunDemoTersedia(apotekId);

    DateTime waktuSimulasi = DateTime(hariAwal.year, hariAwal.month, hariAwal.day, 8, 5);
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

    // 1. Saldo awal, pemasok, katalog 30 obat, aset tetap & anggaran (dalam 1 transaksi awal)
    final pemasokByKode = <String, int>{};
    final obatList = (skenario['obat'] as List).cast<Map<String, dynamic>>();
    final obatByKode = <String, Map<String, dynamic>>{};
    final obatIdByKode = <String, int>{};
    final edAwal = DateTime(hariAkhir.year + 2, hariAkhir.month, 15).toIso8601String().substring(0, 10);

    await db.transaction(() async {
      await _cekOk(
        await dioOwner.post('/saldo-awal', data: {
          'kas': 55000000,
          'bank': 95000000,
          'utang': 0,
        }),
        'saldo-awal',
      );

      for (final raw in (skenario['pemasok'] as List)) {
        final p = raw as Map<String, dynamic>;
        final res = await _cekOk(await dioGudang.post('/pemasok', data: p), 'pemasok');
        pemasokByKode[p['kode'] as String] = (res['id'] as num).toInt();
      }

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

      // Aset tetap & anggaran bulan berjalan
      for (final a in ((skenario['aset_tetap'] as List?) ?? const [])) {
        final m = a as Map<String, dynamic>;
        await _cekOk(
          await dioOwner.post('/aset-tetap', data: {
            ...m,
            'tanggal_perolehan': _isoTanggal(hariAwal),
          }),
          'aset tetap',
        );
      }
      final periodeKini = _isoBulan(hariAkhir);
      for (final ang in ((skenario['anggaran_bulanan'] as List?) ?? const [])) {
        final m = ang as Map<String, dynamic>;
        await _cekOk(
          await dioOwner.post('/anggaran', data: {
            'periode': periodeKini,
            'akun_kode': m['akun_kode'],
            'nominal_anggaran': m['nominal_anggaran'],
          }),
          'anggaran',
        );
      }
    });

    onProgres?.call('Membuat riwayat transaksi 90 hari...', 0.12);

    final otcFast = obatList
        .where((o) =>
            (o['golongan'] == 'bebas' || o['golongan'] == 'bebas_terbatas') &&
            o['kecepatan'] == 'fast')
        .toList();
    final otcSedang = obatList
        .where((o) =>
            (o['golongan'] == 'bebas' || o['golongan'] == 'bebas_terbatas') &&
            o['kecepatan'] != 'fast')
        .toList();
    final otcHujan = obatList
        .where((o) =>
            (o['golongan'] == 'bebas' || o['golongan'] == 'bebas_terbatas') &&
            o['musiman'] == 'hujan')
        .toList();

    final dokterList = (skenario['dokter'] as List).cast<String>();
    final pasienFiktif =
        ((skenario['pasien_fiktif'] as List?) ?? const []).cast<Map<String, dynamic>>();
    final pasienDewasa = pasienFiktif.where((p) => (p['usia'] as num) >= 18).toList();
    final pasienAnak = pasienFiktif.where((p) => (p['usia'] as num) < 18).toList();
    final pasienKronis =
        (skenario['pasien_kronis'] as List).cast<Map<String, dynamic>>();
    final bebanBulanan =
        (skenario['beban_bulanan'] as List).cast<Map<String, dynamic>>();

    final nearExpEd1 =
        hariAkhir.add(const Duration(days: 35)).toIso8601String().substring(0, 10);
    final nearExpEd2 =
        hariAkhir.add(const Duration(days: 62)).toIso8601String().substring(0, 10);
    final expiredEd =
        hariAwal.add(const Duration(days: 55)).toIso8601String().substring(0, 10);

    // 3 barang yang sengaja dibiarkan defekta di 18 hari terakhir
    const biarDefekta = {'ALP-100', 'BTD-30', 'KLR-500'};
    // 2 hari sepi sengaja dalam 30 hari terakhir (mis. hujan deras / libur lokal)
    const hariSepi = {19, 47, 73, 83};

    int totalTrx = 0;
    int totalResep = 0;
    int totalResepDitolak = 0;
    int totalOmzet = 0;
    int poCounter = 1;
    int refCounter = 1000;
    final utangTertundaIds = <({int id, DateTime jatuhTempo})>[];
    final omzetPerHari = <int>[];
    final trxPerHari = <int>[];
    final periodeTerlihat = <String>{};

    Future<int> stokTersedia(int barangId, String hariIso) async {
      final r = (await db.customSelect(
        'SELECT COALESCE(SUM(stok), 0) AS s FROM batch_barang WHERE apotek_id = ? AND barang_id = ? AND stok > 0 AND tanggal_kedaluwarsa >= ?',
        variables: [
          Variable.withInt(apotekId),
          Variable.withInt(barangId),
          Variable.withString(hariIso),
        ],
      ).get()).first;
      return r.read<int>('s');
    }

    ({String cara, String? ref, String? bankEdc}) pilihMetodeBayar(String tglIso) {
      final r = rng.nextDouble();
      refCounter++;
      if (r < 0.55) {
        return (cara: 'tunai', ref: null, bankEdc: null);
      } else if (r < 0.85) {
        return (
          cara: 'qris',
          ref: 'QRIS-${tglIso.replaceAll('-', '')}-$refCounter',
          bankEdc: null,
        );
      } else if (r < 0.95) {
        final bank = refCounter.isEven ? 'BCA' : 'BRI';
        return (
          cara: 'debit',
          ref: 'EDC-$bank-${refCounter.toString().padLeft(6, '0')}',
          bankEdc: bank,
        );
      } else {
        return (
          cara: 'transfer',
          ref: 'TRF-${tglIso.replaceAll('-', '')}-$refCounter',
          bankEdc: 'BRI',
        );
      }
    }

    DateTime buatWaktuTransaksi(DateTime tgl, bool adalahHariIni, int idx, int totalHari) {
      if (adalahHariIni) {
        // Jangan pernah melewati waktu acuan saat ini!
        final batasMenit = (acuan.hour * 60 + acuan.minute - 2).clamp(15, 20 * 60 + 55);
        final mulaiMenit = batasMenit > 8 * 60 + 30 ? 8 * 60 : 5;
        final rentang = (batasMenit - mulaiMenit).clamp(10, 1200);
        final m = mulaiMenit + ((idx * rentang) ~/ totalHari.clamp(1, 100));
        return DateTime(tgl.year, tgl.month, tgl.day, m ~/ 60, m % 60, rng.nextInt(55));
      }
      // Pola puncak realistis: 35% pagi (08-10), 25% siang (11-15), 40% sore-malam (16-20)
      final p = rng.nextDouble();
      int jam;
      if (p < 0.35) {
        jam = 8 + rng.nextInt(3); // 08-10
      } else if (p < 0.60) {
        jam = 11 + rng.nextInt(5); // 11-15
      } else {
        jam = 16 + rng.nextInt(5); // 16-20
      }
      return DateTime(tgl.year, tgl.month, tgl.day, jam, rng.nextInt(60), rng.nextInt(55));
    }

    // 4. Loop simulasi 90 hari — dibungkus 1 transaksi SQLite per hari agar < 20 detik!
    for (int d = 0; d < 90; d++) {
      final tgl = hariAwal.add(Duration(days: d));
      final tglIso = _isoTanggal(tgl);
      final adalahHariIni = d == 89;
      final adalahMusimHujan = tgl.month >= 11 || tgl.month <= 3;
      periodeTerlihat.add(_isoBulan(tgl));

      if (d % 9 == 0) {
        final pct = 0.14 + (d / 90.0) * 0.78;
        onProgres?.call('Membuat riwayat transaksi 90 hari... ${(pct * 100).round()}%', pct);
      }

      int omzetHari = 0;
      int trxHari = 0;

      await db.transaction(() async {
        // 4a. PO Penerimaan otomatis (2-3x/minggu saat stok menipis, + batch exp & near-expired)
        if (d == 2) {
          waktuSimulasi = DateTime(tgl.year, tgl.month, tgl.day, 8, 30);
          await _cekOk(
            await dioGudang.post('/penerimaan', data: {
              'pemasok_id': pemasokByKode['PBF-SAO'],
              'nomor_faktur': 'FAK-SAO-${poCounter++}',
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
          waktuSimulasi = DateTime(tgl.year, tgl.month, tgl.day, 8, 45);
          await _cekOk(
            await dioGudang.post('/penerimaan', data: {
              'pemasok_id': pemasokByKode['PBF-PRH'],
              'nomor_faktur': 'FAK-PRH-${poCounter++}',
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
        } else if (d > 3 && d < 88 && (tgl.weekday == DateTime.monday || tgl.weekday == DateTime.thursday || tgl.weekday == DateTime.saturday)) {
          waktuSimulasi = DateTime(tgl.year, tgl.month, tgl.day, 8, 15);
          // Kelompokkan per pemasok utama untuk obat yang stoknya mulai turun
          final perPemasok = <String, List<Map<String, dynamic>>>{};
          final edBaru = DateTime(tgl.year + 2, ((tgl.month + (d % 6)) % 12) + 1, 20)
              .toIso8601String()
              .substring(0, 10);
          for (final o in obatList) {
            final kode = o['kode'] as String;
            if (d >= 72 && biarDefekta.contains(kode)) continue;
            final bid = obatIdByKode[kode]!;
            final s = await stokTersedia(bid, tglIso);
            final minS = (o['stok_minimum'] as num).toInt();
            if (s < minS * 3) {
              final qtyPesan = (minS * 4) - s + 20;
              final pbfKode = o['pemasok_kode'] as String;
              perPemasok.putIfAbsent(pbfKode, () => []).add({
                'barang_id': bid,
                'nomor_batch': '${kode.replaceAll('-', '')}${tgl.month.toString().padLeft(2, '0')}B$poCounter',
                'tanggal_kedaluwarsa': edBaru,
                'jumlah': qtyPesan,
                'harga_beli': o['harga_beli'],
              });
            }
          }
          for (final entry in perPemasok.entries) {
            if (entry.value.isEmpty) continue;
            await _cekOk(
              await dioGudang.post('/penerimaan', data: {
                'pemasok_id': pemasokByKode[entry.key],
                'nomor_faktur': 'FAK-${entry.key.split('-').last}-${poCounter++}',
                'tanggal_faktur': tglIso,
                'baris': entry.value,
              }),
              'penerimaan rutin ${entry.key}',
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

        // 4b. Lunasi utang PBF yang sudah jatuh tempo (sisakan beberapa utang terbaru aktif)
        for (final u in List.of(utangTertundaIds)) {
          if (!u.jatuhTempo.isAfter(tgl) && d < 84) {
            waktuSimulasi = DateTime(tgl.year, tgl.month, tgl.day, 9, 10);
            await _cekOk(
              await dioOwner.post('/utang-pemasok/${u.id}/bayar', data: {'cara_bayar': 'transfer'}),
              'bayar utang ${u.id}',
            );
            utangTertundaIds.remove(u);
          }
        }

        // 4c. Resep kronis bulanan (10 pasien di tanggal berbeda setiap bulan)
        for (final pk in pasienKronis) {
          if ((pk['hari_tebus'] as num).toInt() != tgl.day) continue;
          waktuSimulasi = buatWaktuTransaksi(tgl, adalahHariIni, 1, 20);
          final obatKodes = (pk['obat'] as List).cast<String>();
          final jmls = (pk['jumlah'] as List).cast<int>();
          final barisJual = <Map<String, dynamic>>[];
          final namaObat = <String>[];
          bool cukup = true;
          for (int i = 0; i < obatKodes.length; i++) {
            final bid = obatIdByKode[obatKodes[i]]!;
            if (await stokTersedia(bid, tglIso) < jmls[i]) {
              cukup = false;
              break;
            }
            barisJual.add({'barang_id': bid, 'jumlah': jmls[i]});
            namaObat.add(obatByKode[obatKodes[i]]!['nama'] as String);
          }
          if (!cukup) continue;

          final resRsp = await _cekOk(
            await dioApa.post('/resep-terverifikasi', data: {
              'nama_dokter': dokterList[rng.nextInt(dokterList.length)],
              'nama_pasien': pk['nama'],
              'usia_pasien': pk['usia'],
              'satuan_usia': 'tahun',
              'daftar_obat': namaObat,
              'peringatan_ai': obatKodes.contains('SMV-20') && obatKodes.contains('AML-5')
                  ? ['Simvastatin + Amlodipin (sedang): pantau nyeri otot']
                  : const <String>[],
              'catatan_klinis': pk['catatan'],
            }),
            'resep kronis',
          );
          totalResep++;
          final bayar = pilihMetodeBayar(tglIso);
          final pj = await _cekOk(
            await dioKasir.post('/penjualan', data: {
              'cara_bayar': bayar.cara,
              if (bayar.ref != null) 'referensi_pembayaran': bayar.ref,
              if (bayar.bankEdc != null) 'bank_edc': bayar.bankEdc,
              'resep_nomor': resRsp['nomor_resep'],
              'resep_pasien': pk['nama'],
              'baris': barisJual,
            }),
            'tebus resep kronis',
          );
          await dioKasir.post('/resep-terverifikasi/${resRsp['id']}/tebus',
              data: {'penjualan_id': pj['id']});
          final tot = (pj['total'] as num).toInt();
          totalTrx++;
          trxHari++;
          totalOmzet += tot;
          omzetHari += tot;
        }

        // 4d. Resep akut harian (2-5 resep per hari, bervariasi)
        final jmlResepAkut = hariSepi.contains(d) ? 2 : (2 + rng.nextInt(4));
        const paketResepAkut = [
          (['AMX-500', 'PCT-500'], [2, 1], 'Antibiotik 3x1 selama 5 hari + antipiretik bila demam'),
          (['CFD-500', 'ASM-500'], [2, 1], 'Cefadroxil 2x1 habis 5 hari + analgesik setelah makan'),
          (['OMP-20', 'ANT-DOEN'], [2, 1], 'Terapi dispepsia: Omeprazole 1x1 sebelum makan pagi'),
          (['ASM-500', 'VITC-500'], [1, 1], 'Analgesik nyeri otot/sendi + suplemen daya tahan'),
          (['DMC-PSE', 'VITC-500'], [1, 1], 'Resep flu dengan prekursor pseudoefedrin, 3x1 sesudah makan'),
          (['AMX-500', 'SNM-SYR'], [1, 1], 'Resep anak: dosis sesuai berat badan (konsultasi dokter anak)'),
        ];
        for (int rIdx = 0; rIdx < jmlResepAkut; rIdx++) {
          final paket = paketResepAkut[rng.nextInt(paketResepAkut.length)];
          final adalahAnak = paket.$1.contains('SNM-SYR');
          final pasienPool = adalahAnak ? pasienAnak : pasienDewasa;
          final pasien = pasienPool[rng.nextInt(pasienPool.length)];
          waktuSimulasi = buatWaktuTransaksi(tgl, adalahHariIni, rIdx + 2, 25);

          final barisJual = <Map<String, dynamic>>[];
          final namaObat = <String>[];
          bool cukup = true;
          for (int i = 0; i < paket.$1.length; i++) {
            final bid = obatIdByKode[paket.$1[i]]!;
            if (await stokTersedia(bid, tglIso) < paket.$2[i]) {
              cukup = false;
              break;
            }
            barisJual.add({'barang_id': bid, 'jumlah': paket.$2[i]});
            namaObat.add(obatByKode[paket.$1[i]]!['nama'] as String);
          }
          if (!cukup) continue;

          final resRsp = await _cekOk(
            await dioApa.post('/resep-terverifikasi', data: {
              'nama_dokter': adalahAnak ? dokterList.last : dokterList[rng.nextInt(dokterList.length - 1)],
              'nama_pasien': pasien['nama'],
              'usia_pasien': pasien['usia'],
              'satuan_usia': 'tahun',
              'daftar_obat': namaObat,
              'catatan_klinis': paket.$3,
            }),
            'resep akut',
          );
          totalResep++;
          final bayar = pilihMetodeBayar(tglIso);
          final pj = await _cekOk(
            await dioKasir.post('/penjualan', data: {
              'cara_bayar': bayar.cara,
              if (bayar.ref != null) 'referensi_pembayaran': bayar.ref,
              if (bayar.bankEdc != null) 'bank_edc': bayar.bankEdc,
              'resep_nomor': resRsp['nomor_resep'],
              'resep_pasien': pasien['nama'],
              'baris': barisJual,
            }),
            'tebus resep akut',
          );
          await dioKasir.post('/resep-terverifikasi/${resRsp['id']}/tebus',
              data: {'penjualan_id': pj['id']});
          final tot = (pj['total'] as num).toInt();
          totalTrx++;
          trxHari++;
          totalOmzet += tot;
          omzetHari += tot;
        }

        // 2 Resep DITOLAK karena interaksi risiko tinggi (Simvastatin + Klaritromisin)
        if (d == 32 || d == 78) {
          waktuSimulasi = buatWaktuTransaksi(tgl, adalahHariIni, 10, 20);
          await _cekOk(
            await dioApa.post('/resep-terverifikasi/tolak', data: {
              'nama_dokter': dokterList[1],
              'nama_pasien': d == 32 ? 'Tn. Rahmat Hidayat' : 'Ny. Kartini Wijaya',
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

        // 4e. Penjualan OTC harian realistis
        final isWeekend = tgl.weekday == DateTime.saturday || tgl.weekday == DateTime.sunday;
        final isAwalBulan = tgl.day <= 5;
        final targetOtc = hariSepi.contains(d)
            ? (10 + rng.nextInt(4)) // total 12-16 trx di hari sepi
            : (isWeekend || isAwalBulan)
                ? (30 + rng.nextInt(11)) // total 34-45 trx
                : (22 + rng.nextInt(11)); // total 25-36 trx

        for (int t = 0; t < targetOtc; t++) {
          waktuSimulasi = buatWaktuTransaksi(tgl, adalahHariIni, t, targetOtc);

          // Komposisi basket: 55% 1 item, 30% 2 item, 15% 3-4 item
          final rb = rng.nextDouble();
          final jumlahItem = rb < 0.55 ? 1 : (rb < 0.85 ? 2 : (3 + rng.nextInt(2)));
          final dipilih = <int, int>{};

          for (int k = 0; k < jumlahItem; k++) {
            final rp = rng.nextDouble();
            final List<Map<String, dynamic>> pool;
            if (adalahMusimHujan && rp < 0.30 && otcHujan.isNotEmpty) {
              pool = otcHujan;
            } else if (rp < 0.65) {
              pool = otcFast;
            } else {
              pool = otcSedang;
            }
            final o = pool[rng.nextInt(pool.length)];
            final kode = o['kode'] as String;
            if (d >= 72 && biarDefekta.contains(kode)) continue;
            final bid = obatIdByKode[kode]!;
            final s = await stokTersedia(bid, tglIso);
            final sudah = dipilih[bid] ?? 0;

            int qty;
            if (o['satuan'] == 'sachet') {
              // Sachet (Tolak Angin / Oralit): 3-5 sachet, sesekali 12 sachet untuk acara
              qty = rng.nextDouble() < 0.05 ? 12 : (3 + rng.nextInt(3));
            } else if (o['satuan'] == 'botol') {
              qty = rng.nextDouble() < 0.78 ? 1 : 2;
            } else {
              // Umumnya 1-2 strip, kadang 3
              final rq = rng.nextDouble();
              qty = rq < 0.55 ? 1 : (rq < 0.88 ? 2 : 3);
            }
            if (s - sudah >= qty) {
              dipilih[bid] = sudah + qty;
            }
          }
          if (dipilih.isEmpty) continue;

          final bayar = pilihMetodeBayar(tglIso);
          final pj = await _cekOk(
            await dioKasir.post('/penjualan', data: {
              'cara_bayar': bayar.cara,
              if (bayar.ref != null) 'referensi_pembayaran': bayar.ref,
              if (bayar.bankEdc != null) 'bank_edc': bayar.bankEdc,
              'baris': dipilih.entries
                  .map((e) => {'barang_id': e.key, 'jumlah': e.value})
                  .toList(),
            }),
            'penjualan harian',
          );
          final tot = (pj['total'] as num).toInt();
          totalTrx++;
          trxHari++;
          totalOmzet += tot;
          omzetHari += tot;
        }

        // 4f. Opname bulanan (selisih kecil 1-2 unit; yang terakhir dibiarkan menunggu)
        if (d == 28 || d == 58 || d == 85) {
          waktuSimulasi = DateTime(tgl.year, tgl.month, tgl.day, 19, 15);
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
                    'keterangan': 'Kemasan rusak saat penyimpanan rak',
                  }
                ],
              }),
              'opname bulanan',
            );
            final pgj = opRes['pengajuan_pengurangan'] as Map<String, dynamic>?;
            if (pgj != null && d < 85) {
              waktuSimulasi = DateTime(tgl.year, tgl.month, tgl.day, 19, 45);
              await _cekOk(
                await dioApa.post('/pengajuan-pengurangan/${pgj['id']}/putuskan', data: {
                  'keputusan': 'setuju',
                  'alasan': 'Terverifikasi fisik oleh Apoteker Penanggung Jawab',
                }),
                'sah opname',
              );
            }
          }
        }

        // Pengajuan pengurangan batch kedaluwarsa (hari ke-60)
        if (d == 60) {
          final expBatch = await db.customSelect(
            "SELECT id, stok FROM batch_barang WHERE apotek_id = ? AND nomor_batch = 'BTD24EXP' AND stok > 0 LIMIT 1",
            variables: [Variable.withInt(apotekId)],
          ).get();
          if (expBatch.isNotEmpty) {
            waktuSimulasi = DateTime(tgl.year, tgl.month, tgl.day, 16, 10);
            final pgj = await _cekOk(
              await dioGudang.post('/pengajuan-pengurangan', data: {
                'alasan': 'kedaluwarsa',
                'baris': [
                  {
                    'batch_id': expBatch.first.read<int>('id'),
                    'jumlah': expBatch.first.read<int>('stok'),
                    'keterangan': 'Melewati tanggal kedaluwarsa, dimusnahkan sesuai SOP',
                  }
                ],
              }),
              'pengajuan exp',
            );
            waktuSimulasi = DateTime(tgl.year, tgl.month, tgl.day, 16, 40);
            await _cekOk(
              await dioApa.post('/pengajuan-pengurangan/${pgj['id']}/putuskan', data: {
                'keputusan': 'setuju',
                'alasan': 'Berita acara pemusnahan obat kedaluwarsa ditandatangani',
              }),
              'sah pengajuan exp',
            );
          }
        }

        // 4g. Beban operasional rinci + penyusutan aset tetap + tutup periode 2 bulan pertama
        final besok = tgl.add(const Duration(days: 1));
        final akhirBulanIni = besok.month != tgl.month;
        if (tgl.day == 27 || (adalahHariIni && tgl.day < 27)) {
          waktuSimulasi = adalahHariIni
              ? DateTime(tgl.year, tgl.month, tgl.day, acuan.hour, (acuan.minute - 1).clamp(0, 59))
              : DateTime(tgl.year, tgl.month, tgl.day, 17, 30);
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
          await _cekOk(
            await dioOwner.post('/aset-tetap/susutkan', data: {'periode': _isoBulan(tgl)}),
            'penyusutan aset',
          );
        }
        if (akhirBulanIni && _isoBulan(tgl) != _isoBulan(hariAkhir)) {
          waktuSimulasi = DateTime(tgl.year, tgl.month, tgl.day, 21, 30);
          await _cekOk(
            await dioOwner.post('/periode/${_isoBulan(tgl)}/tutup'),
            'tutup periode',
          );
        }
      });

      omzetPerHari.add(omzetHari);
      trxPerHari.add(trxHari);
    }

    onProgres?.call('Menyiapkan defekta, surat pesanan, dan validasi...', 0.93);

    // 5. Pastikan 2-3 barang menjadi defekta & buat 2 Surat Pesanan (tanggal simulasi <= acuan)
    waktuSimulasi = acuan.subtract(const Duration(minutes: 1));
    await db.transaction(() async {
      for (final kodeDef in const ['ALP-100', 'KLR-500', 'BTD-30']) {
        final bid = obatIdByKode[kodeDef]!;
        final bRows = await db.customSelect(
          'SELECT id, stok FROM batch_barang WHERE apotek_id = ? AND barang_id = ? AND stok > 0 ORDER BY tanggal_kedaluwarsa ASC',
          variables: [Variable.withInt(apotekId), Variable.withInt(bid)],
        ).get();
        final totalStok = bRows.fold<int>(0, (acc, r) => acc + r.read<int>('stok'));
        int perluKurang = totalStok - 3;
        if (perluKurang > 0) {
          final barisRetur = <Map<String, dynamic>>[];
          for (final r in bRows) {
            if (perluKurang <= 0) break;
            final s = r.read<int>('stok');
            final ambil = s < perluKurang ? s : perluKurang;
            barisRetur.add({
              'batch_id': r.read<int>('id'),
              'jumlah': ambil,
              'keterangan': 'Retur kemasan penyok ke PBF',
            });
            perluKurang -= ambil;
          }
          final pgj = await _cekOk(
            await dioGudang.post('/pengajuan-pengurangan', data: {
              'alasan': 'retur_pemasok',
              'baris': barisRetur,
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
    });

    // Setel jam adapter ke waktu acuan agar validasi menghitung 30 hari terakhir akurat
    waktuSimulasi = acuan;

    // 6. VALIDASI OTOMATIS WAJIB (gagal keras jika ada pelanggaran!)
    final val = await validasiDataDemo(
      apotekId: apotekId,
      dioOwner: dioOwner,
      hariAwal: hariAwal,
      waktuAcuan: acuan,
      periodeTerlihat: periodeTerlihat.toList()..sort(),
      trxPerHari: trxPerHari,
    );

    sw.stop();
    onProgres?.call('Selesai!', 1.0);

    final trx30 = trxPerHari.sublist(60);
    final omzetNonNol = omzetPerHari.where((v) => v > 0).toList();
    final omzetMin = omzetNonNol.isEmpty ? 0 : omzetNonNol.reduce(min);
    final omzetMaks = omzetNonNol.isEmpty ? 0 : omzetNonNol.reduce(max);
    final omzetRata = omzetPerHari.isEmpty ? 0 : (totalOmzet ~/ omzetPerHari.length);

    return RingkasanDemoHasil(
      jumlahBarang: obatList.length,
      jumlahTransaksi: totalTrx,
      jumlahResep: totalResep,
      jumlahResepDitolak: totalResepDitolak,
      jumlahPasienKronis: pasienKronis.length,
      omzetTotal: totalOmzet,
      omzetHarianMin: omzetMin,
      omzetHarianRata: omzetRata,
      omzetHarianMaks: omzetMaks,
      trxHarian30Min: trx30.reduce(min),
      trxHarian30Rata: trx30.reduce((a, b) => a + b) ~/ trx30.length,
      trxHarian30Maks: trx30.reduce(max),
      komposisiBayar: val.komposisiBayar,
      labaPerBulan: val.labaPerBulan,
      labaBulanIni: val.labaBulanIni,
      jumlahUtangAktif: val.utangAktif,
      totalUtangAktif: val.totalUtangAktif,
      jumlahDefekta: val.defekta,
      jumlahNearExpired: val.nearExpired,
      jumlahForecast: val.jumlahForecast,
      durasiMs: sw.elapsedMilliseconds,
    );
  }

  Future<
      ({
        int labaBulanIni,
        Map<String, int> labaPerBulan,
        Map<String, int> komposisiBayar,
        int utangAktif,
        int totalUtangAktif,
        int defekta,
        int nearExpired,
        int jumlahForecast,
      })> validasiDataDemo({
    required int apotekId,
    required Dio dioOwner,
    required DateTime hariAwal,
    required DateTime waktuAcuan,
    required List<String> periodeTerlihat,
    required List<int> trxPerHari,
  }) async {
    final periodeKini = _isoBulan(waktuAcuan);
    final awalIso = _isoTanggal(hariAwal);
    final acuanIso = waktuAcuan.toIso8601String();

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
    if (hargaSalah > 0) throw StateError('Validasi demo gagal: ada $hargaSalah batch dengan harga jual <= harga beli.');

    // 3. ED tidak lebih awal dari tanggal terima faktur
    final edSalah = (await db.customSelect(
      '''SELECT COUNT(*) AS c FROM baris_penerimaan bp
         JOIN penerimaan p ON p.id = bp.penerimaan_id
         WHERE p.apotek_id = ? AND bp.tanggal_kedaluwarsa < p.tanggal_faktur''',
      variables: [Variable.withInt(apotekId)],
    ).get()).first.read<int>('c');
    if (edSalah > 0) throw StateError('Validasi demo gagal: ada $edSalah batch dengan ED < tanggal faktur.');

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

    // 5. Tidak ada waktu transaksi di masa depan, & semua timestamp dalam rentang 90 hari
    final masaDepan = (await db.customSelect(
      'SELECT COUNT(*) AS c FROM penjualan WHERE apotek_id = ? AND waktu > ?',
      variables: [Variable.withInt(apotekId), Variable.withString(acuanIso)],
    ).get()).first.read<int>('c');
    if (masaDepan > 0) {
      throw StateError('Validasi demo gagal: ada $masaDepan transaksi dengan waktu di masa depan.');
    }
    final resepDiLuar = (await db.customSelect(
      '''SELECT COUNT(*) AS c FROM resep_terverifikasi
         WHERE apotek_id = ?
           AND (substr(diverifikasi_pada, 1, 10) < ? OR diverifikasi_pada > ?
                OR (ditebus_pada IS NOT NULL AND (substr(ditebus_pada, 1, 10) < ? OR ditebus_pada > ?)))''',
      variables: [
        Variable.withInt(apotekId),
        Variable.withString(awalIso),
        Variable.withString(acuanIso),
        Variable.withString(awalIso),
        Variable.withString(acuanIso),
      ],
    ).get()).first.read<int>('c');
    if (resepDiLuar > 0) {
      throw StateError('Validasi demo gagal: ada $resepDiLuar resep dengan waktu di luar rentang 90 hari.');
    }

    // 6. Setiap hari dalam 30 hari terakhir punya minimal 10 transaksi (maks 3 hari sepi)
    final hariKurang10 = trxPerHari.sublist(60).where((c) => c < 10).length;
    if (hariKurang10 > 3) {
      throw StateError('Validasi demo gagal: ada $hariKurang10 hari dalam 30 hari terakhir dengan < 10 transaksi.');
    }

    // 7. Neraca saldo seimbang & kas tidak negatif
    final ns = await _cekOk(
      await dioOwner.get('/laporan-keuangan/neraca-saldo', queryParameters: {'periode': periodeKini}),
      'validasi neraca saldo',
    );
    if (ns['seimbang'] != true || ns['total_debit'] != ns['total_kredit']) {
      throw StateError('Validasi demo gagal: neraca saldo tidak seimbang.');
    }
    final barisNs = (ns['baris'] as List).cast<Map<String, dynamic>>();
    final kasRow = barisNs.where((b) => b['akun_kode'] == '1110').toList();
    if (kasRow.isNotEmpty && ((kasRow.first['kredit'] as num?)?.toInt() ?? 0) > 0) {
      throw StateError('Validasi demo gagal: saldo kas (1110) negatif.');
    }

    // 8. Angka kartu beranda == angka halaman tujuan, forecast == 6, 4 metode bayar aktif
    final ringkasan = await _cekOk(await dioOwner.get('/ringkasan'), 'validasi ringkasan');
    final defRes = await dioOwner.get('/laporan/defekta');
    final defList = (defRes.data['data'] as List);
    if (ringkasan['defekta_barang'] != defList.length) {
      throw StateError('Validasi demo gagal: kartu defekta != daftar defekta.');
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

    final forecast = (insight['forecast'] as List);
    if (forecast.length != 6) {
      throw StateError('Validasi demo gagal: forecast harus berisi 6 barang, ditemukan ${forecast.length}.');
    }
    final dist = (insight['distribusi_pembayaran'] as List).cast<Map<String, dynamic>>();
    for (final kodeMetode in const ['tunai', 'qris', 'debit', 'transfer']) {
      final item = dist.firstWhere((d) => d['kode'] == kodeMetode, orElse: () => <String, dynamic>{});
      if (((item['jumlah'] as num?)?.toInt() ?? 0) <= 0) {
        throw StateError('Validasi demo gagal: metode pembayaran $kodeMetode tidak memiliki transaksi bulan ini.');
      }
    }

    final komposisiBayar = <String, int>{
      for (final d in dist)
        if (((d['jumlah'] as num?)?.toInt() ?? 0) > 0)
          d['label'] as String: (d['persen'] as num).toInt(),
    };

    final labaPerBulan = <String, int>{};
    for (final p in periodeTerlihat) {
      final lrP = await _cekOk(
        await dioOwner.get('/laporan-keuangan/laba-rugi', queryParameters: {'periode': p}),
        'laba rugi $p',
      );
      labaPerBulan[p] = (lrP['laba_bersih'] as num).toInt();
    }

    final uRow = (await db.customSelect(
      "SELECT COUNT(*) AS c, COALESCE(SUM(total - terbayar), 0) AS sisa FROM utang_pemasok WHERE apotek_id = ? AND status <> 'lunas'",
      variables: [Variable.withInt(apotekId)],
    ).get()).first;

    return (
      labaBulanIni: labaLaporan,
      labaPerBulan: labaPerBulan,
      komposisiBayar: komposisiBayar,
      utangAktif: uRow.read<int>('c'),
      totalUtangAktif: uRow.read<int>('sisa'),
      defekta: defList.length,
      nearExpired: (ringkasan['near_expired_batch'] as num).toInt(),
      jumlahForecast: forecast.length,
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
