import crypto from 'node:crypto';
import { describe, it, expect, beforeAll, beforeEach, afterAll, afterEach } from 'vitest';
import { bangunServer } from '../../src/server.js';
import { tutupSemuaPool } from '../../src/db/pool.js';
import { withApotek } from '../../src/db/withApotek.js';
import { buatApotekDenganPemilik } from '../../src/cli/apotekBuat.js';
import { Jam } from '../../src/lib/jam.js';
import { resetBasisDataUji } from '../bantu/db.js';

describe('KF-137: Laporan laba rugi bulanan menampilkan laba kotor dan laba bersih sesuai perhitungan', () => {
  let app: Awaited<ReturnType<typeof bangunServer>>;

  beforeAll(async () => {
    app = await bangunServer();
  });

  beforeEach(async () => {
    Jam.atur('2026-11-15T11:00:00+07:00');
    await resetBasisDataUji();
  });

  afterEach(() => {
    Jam.reset();
  });

  afterAll(async () => {
    await app.close();
    await tutupSemuaPool();
  });

  it('menampilkan laba kotor Rp13.000.000 dan laba bersih Rp4.000.000 dari penjualan Rp48jt, HPP Rp35jt, beban Rp9jt', async () => {
    const { apotekId } = await buatApotekDenganPemilik({
      kode: 'UJI137',
      nama: 'Apotek Uji KF-137',
      pemilikUsername: 'pemilik137',
      pemilikNama: 'Pemilik Uji 137',
      pemilikSandi: 'Rahasia123',
      wajibGantiSandi: false,
    });

    let ipSeq = 1;
    const masuk = async (username: string, kata_sandi: string) => {
      const r = await app.inject({
        method: 'POST',
        url: '/api/v1/auth/masuk',
        remoteAddress: `10.137.0.${ipSeq++}`,
        payload: { username, kata_sandi },
      });
      return r.json().data.token_akses as string;
    };

    const tokenPemilik = await masuk('pemilik137', 'Rahasia123');

    // Pastikan apotek berstatus non-PKP agar 100% omzet penjualan masuk ke akun 4110 Penjualan
    await app.inject({
      method: 'PUT',
      url: '/api/v1/pengaturan',
      headers: { authorization: `Bearer ${tokenPemilik}` },
      payload: { status_pkp: false },
    });

    // Buat akun kasir dan staf gudang untuk menyiapkan barang & penjualan
    const buatPengguna = async (username: string, peran: string) => {
      await app.inject({
        method: 'POST',
        url: '/api/v1/pengguna',
        headers: { authorization: `Bearer ${tokenPemilik}` },
        payload: {
          username,
          nama_lengkap: username,
          peran,
          kata_sandi_awal: 'Rahasia123',
        },
      });
      const tAwal = await masuk(username, 'Rahasia123');
      await app.inject({
        method: 'POST',
        url: '/api/v1/auth/ganti-sandi',
        headers: { authorization: `Bearer ${tAwal}` },
        payload: { kata_sandi_lama: 'Rahasia123', kata_sandi_baru: 'SandiBaru1' },
      });
      return masuk(username, 'SandiBaru1');
    };
    const tokenKasir = await buatPengguna('kasir137', 'kasir');
    const tokenGudang = await buatPengguna('gudang137', 'staf_gudang');

    // Buat barang contoh dengan harga jual Rp480.000/box dan harga beli Rp350.000/box
    const resBarang = await app.inject({
      method: 'POST',
      url: '/api/v1/barang',
      headers: { authorization: `Bearer ${tokenGudang}` },
      payload: {
        nama: 'Suplemen Multivitamin Box Uji',
        kategori: 'paten',
        golongan: 'bebas',
        satuan: 'box',
        harga_jual: 480_000,
        stok_minimum: 5,
      },
    });
    expect(resBarang.statusCode).toBe(201);
    const barangId = resBarang.json().data.id as number;

    // Siapkan 100 box stok batch @ Rp350.000 (= HPP Rp35.000.000 saat terjual)
    await withApotek(apotekId, async (client) => {
      await client.query(
        `INSERT INTO batch_barang
           (apotek_id, barang_id, nomor_batch, tanggal_kedaluwarsa, harga_beli, stok, dibuat_pada)
         VALUES ($1, $2, 'VIT-137A', '2028-11-01', 350000, 100, '2026-11-01T08:00:00+07:00')`,
        [apotekId, barangId],
      );
    });

    // DIBERIKAN penjualan Rp48.000.000 (100 box x Rp480.000) dan HPP Rp35.000.000 (100 box x Rp350.000)
    const resJual = await app.inject({
      method: 'POST',
      url: '/api/v1/penjualan',
      headers: {
        authorization: `Bearer ${tokenKasir}`,
        'idempotency-key': crypto.randomUUID(),
      },
      payload: {
        cara_bayar: 'tunai',
        uang_diterima: 48_000_000,
        baris: [{ barang_id: barangId, jumlah: 100 }],
      },
    });
    expect(resJual.statusCode).toBe(201);

    // DAN beban operasional Rp9.000.000 (akun 5210 Beban Gaji / Operasional)
    const resBeban = await app.inject({
      method: 'POST',
      url: '/api/v1/jurnal-manual',
      headers: { authorization: `Bearer ${tokenPemilik}` },
      payload: {
        tanggal: '2026-11-15',
        jenis: 'beban',
        keterangan: 'Beban operasional bulanan uji KF-137',
        baris: [
          { akun_kode: '5210', debit: 9_000_000, kredit: 0 },
          { akun_kode: '1110', debit: 0, kredit: 9_000_000 },
        ],
      },
    });
    expect(resBeban.statusCode).toBe(201);

    // KETIKA Pemilik membuka laba rugi bulan tersebut (2026-11)
    const resLr = await app.inject({
      method: 'GET',
      url: '/api/v1/laporan-keuangan/laba-rugi?periode=2026-11',
      headers: { authorization: `Bearer ${tokenPemilik}` },
    });
    expect(resLr.statusCode).toBe(200);
    const data = resLr.json().data;

    // MAKA laba kotor tampil Rp13.000.000 dan laba bersih tampil Rp4.000.000
    // (Angka harapan ditulis langsung, tidak dihitung dengan kode yang diuji)
    expect(data.total_pendapatan).toBe(48_000_000);
    expect(data.total_hpp).toBe(35_000_000);
    expect(data.total_beban_operasional).toBe(9_000_000);
    expect(data.laba_kotor).toBe(13_000_000);
    expect(data.laba_bersih).toBe(4_000_000);
  });
});
