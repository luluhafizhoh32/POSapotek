import { afterAll, afterEach, beforeAll, beforeEach, describe, expect, it } from 'vitest';
import type { FastifyInstance } from 'fastify';
import { tutupSemuaPool } from '../../src/db/pool.js';
import { Jam } from '../../src/lib/jam.js';
import { bangunServer } from '../../src/server.js';
import { siapkanApotekUji, type ApotekUji } from '../bantu/apotekUji.js';

// KF-106: penjualan, stok, dan jurnal tersimpan bersama
describe('KF-106: penjualan, stok, dan jurnal tersimpan bersama', () => {
  let app: FastifyInstance;
  let uji: ApotekUji;

  beforeAll(async () => {
    app = await bangunServer();
  });
  beforeEach(async () => {
    Jam.atur('2026-12-23T10:15:00+07:00');
    uji = await siapkanApotekUji(app);
  });
  afterEach(() => Jam.reset());
  afterAll(async () => {
    await app.close();
    await tutupSemuaPool();
  });

  it('penjualan batal dan stok tetap 127 bila jurnalnya gagal disimpan', async () => {
    const id = await uji.buatBarang({ kode: 'PCT500', nama: 'Paracetamol 500 mg', harga_jual: 4_500 });
    await uji.saldoAwal([
      { barang_id: id, nomor_batch: 'PCT-A', tanggal_kedaluwarsa: '2028-12-20', jumlah: 127, harga_beli: 3_000 },
    ]);
    // Periode ditutup membuat trigger basis data menolak INSERT jurnal, setelah stok dikurangi.
    await uji.baca(
      `INSERT INTO periode_akuntansi (apotek_id, periode, status) VALUES ($1, '2026-12', 'ditutup')
       ON CONFLICT (apotek_id, periode) DO UPDATE SET status = 'ditutup'`,
      [uji.apotekId],
    );
    const hitung = async () => {
      const [h] = await uji.baca<Record<string, number>>(
        `SELECT (SELECT count(*)::int FROM penjualan) AS penjualan,
                (SELECT count(*)::int FROM baris_penjualan) AS baris,
                (SELECT count(*)::int FROM mutasi_stok) AS mutasi,
                (SELECT count(*)::int FROM jurnal) AS jurnal`,
      );
      return h;
    };
    const sebelum = await hitung();

    const r = await uji.kirim('kasir', 'POST', '/penjualan', {
      baris: [{ barang_id: id, jumlah: 2 }],
      cara_bayar: 'tunai',
      uang_diterima: 50_000,
    });

    expect(r.statusCode).toBe(409);
    expect(r.json().galat.kode).toBe('PERIODE_DITUTUP');
    expect(await uji.stokBatch('PCT-A')).toBe(127);
    expect(await hitung()).toEqual(sebelum);
  });
});
