import type { PoolClient } from 'pg';
import { z } from 'zod';
import { withApotek } from '../../db/withApotek.js';
import type { KonteksPengguna } from '../../lib/authMiddleware.js';
import { GalatAplikasi } from '../../lib/galat.js';
import { Jam } from '../../lib/jam.js';
import {
  BATAS_BEBAS_OP_ACUAN,
  BATAS_OMZET_UMKM_ACUAN,
  DASAR_HUKUM_PPH_ACUAN,
  DASAR_HUKUM_PPN_ACUAN,
  DPP_PEMBILANG_ACUAN,
  DPP_PENYEBUT_ACUAN,
  TARIF_PPH_ACUAN,
  TARIF_PPN_ACUAN,
  buatBarisJurnalKompensasiPpn,
  buatBarisJurnalPphFinal,
  formatPersenRingkas,
  formatRingkasanTarifPpn,
  hitungPphFinalBulanan,
} from '../../lib/pajak.js';
import { keUangBulat } from '../../lib/uang.js';
import { ambilPetaAkun, buatJurnalDiClient } from '../akuntansi/layanan.js';
import { catatAudit } from '../../lib/audit.js';

export type JenisTarifPajak = 'ppn' | 'pph_final';

export interface TarifPajakAktif {
  id: number | null;
  jenis: JenisTarifPajak;
  tarif_persen: number;
  dpp_pembilang: number | null;
  dpp_penyebut: number | null;
  batas_bebas_tahunan_op: number | null;
  batas_omzet_umkm: number | null;
  berlaku_mulai: string;
  dasar_hukum: string;
  catatan: string | null;
}

function normalisasiTanggalDb(val: Date | string): string {
  if (val instanceof Date) return val.toISOString().slice(0, 10);
  return String(val).slice(0, 10);
}

export async function ambilTarifAktifDiClient(
  client: PoolClient,
  jenis: JenisTarifPajak,
  tanggalYmd: string,
): Promise<TarifPajakAktif> {
  const res = await client.query<{
    id: string;
    jenis: JenisTarifPajak;
    tarif_persen: string;
    dpp_pembilang: number | null;
    dpp_penyebut: number | null;
    batas_bebas_tahunan_op: string | null;
    batas_omzet_umkm: string | null;
    berlaku_mulai: Date | string;
    dasar_hukum: string;
    catatan: string | null;
  }>(
    `SELECT id, jenis, tarif_persen, dpp_pembilang, dpp_penyebut,
            batas_bebas_tahunan_op, batas_omzet_umkm, berlaku_mulai, dasar_hukum, catatan
     FROM tarif_pajak
     WHERE jenis = $1 AND berlaku_mulai <= $2::date
     ORDER BY berlaku_mulai DESC
     LIMIT 1`,
    [jenis, tanggalYmd],
  );

  const row = res.rows[0];
  if (row) {
    return {
      id: Number(row.id),
      jenis: row.jenis,
      tarif_persen: Number(row.tarif_persen),
      dpp_pembilang: row.dpp_pembilang,
      dpp_penyebut: row.dpp_penyebut,
      batas_bebas_tahunan_op:
        row.batas_bebas_tahunan_op !== null ? keUangBulat(row.batas_bebas_tahunan_op) : null,
      batas_omzet_umkm:
        row.batas_omzet_umkm !== null ? keUangBulat(row.batas_omzet_umkm) : null,
      berlaku_mulai: normalisasiTanggalDb(row.berlaku_mulai),
      dasar_hukum: row.dasar_hukum,
      catatan: row.catatan,
    };
  }

  if (jenis === 'ppn') {
    return {
      id: null,
      jenis: 'ppn',
      tarif_persen: TARIF_PPN_ACUAN,
      dpp_pembilang: DPP_PEMBILANG_ACUAN,
      dpp_penyebut: DPP_PENYEBUT_ACUAN,
      batas_bebas_tahunan_op: null,
      batas_omzet_umkm: null,
      berlaku_mulai: '2025-01-01',
      dasar_hukum: DASAR_HUKUM_PPN_ACUAN,
      catatan: null,
    };
  }
  return {
    id: null,
    jenis: 'pph_final',
    tarif_persen: TARIF_PPH_ACUAN,
    dpp_pembilang: null,
    dpp_penyebut: null,
    batas_bebas_tahunan_op: BATAS_BEBAS_OP_ACUAN,
    batas_omzet_umkm: BATAS_OMZET_UMKM_ACUAN,
    berlaku_mulai: '2026-01-01',
    dasar_hukum: DASAR_HUKUM_PPH_ACUAN,
    catatan: null,
  };
}

