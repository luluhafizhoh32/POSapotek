import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:flutter/services.dart';
import 'adapter_lokal_pos.dart';
import 'mesin_lokal_db.dart';

class BarisLabaRugiBulan {
  final String periode;
  final bool bulanPenuh;
  final int omzet;
  final int hpp;
  final int labaKotor;
  final double persenLabaKotor;
  final int beban;
  final int labaBersih;
  final double persenLabaBersih;

  const BarisLabaRugiBulan({
    required this.periode,
    required this.bulanPenuh,
    required this.omzet,
    required this.hpp,
    required this.labaKotor,
    required this.persenLabaKotor,
    required this.beban,
    required this.labaBersih,
    required this.persenLabaBersih,
  });
}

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
  final int rataNilaiTransaksi;
  final int trxHarian30Min;
  final int trxHarian30Rata;
  final int trxHarian30Maks;
  final Map<String, int> komposisiBayar;
  final List<BarisLabaRugiBulan> tabelLabaRugi;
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
    required this.rataNilaiTransaksi,
    required this.trxHarian30Min,
    required this.trxHarian30Rata,
    required this.trxHarian30Maks,
    required this.komposisiBayar,
    required this.tabelLabaRugi,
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
    return 'Data demo 3 bulan terakhir siap dalam $detik detik:\n'
        '• $jumlahBarang obat · $jumlahTransaksi transaksi · $jumlahResep resep ($jumlahPasienKronis pasien kronis)\n'
        '• Omzet rata-rata Rp ${_rp(omzetHarianRata)}/hari (rata-rata Rp ${_rp(rataNilaiTransaksi)}/trx)\n'
        '• Defekta: $jumlahDefekta · Near-Expired: $jumlahNearExpired · Utang PBF aktif: $jumlahUtangAktif';
  }

  String laporanKualitasTeks() {
    final buf = StringBuffer();
    buf.writeln('=== LAPORAN KUALITAS DATA DEMO (3 BULAN TERAKHIR) ===');
    buf.writeln('Durasi generate        : ${(durasiMs / 1000).toStringAsFixed(2)} detik');
    buf.writeln('Katalog obat           : $jumlahBarang obat');
    buf.writeln('Total transaksi        : $jumlahTransaksi transaksi (rata-rata Rp ${_rp(rataNilaiTransaksi)}/trx)');
    buf.writeln('Trx/hari (30h terakhir): min $trxHarian30Min / rata $trxHarian30Rata / maks $trxHarian30Maks');
    buf.writeln('Omzet total            : Rp ${_rp(omzetTotal)}');
    buf.writeln('Omzet harian           : min Rp ${_rp(omzetHarianMin)} / rata Rp ${_rp(omzetHarianRata)} / maks Rp ${_rp(omzetHarianMaks)}');
    buf.writeln('Resep                  : $jumlahResep total ($jumlahResepDitolak ditolak interaksi tinggi, $jumlahPasienKronis pasien kronis)');
    buf.writeln('Komposisi metode bayar : ${komposisiBayar.entries.map((e) => '${e.key}=${e.value}%').join(', ')}');
    buf.writeln('Utang PBF aktif        : $jumlahUtangAktif faktur (Rp ${_rp(totalUtangAktif)})');
    buf.writeln('Defekta / Near-Expired : $jumlahDefekta barang / $jumlahNearExpired batch');
    buf.writeln('AI Demand Forecast     : $jumlahForecast barang');
    buf.writeln('');
    buf.writeln('--- TABEL LABA RUGI PER BULAN ---');
    buf.writeln('Periode   | Status   | Omzet          | HPP            | LK%   | Beban          | Laba Bersih    | LB%');
    for (final b in tabelLabaRugi) {
      final st = b.bulanPenuh ? 'Penuh   ' : 'Berjalan';
      buf.writeln(
        '${b.periode}   | $st | Rp ${_rp(b.omzet).padLeft(11)} | Rp ${_rp(b.hpp).padLeft(11)} | ${b.persenLabaKotor.toStringAsFixed(1).padLeft(4)}% | Rp ${_rp(b.beban).padLeft(11)} | Rp ${_rp(b.labaBersih).padLeft(11)} | ${b.persenLabaBersih.toStringAsFixed(1).padLeft(4)}%',
      );
    }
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
        'rata_nilai_transaksi': rataNilaiTransaksi,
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

/// Generator data demo 3 bulan penuh + bulan berjalan yang realistis dan deterministik (`Random(2026)`).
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

  Future<RingkasanDemoHasil> jalankan({
    required int apotekId,
    DateTime? tanggalAcuan,
    void Function(String pesan, double progres)? onProgres,
  }) async {
    final sw = Stopwatch()..start();
    final acuan = tanggalAcuan ?? DateTime.now();
    final hariAkhir = DateTime(acuan.year, acuan.month, acuan.day);
    // Mulai pada tanggal 1, tiga bulan sebelum bulan berjalan (3 bulan penuh + bulan berjalan)
    final hariAwal = DateTime(acuan.year, acuan.month - 3, 1);
    final totalHari = hariAkhir.difference(hariAwal).inDays + 1;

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

    // 1. Saldo awal, pemasok, katalog 42 obat, aset tetap & anggaran
    final pemasokByKode = <String, int>{};
    final obatList = (skenario['obat'] as List).cast<Map<String, dynamic>>();
    final obatByKode = <String, Map<String, dynamic>>{};
    final obatIdByKode = <String, int>{};
    final edAwal = DateTime(hariAkhir.year + 2, hariAkhir.month, 15).toIso8601String().substring(0, 10);

    await db.transaction(() async {
      await _cekOk(
        await dioOwner.put('/pengaturan', data: {
          'status_pkp': true,
          'npwp': '9999000012340000',
          'nama_pkp': 'PT Apotek Sehat Sentosa',
          'harga_termasuk_ppn': true,
          'tarif_ppn_persen': 12,
          'dpp_pembilang': 11,
          'dpp_penyebut': 12,
          'tanggal_berlaku_ppn': '2025-01-01',
          'pph_final_aktif': true,
          'bentuk_usaha': 'pt_perorangan',
          'nama_apj': 'apt. Siti Rahma, S.Farm',
          'nomor_sipa': '19920512/SIPA-14.03/2024/2018',
        }),
        'pengaturan pajak demo',
      );

      await _cekOk(
        await dioOwner.post('/saldo-awal', data: {
          'kas': 65000000,
          'bank': 120000000,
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
        final beliExPpn = ((o['harga_beli'] as num).toInt() / 1.11).round();
        final res = await _cekOk(
          await dioGudang.post('/barang', data: {
            'kode': kode,
            'barcode': o['barcode'],
            'nama': o['nama'],
            'kategori': o['kategori'],
            'golongan': o['golongan'],
            'satuan': o['satuan'],
            'harga_beli_referensi': beliExPpn,
            'harga_jual': o['harga_jual'],
            'stok_minimum': o['stok_minimum'],
            'lokasi_rak': o['rak'],
            'pemasok_utama_id': pemasokByKode[o['pemasok_kode']],
            'stok_awal': {
              'nomor_batch': '${kode.replaceAll('-', '')}25A',
              'tanggal_kedaluwarsa': edAwal,
              'jumlah': o['stok_awal'],
              'harga_beli': beliExPpn,
            },
          }),
          'barang $kode',
        );
        final id = (res['id'] as num).toInt();
        obatIdByKode[kode] = id;
        obatByKode[kode] = {...o, 'id': id};
      }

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

    onProgres?.call('Membuat riwayat transaksi 3 bulan terakhir...', 0.12);

    // Kelompokkan OTC sesuai kalibrasi (murah 45%, menengah 35%, premium 20%)
    final otcMurah = obatList
        .where((o) => (o['golongan'] == 'bebas' || o['golongan'] == 'bebas_terbatas') && o['kelompok'] == 'murah')
        .toList();
    final otcMenengah = obatList
        .where((o) => (o['golongan'] == 'bebas' || o['golongan'] == 'bebas_terbatas') && o['kelompok'] == 'menengah')
        .toList();
    final otcPremium = obatList
        .where((o) => (o['golongan'] == 'bebas' || o['golongan'] == 'bebas_terbatas') && o['kelompok'] == 'premium')
        .toList();

    Map<String, dynamic> pilihDariKelompok(List<Map<String, dynamic>> pool, bool musimHujan) {
      if (!musimHujan) return pool[rng.nextInt(pool.length)];
      // Bobot +30% untuk item musiman hujan di dalam kelompok yang sama
      double totalBobot = 0;
      for (final o in pool) {
        totalBobot += (o['musiman'] == 'hujan') ? 1.3 : 1.0;
      }
      double target = rng.nextDouble() * totalBobot;
      for (final o in pool) {
        target -= (o['musiman'] == 'hujan') ? 1.3 : 1.0;
        if (target <= 0) return o;
      }
      return pool.last;
    }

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

    const biarDefekta = {'ALP-100', 'BTD-30', 'KLR-500'};
    // 2 hari sepi per bulan (tanggal 13 & 26 di bulan penuh; tidak lebih dari 3 hari/bulan)
    bool adalahHariSepi(DateTime tgl) => (tgl.day == 13 && tgl.month != hariAkhir.month) || tgl.day == 26;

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

    DateTime buatWaktuTransaksi(DateTime tgl, bool adalahHariIni, int idx, int totalHariIni) {
      if (adalahHariIni) {
        final batasDetik = (acuan.hour * 3600 + acuan.minute * 60 + acuan.second - 5)
            .clamp(5, 20 * 3600 + 55 * 60);
        final mulaiDetik = batasDetik > 8 * 3600 + 30 * 60 ? 8 * 3600 : 1;
        final rentang = (batasDetik - mulaiDetik).clamp(1, 13 * 3600);
        final s = (mulaiDetik + ((idx * rentang) ~/ totalHariIni.clamp(1, 200)))
            .clamp(1, batasDetik);
        return DateTime(tgl.year, tgl.month, tgl.day, s ~/ 3600, (s % 3600) ~/ 60, s % 60);
      }
      final p = rng.nextDouble();
      int jam;
      if (p < 0.35) {
        jam = 8 + rng.nextInt(3);
      } else if (p < 0.60) {
        jam = 11 + rng.nextInt(5);
      } else {
        jam = 16 + rng.nextInt(5);
      }
      return DateTime(tgl.year, tgl.month, tgl.day, jam, rng.nextInt(60), rng.nextInt(55));
    }

    const paketResepAkut = [
      (['AMX-500', 'PCT-500', 'VITC-500'], [2, 1, 1], 'Antibiotik 3x1 selama 5 hari + antipiretik + vitamin C'),
      (['CFD-500', 'ASM-500'], [2, 1], 'Cefadroxil 2x1 habis 5 hari + analgesik setelah makan'),
      (['OMP-20', 'ANT-DOEN', 'PRMG-12'], [2, 1, 1], 'Terapi dispepsia: Omeprazole 1x1 sebelum makan pagi'),
      (['ASM-500', 'VBK-100'], [1, 1], 'Analgesik nyeri otot/sendi + suplemen vitamin B kompleks'),
      (['DMC-PSE', 'VTC-1000'], [1, 1], 'Resep flu dengan prekursor pseudoefedrin + vitamin C 1000 mg'),
      (['AMX-500', 'SNM-SYR', 'ZNC-SYR'], [1, 1, 1], 'Resep anak: dosis sesuai berat badan (konsultasi dokter anak)'),
      (['CIP-500', 'PCT-500'], [2, 1], 'Ciprofloxacin 2x1 selama 5 hari, beri jeda 2 jam dari antasida'),
      (['LOR-10', 'MCZ-10'], [1, 1], 'Antihistamin 1x1 + krim antijamur oles 2x sehari'),
    ];

    // 4. Loop simulasi dari tanggal 1 (3 bulan lalu) sampai hari ini — 1 transaksi SQLite per hari
    for (int d = 0; d < totalHari; d++) {
      final tgl = hariAwal.add(Duration(days: d));
      final tglIso = _isoTanggal(tgl);
      final adalahHariIni = d == totalHari - 1;
      final adalahMusimHujan = tgl.month >= 11 || tgl.month <= 3;
      final sepi = adalahHariSepi(tgl);
      periodeTerlihat.add(_isoBulan(tgl));

      if (d % 10 == 0) {
        final pct = 0.14 + (d / totalHari) * 0.78;
        onProgres?.call('Membuat riwayat transaksi 3 bulan... ${(pct * 100).round()}%', pct);
      }

      int omzetHari = 0;
      int trxHari = 0;

      await db.transaction(() async {
        // 4a. PO Penerimaan otomatis (3x/minggu saat stok menipis, + batch exp & near-expired)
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
        } else if (d == totalHari - 7) {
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
        } else if (d > 2 &&
            !adalahHariIni &&
            (tgl.weekday == DateTime.monday ||
                tgl.weekday == DateTime.wednesday ||
                tgl.weekday == DateTime.friday)) {
          waktuSimulasi = DateTime(tgl.year, tgl.month, tgl.day, 8, 15);
          final perPemasok = <String, List<Map<String, dynamic>>>{};
          final edBaru = DateTime(tgl.year + 2, ((tgl.month + (d % 6)) % 12) + 1, 20)
              .toIso8601String()
              .substring(0, 10);
          for (final o in obatList) {
            final kode = o['kode'] as String;
            if (d >= totalHari - 18 && biarDefekta.contains(kode)) continue;
            final bid = obatIdByKode[kode]!;
            final s = await stokTersedia(bid, tglIso);
            final minS = (o['stok_minimum'] as num).toInt();
            if (s < minS * 3) {
              final qtyPesan = (minS * 5) - s + 30;
              final pbfKode = o['pemasok_kode'] as String;
              perPemasok.putIfAbsent(pbfKode, () => []).add({
                'barang_id': bid,
                'nomor_batch': '${kode.replaceAll('-', '')}${tgl.month.toString().padLeft(2, '0')}B$poCounter',
                'tanggal_kedaluwarsa': edBaru,
                'jumlah': qtyPesan,
                'harga_beli': ((o['harga_beli'] as num).toInt() / 1.11).round(),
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

        // 4b. Lunasi utang PBF yang jatuh tempo (sisakan beberapa utang terbaru aktif)
        for (final u in List.of(utangTertundaIds)) {
          if (!u.jatuhTempo.isAfter(tgl) && d < totalHari - 6) {
            waktuSimulasi = DateTime(tgl.year, tgl.month, tgl.day, 9, 10);
            await _cekOk(
              await dioOwner.post('/utang-pemasok/${u.id}/bayar', data: {'cara_bayar': 'transfer'}),
              'bayar utang ${u.id}',
            );
            utangTertundaIds.remove(u);
          }
        }

        // 4c. Resep kronis bulanan (12 pasien di tanggal berbeda setiap bulan)
        for (final pk in pasienKronis) {
          if ((pk['hari_tebus'] as num).toInt() != tgl.day) continue;
          waktuSimulasi = buatWaktuTransaksi(tgl, adalahHariIni, 1, 45);
          final obatKodes = (pk['obat'] as List).cast<String>();
          final jmls = (pk['jumlah'] as List).cast<int>();
          final barisJual = <Map<String, dynamic>>[];
          final daftarObatObj = <Map<String, dynamic>>[];
          bool cukup = true;
          for (int i = 0; i < obatKodes.length; i++) {
            final kodeOb = obatKodes[i];
            final bid = obatIdByKode[kodeOb]!;
            if (await stokTersedia(bid, tglIso) < jmls[i]) {
              cukup = false;
              break;
            }
            barisJual.add({'barang_id': bid, 'jumlah': jmls[i]});
            daftarObatObj.add({
              'barang_id': bid,
              'nama': obatByKode[kodeOb]!['nama'],
              'dosis': kodeOb.startsWith('SMV') ? '1x1 malam sebelum tidur' : '1x1 pagi sesudah makan',
              'jumlah': '${jmls[i]} ${obatByKode[kodeOb]!['satuan']}',
            });
          }
          if (!cukup) continue;

          final namaDokter = dokterList[rng.nextInt(dokterList.length)];
          final resRsp = await _cekOk(
            await dioApa.post('/resep-terverifikasi', data: {
              'nama_dokter': namaDokter,
              'nama_pasien': pk['nama'],
              'usia_pasien': pk['usia'],
              'satuan_usia': 'tahun',
              'daftar_obat': daftarObatObj,
              'peringatan_ai': obatKodes.contains('SMV-20') && obatKodes.contains('AML-5')
                  ? [
                      {
                        'judul': 'Simvastatin + Amlodipin',
                        'tingkat': 'sedang',
                        'mekanisme':
                            'Amlodipin meningkatkan paparan sistemik simvastatin sehingga meningkatkan risiko nyeri otot (miopati).',
                        'saran':
                            'Konfirmasi ke dokter penulis resep terkait pemakaian bersamaan, serta edukasi pasien untuk melapor bila muncul nyeri otot atau kram.',
                      }
                    ]
                  : const <Map<String, dynamic>>[],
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
              'resep': {
                'nomor_resep': resRsp['nomor_resep'],
                'nama_dokter': namaDokter,
                'nama_pasien': pk['nama'],
                'tanggal_resep': tglIso,
              },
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

        // 4d. Resep akut harian (4-7 per hari; hari sepi 2-3)
        final jmlResepAkut = sepi ? (2 + rng.nextInt(2)) : (4 + rng.nextInt(4));
        for (int rIdx = 0; rIdx < jmlResepAkut; rIdx++) {
          final paket = paketResepAkut[rng.nextInt(paketResepAkut.length)];
          final adalahAnak = paket.$1.contains('SNM-SYR');
          final pasienPool = adalahAnak ? pasienAnak : pasienDewasa;
          final pasien = pasienPool[rng.nextInt(pasienPool.length)];
          waktuSimulasi = buatWaktuTransaksi(tgl, adalahHariIni, rIdx + 2, 48);

          final barisJual = <Map<String, dynamic>>[];
          final daftarObatObj = <Map<String, dynamic>>[];
          bool cukup = true;
          for (int i = 0; i < paket.$1.length; i++) {
            final kodeOb = paket.$1[i];
            final bid = obatIdByKode[kodeOb]!;
            if (await stokTersedia(bid, tglIso) < paket.$2[i]) {
              cukup = false;
              break;
            }
            barisJual.add({'barang_id': bid, 'jumlah': paket.$2[i]});
            daftarObatObj.add({
              'barang_id': bid,
              'nama': obatByKode[kodeOb]!['nama'],
              'dosis': i == 0 ? '3x1 sesudah makan, habiskan' : '3x1 bila perlu sesudah makan',
              'jumlah': '${paket.$2[i]} ${obatByKode[kodeOb]!['satuan']}',
            });
          }
          if (!cukup) continue;

          final namaDokter = adalahAnak
              ? dokterList.last
              : dokterList[rng.nextInt(dokterList.length - 1)];
          final resRsp = await _cekOk(
            await dioApa.post('/resep-terverifikasi', data: {
              'nama_dokter': namaDokter,
              'nama_pasien': pasien['nama'],
              'usia_pasien': pasien['usia'],
              'satuan_usia': 'tahun',
              'daftar_obat': daftarObatObj,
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
              'resep': {
                'nomor_resep': resRsp['nomor_resep'],
                'nama_dokter': namaDokter,
                'nama_pasien': pasien['nama'],
                'tanggal_resep': tglIso,
              },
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
        if (d == 35 || d == totalHari - 12) {
          waktuSimulasi = buatWaktuTransaksi(tgl, adalahHariIni, 15, 48);
          await _cekOk(
            await dioApa.post('/resep-terverifikasi/tolak', data: {
              'nama_dokter': dokterList[1],
              'nama_pasien': d == 35 ? 'Tn. Rahmat Hidayat' : 'Ny. Kartini Wijaya',
              'usia_pasien': 61,
              'satuan_usia': 'tahun',
              'daftar_obat': [
                {
                  'barang_id': obatIdByKode['SMV-20'],
                  'nama': 'Simvastatin 20 mg',
                  'dosis': '1x1 malam sebelum tidur',
                  'jumlah': '3 strip',
                },
                {
                  'barang_id': obatIdByKode['KLR-500'],
                  'nama': 'Klaritromisin 500 mg',
                  'dosis': '2x1 selama 5 hari',
                  'jumlah': '1 strip',
                },
              ],
              'peringatan_ai': [
                {
                  'judul': 'Simvastatin + Klaritromisin',
                  'tingkat': 'tinggi',
                  'mekanisme':
                      'Klaritromisin menghambat enzim CYP3A4 sehingga kadar statin meningkat tajam dan memicu risiko miopati serta rabdomiolisis.',
                  'saran':
                      'Konfirmasi ke dokter penulis resep sebelum diserahkan (pertimbangkan penundaan statin sementara atau penggantian antibiotik).',
                }
              ],
              'alasan_penolakan':
                  'Interaksi obat berisiko tinggi (Simvastatin + Klaritromisin), perlu konfirmasi dokter untuk penggantian antibiotik.',
            }),
            'resep ditolak',
          );
          totalResep++;
          totalResepDitolak++;
        }

        // 4e. Penjualan OTC harian terkalibrasi PKP (target laba bersih 3-8% dari pendapatan ex-PPN)
        final isWeekend = tgl.weekday == DateTime.saturday || tgl.weekday == DateTime.sunday;
        final isAwalBulan = tgl.day <= 5;
        final targetOtc = sepi
            ? (18 + rng.nextInt(6))
            : (isWeekend || isAwalBulan)
                ? (49 + rng.nextInt(10))
                : (38 + rng.nextInt(10));

        for (int t = 0; t < targetOtc; t++) {
          waktuSimulasi = buatWaktuTransaksi(tgl, adalahHariIni, t, targetOtc);

          // Komposisi keranjang: 50% 1 item, 32% 2 item, 18% 3-4 item
          final rb = rng.nextDouble();
          final jumlahItem = rb < 0.50 ? 1 : (rb < 0.82 ? 2 : (3 + rng.nextInt(2)));
          final dipilih = <int, int>{};

          for (int k = 0; k < jumlahItem; k++) {
            // Pilihan kelompok: 45% murah, 35% menengah, 20% premium
            final rk = rng.nextDouble();
            final pool = rk < 0.45
                ? otcMurah
                : (rk < 0.80 ? otcMenengah : otcPremium);
            final o = pilihDariKelompok(pool, adalahMusimHujan);
            final kode = o['kode'] as String;
            if (d >= totalHari - 18 && biarDefekta.contains(kode)) continue;
            final bid = obatIdByKode[kode]!;
            final s = await stokTersedia(bid, tglIso);
            final sudah = dipilih[bid] ?? 0;

            int qty;
            final sat = o['satuan'] as String;
            if (sat == 'sachet') {
              qty = 3 + rng.nextInt(3); // 3-5 sachet
            } else if (sat == 'strip') {
              final rq = rng.nextDouble();
              qty = rq < 0.50 ? 1 : (rq < 0.85 ? 2 : 3);
            } else {
              // botol / box / tube / pcs / kaleng: 85% 1 unit, 15% 2 unit
              qty = rng.nextDouble() < 0.85 ? 1 : 2;
            }
            if (s - sudah >= qty) {
              dipilih[bid] = sudah + qty;
            }
          }
          if (dipilih.isEmpty) continue;

          final bayar = pilihMetodeBayar(tglIso);
          final barisPayload = <Map<String, dynamic>>[];
          bool sudahCobaOverride = false;
          for (final e in dipilih.entries) {
            final rowMap = <String, dynamic>{'barang_id': e.key, 'jumlah': e.value};
            // ~1.5% transaksi OTC menyertakan penyimpangan FEFO realistis bila ada >= 2 batch aktif
            if (!sudahCobaOverride && rng.nextDouble() < 0.015) {
              sudahCobaOverride = true;
              final btAktif = await db.customSelect(
                '''SELECT id, stok FROM batch_barang
                   WHERE apotek_id = ? AND barang_id = ? AND stok > 0 AND tanggal_kedaluwarsa >= ?
                   ORDER BY tanggal_kedaluwarsa ASC, id ASC LIMIT 2''',
                variables: [
                  Variable.withInt(apotekId),
                  Variable.withInt(e.key),
                  Variable.withString(tglIso),
                ],
              ).get();
              if (btAktif.length == 2 && btAktif[1].read<int>('stok') >= e.value) {
                const alasanPool = [
                  'Kemasan batch FEFO rusak',
                  'Permintaan dokter/pasien',
                  'Batch FEFO tidak ditemukan di rak',
                ];
                rowMap['batch_dipilih_id'] = btAktif[1].read<int>('id');
                rowMap['alasan_bukan_fefo'] = alasanPool[rng.nextInt(alasanPool.length)];
              }
            }
            barisPayload.add(rowMap);
          }

          final pj = await _cekOk(
            await dioKasir.post('/penjualan', data: {
              'cara_bayar': bayar.cara,
              if (bayar.ref != null) 'referensi_pembayaran': bayar.ref,
              if (bayar.bankEdc != null) 'bank_edc': bayar.bankEdc,
              'baris': barisPayload,
            }),
            'penjualan harian',
          );
          final tot = (pj['total'] as num).toInt();
          totalTrx++;
          trxHari++;
          totalOmzet += tot;
          omzetHari += tot;
        }

        // 4f. Opname bulanan (selisih kecil 1-2 unit; terakhir dibiarkan menunggu)
        if (tgl.day == 28 && !adalahHariIni) {
          waktuSimulasi = DateTime(tgl.year, tgl.month, tgl.day, 19, 15);
          final targetKode = d < 35 ? 'PCT-500' : (d < 65 ? 'VITC-500' : 'ANT-DOEN');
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
            if (pgj != null && d < totalHari - 20) {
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

        // 4g. Beban operasional sesuai tanggal bayar (Sewa tgl 1, ATK tgl 5, Internet tgl 10, Listrik tgl 20, Gaji tgl 25, Bank/MDR akhir bulan)
        final besok = tgl.add(const Duration(days: 1));
        final akhirBulanIni = besok.month != tgl.month;
        for (final beb in bebanBulanan) {
          final tglBayar = (beb['tanggal_bayar'] as num).toInt();
          final cocokTanggal = (tglBayar == 31) ? akhirBulanIni : (tgl.day == tglBayar);
          if (!cocokTanggal) continue;
          // Di bulan berjalan, hanya catat beban yang tanggalnya sudah lewat / hari ini (otomatis karena loop berhenti di hariAkhir!)
          waktuSimulasi = adalahHariIni
              ? DateTime(tgl.year, tgl.month, tgl.day, acuan.hour, (acuan.minute - 1).clamp(0, 59))
              : DateTime(tgl.year, tgl.month, tgl.day, 17, 0);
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
            'beban ${beb['keterangan']}',
          );
        }

        // Penyusutan aset tetap, jurnal pajak bulanan (PPN & PPh Final), & tutup periode untuk bulan penuh
        if (akhirBulanIni && _isoBulan(tgl) != _isoBulan(hariAkhir)) {
          final perPenuh = _isoBulan(tgl);
          waktuSimulasi = DateTime(tgl.year, tgl.month, tgl.day, 21, 15);
          await _cekOk(
            await dioOwner.post('/aset-tetap/susutkan', data: {'periode': perPenuh}),
            'penyusutan aset',
          );
          waktuSimulasi = DateTime(tgl.year, tgl.month, tgl.day, 21, 20);
          await _cekOk(
            await dioOwner.post('/laporan-pajak/kompensasi', data: {'periode': perPenuh}),
            'kompensasi ppn $perPenuh',
          );
          waktuSimulasi = DateTime(tgl.year, tgl.month, tgl.day, 21, 25);
          await _cekOk(
            await dioOwner.post('/laporan-pajak/pph-final', data: {'periode': perPenuh}),
            'pph final $perPenuh',
          );
          waktuSimulasi = DateTime(tgl.year, tgl.month, tgl.day, 21, 30);
          await _cekOk(
            await dioOwner.post('/periode/$perPenuh/tutup'),
            'tutup periode',
          );
        }
      });

      omzetPerHari.add(omzetHari);
      trxPerHari.add(trxHari);
    }

    onProgres?.call('Menyiapkan defekta, surat pesanan, dan validasi...', 0.93);

    // 5. Pastikan 3 barang defekta & 2 Surat Pesanan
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

    waktuSimulasi = acuan;

    // 6. VALIDASI OTOMATIS WAJIB (termasuk kalibrasi laba bersih 3-12% per bulan penuh!)
    final val = await validasiDataDemo(
      apotekId: apotekId,
      dioOwner: dioOwner,
      hariAwal: hariAwal,
      waktuAcuan: acuan,
      periodeTerlihat: periodeTerlihat.toList()..sort(),
      trxPerHari: trxPerHari,
      omzetTotal: totalOmzet,
      totalTrx: totalTrx,
    );

    sw.stop();
    onProgres?.call('Selesai!', 1.0);

    final trx30 = trxPerHari.sublist(max(0, trxPerHari.length - 30));
    final omzetNonNol = omzetPerHari.where((v) => v > 0).toList();
    final omzetMin = omzetNonNol.isEmpty ? 0 : omzetNonNol.reduce(min);
    final omzetMaks = omzetNonNol.isEmpty ? 0 : omzetNonNol.reduce(max);
    final omzetRata = omzetPerHari.isEmpty ? 0 : (totalOmzet ~/ omzetPerHari.length);
    final rataTrx = totalTrx == 0 ? 0 : (totalOmzet ~/ totalTrx);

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
      rataNilaiTransaksi: rataTrx,
      trxHarian30Min: trx30.reduce(min),
      trxHarian30Rata: trx30.reduce((a, b) => a + b) ~/ trx30.length,
      trxHarian30Maks: trx30.reduce(max),
      komposisiBayar: val.komposisiBayar,
      tabelLabaRugi: val.tabelLabaRugi,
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
        List<BarisLabaRugiBulan> tabelLabaRugi,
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
    required int omzetTotal,
    required int totalTrx,
  }) async {
    final periodeKini = _isoBulan(waktuAcuan);
    final awalIso = _isoTanggal(hariAwal);
    final acuanIso = waktuAcuan.toIso8601String();

    // 1. Tidak ada stok negatif
    final negStok = (await db.customSelect(
      'SELECT COUNT(*) AS c FROM batch_barang WHERE apotek_id = ? AND stok < 0',
      variables: [Variable.withInt(apotekId)],
    ).get()).first.read<int>('c');
    if (negStok > 0) throw StateError('Validasi demo gagal: ditemukan $negStok batch stok negatif.');

    // 1b. Integritas buku besar mutasi_stok: SUM(mutasi) == batch.stok & sisa terakhir == batch.stok
    final tidakCocok = await db.periksaIntegritasStokApotek(apotekId);
    if (tidakCocok.isNotEmpty) {
      final contoh = tidakCocok.take(3).map((e) => '${e.nomorBatch}: ${e.alasan}').join(' | ');
      throw StateError(
        'Validasi demo gagal: ${tidakCocok.length} batch tidak cocok dengan mutasi_stok ($contoh).',
      );
    }

    // 2. Harga jual selalu > harga beli
    final hargaSalah = (await db.customSelect(
      '''SELECT COUNT(*) AS c FROM batch_barang bb
         JOIN barang b ON b.id = bb.barang_id
         WHERE bb.apotek_id = ? AND b.harga_jual <= bb.harga_beli''',
      variables: [Variable.withInt(apotekId)],
    ).get()).first.read<int>('c');
    if (hargaSalah > 0) throw StateError('Validasi demo gagal: ada $hargaSalah batch harga jual <= beli.');

    // 3. ED >= tanggal faktur
    final edSalah = (await db.customSelect(
      '''SELECT COUNT(*) AS c FROM baris_penerimaan bp
         JOIN penerimaan p ON p.id = bp.penerimaan_id
         WHERE p.apotek_id = ? AND bp.tanggal_kedaluwarsa < p.tanggal_faktur''',
      variables: [Variable.withInt(apotekId)],
    ).get()).first.read<int>('c');
    if (edSalah > 0) throw StateError('Validasi demo gagal: ada $edSalah batch ED < tanggal faktur.');

    // 4. Obat keras/prekursor hanya lewat resep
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
      throw StateError('Validasi demo gagal: ada $kerasTanpaResep penjualan obat keras tanpa resep.');
    }

    // 5. Tidak ada waktu transaksi di masa depan, semua timestamp dalam rentang simulasi
    final masaDepan = (await db.customSelect(
      'SELECT COUNT(*) AS c FROM penjualan WHERE apotek_id = ? AND waktu > ?',
      variables: [Variable.withInt(apotekId), Variable.withString(acuanIso)],
    ).get()).first.read<int>('c');
    if (masaDepan > 0) throw StateError('Validasi demo gagal: ada $masaDepan transaksi di masa depan.');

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
      throw StateError('Validasi demo gagal: ada $resepDiLuar resep di luar rentang simulasi.');
    }

    // 6. Setiap hari dalam 30 hari terakhir punya >= 10 transaksi (maks 3 hari sepi)
    final trx30 = trxPerHari.sublist(max(0, trxPerHari.length - 30));
    final hariKurang10 = trx30.where((c) => c < 10).length;
    if (hariKurang10 > 3) {
      throw StateError('Validasi demo gagal: ada $hariKurang10 hari di 30h terakhir dengan < 10 trx.');
    }

    // 7. Rata-rata omzet harian Rp 1,8-3,0 juta & rata-rata transaksi Rp 35-55 ribu
    final omzetRataHarian = omzetTotal ~/ trxPerHari.length;
    final rataTrx = totalTrx == 0 ? 0 : (omzetTotal ~/ totalTrx);
    if (omzetRataHarian < 1800000 || omzetRataHarian > 3200000) {
      throw StateError('Validasi demo gagal: omzet rata-rata harian Rp $omzetRataHarian di luar target Rp 1,8-3,2 jt.');
    }
    if (rataTrx < 35000 || rataTrx > 55000) {
      throw StateError('Validasi demo gagal: rata-rata nilai transaksi Rp $rataTrx di luar target Rp 35-55 rb.');
    }

    // 8. Neraca saldo seimbang & kas tidak negatif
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

    // 9. Kartu beranda == laporan, forecast == 6, 4 metode bayar aktif
    final ringkasan = await _cekOk(await dioOwner.get('/ringkasan'), 'validasi ringkasan');
    final defList = ((await dioOwner.get('/laporan/defekta')).data['data'] as List);
    if (ringkasan['defekta_barang'] != defList.length) {
      throw StateError('Validasi demo gagal: kartu defekta != daftar defekta.');
    }

    final insight = await _cekOk(await dioOwner.get('/ai/insight'), 'validasi insight');
    final forecast = (insight['forecast'] as List);
    if (forecast.length != 6) {
      throw StateError('Validasi demo gagal: forecast harus 6 barang, ditemukan ${forecast.length}.');
    }
    final dist = (insight['distribusi_pembayaran'] as List).cast<Map<String, dynamic>>();
    for (final kodeMetode in const ['tunai', 'qris', 'debit', 'transfer']) {
      final item = dist.firstWhere((d) => d['kode'] == kodeMetode, orElse: () => <String, dynamic>{});
      if (((item['jumlah'] as num?)?.toInt() ?? 0) <= 0) {
        throw StateError('Validasi demo gagal: metode $kodeMetode tidak memiliki transaksi bulan ini.');
      }
    }

    // 10. Validasi Laba Rugi per bulan penuh: laba kotor 22-30% & laba bersih 3-12% (positif!)
    final tabelLr = <BarisLabaRugiBulan>[];
    final labaPerBulan = <String, int>{};
    int labaBulanIni = 0;

    for (final p in periodeTerlihat) {
      final lrP = await _cekOk(
        await dioOwner.get('/laporan-keuangan/laba-rugi', queryParameters: {'periode': p}),
        'laba rugi $p',
      );
      final omz = (lrP['total_pendapatan'] as num).toInt();
      final hpp = (lrP['total_hpp'] as num).toInt();
      final lk = (lrP['laba_kotor'] as num).toInt();
      final bebOps = (lrP['total_beban_operasional'] as num).toInt();
      final lb = (lrP['laba_bersih'] as num).toInt();
      final lkPct = omz > 0 ? (lk * 100.0) / omz : 0.0;
      final lbPct = omz > 0 ? (lb * 100.0) / omz : 0.0;
      final adalahBulanPenuh = p != periodeKini;

      if (adalahBulanPenuh) {
        if (lkPct < 22.0 || lkPct > 30.0) {
          throw StateError('Validasi demo gagal: laba kotor $p = ${lkPct.toStringAsFixed(1)}% (target 22-30%).');
        }
        if (lb <= 0 || lbPct < 3.0 || lbPct > 12.0) {
          throw StateError('Validasi demo gagal: laba bersih $p = Rp $lb (${lbPct.toStringAsFixed(1)}%, target 3-12% positif).');
        }
      } else {
        labaBulanIni = lb;
        final labaKartu = ((insight['ringkasan'] as Map)['laba_bulan_ini'] as num).toInt();
        if (labaKartu != lb) {
          throw StateError('Validasi demo gagal: kartu Laba Bulan Ini ($labaKartu) != Laba Rugi ($lb).');
        }
      }

      tabelLr.add(BarisLabaRugiBulan(
        periode: p,
        bulanPenuh: adalahBulanPenuh,
        omzet: omz,
        hpp: hpp,
        labaKotor: lk,
        persenLabaKotor: lkPct,
        beban: bebOps,
        labaBersih: lb,
        persenLabaBersih: lbPct,
      ));
      labaPerBulan[p] = lb;
    }

    // 11. Validasi PPN PKP: total PPN di penjualan == total kredit akun 2130 (Utang PPN Keluaran)
    final ppnStrukTotal = (await db.customSelect(
      'SELECT COALESCE(SUM(ppn_nominal), 0) AS s FROM penjualan WHERE apotek_id = ?',
      variables: [Variable.withInt(apotekId)],
    ).get()).first.read<int>('s');
    final ppnJurnalKredit = (await db.customSelect(
      "SELECT COALESCE(SUM(kredit), 0) AS k FROM baris_jurnal WHERE apotek_id = ? AND akun_kode = '2130'",
      variables: [Variable.withInt(apotekId)],
    ).get()).first.read<int>('k');
    if (ppnStrukTotal <= 0 || ppnStrukTotal != ppnJurnalKredit) {
      throw StateError(
        'Validasi demo gagal: total PPN struk (Rp $ppnStrukTotal) != kredit akun 2130 (Rp $ppnJurnalKredit).',
      );
    }

    final komposisiBayar = <String, int>{
      for (final d in dist)
        if (((d['jumlah'] as num?)?.toInt() ?? 0) > 0)
          d['label'] as String: (d['persen'] as num).toInt(),
    };

    final uRow = (await db.customSelect(
      "SELECT COUNT(*) AS c, COALESCE(SUM(total - terbayar), 0) AS sisa FROM utang_pemasok WHERE apotek_id = ? AND status <> 'lunas'",
      variables: [Variable.withInt(apotekId)],
    ).get()).first;

    return (
      labaBulanIni: labaBulanIni,
      tabelLabaRugi: tabelLr,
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
