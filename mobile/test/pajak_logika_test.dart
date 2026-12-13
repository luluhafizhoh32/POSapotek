import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:pharmapos_mobile/data/logika/akuntansi_logika.dart';
import 'package:pharmapos_mobile/data/logika/pajak_logika.dart';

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
}
