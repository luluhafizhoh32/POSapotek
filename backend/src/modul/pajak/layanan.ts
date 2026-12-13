import { z } from 'zod';
import { withApotek } from '../../db/withApotek.js';
import type { KonteksPengguna } from '../../lib/authMiddleware.js';
import { GalatAplikasi } from '../../lib/galat.js';
import { Jam } from '../../lib/jam.js';
import {
  buatBarisJurnalKompensasiPpn,
  buatBarisJurnalPphFinal,
  hitungPphFinalBulanan,
} from '../../lib/pajak.js';
import { keUangBulat } from '../../lib/uang.js';
import { ambilPetaAkun, buatJurnalDiClient } from '../akuntansi/layanan.js';

export const skemaPeriodePajak = z.object({
  periode: z
    .string()
    .regex(/^\d{4}-\d{2}$/, 'Format periode harus YYYY-MM')
    .optional(),
});

function akhirBulanDariPeriode(periode: string): string {
  const [yStr, mStr] = periode.split('-');
  const y = Number(yStr);
  const m = Number(mStr);
  const akhir = new Date(Date.UTC(y, m, 0));
  return akhir.toISOString().slice(0, 10);
}

export async function laporanPajakLayanan(apotekId: number, periodeRaw?: string) {
  const periode = periodeRaw ?? Jam.hariIniWib().slice(0, 7);
  const tahun = periode.slice(0, 4);

  return withApotek(apotekId, async (client) => {
    const cfgRes = await client.query<{
      status_pkp: boolean;
      npwp: string | null;
      nama_pkp: string | null;
      tarif_ppn_persen: number;
      dpp_pembilang: number;
      dpp_penyebut: number;
      pph_final_aktif: boolean;
      bentuk_usaha: string;
    }>(
      `SELECT status_pkp, npwp, nama_pkp, tarif_ppn_persen, dpp_pembilang, dpp_penyebut,
              pph_final_aktif, bentuk_usaha
       FROM pengaturan_apotek WHERE apotek_id = $1`,
      [apotekId],
    );
    const cfg = cfgRes.rows[0];
    const statusPkp = Boolean(cfg?.status_pkp);

    const pjRes = await client.query<{
      omzet_neto: string;
      total_dpp: string;
      total_ppn_keluaran: string;
      jumlah_transaksi: string;
    }>(
      `SELECT COALESCE(SUM(total - COALESCE(ppn_nominal, 0)), 0) AS omzet_neto,
              COALESCE(SUM(COALESCE(dpp_nilai_lain, 0)), 0) AS total_dpp,
              COALESCE(SUM(COALESCE(ppn_nominal, 0)), 0) AS total_ppn_keluaran,
              COUNT(*) AS jumlah_transaksi
       FROM penjualan
       WHERE to_char(waktu AT TIME ZONE 'Asia/Jakarta', 'YYYY-MM') = $1`,
      [periode],
    );
    const pj = pjRes.rows[0]!;
    const omzetNeto = keUangBulat(pj.omzet_neto);
    const totalDpp = keUangBulat(pj.total_dpp);
    const ppnKeluaran = keUangBulat(pj.total_ppn_keluaran);
    const jumlahTrx = Number(pj.jumlah_transaksi);

    const poRes = await client.query<{
      total_ppn_masukan: string;
      jumlah_faktur: string;
    }>(
      `SELECT COALESCE(SUM(COALESCE(ppn_masukan, 0)), 0) AS total_ppn_masukan,
              COUNT(*) AS jumlah_faktur
       FROM penerimaan_barang
       WHERE to_char(waktu AT TIME ZONE 'Asia/Jakarta', 'YYYY-MM') = $1`,
      [periode],
    );
    const po = poRes.rows[0]!;
    const ppnMasukan = keUangBulat(po.total_ppn_masukan);
    const jumlahFaktur = Number(po.jumlah_faktur);

    const selisihPpn = ppnKeluaran - ppnMasukan;
    const ppnKurangBayar = selisihPpn > 0 ? selisihPpn : 0;
    const ppnLebihBayar = selisihPpn < 0 ? -selisihPpn : 0;

    const kompRes = await client.query(
      `SELECT id FROM jurnal WHERE periode = $1 AND jenis = 'kompensasi_ppn' LIMIT 1`,
      [periode],
    );
    const pphJurnalRes = await client.query(
      `SELECT id FROM jurnal WHERE periode = $1 AND jenis = 'pph_final' LIMIT 1`,
      [periode],
    );

    const kumRes = await client.query<{ omzet_sebelum: string }>(
      `SELECT COALESCE(SUM(total - COALESCE(ppn_nominal, 0)), 0) AS omzet_sebelum
       FROM penjualan
       WHERE to_char(waktu AT TIME ZONE 'Asia/Jakarta', 'YYYY') = $1
         AND to_char(waktu AT TIME ZONE 'Asia/Jakarta', 'YYYY-MM') < $2`,
      [tahun, periode],
    );
    const omzetSebelum = keUangBulat(kumRes.rows[0]?.omzet_sebelum ?? 0);

    const pphFinal = hitungPphFinalBulanan({
      aktif: cfg?.pph_final_aktif !== false,
      bentukUsaha: cfg?.bentuk_usaha ?? 'pt_perorangan',
      omzetBulanIni: omzetNeto,
      omzetKumulatifSebelumBulanIni: omzetSebelum,
    });

    return {
      periode,
      status_pkp: statusPkp,
      npwp: cfg?.npwp ?? '',
      nama_pkp: cfg?.nama_pkp ?? '',
      tarif_ppn_persen: cfg?.tarif_ppn_persen ?? 12,
      dpp_pembilang: cfg?.dpp_pembilang ?? 11,
      dpp_penyebut: cfg?.dpp_penyebut ?? 12,
      dasar_hukum_ppn: 'PMK 131/2024 (12% × DPP 11/12 = efektif 11%)',
      dasar_hukum_pph: 'PP 20/2026 (PPh Final UMKM 0,5%)',
      ppn: {
        jumlah_transaksi: jumlahTrx,
        jumlah_faktur_masukan: jumlahFaktur,
        omzet_kena_ppn: omzetNeto,
        dpp_nilai_lain: totalDpp,
        ppn_keluaran: ppnKeluaran,
        ppn_masukan: ppnMasukan,
        ppn_kurang_bayar: ppnKurangBayar,
        ppn_lebih_bayar: ppnLebihBayar,
        sudah_dikompensasi: (kompRes.rowCount ?? 0) > 0,
      },
      pph_final: {
        ...pphFinal,
        sudah_dijurnal: (pphJurnalRes.rowCount ?? 0) > 0,
      },
    };
  });
}

