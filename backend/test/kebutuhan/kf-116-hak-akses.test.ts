import { afterAll, afterEach, beforeAll, beforeEach, describe, expect, it } from 'vitest';
import type { FastifyInstance } from 'fastify';
import { tutupSemuaPool } from '../../src/db/pool.js';
import { Jam } from '../../src/lib/jam.js';
import { bangunServer } from '../../src/server.js';
import { siapkanApotekUji, type ApotekUji, type NamaPeran } from '../bantu/apotekUji.js';

// KF-116: penolakan fungsi di luar hak peran
describe('KF-116: penolakan fungsi di luar hak peran', () => {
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

  it('kasir ditolak saat meminta laba rugi dan tidak menerima angkanya', async () => {
    const r = await uji.kirim('kasir', 'GET', '/laporan-keuangan/laba-rugi?periode=2026-12');
    expect(r.statusCode).toBe(403);
    expect(r.json()).not.toHaveProperty('data');
    expect(r.body).not.toMatch(/laba/i);
  });

  // Permintaan dikirim langsung ke peladen, bukan lewat menu. Baris mengikuti tabel hak akses PRD bab 4.
  const larangan: Array<[string, NamaPeran, 'GET' | 'POST', string]> = [
    ['mencatat penjualan', 'apoteker', 'POST', '/penjualan'],
    ['mencatat penjualan', 'gudang', 'POST', '/penjualan'],
    ['mencatat penjualan', 'pemilik', 'POST', '/penjualan'],
    ['mengirim foto resep', 'gudang', 'POST', '/resep-terverifikasi/terima'],
    ['mengirim foto resep', 'pemilik', 'POST', '/resep-terverifikasi/terima'],
    ['memverifikasi resep', 'kasir', 'POST', '/resep-terverifikasi'],
    ['memverifikasi resep', 'gudang', 'POST', '/resep-terverifikasi'],
    ['memverifikasi resep', 'pemilik', 'POST', '/resep-terverifikasi'],
    ['menolak resep', 'pemilik', 'POST', '/resep-terverifikasi/tolak'],
    ['menandatangani SP', 'gudang', 'POST', '/surat-pesanan/1/tandatangani'],
    ['menandatangani SP', 'pemilik', 'POST', '/surat-pesanan/1/tandatangani'],
    ['mencatat penerimaan', 'kasir', 'POST', '/penerimaan'],
    ['mencatat penerimaan', 'pemilik', 'POST', '/penerimaan'],
    ['mengesahkan pengurangan stok', 'gudang', 'POST', '/pengajuan-pengurangan/1/putuskan'],
    ['mengesahkan pengurangan stok', 'pemilik', 'POST', '/pengajuan-pengurangan/1/putuskan'],
    ['melihat kartu stok', 'kasir', 'GET', '/kartu-stok'],
    ['melihat omzet', 'apoteker', 'GET', '/laporan/omzet'],
    ['menutup periode', 'apoteker', 'POST', '/periode/2026-11/tutup'],
    ['mengatur pengguna', 'kasir', 'GET', '/pengguna'],
  ];

  it.each(larangan)('%s oleh %s ditolak', async (_fungsi, peran, method, jalur) => {
    const r = await uji.kirim(peran, method, jalur, method === 'POST' ? {} : undefined);
    expect(r.statusCode).toBe(403);
    expect(r.json().galat.kode).toBe('DILARANG');
  });

  it('Pemilik hanya boleh memutuskan resep bila ia tercatat sebagai apoteker penanggung jawab', async () => {
    const setujui = () =>
      uji.kirim('pemilik', 'POST', '/resep-terverifikasi', {
        nama_dokter: 'dr. Contoh',
        nama_pasien: 'Ibu Sari',
        daftar_obat: [{ nama: 'Amoxicillin 500 mg', jumlah: '2 strip' }],
      });
    const atur = (isi: object) => uji.kirim('pemilik', 'PUT', '/pengaturan', isi);

    expect((await setujui()).statusCode).toBe(403);
    expect((await atur({ nama_apj: 'Apoteker Lain', nomor_sipa: 'SIPA-CONTOH-1' })).statusCode).toBe(200);
    expect((await setujui()).statusCode).toBe(403);
    expect((await atur({ nama_apj: 'Pemilik Contoh', nomor_sipa: '' })).statusCode).toBe(200);
    expect((await setujui()).statusCode).toBe(403);
    expect((await atur({ nama_apj: 'Pemilik Contoh', nomor_sipa: 'SIPA-CONTOH-1' })).statusCode).toBe(200);
    expect((await setujui()).statusCode).toBe(201);
  });
});
