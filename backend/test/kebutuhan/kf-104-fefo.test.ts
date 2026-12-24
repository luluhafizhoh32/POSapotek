import { afterAll, afterEach, beforeAll, beforeEach, describe, expect, it } from 'vitest';
import type { FastifyInstance } from 'fastify';
import { tutupSemuaPool } from '../../src/db/pool.js';
import { Jam } from '../../src/lib/jam.js';
import { bangunServer } from '../../src/server.js';
import { siapkanApotekUji, type ApotekUji } from '../bantu/apotekUji.js';

// KF-104: stok diambil dari batch dengan ED terdekat
describe('KF-104: stok diambil dari batch dengan ED terdekat', () => {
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

  const barisBatch = (barangId: number) => [
    // Sengaja tidak berurutan supaya urutan simpan tidak ikut membantu.
    { barang_id: barangId, nomor_batch: 'B', tanggal_kedaluwarsa: '2027-12-20', jumlah: 20, harga_beli: 9_500 },
    { barang_id: barangId, nomor_batch: 'A', tanggal_kedaluwarsa: '2027-03-15', jumlah: 10, harga_beli: 9_000 },
  ];

  const jual = (barangId: number, jumlah: number) =>
    uji.kirim('kasir', 'POST', '/penjualan', {
      baris: [{ barang_id: barangId, jumlah }],
      cara_bayar: 'tunai',
      uang_diterima: 1_000_000,
    });

  it('15 strip diambil 10 dari batch A dan 5 dari batch B', async () => {
    const id = await uji.buatBarang({ kode: 'AMX', nama: 'Obat FEFO', harga_jual: 12_000 });
    await uji.saldoAwal(barisBatch(id));
    const r = await jual(id, 15);
    expect(r.statusCode).toBe(201);
    const ambil = r.json().data.baris[0].pengambilan as Array<{ nomor_batch: string; jumlah: number }>;
    expect(ambil.map((a) => [a.nomor_batch, a.jumlah])).toEqual([['A', 10], ['B', 5]]);
    expect(await uji.stokBatch('A')).toBe(0);
    expect(await uji.stokBatch('B')).toBe(15);
  });

  it('batch yang lewat atau habis masanya hari ini tidak dijual, batch yang habis besok masih dijual', async () => {
    const id = await uji.buatBarang({ kode: 'FEF', nama: 'Obat FEFO 2', harga_jual: 5_000 });
    await uji.saldoAwal([
      { barang_id: id, nomor_batch: 'LEWAT', tanggal_kedaluwarsa: '2026-12-22', jumlah: 5, harga_beli: 3_000 },
      { barang_id: id, nomor_batch: 'HARI-INI', tanggal_kedaluwarsa: '2026-12-23', jumlah: 5, harga_beli: 3_000 },
      { barang_id: id, nomor_batch: 'BESOK', tanggal_kedaluwarsa: '2026-12-24', jumlah: 5, harga_beli: 3_000 },
    ]);
    expect((await jual(id, 5)).statusCode).toBe(201);
    expect(await uji.stokBatch('BESOK')).toBe(0);
    expect((await jual(id, 1)).statusCode).toBe(422);
    expect(await uji.stokBatch('HARI-INI')).toBe(5);
    expect(await uji.stokBatch('LEWAT')).toBe(5);
  });

  it('batch pilihan di luar FEFO wajib beralasan, tercatat, dan diberitahukan ke apoteker', async () => {
    const id = await uji.buatBarang({ kode: 'OVR', nama: 'Obat FEFO 3', harga_jual: 12_000 });
    await uji.saldoAwal(barisBatch(id));
    const [b] = await uji.baca<{ id: string }>(`SELECT id FROM batch_barang WHERE nomor_batch = 'B'`);
    const jualB = (alasan?: string) =>
      uji.kirim('kasir', 'POST', '/penjualan', {
        baris: [{ barang_id: id, jumlah: 1, batch_dipilih_id: Number(b!.id), alasan_bukan_fefo: alasan ?? null }],
        cara_bayar: 'tunai',
        uang_diterima: 20_000,
      });
    expect((await jualB()).statusCode).toBe(400);
    expect((await jualB('Kemasan batch FEFO rusak')).statusCode).toBe(201);
    const kotak = await uji.kirim('apoteker', 'GET', '/notifikasi');
    expect(kotak.json().data[0].jenis).toBe('override_fefo');
  });
});