export async function kompensasiPpnLayanan(pengguna: KonteksPengguna, periodeRaw?: string) {
  const periode = periodeRaw ?? Jam.hariIniWib().slice(0, 7);

  return withApotek(pengguna.apotekId, async (client) => {
    const ada = await client.query(
      `SELECT id FROM jurnal WHERE periode = $1 AND jenis = 'kompensasi_ppn' LIMIT 1`,
      [periode],
    );
    if ((ada.rowCount ?? 0) > 0) {
      throw new GalatAplikasi('DUPLIKAT', {
        pesan: `Kompensasi PPN periode ${periode} sudah dicatat.`,
      });
    }

    const pjRes = await client.query<{ k: string }>(
      `SELECT COALESCE(SUM(COALESCE(ppn_nominal, 0)), 0) AS k
       FROM penjualan
       WHERE to_char(waktu AT TIME ZONE 'Asia/Jakarta', 'YYYY-MM') = $1`,
      [periode],
    );
    const poRes = await client.query<{ m: string }>(
      `SELECT COALESCE(SUM(COALESCE(ppn_masukan, 0)), 0) AS m
       FROM penerimaan_barang
       WHERE to_char(waktu AT TIME ZONE 'Asia/Jakarta', 'YYYY-MM') = $1`,
      [periode],
    );
    const ppnKeluaran = keUangBulat(pjRes.rows[0]?.k ?? 0);
    const ppnMasukan = keUangBulat(poRes.rows[0]?.m ?? 0);
    const barisKode = buatBarisJurnalKompensasiPpn(ppnKeluaran, ppnMasukan);
    if (barisKode.length === 0) {
      throw new GalatAplikasi('VALIDASI_GAGAL', {
        periode: [`Tidak ada PPN Keluaran untuk dikompensasi pada ${periode}.`],
      });
    }

    const petaAkun = await ambilPetaAkun(client);
    const tglAkhir = akhirBulanDariPeriode(periode);
    await buatJurnalDiClient(client, {
      apotekId: pengguna.apotekId,
      tanggal: tglAkhir,
      jenis: 'kompensasi_ppn',
      keterangan: `Kompensasi PPN Masa ${periode}`,
      sumberTipe: 'pajak',
      sumberId: null,
      dibuatOleh: pengguna.id,
      baris: barisKode.map((b) => ({
        akunId: petaAkun.get(b.akunKode)!.id,
        debit: b.debit,
        kredit: b.kredit,
      })),
    });

    return { status: 'berhasil', periode };
  });
}

export async function jurnalPphFinalLayanan(pengguna: KonteksPengguna, periodeRaw?: string) {
  const periode = periodeRaw ?? Jam.hariIniWib().slice(0, 7);
  const lap = await laporanPajakLayanan(pengguna.apotekId, periode);

  return withApotek(pengguna.apotekId, async (client) => {
    const ada = await client.query(
      `SELECT id FROM jurnal WHERE periode = $1 AND jenis = 'pph_final' LIMIT 1`,
      [periode],
    );
    if ((ada.rowCount ?? 0) > 0) {
      throw new GalatAplikasi('DUPLIKAT', {
        pesan: `PPh Final UMKM periode ${periode} sudah dicatat.`,
      });
    }

    const pph = lap.pph_final.pph_terutang;
    const barisKode = buatBarisJurnalPphFinal(pph);
    if (barisKode.length === 0) {
      throw new GalatAplikasi('VALIDASI_GAGAL', {
        periode: [`PPh Final terutang periode ${periode} bernilai Rp 0.`],
      });
    }

    const petaAkun = await ambilPetaAkun(client);
    const tglAkhir = akhirBulanDariPeriode(periode);
    await buatJurnalDiClient(client, {
      apotekId: pengguna.apotekId,
      tanggal: tglAkhir,
      jenis: 'pph_final',
      keterangan: `PPh Final UMKM 0,5% Masa ${periode} (PP 20/2026)`,
      sumberTipe: 'pajak',
      sumberId: null,
      dibuatOleh: pengguna.id,
      baris: barisKode.map((b) => ({
        akunId: petaAkun.get(b.akunKode)!.id,
        debit: b.debit,
        kredit: b.kredit,
      })),
    });

    return { status: 'berhasil', periode, pph_terutang: pph };
  });
}
