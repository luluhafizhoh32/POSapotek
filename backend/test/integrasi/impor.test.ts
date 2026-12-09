import crypto from 'node:crypto';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import type { FastifyInstance } from 'fastify';
import { bangunServer } from '../../src/server.js';
import { tutupSemuaPool } from '../../src/db/pool.js';
import { buatApotekDenganPemilik } from '../../src/cli/apotekBuat.js';

describe('Modul Impor Data Lokal -> Server (Migrasi Satu Arah)', () => {
  let app: FastifyInstance;
  let tokenPemilik = '';
  let tokenKasir = '';

  beforeAll(async () => {
    app = await bangunServer();
    const kodeUnik = `IMP${Date.now().toString().slice(-6)}`;
    const ownerUsername = `owner_${kodeUnik.toLowerCase()}`;
    await buatApotekDenganPemilik({
      kode: kodeUnik,
      nama: 'Apotek Kosong Tujuan',
      pemilikUsername: ownerUsername,
      pemilikNama: 'Owner Tujuan',
      pemilikSandi: 'Rahasia1234',
      wajibGantiSandi: false,
    });

    const resOwner = await app.inject({
      method: 'POST',
      url: '/api/v1/auth/masuk',
      payload: { username: ownerUsername, kata_sandi: 'Rahasia1234' },
    });
    expect(resOwner.statusCode).toBe(200);
    tokenPemilik = resOwner.json().data.token_akses as string;

    // Buat akun kasir untuk tes RBAC
    const kasirUsername = `kasir_${kodeUnik.toLowerCase()}`;
    const resBuatKasir = await app.inject({
      method: 'POST',
      url: '/api/v1/pengguna',
      headers: { authorization: `Bearer ${tokenPemilik}` },
      payload: {
        username: kasirUsername,
        nama_lengkap: 'Kasir Uji Impor',
        peran: 'kasir',
        kata_sandi_awal: 'Rahasia1234',
      },
    });
    expect(resBuatKasir.statusCode).toBe(201);

    const resKasir = await app.inject({
      method: 'POST',
      url: '/api/v1/auth/masuk',
      payload: { username: kasirUsername, kata_sandi: 'Rahasia1234' },
    });
    expect(resKasir.statusCode).toBe(200);
    tokenKasir = resKasir.json().data.token_akses as string;
  });

  afterAll(async () => {
    await app.close();
    await tutupSemuaPool();
  });

  const paketContoh = () => {
    const hariIni = new Date().toISOString().slice(0, 10);
    return {
      paket: {
        format: 'pharmapos_backup',
        versi_skema: 1,
        dibuat_pada: new Date().toISOString(),
        tabel: {
          apotek: [{ id: 1, nama: 'Apotek Lokal Bengkalis', alamat: 'Jl. Sudirman 10' }],
          pemasok: [{ id: 10, kode: 'PBF01', nama: 'PT Bina San Prima', telepon: '081211112222' }],
          barang: [
            {
              id: 20,
              kode: 'PCT500',
              nama: 'Paracetamol 500 mg',
              kategori: 'generik',
              golongan: 'bebas',
              satuan: 'strip',
              harga_jual: 5000,
              stok_minimum: 10,
              pemasok_utama_id: 10,
            },
          ],
          batch_barang: [
            {
              id: 30,
              barang_id: 20,
              nomor_batch: 'EQ-B',
              tanggal_kedaluwarsa: '2027-06-30',
              harga_beli: 3000,
              stok: 13,
            },
          ],
          penjualan: [
            {
              id: 40,
              uuid: crypto.randomUUID(),
              nomor: 'PJ-LOKAL-0001',
              waktu: new Date().toISOString(),
              cara_bayar: 'tunai',
              total: 75000,
              total_hpp: 40000,
              uang_diterima: 80000,
              kembalian: 5000,
            },
          ],
          baris_penjualan: [
            {
              id: 50,
              penjualan_id: 40,
              barang_id: 20,
              jumlah: 15,
              harga_satuan: 5000,
              subtotal: 75000,
            },
          ],
          jurnal: [
            {
              id: 60,
              nomor: 'JR-LOKAL-0001',
              tanggal: hariIni,
              periode: hariIni.slice(0, 7),
              jenis: 'penjualan',
              keterangan: 'Penjualan PJ-LOKAL-0001',
            },
          ],
          baris_jurnal: [
            { jurnal_id: 60, akun_kode: '1110', debit: 75000, kredit: 0 },
            { jurnal_id: 60, akun_kode: '4110', debit: 0, kredit: 75000 },
            { jurnal_id: 60, akun_kode: '5110', debit: 40000, kredit: 0 },
            { jurnal_id: 60, akun_kode: '1140', debit: 0, kredit: 40000 },
          ],
          resep_terverifikasi: [],
        },
      },
    };
  };

  it('Kasir tidak boleh melakukan impor data lokal (403)', async () => {
    const res = await app.inject({
      method: 'POST',
      url: '/api/v1/impor/data-lokal',
      headers: { authorization: `Bearer ${tokenKasir}` },
      payload: paketContoh(),
    });
    expect(res.statusCode).toBe(403);
  });

  it('Owner berhasil mengimpor paket .pharmapos ke apotek kosong dalam 1 transaksi', async () => {
    const res = await app.inject({
      method: 'POST',
      url: '/api/v1/impor/data-lokal',
      headers: { authorization: `Bearer ${tokenPemilik}` },
      payload: paketContoh(),
    });
    expect(res.statusCode).toBe(201);
    const body = res.json();
    expect(body.data.status).toBe('berhasil');
    expect(body.data.ringkasan).toEqual({
      pemasok: 1,
      barang: 1,
      batch_barang: 1,
      penjualan: 1,
      jurnal: 1,
      resep_terverifikasi: 0,
    });

    // Pastikan barang & stok benar-benar masuk ke PostgreSQL
    const resBarang = await app.inject({
      method: 'GET',
      url: '/api/v1/barang',
      headers: { authorization: `Bearer ${tokenPemilik}` },
    });
    expect(resBarang.statusCode).toBe(200);
    const items = resBarang.json().data as Array<{ kode: string; stok_total: number }>;
    expect(items).toHaveLength(1);
    expect(items[0]?.kode).toBe('PCT500');
    expect(items[0]?.stok_total).toBe(13);
  });

  it('Impor kedua ke apotek yang sudah berisi data ditolak dengan 409 APOTEK_SUDAH_BERISI', async () => {
    const res = await app.inject({
      method: 'POST',
      url: '/api/v1/impor/data-lokal',
      headers: { authorization: `Bearer ${tokenPemilik}` },
      payload: paketContoh(),
    });
    expect(res.statusCode).toBe(409);
    expect(res.json().galat.kode).toBe('APOTEK_SUDAH_BERISI');
  });
});
