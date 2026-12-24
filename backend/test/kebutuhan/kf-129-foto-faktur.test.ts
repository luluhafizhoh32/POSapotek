import crypto from 'node:crypto';
import { describe, it, expect, beforeAll, beforeEach, afterAll, afterEach } from 'vitest';
import { bangunServer } from '../../src/server.js';
import { tutupSemuaPool } from '../../src/db/pool.js';
import { withApotek } from '../../src/db/withApotek.js';
import { buatApotekDenganPemilik } from '../../src/cli/apotekBuat.js';
import { Jam } from '../../src/lib/jam.js';
import { resetBasisDataUji } from '../bantu/db.js';

describe('KF-129: Penerimaan barang wajib melampirkan foto faktur', () => {
  let app: Awaited<ReturnType<typeof bangunServer>>;

  beforeAll(async () => {
    app = await bangunServer();
  });

  beforeEach(async () => {
    Jam.atur('2026-11-10T10:00:00+07:00');
    await resetBasisDataUji();
  });

  afterEach(() => {
    Jam.reset();
  });

  afterAll(async () => {
    await app.close();
    await tutupSemuaPool();
  });

  async function siapkanDataUji() {
    const { apotekId } = await buatApotekDenganPemilik({
      kode: 'UJI129',
      nama: 'Apotek Uji KF-129',
      pemilikUsername: 'pemilik129',
      pemilikNama: 'Pemilik Uji 129',
      pemilikSandi: 'Rahasia123',
      wajibGantiSandi: false,
    });

    let ipSeq = 1;
    const masuk = async (username: string, kata_sandi: string) => {
      const r = await app.inject({
        method: 'POST',
        url: '/api/v1/auth/masuk',
        remoteAddress: `10.129.0.${ipSeq++}`,
        payload: { username, kata_sandi },
      });
      return r.json().data.token_akses as string;
    };

    const tokenPemilik = await masuk('pemilik129', 'Rahasia123');

    await app.inject({
      method: 'POST',
      url: '/api/v1/pengguna',
      headers: { authorization: `Bearer ${tokenPemilik}` },
      payload: {
        username: 'gudang129',
        nama_lengkap: 'Staf Gudang 129',
        peran: 'staf_gudang',
        kata_sandi_awal: 'Rahasia123',
      },
    });
    const tGudangAwal = await masuk('gudang129', 'Rahasia123');
    await app.inject({
      method: 'POST',
      url: '/api/v1/auth/ganti-sandi',
      headers: { authorization: `Bearer ${tGudangAwal}` },
      payload: { kata_sandi_lama: 'Rahasia123', kata_sandi_baru: 'SandiBaru1' },
    });
    const tokenGudang = await masuk('gudang129', 'SandiBaru1');

    const resPemasok = await app.inject({
      method: 'POST',
      url: '/api/v1/pemasok',
      headers: { authorization: `Bearer ${tokenGudang}` },
      payload: {
        kode: 'PBF129',
        nama: 'PT PBF Nusantara Karangan',
        telepon: '0215550129',
        alamat: 'Jl. Farmasi No. 129',
      },
    });
    expect(resPemasok.statusCode).toBe(201);
    const pemasokId = resPemasok.json().data.id as number;

    const resBarang = await app.inject({
      method: 'POST',
      url: '/api/v1/barang',
      headers: { authorization: `Bearer ${tokenGudang}` },
      payload: {
        nama: 'Paracetamol 500 mg Uji',
        kategori: 'generik',
        golongan: 'bebas',
        satuan: 'strip',
        harga_jual: 5000,
        stok_minimum: 10,
      },
    });
    expect(resBarang.statusCode).toBe(201);
    const barangId = resBarang.json().data.id as number;

    return { apotekId, tokenGudang, pemasokId, barangId };
  }

  it('menolak penyimpanan faktur "F-0091" tanpa foto dan stok tidak berubah', async () => {
    const { apotekId, tokenGudang, pemasokId, barangId } = await siapkanDataUji();

    // Pastikan stok awal 0 sebelum percobaan penyimpanan
    const stokAwal = await withApotek(apotekId, async (client) => {
      const r = await client.query<{ total: string }>(
        `SELECT COALESCE(SUM(stok), 0)::text AS total FROM batch_barang WHERE barang_id = $1`,
        [barangId],
      );
      return Number(r.rows[0]?.total ?? 0);
    });
    expect(stokAwal).toBe(0);

    // DIBERIKAN staf gudang mengisi faktur "F-0091" tanpa foto (tanpa lampiran_id)
    // KETIKA ia menyimpan penerimaan
    const resTanpaFoto = await app.inject({
      method: 'POST',
      url: '/api/v1/penerimaan',
      headers: {
        authorization: `Bearer ${tokenGudang}`,
        'idempotency-key': crypto.randomUUID(),
      },
      payload: {
        pemasok_id: pemasokId,
        nomor_faktur: 'F-0091',
        tanggal_faktur: '2026-11-10',
        cara_bayar: 'tempo',
        baris: [
          {
            barang_id: barangId,
            nomor_batch: 'PCT-0091',
            tanggal_kedaluwarsa: '2028-11-10',
            jumlah: 50,
            harga_beli: 3000,
          },
        ],
      },
    });

    // MAKA sistem menolak penyimpanan
    expect(resTanpaFoto.statusCode).toBe(400);
    expect(resTanpaFoto.json().galat?.kode).toBe('VALIDASI_GAGAL');

    // Percobaan dengan lampiran_id kosong juga wajib ditolak
    const resFotoKosong = await app.inject({
      method: 'POST',
      url: '/api/v1/penerimaan',
      headers: {
        authorization: `Bearer ${tokenGudang}`,
        'idempotency-key': crypto.randomUUID(),
      },
      payload: {
        pemasok_id: pemasokId,
        nomor_faktur: 'F-0091',
        tanggal_faktur: '2026-11-10',
        cara_bayar: 'tempo',
        lampiran_id: '',
        baris: [
          {
            barang_id: barangId,
            nomor_batch: 'PCT-0091',
            tanggal_kedaluwarsa: '2028-11-10',
            jumlah: 50,
            harga_beli: 3000,
          },
        ],
      },
    });
    expect(resFotoKosong.statusCode).toBe(400);

    // DAN stok tidak berubah serta faktur F-0091 tidak tercatat
    const hasilDb = await withApotek(apotekId, async (client) => {
      const s = await client.query<{ total: string }>(
        `SELECT COALESCE(SUM(stok), 0)::text AS total FROM batch_barang WHERE barang_id = $1`,
        [barangId],
      );
      const p = await client.query<{ cnt: string }>(
        `SELECT COUNT(*)::text AS cnt FROM penerimaan_barang WHERE nomor_faktur = 'F-0091'`,
      );
      return {
        stokAkhir: Number(s.rows[0]?.total ?? 0),
        jumlahPenerimaan: Number(p.rows[0]?.cnt ?? 0),
      };
    });

    expect(hasilDb.stokAkhir).toBe(0);
    expect(hasilDb.jumlahPenerimaan).toBe(0);
  });
});
