import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import type { FastifyInstance } from 'fastify';
import { bangunServer } from '../../src/server.js';
import { tutupSemuaPool } from '../../src/db/pool.js';
import { buatApotekDenganPemilik } from '../../src/cli/apotekBuat.js';

describe('Modul AI PharmaPOS (Cek Interaksi & AI Insight)', () => {
  let app: FastifyInstance;
  let tokenPemilik = '';

  beforeAll(async () => {
    app = await bangunServer();
    const kodeUnik = `AI${Date.now().toString().slice(-6)}`;
    await buatApotekDenganPemilik({
      kode: kodeUnik,
      nama: 'Apotek Uji AI',
      pemilikUsername: `owner_${kodeUnik.toLowerCase()}`,
      pemilikNama: 'Owner AI',
      pemilikSandi: 'Rahasia1234',
      wajibGantiSandi: false,
    });

    const resMasuk = await app.inject({
      method: 'POST',
      url: '/api/v1/auth/masuk',
      payload: {
        username: `owner_${kodeUnik.toLowerCase()}`,
        kata_sandi: 'Rahasia1234',
      },
    });
    expect(resMasuk.statusCode).toBe(200);
    tokenPemilik = resMasuk.json().data.token_akses as string;
  });

  afterAll(async () => {
    await app.close();
    await tutupSemuaPool();
  });

  it('POST /api/v1/ai/cek-interaksi mendeteksi Simvastatin + Klaritromisin', async () => {
    const res = await app.inject({
      method: 'POST',
      url: '/api/v1/ai/cek-interaksi',
      headers: { authorization: `Bearer ${tokenPemilik}` },
      payload: {
        daftar_obat: ['Simvastatin 20 mg', 'Klaritromisin 500 mg', 'Amlodipin 5 mg'],
      },
    });
    expect(res.statusCode).toBe(200);
    const data = res.json().data;
    expect(data.status_keamanan).toBe('tinggi');
    expect(data.jumlah_interaksi).toBeGreaterThanOrEqual(1);
    expect(data.peringatan[0].judul).toContain('Simvastatin');
    expect(data.disclaimer).toContain('pendukung keputusan');
    expect(data.peringatan[0].saran).not.toContain('ganti antibiotik ke Azitromisin');
  });

  it('GET /api/v1/ai/insight mengembalikan ringkasan, tren 7 hari, distribusi 5 metode bayar, forecast nyata, dan analisis ABC', async () => {
    const res = await app.inject({
      method: 'GET',
      url: '/api/v1/ai/insight',
      headers: { authorization: `Bearer ${tokenPemilik}` },
    });
    expect(res.statusCode).toBe(200);
    const data = res.json().data;
    expect(data.ringkasan).toBeDefined();
    expect(data.tren_7_hari).toHaveLength(7);
    expect(data.distribusi_pembayaran).toHaveLength(5);
    expect(Array.isArray(data.forecast)).toBe(true);
    expect(data.rfm).toBeUndefined();
    expect(data.analisis_abc).toBeDefined();
    expect(Array.isArray(data.analisis_abc.kelas)).toBe(true);
  });

  it('POST/GET/tebus /api/v1/resep-terverifikasi menyimpan resep dari APA ke antrean Kasir POS lalu menandai ditebus', async () => {
    const buat = await app.inject({
      method: 'POST',
      url: '/api/v1/resep-terverifikasi',
      headers: { authorization: `Bearer ${tokenPemilik}` },
      payload: {
        nama_dokter: 'dr. Rina Kusuma, Sp.PD',
        nama_pasien: 'Budi Santoso, 52 th',
        daftar_obat: [
          { nama: 'Simvastatin 20 mg', dosis: '1x1 malam', jumlah: '30 tab' },
          { nama: 'Amlodipin 5 mg', dosis: '1x1 pagi', jumlah: '30 tab' },
        ],
      },
    });
    expect(buat.statusCode).toBe(201);
    const created = buat.json().data;
    expect(created.status).toBe('siap_ditebus');
    expect(created.nomor_resep).toContain('RSP-');

    const antrean = await app.inject({
      method: 'GET',
      url: '/api/v1/resep-terverifikasi?status=siap_ditebus',
      headers: { authorization: `Bearer ${tokenPemilik}` },
    });
    expect(antrean.statusCode).toBe(200);
    expect(antrean.json().data.some((r: { id: number }) => r.id === created.id)).toBe(true);

    const tebus = await app.inject({
      method: 'POST',
      url: `/api/v1/resep-terverifikasi/${created.id}/tebus`,
      headers: { authorization: `Bearer ${tokenPemilik}` },
      payload: {},
    });
    expect(tebus.statusCode).toBe(200);
    expect(tebus.json().data.status).toBe('ditebus');

    const antreanSetelah = await app.inject({
      method: 'GET',
      url: '/api/v1/resep-terverifikasi?status=siap_ditebus',
      headers: { authorization: `Bearer ${tokenPemilik}` },
    });
    expect(antreanSetelah.json().data.some((r: { id: number }) => r.id === created.id)).toBe(false);
  });

  it('POST /api/v1/resep-terverifikasi/tolak hanya untuk peran apa, wajib alasan >= 10 karakter, tidak muncul di antrean kasir', async () => {
    const apaUsername = `apa_${Date.now().toString().slice(-6)}`;
    // Buat akun APA
    const buatApa = await app.inject({
      method: 'POST',
      url: '/api/v1/pengguna',
      headers: { authorization: `Bearer ${tokenPemilik}` },
      payload: { username: apaUsername, nama_lengkap: 'APA AI', peran: 'apa', kata_sandi_awal: 'Rahasia123' },
    });
    expect(buatApa.statusCode).toBe(201);
    const m1 = await app.inject({
      method: 'POST',
      url: '/api/v1/auth/masuk',
      payload: { username: apaUsername, kata_sandi: 'Rahasia123' },
    });
    const t1 = m1.json().data.token_akses as string;
    await app.inject({
      method: 'POST',
      url: '/api/v1/auth/ganti-sandi',
      headers: { authorization: `Bearer ${t1}` },
      payload: { kata_sandi_lama: 'Rahasia123', kata_sandi_baru: 'SandiBaru1' },
    });
    const m2 = await app.inject({
      method: 'POST',
      url: '/api/v1/auth/masuk',
      payload: { username: apaUsername, kata_sandi: 'SandiBaru1' },
    });
    const tokenApa = m2.json().data.token_akses as string;

    const payloadDasar = {
      nama_dokter: 'dr. Rina Kusuma, Sp.PD',
      nama_pasien: 'Siti Aminah, 40 th',
      daftar_obat: [{ nama: 'Warfarin 2 mg', dosis: '1x1', jumlah: '10 tab' }],
    };

    // Pemilik tidak boleh menolak resep klinis -> 403
    const bukanApa = await app.inject({
      method: 'POST',
      url: '/api/v1/resep-terverifikasi/tolak',
      headers: { authorization: `Bearer ${tokenPemilik}` },
      payload: { ...payloadDasar, alasan_penolakan: 'Interaksi obat berisiko tinggi' },
    });
    expect(bukanApa.statusCode).toBe(403);

    // Alasan < 10 karakter -> 400 (VALIDASI_GAGAL)
    const alasanPendek = await app.inject({
      method: 'POST',
      url: '/api/v1/resep-terverifikasi/tolak',
      headers: { authorization: `Bearer ${tokenApa}` },
      payload: { ...payloadDasar, alasan_penolakan: 'Salah' },
    });
    expect(alasanPendek.statusCode).toBe(400);

    // Tolak valid -> 201 status ditolak
    const tolak = await app.inject({
      method: 'POST',
      url: '/api/v1/resep-terverifikasi/tolak',
      headers: { authorization: `Bearer ${tokenApa}` },
      payload: {
        ...payloadDasar,
        alasan_penolakan: 'Interaksi obat berisiko tinggi, perlu konfirmasi dokter',
      },
    });
    expect(tolak.statusCode).toBe(201);
    const dTolak = tolak.json().data;
    expect(dTolak.status).toBe('ditolak');
    expect(dTolak.alasan_penolakan).toContain('Interaksi obat');

    // Tidak muncul di siap_ditebus, muncul di filter ditolak
    const siap = await app.inject({
      method: 'GET',
      url: '/api/v1/resep-terverifikasi?status=siap_ditebus',
      headers: { authorization: `Bearer ${tokenApa}` },
    });
    expect(siap.json().data.some((r: { id: number }) => r.id === dTolak.id)).toBe(false);

    const daftarDitolak = await app.inject({
      method: 'GET',
      url: '/api/v1/resep-terverifikasi?status=ditolak',
      headers: { authorization: `Bearer ${tokenApa}` },
    });
    expect(daftarDitolak.json().data.some((r: { id: number }) => r.id === dTolak.id)).toBe(true);

    // Revisi 2: Peran APA dilarang akses laporan operasional/omzet/AI insight, tapi boleh defekta & golongan khusus
    for (const url of [
      '/api/v1/laporan/omzet',
      '/api/v1/laporan/margin-kategori',
      '/api/v1/laporan/fast-slow',
      '/api/v1/ai/insight',
    ]) {
      const r = await app.inject({
        method: 'GET',
        url,
        headers: { authorization: `Bearer ${tokenApa}` },
      });
      expect(r.statusCode).toBe(403);
    }

    const tanyaApa = await app.inject({
      method: 'POST',
      url: '/api/v1/ai/tanya',
      headers: { authorization: `Bearer ${tokenApa}` },
      payload: { pertanyaan: 'Berapa omzet dan laba bulan ini?' },
    });
    expect(tanyaApa.statusCode).toBe(200);
    expect(tanyaApa.json().data.fakta.omzet_bulan_ini).toBeNull();
    expect(tanyaApa.json().data.fakta.laba_kotor_bulan_ini).toBeNull();
    expect(tanyaApa.json().data.jawaban).toContain('tidak memiliki akses ke angka keuangan');
  });
});
