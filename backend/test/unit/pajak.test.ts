import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { describe, expect, it } from 'vitest';
import {
  buatBarisJurnalKompensasiPpn,
  buatBarisJurnalPphFinal,
  hitungPphFinalBulanan,
  hitungPpn,
  hitungPpnPembelian,
} from '../../src/lib/pajak.js';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const fixturePath = path.resolve(__dirname, '../../../shared/fixture_pajak.json');
const fixture = JSON.parse(fs.readFileSync(fixturePath, 'utf-8')) as {
  ppn: Array<{
    nama: string;
    input: {
      nominal: number;
      status_pkp: boolean;
      harga_termasuk_ppn: boolean;
      tarif_ppn_persen: number;
      dpp_pembilang: number;
      dpp_penyebut: number;
    };
    expected: {
      subtotal_harga_jual: number;
      dpp_nilai_lain: number;
      ppn: number;
      total_dibayar: number;
    };
  }>;
  pph_final: Array<{
    nama: string;
    input: {
      aktif: boolean;
      bentuk_usaha: string;
      omzet_bulan_ini: number;
      omzet_kumulatif_sebelum: number;
    };
    expected: {
      dasar_pengenaan: number;
      pph_terutang: number;
    };
  }>;
};

describe('Pajak Indonesia (shared/fixture_pajak.json — identik Mode Lokal & Mode Server)', () => {
  for (const kasus of fixture.ppn) {
    it(`PPN: ${kasus.nama}`, () => {
      const r = hitungPpn({
        nominal: kasus.input.nominal,
        statusPkp: kasus.input.status_pkp,
        hargaTermasukPpn: kasus.input.harga_termasuk_ppn,
        tarifPpnPersen: kasus.input.tarif_ppn_persen,
        dppPembilang: kasus.input.dpp_pembilang,
        dppPenyebut: kasus.input.dpp_penyebut,
      });
      expect(r.subtotal_harga_jual).toBe(kasus.expected.subtotal_harga_jual);
      expect(r.dpp_nilai_lain).toBe(kasus.expected.dpp_nilai_lain);
      expect(r.ppn).toBe(kasus.expected.ppn);
      expect(r.total_dibayar).toBe(kasus.expected.total_dibayar);
    });
  }

  for (const kasus of fixture.pph_final) {
    it(`PPh Final: ${kasus.nama}`, () => {
      const r = hitungPphFinalBulanan({
        aktif: kasus.input.aktif,
        bentukUsaha: kasus.input.bentuk_usaha,
        omzetBulanIni: kasus.input.omzet_bulan_ini,
        omzetKumulatifSebelumBulanIni: kasus.input.omzet_kumulatif_sebelum,
      });
      expect(r.dasar_pengenaan).toBe(kasus.expected.dasar_pengenaan);
      expect(r.pph_terutang).toBe(kasus.expected.pph_terutang);
    });
  }

  it('Skenario kesetaraan penuh: penjualan + penerimaan + kompensasi PPN + PPh Final', () => {
    // 1. Pembelian dari PBF PKP: subtotal Rp 100.000 (ex-PPN) -> PPN Masukan Rp 11.000, Utang PBF Rp 111.000
    const beli = hitungPpn({ nominal: 100_000, statusPkp: true, hargaTermasukPpn: false });
    expect(beli.ppn).toBe(11_000);
    expect(beli.total_dibayar).toBe(111_000);

    // 2. Penjualan PKP inklusif: Rp 166.500 -> Pendapatan Rp 150.000, PPN Keluaran Rp 16.500
    const jual = hitungPpn({ nominal: 166_500, statusPkp: true, hargaTermasukPpn: true });
    expect(jual.subtotal_harga_jual).toBe(150_000);
    expect(jual.ppn).toBe(16_500);

    // 3. Kompensasi PPN akhir bulan: 2130 (D) 16.500 | 1150 (K) 11.000 | 2131 (K) 5.500
    const jKomp = buatBarisJurnalKompensasiPpn(jual.ppn, beli.ppn);
    expect(jKomp).toEqual([
      { akunKode: '2130', debit: 16_500, kredit: 0 },
      { akunKode: '1150', debit: 0, kredit: 11_000 },
      { akunKode: '2131', debit: 0, kredit: 5_500 },
    ]);

    // 4. PPh Final UMKM 0,5% (PT Perorangan) dari omzet ex-PPN Rp 150.000 = Rp 750
    const pph = hitungPphFinalBulanan({
      aktif: true,
      bentukUsaha: 'pt_perorangan',
      omzetBulanIni: jual.subtotal_harga_jual,
    });
    expect(pph.pph_terutang).toBe(750);
    expect(buatBarisJurnalPphFinal(pph.pph_terutang)).toEqual([
      { akunKode: '5310', debit: 750, kredit: 0 },
      { akunKode: '2140', debit: 0, kredit: 750 },
    ]);

    // 5. Laba Bersih = Pendapatan (150.000) - HPP (100.000) - PPh Final (750) = 49.250
    const labaBersih = jual.subtotal_harga_jual - 100_000 - pph.pph_terutang;
    expect(labaBersih).toBe(49_250);
  });

  it('PPN Pembelian (3 kombinasi PKP/Non-PKP): Utang PBF selalu sama dengan Total Faktur', () => {
    // 1. Apotek PKP + Pemasok PKP -> Persediaan 100.000, PPN Masukan 11.000, Utang PBF 111.000
    const pkpPkp = hitungPpnPembelian({
      subtotalSebelumPpn: 100_000,
      apotekPkp: true,
      pemasokPkp: true,
    });
    expect(pkpPkp.nilai_persediaan).toBe(100_000);
    expect(pkpPkp.ppn_masukan_dikreditkan).toBe(11_000);
    expect(pkpPkp.ppn_dikapitalisasi).toBe(0);
    expect(pkpPkp.total_faktur).toBe(111_000);
    expect(pkpPkp.dikapitalisasi_ke_persediaan).toBe(false);

    // 2. Apotek Non-PKP + Pemasok PKP -> PPN dikapitalisasi: Persediaan 111.000, PPN Masukan 0, Utang PBF 111.000
    const nonPkpPkp = hitungPpnPembelian({
      subtotalSebelumPpn: 100_000,
      apotekPkp: false,
      pemasokPkp: true,
    });
    expect(nonPkpPkp.nilai_persediaan).toBe(111_000);
    expect(nonPkpPkp.ppn_masukan_dikreditkan).toBe(0);
    expect(nonPkpPkp.ppn_dikapitalisasi).toBe(11_000);
    expect(nonPkpPkp.total_faktur).toBe(111_000);
    expect(nonPkpPkp.dikapitalisasi_ke_persediaan).toBe(true);

    // 3. Pemasok Non-PKP -> Tanpa PPN: Persediaan 100.000, PPN Masukan 0, Utang PBF 100.000
    const pmkNonPkp = hitungPpnPembelian({
      subtotalSebelumPpn: 100_000,
      apotekPkp: true,
      pemasokPkp: false,
    });
    expect(pmkNonPkp.nilai_persediaan).toBe(100_000);
    expect(pmkNonPkp.ppn_masukan_dikreditkan).toBe(0);
    expect(pmkNonPkp.ppn_faktur).toBe(0);
    expect(pmkNonPkp.total_faktur).toBe(100_000);
  });

  it('Tarif dinamis (PPN 12% DPP penuh 1/1, PPh 0,75%) & peringatan batas omzet UMKM 80%/100%', () => {
    const ppnPenuh = hitungPpn({
      nominal: 100_000,
      statusPkp: true,
      hargaTermasukPpn: false,
      tarifPpnPersen: 12,
      dppPembilang: 1,
      dppPenyebut: 1,
    });
    expect(ppnPenuh.ppn).toBe(12_000);
    expect(ppnPenuh.total_dibayar).toBe(112_000);

    const pphBaru = hitungPphFinalBulanan({
      aktif: true,
      bentukUsaha: 'pt_perorangan',
      omzetBulanIni: 100_000_000,
      omzetKumulatifSebelumBulanIni: 3_800_000_000,
      tarifPersen: 0.75,
      batasOmzetUmkm: 4_800_000_000,
    });
    expect(pphBaru.pph_terutang).toBe(750_000);
    expect(pphBaru.peringatan_batas_umkm).toBe('mendekati_80');

    const pphLewat = hitungPphFinalBulanan({
      aktif: true,
      bentukUsaha: 'pt_perorangan',
      omzetBulanIni: 200_000_000,
      omzetKumulatifSebelumBulanIni: 4_700_000_000,
      tarifPersen: 0.5,
      batasOmzetUmkm: 4_800_000_000,
    });
    expect(pphLewat.peringatan_batas_umkm).toBe('melewati_100');
  });
});