export const skemaTarifPajak = z
  .object({
    jenis: z.enum(['ppn', 'pph_final']),
    tarif_persen: z.number().min(0).max(25),
    dpp_pembilang: z.number().int().min(1).max(100).nullable().optional(),
    dpp_penyebut: z.number().int().min(1).max(100).nullable().optional(),
    batas_bebas_tahunan_op: z.number().int().min(0).nullable().optional(),
    batas_omzet_umkm: z.number().int().min(1).nullable().optional(),
    berlaku_mulai: z.string().regex(/^\d{4}-\d{2}-\d{2}$/, 'Format tanggal berlaku_mulai harus YYYY-MM-DD'),
    dasar_hukum: z.string().trim().min(2, 'Dasar hukum wajib diisi').max(120),
    catatan: z.string().trim().max(300).nullable().optional(),
  })
  .superRefine((v, ctx) => {
    if (v.jenis === 'pph_final' && v.tarif_persen > 5) {
      ctx.addIssue({
        code: z.ZodIssueCode.custom,
        path: ['tarif_persen'],
        message: 'Tarif PPh Final UMKM harus antara 0% sampai 5%',
      });
    }
    if (v.jenis === 'ppn') {
      const pemb = v.dpp_pembilang ?? 1;
      const peny = v.dpp_penyebut ?? 1;
      if (peny <= 0 || pemb <= 0 || pemb > peny) {
        ctx.addIssue({
          code: z.ZodIssueCode.custom,
          path: ['dpp_pembilang'],
          message: 'Pembilang DPP harus lebih besar dari 0 dan tidak melebihi penyebut',
        });
      }
    }
  });

export const skemaIdTarif = z.object({
  id: z.coerce.number().int().positive(),
});

async function pastikanTidakDiPeriodeDitutup(client: PoolClient, tanggalYmd: string): Promise<void> {
  const periode = tanggalYmd.slice(0, 7);
  const res = await client.query<{ periode: string }>(
    `SELECT periode FROM periode_akuntansi WHERE status = 'ditutup' AND periode >= $1 LIMIT 1`,
    [periode],
  );
  if ((res.rowCount ?? 0) > 0) {
    throw new GalatAplikasi('PERIODE_DITUTUP', {
      berlaku_mulai: [
        `Tanggal berlaku ${tanggalYmd} berada pada atau sebelum periode yang sudah ditutup (${res.rows[0]!.periode}).`,
      ],
    });
  }
}

export async function daftarTarifPajakLayanan(apotekId: number) {
  const hariIni = Jam.hariIniWib();
  return withApotek(apotekId, async (client) => {
    const res = await client.query<{
      id: string;
      jenis: JenisTarifPajak;
      tarif_persen: string;
      dpp_pembilang: number | null;
      dpp_penyebut: number | null;
      batas_bebas_tahunan_op: string | null;
      batas_omzet_umkm: string | null;
      berlaku_mulai: Date | string;
      dasar_hukum: string;
      catatan: string | null;
      dibuat_pada: Date;
    }>(
      `SELECT id, jenis, tarif_persen, dpp_pembilang, dpp_penyebut,
              batas_bebas_tahunan_op, batas_omzet_umkm, berlaku_mulai, dasar_hukum, catatan, dibuat_pada
       FROM tarif_pajak
       ORDER BY jenis ASC, berlaku_mulai DESC`,
    );
    const aktifPpn = await ambilTarifAktifDiClient(client, 'ppn', hariIni);
    const aktifPph = await ambilTarifAktifDiClient(client, 'pph_final', hariIni);

    const riwayat = res.rows.map((r) => {
      const tgl = normalisasiTanggalDb(r.berlaku_mulai);
      return {
        id: Number(r.id),
        jenis: r.jenis,
        tarif_persen: Number(r.tarif_persen),
        dpp_pembilang: r.dpp_pembilang,
        dpp_penyebut: r.dpp_penyebut,
        batas_bebas_tahunan_op:
          r.batas_bebas_tahunan_op !== null ? keUangBulat(r.batas_bebas_tahunan_op) : null,
        batas_omzet_umkm:
          r.batas_omzet_umkm !== null ? keUangBulat(r.batas_omzet_umkm) : null,
        berlaku_mulai: tgl,
        dasar_hukum: r.dasar_hukum,
        catatan: r.catatan,
        bisa_diubah: tgl > hariIni,
        dibuat_pada: Jam.keIsoWib(r.dibuat_pada),
      };
    });

    return {
      tanggal_acuan: hariIni,
      aktif_ppn: aktifPpn,
      aktif_pph_final: aktifPph,
      riwayat,
    };
  });
}

