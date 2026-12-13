import 'package:flutter_test/flutter_test.dart';
import 'package:pharmapos_mobile/data/logika/pajak_logika.dart';

void main() {
  group('PPN PMK 131/2024 (tarif formal 12%, DPP nilai lain 11/12 → efektif 11%)', () {
    test('Contoh 1: Total Rp 48.500 inklusif PPN (PKP)', () {
      final r = hitungPpn(nominal: 48500, statusPkp: true, hargaTermasukPpn: true);
      expect(r.subtotalHargaJual, 43694);
      expect(r.dppNilaiLain, 40053);
      expect(r.ppn, 4806);
      expect(r.totalDibayar, 48500);
      expect(r.subtotalHargaJual + r.ppn, r.totalDibayar);
    });

    test('Contoh 2: Total Rp 111.000 inklusif PPN (PKP)', () {
      final r = hitungPpn(nominal: 111000, statusPkp: true, hargaTermasukPpn: true);
      expect(r.subtotalHargaJual, 100000);
      expect(r.dppNilaiLain, 91667);
      expect(r.ppn, 11000);
      expect(r.totalDibayar, 111000);
    });

    test('Harga belum termasuk PPN (eksklusif PKP): Rp 100.000 → Rp 111.000', () {
      final r = hitungPpn(nominal: 100000, statusPkp: true, hargaTermasukPpn: false);
      expect(r.subtotalHargaJual, 100000);
      expect(r.dppNilaiLain, 91667);
      expect(r.ppn, 11000);
      expect(r.totalDibayar, 111000);
    });

    test('Non-PKP: tidak memungut PPN, DPP 0, PPN 0', () {
      final r = hitungPpn(nominal: 48500, statusPkp: false, hargaTermasukPpn: true);
      expect(r.subtotalHargaJual, 48500);
      expect(r.dppNilaiLain, 0);
      expect(r.ppn, 0);
      expect(r.totalDibayar, 48500);
    });
  });

  group('PPh Final UMKM 0,5% (PP 20/2026)', () {
    test('Orang Pribadi di bawah Rp 500 juta/tahun → PPh 0', () {
      final r = hitungPphFinalBulanan(
        aktif: true,
        bentukUsaha: 'orang_pribadi',
        omzetBulanIni: 65000000,
        omzetKumulatifSebelumBulanIni: 200000000,
      );
      expect(r.dasarPengenaan, 0);
      expect(r.pphTerutang, 0);
    });

    test('Orang Pribadi melampaui Rp 500 juta/tahun → hanya kelebihan yang kena 0,5%', () {
      final r = hitungPphFinalBulanan(
        aktif: true,
        bentukUsaha: 'orang_pribadi',
        omzetBulanIni: 60000000,
        omzetKumulatifSebelumBulanIni: 480000000,
      );
      expect(r.dasarPengenaan, 40000000);
      expect(r.pphTerutang, 200000);
    });

    test('PT Perorangan → seluruh omzet bruto kena 0,5%', () {
      final r = hitungPphFinalBulanan(
        aktif: true,
        bentukUsaha: 'pt_perorangan',
        omzetBulanIni: 60000000,
        omzetKumulatifSebelumBulanIni: 120000000,
      );
      expect(r.dasarPengenaan, 60000000);
      expect(r.pphTerutang, 300000);
    });
  });
}
