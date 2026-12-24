import { afterAll, afterEach, beforeAll, beforeEach, describe, expect, it } from 'vitest';
import type { FastifyInstance } from 'fastify';
import { tutupSemuaPool } from '../../src/db/pool.js';
import { Jam } from '../../src/lib/jam.js';
import { bangunServer } from '../../src/server.js';
import { siapkanApotekUji, unggahFoto, type ApotekUji } from '../bantu/apotekUji.js';

// KF-136: jurnal seimbang dari setiap transaksi
describe('KF-136: jurnal seimbang dari setiap transaksi', () => {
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

  it('penjualan tunai 2 strip membentuk Kas, Penjualan, HPP, dan Persediaan', async () => {
    const id = await siapkanParacetamol(1, 3_000);
    const r = await uji.kirim('kasir', 'POST', '/penjualan', {
      baris: [{ barang_id: id, jumlah: 2 }],
      cara_bayar: 'tunai',
      uang_diterima: 9_000,
    });
    expect(r.statusCode).toBe(201);
    const b = await jurnalTerakhir('penjualan');
    expect(b).toEqual([
      ['1110', 9_000, 0],
      ['4110', 0, 9_000],
      ['5110', 6_000, 0],
      ['1140', 0, 6_000],
    ]);
    expect(jumlah(b, 1)).toBe(15_000);
    expect(jumlah(b, 2)).toBe(15_000);
  });

  it('penerimaan tempo membentuk Persediaan dan Utang Usaha', async () => {
    const id = await siapkanParacetamol(1, 3_000);
    const pbf = await uji.kirim('gudang', 'POST', '/pemasok', { kode: 'PBF1', nama: 'PBF Contoh', status_pkp: false });
    const r = await uji.kirim('gudang', 'POST', '/penerimaan', {
      pemasok_id: pbf.json().data.id,
      nomor_faktur: 'F-0091',
      tanggal_faktur: '2026-12-23',
      lampiran_id: await unggahFoto(app, uji.token.gudang, 'faktur'),
      baris: [
        {
          barang_id: id,
          nomor_batch: 'E',
          tanggal_kedaluwarsa: '2028-12-20',
          jumlah: 100,
          harga_beli: 3_000,
          gabung_ke_batch_ada: false,
        },
      ],
    });
    expect(r.statusCode).toBe(201);
    expect(await jurnalTerakhir('penerimaan')).toEqual([
      ['1140', 300_000, 0],
      ['2110', 0, 300_000],
    ]);
  });

  it('status PKP pemasok tersimpan saat dibuat dan saat diubah', async () => {
    const isi = { nama: 'PBF Contoh', status_pkp: false };
    const buat = await uji.kirim('gudang', 'POST', '/pemasok', { kode: 'PBF2', ...isi });
    const jalur = `/pemasok/${buat.json().data.id}`;
    const status = async () => (await uji.kirim('gudang', 'GET', jalur)).json().data.status_pkp;
    expect(await status()).toBe(false);
    await uji.kirim('gudang', 'PUT', jalur, { ...isi, status_pkp: true });
    expect(await status()).toBe(true);
    await uji.kirim('gudang', 'PUT', jalur, { nama: 'PBF Contoh Baru' });
    expect(await status()).toBe(true);
  });

  it('pengurangan 4 strip kedaluwarsa membentuk Kerugian Kedaluwarsa dan Persediaan', async () => {
    await siapkanParacetamol(10, 3_000);
    const [batch] = await uji.baca<{ id: string }>(`SELECT id FROM batch_barang WHERE nomor_batch = 'C'`);
    const aju = await uji.kirim('gudang', 'POST', '/pengajuan-pengurangan', {
      alasan: 'kedaluwarsa',
      lampiran_id: await unggahFoto(app, uji.token.gudang, 'bukti_pengurangan'),
      baris: [{ batch_id: Number(batch!.id), jumlah: 4 }],
    });
    expect(aju.statusCode, aju.body).toBe(201);
    expect(await uji.stokBatch('C')).toBe(10);

    const sah = await uji.kirim('apoteker', 'POST', `/pengajuan-pengurangan/${aju.json().data.id}/putuskan`, {
      keputusan: 'setuju',
    });
    expect(sah.statusCode, sah.body).toBe(200);
    expect(await uji.stokBatch('C')).toBe(6);
    expect(await jurnalTerakhir('pengurangan')).toEqual([
      ['5130', 48_000, 0],
      ['1140', 0, 48_000],
    ]);
  });
});