export async function tambahTarifPajakLayanan(
  pengguna: KonteksPengguna,
  input: z.infer<typeof skemaTarifPajak>,
) {
  return withApotek(pengguna.apotekId, async (client) => {
    await pastikanTidakDiPeriodeDitutup(client, input.berlaku_mulai);

    const dup = await client.query(
      `SELECT id FROM tarif_pajak WHERE jenis = $1 AND berlaku_mulai = $2::date`,
      [input.jenis, input.berlaku_mulai],
    );
    if ((dup.rowCount ?? 0) > 0) {
      throw new GalatAplikasi('DUPLIKAT', {
        berlaku_mulai: [
          `Sudah ada tarif ${input.jenis.toUpperCase()} untuk tanggal mulai ${input.berlaku_mulai}.`,
        ],
      });
    }

    const res = await client.query<{ id: string }>(
      `INSERT INTO tarif_pajak (
         apotek_id, jenis, tarif_persen, dpp_pembilang, dpp_penyebut,
         batas_bebas_tahunan_op, batas_omzet_umkm, berlaku_mulai, dasar_hukum, catatan, dibuat_oleh
       ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8::date, $9, $10, $11)
       RETURNING id`,
      [
        pengguna.apotekId,
        input.jenis,
        input.tarif_persen,
        input.jenis === 'ppn' ? (input.dpp_pembilang ?? 1) : null,
        input.jenis === 'ppn' ? (input.dpp_penyebut ?? 1) : null,
        input.jenis === 'pph_final' ? (input.batas_bebas_tahunan_op ?? 0) : null,
        input.jenis === 'pph_final' ? (input.batas_omzet_umkm ?? BATAS_OMZET_UMKM_ACUAN) : null,
        input.berlaku_mulai,
        input.dasar_hukum,
        input.catatan ?? null,
        pengguna.id,
      ],
    );
    const id = Number(res.rows[0]!.id);
    await catatAudit(client, {
      apotekId: pengguna.apotekId,
      penggunaId: pengguna.id,
      aksi: 'TAMBAH_TARIF_PAJAK',
      entitas: 'tarif_pajak',
      entitasId: String(id),
      hasil: 'berhasil',
      detail: input,
    });
    return { id, ...input };
  });
}

