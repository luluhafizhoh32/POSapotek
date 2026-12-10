import { z } from 'zod';
import { withApotek } from '../../db/withApotek.js';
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
    }>(
      `SELECT a.kode, a.nama, a.alamat, a.telepon,
              p.batas_near_expired_hari, p.laporan_bulanan_tanggal,
              p.kepala_struk, p.kaki_struk,
              p.qris_lampiran_id, p.bank_nama, p.bank_nomor_rekening, p.bank_atas_nama
       FROM apotek a
       JOIN pengaturan_apotek p ON p.apotek_id = a.id
       WHERE a.id = $1`,
      [apotekId],
    );

    const row = res.rows[0];
    if (!row) {
      throw new GalatAplikasi('TIDAK_DITEMUKAN');
    }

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
      input.bank_atas_nama !== undefined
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
             bank_atas_nama = CASE WHEN $11::boolean THEN $12 ELSE bank_atas_nama END
         WHERE apotek_id = $13`,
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
