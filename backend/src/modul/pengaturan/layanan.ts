import { z } from 'zod';
import { withApotek } from '../../db/withApotek.js';
import { Jam } from '../../lib/jam.js';
import { ambilTarifAktifDiClient } from '../pajak/layanan.js';
import { catatAudit } from '../../lib/audit.js';
import type { KonteksPengguna } from '../../lib/authMiddleware.js';
import { GalatAplikasi } from '../../lib/galat.js';
import { teksOpsional, teksWajib } from '../../lib/validasi.js';

export const skemaUbahPengaturan = z
  .object({
    nama: teksWajib(1, 150).optional(),
    alamat: teksOpsional(500).optional(),
    telepon: teksOpsional(50).optional(),
    batas_near_expired_hari: z.number().int().min(1).max(365).optional(),
    laporan_bulanan_tanggal: z.number().int().min(1).max(28).optional(),
    kepala_struk: z.string().trim().max(200).optional(),
    kaki_struk: z.string().trim().max(200).optional(),
    qris_lampiran_id: z.string().uuid().nullable().optional(),
    bank_nama: teksOpsional(100).optional(),
    bank_nomor_rekening: teksOpsional(60).optional(),
    bank_atas_nama: teksOpsional(150).optional(),
    status_pkp: z.boolean().optional(),
    npwp: z
      .string()
      .trim()
      .max(30)
      .refine(
        (v) => {
          if (v === '') return true;
          const d = v.replace(/\D/g, '');
          return d.length === 16 || d.length === 15;
        },
        { message: 'NPWP harus 16 digit (atau 15 digit format lama).' },
      )
      .nullable()
      .optional(),
    nama_pkp: z.string().trim().max(150).nullable().optional(),
    harga_termasuk_ppn: z.boolean().optional(),
    tarif_ppn_persen: z.number().int().min(0).max(30).optional(),
    dpp_pembilang: z.number().int().min(1).max(100).optional(),
    dpp_penyebut: z.number().int().min(1).max(100).optional(),
    tanggal_berlaku_ppn: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).nullable().optional(),
    pph_final_aktif: z.boolean().optional(),
    bentuk_usaha: z.enum(['orang_pribadi', 'pt_perorangan']).optional(),
    nama_apj: z.string().trim().max(120).nullable().optional(),
    nomor_sipa: z.string().trim().max(100).nullable().optional(),
    wajib_pindai_batch: z.boolean().optional(),
  })
  .strict();

export async function ambilPengaturanLayanan(apotekId: number) {
  return withApotek(apotekId, async (client) => {
    const res = await client.query<{
      kode: string;
      nama: string;
      alamat: string | null;
      telepon: string | null;
      batas_near_expired_hari: number;
      laporan_bulanan_tanggal: number;
      kepala_struk: string;
      kaki_struk: string;
      qris_lampiran_id: string | null;
      bank_nama: string | null;
      bank_nomor_rekening: string | null;
      bank_atas_nama: string | null;
      status_pkp: boolean;
      npwp: string | null;
      nama_pkp: string | null;
      harga_termasuk_ppn: boolean;
      tarif_ppn_persen: number;
      dpp_pembilang: number;
      dpp_penyebut: number;
      tanggal_berlaku_ppn: Date | string | null;
      pph_final_aktif: boolean;
      bentuk_usaha: string;
      nama_apj: string | null;
      nomor_sipa: string | null;
      wajib_pindai_batch: boolean;
    }>(
      `SELECT a.kode, a.nama, a.alamat, a.telepon,
              p.batas_near_expired_hari, p.laporan_bulanan_tanggal,
              p.kepala_struk, p.kaki_struk,
              p.qris_lampiran_id, p.bank_nama, p.bank_nomor_rekening, p.bank_atas_nama,
              p.status_pkp, p.npwp, p.nama_pkp, p.harga_termasuk_ppn,
              p.tarif_ppn_persen, p.dpp_pembilang, p.dpp_penyebut, p.tanggal_berlaku_ppn,
              p.pph_final_aktif, p.bentuk_usaha, p.nama_apj, p.nomor_sipa,
              COALESCE(p.wajib_pindai_batch, false) AS wajib_pindai_batch
       FROM apotek a
       JOIN pengaturan_apotek p ON p.apotek_id = a.id
       WHERE a.id = $1`,
      [apotekId],
    );

    const row = res.rows[0];
    if (!row) {
      throw new GalatAplikasi('TIDAK_DITEMUKAN');
    }

    const hariIni = Jam.hariIniWib();
    const tarifPpnAktif = await ambilTarifAktifDiClient(client, 'ppn', hariIni);
    const tarifPphAktif = await ambilTarifAktifDiClient(client, 'pph_final', hariIni);

    return {
      apotek: {
        kode: row.kode,
        nama: row.nama,
        alamat: row.alamat,
        telepon: row.telepon,
      },
      batas_near_expired_hari: row.batas_near_expired_hari,
      laporan_bulanan_tanggal: row.laporan_bulanan_tanggal,
      kepala_struk: row.kepala_struk,
      kaki_struk: row.kaki_struk,
      qris_lampiran_id: row.qris_lampiran_id,
      bank_nama: row.bank_nama,
      bank_nomor_rekening: row.bank_nomor_rekening,
      bank_atas_nama: row.bank_atas_nama,
      status_pkp: Boolean(row.status_pkp),
      npwp: row.npwp ?? '',
      nama_pkp: row.nama_pkp ?? '',
      harga_termasuk_ppn: row.harga_termasuk_ppn !== false,
      tarif_ppn_persen: tarifPpnAktif.tarif_persen,
      dpp_pembilang: tarifPpnAktif.dpp_pembilang ?? 1,
      dpp_penyebut: tarifPpnAktif.dpp_penyebut ?? 1,
      dasar_hukum_ppn: tarifPpnAktif.dasar_hukum,
      tanggal_berlaku_ppn: tarifPpnAktif.berlaku_mulai,
      pph_final_aktif: row.pph_final_aktif !== false,
      tarif_pph_persen: tarifPphAktif.tarif_persen,
      batas_bebas_tahunan_op: tarifPphAktif.batas_bebas_tahunan_op ?? 0,
      batas_omzet_umkm: tarifPphAktif.batas_omzet_umkm ?? 4_800_000_000,
      dasar_hukum_pph: tarifPphAktif.dasar_hukum,
      bentuk_usaha: row.bentuk_usaha ?? 'pt_perorangan',
      nama_apj: row.nama_apj ?? '',
      nomor_sipa: row.nomor_sipa ?? '',
      wajib_pindai_batch: Boolean(row.wajib_pindai_batch),
    };
  });
}

