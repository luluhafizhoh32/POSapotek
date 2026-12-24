import { afterAll, afterEach, beforeAll, beforeEach, describe, expect, it } from 'vitest';
import type { FastifyInstance } from 'fastify';
import { tutupSemuaPool } from '../../src/db/pool.js';
import { Jam } from '../../src/lib/jam.js';
import { bangunServer } from '../../src/server.js';
import { siapkanApotekUji, unggahFoto, type ApotekUji } from '../bantu/apotekUji.js';

// KF-136: jurnal seimbang dari setiap transaksi
describe('KF-136: selisih pembulatan PPN', () => {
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

  type Baris = [string, number, number];

  async function jurnalTerakhir(jenis: string): Promise<Baris[]> {
    const b = await uji.baca<{ kode: string; debit: string; kredit: string }>(
      `SELECT a.kode, bj.debit, bj.kredit FROM baris_jurnal bj JOIN akun a ON a.id = bj.akun_id
       WHERE bj.jurnal_id = (SELECT max(id) FROM jurnal WHERE jenis = $1) ORDER BY bj.id`,
      [jenis],
    );
    return b.map((x) => [x.kode, Number(x.debit), Number(x.kredit)]);
  }
  const jumlah = (b: Baris[], kolom: 1 | 2) => b.reduce((t, x) => t + x[kolom], 0);

  async function siapkanParacetamol(jumlahAwal: number, hargaBeli: number): Promise<number> {
    const id = await uji.buatBarang({ kode: 'PCT500', nama: 'Paracetamol 500 mg', harga_jual: 4_500 });
    await uji.saldoAwal([
      { barang_id: id, nomor_batch: 'C', tanggal_kedaluwarsa: '2026-12-20', jumlah: jumlahAwal, harga_beli: 12_000 },
      { barang_id: id, nomor_batch: 'D', tanggal_kedaluwarsa: '2028-12-20', jumlah: 50, harga_beli: hargaBeli },
    ]);
    return id;
  }

  const terima = async (barangId: number, pemasokId: number, faktur: string, gabung: boolean) =>
    uji.kirim('gudang', 'POST', '/penerimaan', {
      pemasok_id: pemasokId, nomor_faktur: faktur, tanggal_faktur: '2026-12-23',
      lampiran_id: await unggahFoto(app, uji.token.gudang, 'faktur'),
      baris: [{ barang_id: barangId, nomor_batch: 'E', tanggal_kedaluwarsa: '2028-12-20', jumlah: 1000, harga_beli: 3_333, gabung_ke_batch_ada: gabung }],
    });

  it('selisih dicatat ke 5120 dan nilai batch sama dengan akun 1140', async () => {
    const id = await siapkanParacetamol(1, 3_000);
    const pbf = await uji.kirim('gudang', 'POST', '/pemasok', { kode: 'PKP1', nama: 'PBF PKP' });
    expect((await terima(id, pbf.json().data.id, 'X1', false)).statusCode).toBe(201);
    const b = await jurnalTerakhir('penerimaan');
    expect(b).toEqual([['1140', 3_700_000, 0], ['2110', 0, 3_699_630], ['5120', 0, 370]]);
    expect(jumlah(b, 1)).toBe(jumlah(b, 2));
  });

  it('batch yang sama dari faktur kedua dapat digabung', async () => {
    const id = await siapkanParacetamol(1, 3_000);
    const pbf = await uji.kirim('gudang', 'POST', '/pemasok', { kode: 'PKP1', nama: 'PBF PKP' });
    expect((await terima(id, pbf.json().data.id, 'X1', false)).statusCode).toBe(201);
    const cek = await uji.kirim('gudang', 'POST', '/penerimaan/periksa-baris', {
      barang_id: id, nomor_batch: 'E', tanggal_kedaluwarsa: '2028-12-20', harga_beli: 3_333, pemasok_id: pbf.json().data.id,
    });
    expect(cek.json().data.dapat_digabung).toBe(true);
    const r = await terima(id, pbf.json().data.id, 'X2', true);
    expect(r.statusCode).toBe(201);
    expect(await uji.stokBatch('E')).toBe(2000);
  });
});
