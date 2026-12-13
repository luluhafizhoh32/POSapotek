/**
 * Logika pajak apotek Indonesia (acuan per Desember 2026) — identik dengan mobile/lib/data/logika/pajak_logika.dart:
 * 1. PPN — PMK 131/2024: tarif formal 12%, DPP Nilai Lain = 11/12 × Harga Jual → tarif efektif 11%.
 * 2. PPh Final UMKM — PP 20/2026: tarif 0,5% dari peredaran bruto (omzet tanpa PPN).
 *    - Orang Pribadi: bebas pajak untuk omzet kumulatif sampai Rp 500.000.000/tahun.
 *    - PT Perorangan / Badan UMKM: dikenakan 0,5% atas seluruh omzet bruto.
 */

export interface RincianPpn {
  status_pkp: boolean;
  harga_termasuk_ppn: boolean;
  subtotal_harga_jual: number;
  dpp_nilai_lain: number;
  ppn: number;
  total_dibayar: number;
  tarif_ppn_persen: number;
  dpp_pembilang: number;
  dpp_penyebut: number;
}

export function hitungPpn(params: {
  nominal: number;
  statusPkp: boolean;
  hargaTermasukPpn?: boolean;
  tarifPpnPersen?: number;
  dppPembilang?: number;
  dppPenyebut?: number;
}): RincianPpn {
  const {
    nominal,
    statusPkp,
    hargaTermasukPpn = true,
    tarifPpnPersen = 12,
    dppPembilang = 11,
    dppPenyebut = 12,
  } = params;

  if (nominal <= 0) {
    return {
      status_pkp: statusPkp,
      harga_termasuk_ppn: hargaTermasukPpn,
      subtotal_harga_jual: 0,
      dpp_nilai_lain: 0,
      ppn: 0,
      total_dibayar: 0,
      tarif_ppn_persen: tarifPpnPersen,
      dpp_pembilang: dppPembilang,
      dpp_penyebut: dppPenyebut,
    };
  }

  if (!statusPkp) {
    return {
      status_pkp: false,
      harga_termasuk_ppn: hargaTermasukPpn,
      subtotal_harga_jual: nominal,
      dpp_nilai_lain: 0,
      ppn: 0,
      total_dibayar: nominal,
      tarif_ppn_persen: tarifPpnPersen,
      dpp_pembilang: dppPembilang,
      dpp_penyebut: dppPenyebut,
    };
  }

  const penyebut = dppPenyebut <= 0 ? 12 : dppPenyebut;
  const tarifEfektif = (tarifPpnPersen / 100) * (dppPembilang / penyebut);

  if (hargaTermasukPpn) {
    const hargaJual = Math.round(nominal / (1 + tarifEfektif));
    const dppNilaiLain = Math.round((hargaJual * dppPembilang) / penyebut);
    const ppn = nominal - hargaJual;
    return {
      status_pkp: true,
      harga_termasuk_ppn: true,
      subtotal_harga_jual: hargaJual,
      dpp_nilai_lain: dppNilaiLain,
      ppn,
      total_dibayar: nominal,
      tarif_ppn_persen: tarifPpnPersen,
      dpp_pembilang: dppPembilang,
      dpp_penyebut: penyebut,
    };
  } else {
    const dppNilaiLain = Math.round((nominal * dppPembilang) / penyebut);
    const ppn = Math.round(nominal * tarifEfektif);
    return {
      status_pkp: true,
      harga_termasuk_ppn: false,
      subtotal_harga_jual: nominal,
      dpp_nilai_lain: dppNilaiLain,
      ppn,
      total_dibayar: nominal + ppn,
      tarif_ppn_persen: tarifPpnPersen,
      dpp_pembilang: dppPembilang,
      dpp_penyebut: penyebut,
    };
  }
}

export interface RincianPphFinal {
  aktif: boolean;
  bentuk_usaha: string;
  omzet_bulan_ini: number;
  omzet_kumulatif_tahun_berjalan: number;
  batas_bebas_tahunan: number;
  dasar_pengenaan: number;
  tarif_persen: number;
  pph_terutang: number;
}

export function hitungPphFinalBulanan(params: {
  aktif: boolean;
  bentukUsaha: string;
  omzetBulanIni: number;
  omzetKumulatifSebelumBulanIni?: number;
}): RincianPphFinal {
  const {
    aktif,
    bentukUsaha,
    omzetBulanIni,
    omzetKumulatifSebelumBulanIni = 0,
  } = params;

  const batasOp = 500_000_000;
  const kumulatif = omzetKumulatifSebelumBulanIni + omzetBulanIni;
  const isOp = bentukUsaha === 'orang_pribadi';

  if (!aktif || omzetBulanIni <= 0) {
    return {
      aktif,
      bentuk_usaha: bentukUsaha,
      omzet_bulan_ini: omzetBulanIni,
      omzet_kumulatif_tahun_berjalan: kumulatif,
      batas_bebas_tahunan: isOp ? batasOp : 0,
      dasar_pengenaan: 0,
      tarif_persen: 0.5,
      pph_terutang: 0,
    };
  }

  let dasarPengenaan = omzetBulanIni;
  if (isOp) {
    const sisaBebas = Math.max(0, Math.min(batasOp, batasOp - omzetKumulatifSebelumBulanIni));
    dasarPengenaan = Math.max(0, Math.min(omzetBulanIni, omzetBulanIni - sisaBebas));
  }

  const pphTerutang = Math.round(dasarPengenaan * 0.005);
  return {
    aktif: true,
    bentuk_usaha: bentukUsaha,
    omzet_bulan_ini: omzetBulanIni,
    omzet_kumulatif_tahun_berjalan: kumulatif,
    batas_bebas_tahunan: isOp ? batasOp : 0,
    dasar_pengenaan: dasarPengenaan,
    tarif_persen: 0.5,
    pph_terutang: pphTerutang,
  };
}

export interface BarisJurnalPajak {
  akunKode: string;
  debit: number;
  kredit: number;
}

export function buatBarisJurnalKompensasiPpn(
  ppnKeluaran: number,
  ppnMasukan: number,
): BarisJurnalPajak[] {
  if (ppnKeluaran <= 0) return [];
  const dikompensasi = Math.min(ppnKeluaran, Math.max(0, ppnMasukan));
  const kurangBayar = ppnKeluaran - dikompensasi;
  const baris: BarisJurnalPajak[] = [
    { akunKode: '2130', debit: ppnKeluaran, kredit: 0 },
  ];
  if (dikompensasi > 0) {
    baris.push({ akunKode: '1150', debit: 0, kredit: dikompensasi });
  }
  if (kurangBayar > 0) {
    baris.push({ akunKode: '2131', debit: 0, kredit: kurangBayar });
  }
  return baris;
}

export function buatBarisJurnalPphFinal(nominal: number): BarisJurnalPajak[] {
  if (nominal <= 0) return [];
  return [
    { akunKode: '5310', debit: nominal, kredit: 0 },
    { akunKode: '2140', debit: 0, kredit: nominal },
  ];
}