export async function ubahPengaturanLayanan(
  pengguna: KonteksPengguna,
  input: z.infer<typeof skemaUbahPengaturan>,
) {
  await withApotek(pengguna.apotekId, async (client) => {
    if (
      input.nama !== undefined ||
      input.alamat !== undefined ||
      input.telepon !== undefined
    ) {
      await client.query(
        `UPDATE apotek
         SET nama = COALESCE($1, nama),
             alamat = CASE WHEN $2::boolean THEN $3 ELSE alamat END,
             telepon = CASE WHEN $4::boolean THEN $5 ELSE telepon END
         WHERE id = $6`,
        [
          input.nama ?? null,
          input.alamat !== undefined,
          input.alamat ?? null,
          input.telepon !== undefined,
          input.telepon ?? null,
          pengguna.apotekId,
        ],
      );
    }

    if (
      input.batas_near_expired_hari !== undefined ||
      input.laporan_bulanan_tanggal !== undefined ||
      input.kepala_struk !== undefined ||
      input.kaki_struk !== undefined ||
      input.qris_lampiran_id !== undefined ||
      input.bank_nama !== undefined ||
      input.bank_nomor_rekening !== undefined ||
      input.bank_atas_nama !== undefined ||
      input.status_pkp !== undefined ||
      input.npwp !== undefined ||
      input.nama_pkp !== undefined ||
      input.harga_termasuk_ppn !== undefined ||
      input.tarif_ppn_persen !== undefined ||
      input.dpp_pembilang !== undefined ||
      input.dpp_penyebut !== undefined ||
      input.tanggal_berlaku_ppn !== undefined ||
      input.pph_final_aktif !== undefined ||
      input.bentuk_usaha !== undefined ||
      input.nama_apj !== undefined ||
      input.nomor_sipa !== undefined ||
      input.wajib_pindai_batch !== undefined
    ) {
      await client.query(
        `UPDATE pengaturan_apotek
         SET batas_near_expired_hari = COALESCE($1, batas_near_expired_hari),
             laporan_bulanan_tanggal = COALESCE($2, laporan_bulanan_tanggal),
             kepala_struk = COALESCE($3, kepala_struk),
             kaki_struk = COALESCE($4, kaki_struk),
             qris_lampiran_id = CASE WHEN $5::boolean THEN $6::uuid ELSE qris_lampiran_id END,
             bank_nama = CASE WHEN $7::boolean THEN $8 ELSE bank_nama END,
             bank_nomor_rekening = CASE WHEN $9::boolean THEN $10 ELSE bank_nomor_rekening END,
             bank_atas_nama = CASE WHEN $11::boolean THEN $12 ELSE bank_atas_nama END,
             status_pkp = COALESCE($13, status_pkp),
             npwp = CASE WHEN $14::boolean THEN $15 ELSE npwp END,
             nama_pkp = CASE WHEN $16::boolean THEN $17 ELSE nama_pkp END,
             harga_termasuk_ppn = COALESCE($18, harga_termasuk_ppn),
             tarif_ppn_persen = COALESCE($19, tarif_ppn_persen),
             dpp_pembilang = COALESCE($20, dpp_pembilang),
             dpp_penyebut = COALESCE($21, dpp_penyebut),
             tanggal_berlaku_ppn = CASE WHEN $22::boolean THEN $23::date ELSE tanggal_berlaku_ppn END,
             pph_final_aktif = COALESCE($24, pph_final_aktif),
             bentuk_usaha = COALESCE($25, bentuk_usaha),
             nama_apj = CASE WHEN $26::boolean THEN $27 ELSE nama_apj END,
             nomor_sipa = CASE WHEN $28::boolean THEN $29 ELSE nomor_sipa END,
             wajib_pindai_batch = COALESCE($30, wajib_pindai_batch)
         WHERE apotek_id = $31`,
        [
          input.batas_near_expired_hari ?? null,
          input.laporan_bulanan_tanggal ?? null,
          input.kepala_struk ?? null,
          input.kaki_struk ?? null,
          input.qris_lampiran_id !== undefined,
          input.qris_lampiran_id ?? null,
          input.bank_nama !== undefined,
          input.bank_nama ?? null,
          input.bank_nomor_rekening !== undefined,
          input.bank_nomor_rekening ?? null,
          input.bank_atas_nama !== undefined,
          input.bank_atas_nama ?? null,
          input.status_pkp ?? null,
          input.npwp !== undefined,
          input.npwp ?? null,
          input.nama_pkp !== undefined,
          input.nama_pkp ?? null,
          input.harga_termasuk_ppn ?? null,
          input.tarif_ppn_persen ?? null,
          input.dpp_pembilang ?? null,
          input.dpp_penyebut ?? null,
          input.tanggal_berlaku_ppn !== undefined,
          input.tanggal_berlaku_ppn ?? null,
          input.pph_final_aktif ?? null,
          input.bentuk_usaha ?? null,
          input.nama_apj !== undefined,
          input.nama_apj ?? null,
          input.nomor_sipa !== undefined,
          input.nomor_sipa ?? null,
          input.wajib_pindai_batch ?? null,
          pengguna.apotekId,
        ],
      );
    }

    await catatAudit(client, {
      apotekId: pengguna.apotekId,
      penggunaId: pengguna.id,
      aksi: 'pengaturan.ubah',
      entitas: 'pengaturan_apotek',
      entitasId: pengguna.apotekId,
      hasil: 'berhasil',
    });
  });

  return ambilPengaturanLayanan(pengguna.apotekId);
}