export async function ubahTarifPajakLayanan(
  pengguna: KonteksPengguna,
  id: number,
  input: z.infer<typeof skemaTarifPajak>,
) {
  const hariIni = Jam.hariIniWib();
  return withApotek(pengguna.apotekId, async (client) => {
    const lamaRes = await client.query<{ berlaku_mulai: Date | string; jenis: JenisTarifPajak }>(
      `SELECT berlaku_mulai, jenis FROM tarif_pajak WHERE id = $1`,
      [id],
    );
    if ((lamaRes.rowCount ?? 0) === 0) {
      throw new GalatAplikasi('TIDAK_DITEMUKAN', { pesan: 'Tarif pajak tidak ditemukan.' });
    }
    const tglLama = normalisasiTanggalDb(lamaRes.rows[0]!.berlaku_mulai);
    if (tglLama <= hariIni) {
      throw new GalatAplikasi('VALIDASI_GAGAL', {
        berlaku_mulai: ['Tarif yang sudah berlaku tidak boleh diubah. Tambahkan tarif baru dengan tanggal berlaku baru.'],
      });
    }
    await pastikanTidakDiPeriodeDitutup(client, input.berlaku_mulai);

    const dup = await client.query(
      `SELECT id FROM tarif_pajak WHERE jenis = $1 AND berlaku_mulai = $2::date AND id <> $3`,
      [input.jenis, input.berlaku_mulai, id],
    );
    if ((dup.rowCount ?? 0) > 0) {
      throw new GalatAplikasi('DUPLIKAT', {
        berlaku_mulai: [`Sudah ada tarif ${input.jenis.toUpperCase()} untuk tanggal ${input.berlaku_mulai}.`],
      });
    }

    await client.query(
      `UPDATE tarif_pajak
       SET jenis = $1, tarif_persen = $2, dpp_pembilang = $3, dpp_penyebut = $4,
           batas_bebas_tahunan_op = $5, batas_omzet_umkm = $6,
           berlaku_mulai = $7::date, dasar_hukum = $8, catatan = $9
       WHERE id = $10`,
      [
        input.jenis,
        input.tarif_persen,
        input.jenis === 'ppn' ? (input.dpp_pembilang ?? 1) : null,
        input.jenis === 'ppn' ? (input.dpp_penyebut ?? 1) : null,
        input.jenis === 'pph_final' ? (input.batas_bebas_tahunan_op ?? 0) : null,
        input.jenis === 'pph_final' ? (input.batas_omzet_umkm ?? BATAS_OMZET_UMKM_ACUAN) : null,
        input.berlaku_mulai,
        input.dasar_hukum,
        input.catatan ?? null,
        id,
      ],
    );
    await catatAudit(client, {
      apotekId: pengguna.apotekId,
      penggunaId: pengguna.id,
      aksi: 'UBAH_TARIF_PAJAK',
      entitas: 'tarif_pajak',
      entitasId: String(id),
      hasil: 'berhasil',
      detail: input,
    });
    return { id, ...input };
  });
}

export async function hapusTarifPajakLayanan(pengguna: KonteksPengguna, id: number) {
  const hariIni = Jam.hariIniWib();
  return withApotek(pengguna.apotekId, async (client) => {
    const lamaRes = await client.query<{ berlaku_mulai: Date | string; jenis: string }>(
      `SELECT berlaku_mulai, jenis FROM tarif_pajak WHERE id = $1`,
      [id],
    );
    if ((lamaRes.rowCount ?? 0) === 0) {
      throw new GalatAplikasi('TIDAK_DITEMUKAN', { pesan: 'Tarif pajak tidak ditemukan.' });
    }
    const tglLama = normalisasiTanggalDb(lamaRes.rows[0]!.berlaku_mulai);
    if (tglLama <= hariIni) {
      throw new GalatAplikasi('VALIDASI_GAGAL', {
        id: ['Tarif yang sudah atau sedang berlaku tidak boleh dihapus demi keutuhan riwayat pajak.'],
      });
    }
    await client.query(`DELETE FROM tarif_pajak WHERE id = $1`, [id]);
    await catatAudit(client, {
      apotekId: pengguna.apotekId,
      penggunaId: pengguna.id,
      aksi: 'HAPUS_TARIF_PAJAK',
      entitas: 'tarif_pajak',
      entitasId: String(id),
      hasil: 'berhasil',
      detail: { berlaku_mulai: tglLama, jenis: lamaRes.rows[0]!.jenis },
    });
    return { status: 'dihapus', id };
  });
}

