import { afterAll, afterEach, beforeAll, beforeEach, describe, expect, it } from 'vitest';
import type { FastifyInstance } from 'fastify';
import { tutupSemuaPool } from '../../src/db/pool.js';
import { Jam } from '../../src/lib/jam.js';
import { bangunServer } from '../../src/server.js';
import { siapkanApotekUji, type ApotekUji } from '../bantu/apotekUji.js';

// KF-125: obat wajib resep ditolak tanpa resep siap ditebus
describe('KF-125: obat wajib resep ditolak tanpa resep siap ditebus', () => {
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

  async function siapkanAmoxicillin(): Promise<number> {
    const id = await uji.buatBarang({ kode: 'AMX500', nama: 'Amoxicillin 500 mg', golongan: 'keras', harga_jual: 12_000 });
    await uji.saldoAwal([
      { barang_id: id, nomor_batch: 'AMX-A', tanggal_kedaluwarsa: '2027-12-20', jumlah: 20, harga_beli: 9_000 },
    ]);
    return id;
  }

  const jual = (barangId: number, jumlah: number, resepId?: number) =>
    uji.kirim('kasir', 'POST', '/penjualan', {
      baris: [{ barang_id: barangId, jumlah }],
      cara_bayar: 'tunai',
      uang_diterima: 500_000,
      ...(resepId ? { resep_terverifikasi_id: resepId } : {}),
    });

  const setujuiResep = async (barangId: number, jumlah: string): Promise<number> => {
    const r = await uji.kirim('apoteker', 'POST', '/resep-terverifikasi', {
      nama_dokter: 'dr. Contoh',
      nama_pasien: 'Ibu Sari',
      daftar_obat: [{ barang_id: barangId, nama: 'Amoxicillin 500 mg', jumlah }],
    });
    expect(r.statusCode).toBe(201);
    return r.json().data.id as number;
  };

  it('menolak dan menjelaskan bahwa resep harus diverifikasi apoteker', async () => {
    const amx = await siapkanAmoxicillin();
    const r = await jual(amx, 2);
    expect(r.statusCode).toBe(422);
    expect(r.json().galat.kode).toBe('RESEP_BELUM_DIVERIFIKASI');
    expect(r.json().galat.pesan).toMatch(/diverifikasi Apoteker/);
    expect(await uji.stokBatch('AMX-A')).toBe(20);
    expect(await uji.baca(`SELECT id FROM penjualan`)).toHaveLength(0);
  });

  it('menerima bila resepnya siap ditebus, dan resep itu hanya berlaku sekali', async () => {
    const amx = await siapkanAmoxicillin();
    const resep = await setujuiResep(amx, '2 strip');
    expect((await jual(amx, 2, resep)).statusCode).toBe(201);
    expect(await uji.stokBatch('AMX-A')).toBe(18);
    expect((await jual(amx, 1, resep)).statusCode).toBe(422);
    expect(await uji.stokBatch('AMX-A')).toBe(18);
  });

  it('resep dapat ditebus bertahap sampai jumlahnya habis', async () => {
    const amx = await siapkanAmoxicillin();
    const resep = await setujuiResep(amx, '5 strip');
    const status = async () => {
      const d = (await uji.kirim('kasir', 'GET', '/resep-terverifikasi')).json().data;
      return [d[0].status, d[0].daftar_obat[0].sisa];
    };
    expect((await jual(amx, 2, resep)).statusCode).toBe(201);
    expect(await status()).toEqual(['siap_ditebus', 3]);
    expect((await jual(amx, 4, resep)).statusCode).toBe(422);
    expect((await jual(amx, 3, resep)).statusCode).toBe(201);
    expect(await status()).toEqual(['ditebus', 0]);
    expect((await jual(amx, 1, resep)).statusCode).toBe(422);
    expect(await uji.stokBatch('AMX-A')).toBe(15);
  });

  it('menolak jumlah yang melebihi resep', async () => {
    const amx = await siapkanAmoxicillin();
    const resep = await setujuiResep(amx, '2 strip');
    expect((await jual(amx, 3, resep)).statusCode).toBe(422);
    expect(await uji.stokBatch('AMX-A')).toBe(20);
  });
});