export const skemaHapusDataContoh = z
  .object({
    konfirmasi: z.literal('HAPUS'),
  })
  .strict();

/**
 * Menghapus seluruh data contoh / operasional awal (barang, batch, pemasok, transaksi,
 * jurnal, resep, dan akun demo selain pemilik) dalam satu transaksi atomik.
 */
export async function hapusDataContohLayanan(pengguna: KonteksPengguna) {
  return withApotek(pengguna.apotekId, async (client) => {
    const tabelUrut = [
      'baris_pengajuan',
      'pengajuan_pengurangan',
      'baris_opname',
      'opname',
      'baris_penerimaan',
      'penerimaan_barang',
      'pengambilan_batch',
      'baris_penjualan',
      'penjualan',
      'pembayaran_nontunai',
      'mutasi_stok',
      'baris_jurnal',
      'jurnal',
      'periode_akuntansi',
      'resep_terverifikasi',
      'batch_barang',
      'barang',
      'pemasok',
      'notifikasi',
    ];
    for (const t of tabelUrut) {
      await client.query(`DELETE FROM ${t} WHERE apotek_id = $1`, [pengguna.apotekId]);
    }
    await client.query(
      `DELETE FROM sesi_segar WHERE pengguna_id IN (
         SELECT id FROM pengguna WHERE apotek_id = $1 AND peran <> 'pemilik'
       )`,
      [pengguna.apotekId],
    );
    await client.query(
      `DELETE FROM pengguna WHERE apotek_id = $1 AND peran <> 'pemilik'`,
      [pengguna.apotekId],
    );

    await catatAudit(client, {
      apotekId: pengguna.apotekId,
      penggunaId: pengguna.id,
      aksi: 'pengaturan.hapus_data_contoh',
      entitas: 'apotek',
      entitasId: String(pengguna.apotekId),
      hasil: 'berhasil',
      detail: { mode: 'mulai_dari_nol' },
    });

    return { status: 'berhasil' as const };
  });
}