export async function kembalikanTarifBawaanLayanan(pengguna: KonteksPengguna) {
  const hariIni = Jam.hariIniWib();
  return withApotek(pengguna.apotekId, async (client) => {
    await pastikanTidakDiPeriodeDitutup(client, hariIni);
    await client.query(
      `INSERT INTO tarif_pajak (apotek_id, jenis, tarif_persen, dpp_pembilang, dpp_penyebut, berlaku_mulai, dasar_hukum, catatan, dibuat_oleh)
       VALUES ($1, 'ppn', $2, $3, $4, $5::date, $6, 'Dikembalikan ke acuan bawaan', $7)
       ON CONFLICT (apotek_id, jenis, berlaku_mulai) DO UPDATE
       SET tarif_persen = EXCLUDED.tarif_persen, dpp_pembilang = EXCLUDED.dpp_pembilang,
           dpp_penyebut = EXCLUDED.dpp_penyebut, dasar_hukum = EXCLUDED.dasar_hukum, catatan = EXCLUDED.catatan`,
      [pengguna.apotekId, TARIF_PPN_ACUAN, DPP_PEMBILANG_ACUAN, DPP_PENYEBUT_ACUAN, hariIni, DASAR_HUKUM_PPN_ACUAN, pengguna.id],
    );
    await client.query(
      `INSERT INTO tarif_pajak (apotek_id, jenis, tarif_persen, batas_bebas_tahunan_op, batas_omzet_umkm, berlaku_mulai, dasar_hukum, catatan, dibuat_oleh)
       VALUES ($1, 'pph_final', $2, $3, $4, $5::date, $6, 'Dikembalikan ke acuan bawaan', $7)
       ON CONFLICT (apotek_id, jenis, berlaku_mulai) DO UPDATE
       SET tarif_persen = EXCLUDED.tarif_persen, batas_bebas_tahunan_op = EXCLUDED.batas_bebas_tahunan_op,
           batas_omzet_umkm = EXCLUDED.batas_omzet_umkm, dasar_hukum = EXCLUDED.dasar_hukum, catatan = EXCLUDED.catatan`,
      [pengguna.apotekId, TARIF_PPH_ACUAN, BATAS_BEBAS_OP_ACUAN, BATAS_OMZET_UMKM_ACUAN, hariIni, DASAR_HUKUM_PPH_ACUAN, pengguna.id],
    );
    await catatAudit(client, {
      apotekId: pengguna.apotekId,
      penggunaId: pengguna.id,
      aksi: 'KEMBALIKAN_TARIF_BAWAAN',
      entitas: 'tarif_pajak',
      entitasId: hariIni,
      hasil: 'berhasil',
      detail: { berlaku_mulai: hariIni },
    });
    return { status: 'berhasil', berlaku_mulai: hariIni };
  });
}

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

    const tglAcuanPeriode = akhirBulanDariPeriode(periode);
    const tarifPpnAktif = await ambilTarifAktifDiClient(client, 'ppn', tglAcuanPeriode);
    const tarifPphAktif = await ambilTarifAktifDiClient(client, 'pph_final', tglAcuanPeriode);

    const pphFinal = hitungPphFinalBulanan({
      aktif: cfg?.pph_final_aktif !== false,
      bentukUsaha: cfg?.bentuk_usaha ?? 'pt_perorangan',
      omzetBulanIni: omzetNeto,
      omzetKumulatifSebelumBulanIni: omzetSebelum,
      tarifPersen: tarifPphAktif.tarif_persen,
      batasBebasTahunanOp: tarifPphAktif.batas_bebas_tahunan_op ?? 0,
      batasOmzetUmkm: tarifPphAktif.batas_omzet_umkm ?? BATAS_OMZET_UMKM_ACUAN,
    });

    const pembilang = tarifPpnAktif.dpp_pembilang ?? DPP_PEMBILANG_ACUAN;
    const penyebut = tarifPpnAktif.dpp_penyebut ?? DPP_PENYEBUT_ACUAN;

    return {
      periode,
      status_pkp: statusPkp,
      npwp: cfg?.npwp ?? '',
      nama_pkp: cfg?.nama_pkp ?? '',
      tarif_ppn_persen: tarifPpnAktif.tarif_persen,
      dpp_pembilang: pembilang,
      dpp_penyebut: penyebut,
      dasar_hukum_ppn: formatRingkasanTarifPpn({
        tarifPersen: tarifPpnAktif.tarif_persen,
        dppPembilang: pembilang,
        dppPenyebut: penyebut,
        dasarHukum: tarifPpnAktif.dasar_hukum,
      }),
      dasar_hukum_pph: `${tarifPphAktif.dasar_hukum} (PPh Final UMKM ${formatPersenRingkas(tarifPphAktif.tarif_persen)})`,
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
      keterangan: `PPh Final UMKM ${formatPersenRingkas(lap.pph_final.tarif_persen)} Masa ${periode} (${lap.dasar_hukum_pph})`,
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
