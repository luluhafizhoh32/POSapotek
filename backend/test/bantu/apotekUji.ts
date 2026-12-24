import crypto from 'node:crypto';
import type { FastifyInstance } from 'fastify';
import { buatApotekDenganPemilik } from '../../src/cli/apotekBuat.js';
import { withApotek } from '../../src/db/withApotek.js';
import { resetBasisDataUji } from './db.js';

/**
 * Apotek contoh untuk uji per kebutuhan (KF-).
 * Seluruh nama, faktur, dan pasien di sini karangan. Jangan memakai data klien.
 */
export type NamaPeran = 'pemilik' | 'kasir' | 'gudang' | 'apoteker';

export interface ApotekUji {
  apotekId: number;
  token: Record<NamaPeran, string>;
  kirim: (peran: NamaPeran, method: 'GET' | 'POST' | 'PUT', jalur: string, isi?: object) => ReturnType<typeof kirimMentah>;
  buatBarang: (isi: Record<string, unknown>) => Promise<number>;
  saldoAwal: (stok: BatchAwal[]) => Promise<void>;
  stokBatch: (nomorBatch: string) => Promise<number>;
  baca: <T>(sql: string, param?: unknown[]) => Promise<T[]>;
}

export interface BatchAwal {
  barang_id: number;
  nomor_batch: string;
  tanggal_kedaluwarsa: string;
  jumlah: number;
  harga_beli: number;
}

function kirimMentah(
  app: FastifyInstance,
  token: string,
  method: 'GET' | 'POST' | 'PUT',
  jalur: string,
  isi?: object,
) {
  return app.inject({
    method,
    url: `/api/v1${jalur}`,
    headers: { authorization: `Bearer ${token}`, 'idempotency-key': crypto.randomUUID() },
    ...(isi ? { payload: isi } : {}),
  });
}

// Batas percobaan masuk dihitung per IP, jadi tiap permintaan masuk memakai IP yang berbeda.
let urutIp = 0;
const ipBaru = () => `10.9.${Math.floor(++urutIp / 250)}.${(urutIp % 250) + 1}`;

const SANDI_AWAL = 'Rahasia123';
const SANDI_BARU = 'SandiBaru1';

export async function siapkanApotekUji(app: FastifyInstance): Promise<ApotekUji> {
  await resetBasisDataUji();
  const { apotekId } = await buatApotekDenganPemilik({
    kode: 'UJIKF',
    nama: 'Apotek Contoh',
    pemilikUsername: 'pemilik1',
    pemilikNama: 'Pemilik Contoh',
    pemilikSandi: SANDI_AWAL,
    wajibGantiSandi: false,
  });

  const masuk = async (username: string, sandi: string): Promise<string> => {
    const r = await app.inject({
      method: 'POST',
      url: '/api/v1/auth/masuk',
      remoteAddress: ipBaru(),
      payload: { username, kata_sandi: sandi },
    });
    return r.json().data.token_akses as string;
  };

  const pemilik = await masuk('pemilik1', SANDI_AWAL);
  const buatPengguna = async (username: string, peran: string): Promise<string> => {
    await kirimMentah(app, pemilik, 'POST', '/pengguna', {
      username,
      nama_lengkap: username,
      peran,
      kata_sandi_awal: SANDI_AWAL,
    });
    const awal = await masuk(username, SANDI_AWAL);
    await kirimMentah(app, awal, 'POST', '/auth/ganti-sandi', {
      kata_sandi_lama: SANDI_AWAL,
      kata_sandi_baru: SANDI_BARU,
    });
    return masuk(username, SANDI_BARU);
  };

  const token: Record<NamaPeran, string> = {
    pemilik,
    kasir: await buatPengguna('kasir1', 'kasir'),
    gudang: await buatPengguna('gudang1', 'staf_gudang'),
    apoteker: await buatPengguna('apoteker1', 'apa'),
  };

  const kirim: ApotekUji['kirim'] = (peran, method, jalur, isi) =>
    kirimMentah(app, token[peran], method, jalur, isi);

  const baca: ApotekUji['baca'] = (sql, param = []) =>
    withApotek(apotekId, async (c) => (await c.query(sql, param)).rows as never);

  return {
    apotekId,
    token,
    kirim,
    baca,
    async buatBarang(isi) {
      const r = await kirim('pemilik', 'POST', '/barang', {
        kategori: 'generik',
        golongan: 'bebas',
        satuan: 'strip',
        ...isi,
      });
      if (r.statusCode !== 201) throw new Error(`Barang contoh gagal dibuat: ${r.body}`);
      return r.json().data.id as number;
    },
    async saldoAwal(stok) {
      const r = await kirim('pemilik', 'POST', '/saldo-awal', {
        tanggal: '2026-12-01',
        akun: [{ kode: '1110', saldo: 1_000_000 }],
        stok,
      });
      if (r.statusCode !== 201) throw new Error(`Saldo awal contoh gagal dibuat: ${r.body}`);
    },
    async stokBatch(nomorBatch) {
      const [b] = await baca<{ stok: number }>(
        `SELECT stok FROM batch_barang WHERE nomor_batch = $1`,
        [nomorBatch],
      );
      return Number(b?.stok);
    },
  };
}

export async function unggahFoto(app: FastifyInstance, token: string, jenis: string): Promise<string> {
  const batas = '----BatasUji';
  const png = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0x00, 0x00]);
  const r = await app.inject({
    method: 'POST',
    url: '/api/v1/lampiran',
    headers: { authorization: `Bearer ${token}`, 'content-type': `multipart/form-data; boundary=${batas}` },
    payload: Buffer.concat([
      Buffer.from(`--${batas}\r\nContent-Disposition: form-data; name="jenis"\r\n\r\n${jenis}\r\n`),
      Buffer.from(
        `--${batas}\r\nContent-Disposition: form-data; name="berkas"; filename="foto.png"\r\nContent-Type: image/png\r\n\r\n`,
      ),
      png,
      Buffer.from(`\r\n--${batas}--\r\n`),
    ]),
  });
  if (r.statusCode !== 201) throw new Error(`Foto contoh gagal diunggah: ${r.body}`);
  return r.json().data.id as string;
}
