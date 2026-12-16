import type pg from 'pg';
import { Jam } from './jam.js';

export type KodeDokumen = 'PJ' | 'PB' | 'OP' | 'PP' | 'JU' | 'SP' | 'RSP';

/**
 * Membangkitkan nomor dokumen berformat KODE-YYYYMM-NNNNN di dalam transaksi yang sama.
 * Bulan diambil dari tanggal bisnis WIB; urutan direset tiap bulan per apotek.
 */
export async function buatNomorDokumen(
  client: pg.PoolClient,
  apotekId: number | string,
  kode: KodeDokumen,
  tanggalWib?: string,
): Promise<string> {
  const tgl = tanggalWib ?? Jam.hariIniWib();
  const ym = tgl.slice(0, 7); // YYYY-MM
  const yyyymm = ym.replace('-', '');

  const res = await client.query<{ terakhir: number }>(
    `INSERT INTO urutan_nomor (apotek_id, jenis, periode, terakhir)
     VALUES ($1, $2, $3, 1)
     ON CONFLICT (apotek_id, jenis, periode)
     DO UPDATE SET terakhir = urutan_nomor.terakhir + 1
     RETURNING terakhir`,
    [apotekId, kode, ym],
  );

  const urutan = res.rows[0]?.terakhir ?? 1;
  return `${kode}-${yyyymm}-${String(urutan).padStart(5, '0')}`;
}

/**
 * Membangkitkan kode barang otomatis (BRG-0001, BRG-0002, ...) per apotek secara aman dari bentrok
 * di dalam transaksi yang sama (menghindari duplikat walau barang dihapus/dinonaktifkan).
 */
export async function buatKodeBarangOtomatis(
  client: pg.PoolClient,
  apotekId: number | string,
): Promise<string> {
  const maxRes = await client.query<{ maks: string | null }>(
    `SELECT MAX(SUBSTRING(kode FROM '^BRG-([0-9]+)$')::int)::text AS maks
     FROM barang
     WHERE apotek_id = $1 AND kode ~ '^BRG-[0-9]+$'`,
    [apotekId],
  );
  const maksAda = Number(maxRes.rows[0]?.maks ?? 0);

  const res = await client.query<{ terakhir: number }>(
    `INSERT INTO urutan_nomor (apotek_id, jenis, periode, terakhir)
     VALUES ($1, 'BRG', 'ALL', $2)
     ON CONFLICT (apotek_id, jenis, periode)
     DO UPDATE SET terakhir = GREATEST(urutan_nomor.terakhir, $3) + 1
     RETURNING terakhir`,
    [apotekId, maksAda + 1, maksAda],
  );

  const urutan = res.rows[0]?.terakhir ?? maksAda + 1;
  return `BRG-${String(urutan).padStart(4, '0')}`;
}
