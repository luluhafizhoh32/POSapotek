import { withApotek } from '../../db/withApotek.js';
import { Jam } from '../../lib/jam.js';
import { periksaIntegritasStok } from '../../lib/kartuStok.js';

export async function periksaIntegritasStokLayanan(apotekId: number) {
  return withApotek(apotekId, async (client) => {
    const batchRes = await client.query<{
      id: string;
      barang_id: string;
      nomor_batch: string;
      nama_barang: string;
      stok: number;
    }>(
      `SELECT bb.id, bb.barang_id, bb.nomor_batch, bb.stok, b.nama AS nama_barang
       FROM batch_barang bb
       JOIN barang b ON b.id = bb.barang_id
       ORDER BY bb.id ASC`,
    );

    const mutasiRes = await client.query<{
      id: string;
      batch_id: string;
      jumlah: number;
      waktu: Date;
      sisa_batch_setelah: number | null;
    }>(
      `SELECT id, batch_id, jumlah, waktu, sisa_batch_setelah
       FROM mutasi_stok
       ORDER BY waktu ASC, id ASC`,
    );

    const tidakCocok = periksaIntegritasStok(
      batchRes.rows.map((r) => ({
        batch_id: Number(r.id),
        barang_id: Number(r.barang_id),
        nomor_batch: r.nomor_batch,
        nama_barang: r.nama_barang,
        stok: Number(r.stok),
      })),
      mutasiRes.rows.map((r) => ({
        id: Number(r.id),
        batch_id: Number(r.batch_id),
        jumlah: Number(r.jumlah),
        waktu: Jam.keIsoWib(r.waktu),
        sisa_batch_setelah:
          r.sisa_batch_setelah === null || r.sisa_batch_setelah === undefined
            ? null
            : Number(r.sisa_batch_setelah),
      })),
    );

    return {
      status: tidakCocok.length === 0 ? 'cocok' : 'tidak_cocok',
      total_batch: batchRes.rows.length,
      jumlah_tidak_cocok: tidakCocok.length,
      batch_tidak_cocok: tidakCocok,
    };
  });
}
