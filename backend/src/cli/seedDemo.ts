import path from 'node:path';
import { fileURLToPath } from 'node:url';
import argon2 from 'argon2';
import { getEnv } from '../config/env.js';
import { getPool, tutupSemuaPool } from '../db/pool.js';
import { buatNomorDokumen } from '../lib/nomor.js';
import { Jam } from '../lib/jam.js';
import { buatApotekDenganPemilik } from './apotekBuat.js';

export async function jalankanSeedDemo(opsi?: { paksa?: boolean }): Promise<void> {
  const env = getEnv();
  if (env.NODE_ENV === 'production') {
    throw new Error('seed:demo DILARANG dijalankan di production.');
  }
  const paksa = opsi?.paksa ?? process.argv.includes('--paksa');

  const pool = getPool();
  const cekAsli = await pool.query(`SELECT COUNT(*)::int AS c FROM apotek WHERE kode <> 'DEMO1'`);
  if ((cekAsli.rows[0]?.c ?? 0) > 0 && !paksa) {
    throw new Error(
      'Database sudah berisi data apotek asli. Jalankan dengan flag --paksa jika benar-benar ingin menambahkan data demo.',
    );
  }
  const cek = await pool.query(`SELECT id FROM apotek WHERE kode = 'DEMO1'`);
  if (cek.rowCount && cek.rowCount > 0) {
    console.log('Apotek DEMO1 sudah ada. Melewati seed.');
    return;
  }

  const { apotekId, pemilikId } = await buatApotekDenganPemilik({
    kode: 'DEMO1',
    nama: 'Apotek Sehat Sentosa',
    alamat: 'Jl. Merdeka No. 10, Jakarta',
    telepon: '081200000001',
    pemilikUsername: 'pemilik1',
    pemilikNama: 'Pemilik Demo',
    pemilikSandi: 'Demo12345',
    wajibGantiSandi: false,
  });

  const sandiHash = await argon2.hash('Demo12345', { type: argon2.argon2id });
  const penggunaTambahan = [
    { username: 'apoteker1', nama: 'Apoteker Demo', peran: 'apa' },
    { username: 'gudang1', nama: 'Staf Gudang Demo', peran: 'staf_gudang' },
    { username: 'kasir1', nama: 'Kasir Demo', peran: 'kasir' },
  ];

  for (const u of penggunaTambahan) {
    await pool.query(
      `INSERT INTO pengguna (apotek_id, username, nama_lengkap, kata_sandi_hash, peran, wajib_ganti_sandi)
       VALUES ($1, $2, $3, $4, $5, false)`,
      [apotekId, u.username, u.nama, sandiHash, u.peran],
    );
  }

  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    await client.query(`SELECT set_config('app.apotek_id', $1, true)`, [String(apotekId)]);

    const pbf1 = await client.query<{ id: string }>(
      `INSERT INTO pemasok (apotek_id, kode, nama, nama_kontak, telepon, alamat)
       VALUES ($1, 'PBF-SMD', 'PBF Sehat Medika Distribusi', 'Budi', '021-5550101', 'Jl. Industri Farmasi Blok A-12, Kota Fiktif')
       RETURNING id`,
      [apotekId],
    );
    const pbf2 = await client.query<{ id: string }>(
      `INSERT INTO pemasok (apotek_id, kode, nama, nama_kontak, telepon, alamat)
       VALUES ($1, 'PBF-NSF', 'PBF Nusantara Farma', 'Siti', '021-5550202', 'Jl. Raya Distribusi No. 45, Kota Fiktif')
       RETURNING id`,
      [apotekId],
    );
    const pbf1Id = Number(pbf1.rows[0]!.id);
    const pbf2Id = Number(pbf2.rows[0]!.id);

    const sekarang = Jam.sekarang();
    const tglTambahHari = (hari: number) => sekarang.plus({ days: hari }).toISODate()!;

    // Atur rekening transfer & konfigurasi pajak PKP + PPh Final demo (identik Mode Lokal)
    await client.query(
      `UPDATE pengaturan_apotek
       SET bank_nama = 'Bank Riau Kepri Syariah',
           bank_nomor_rekening = '104-20-08912',
           bank_atas_nama = 'Apotek Sehat Sentosa',
           status_pkp = TRUE,
           npwp = '9999000012340000',
           nama_pkp = 'PT Apotek Sehat Sentosa',
           harga_termasuk_ppn = TRUE,
           tarif_ppn_persen = 12,
           dpp_pembilang = 11,
           dpp_penyebut = 12,
           tanggal_berlaku_ppn = '2025-01-01',
           pph_final_aktif = TRUE,
           bentuk_usaha = 'pt_perorangan',
           nama_apj = 'apt. Siti Rahma, S.Farm',
           nomor_sipa = '19920512/SIPA-14.03/2024/2018'
       WHERE apotek_id = $1`,
      [apotekId],
    );

    const daftarBarang: Array<{
      kode: string;
      barcode: string;
      nama: string;
      kategori: string;
      golongan: string;
      satuan: string;
      harga: number;
      min: number;
      pbf: number;
      batches: Array<{ suffix: string; beli: number; stok: number; exp: string }>;
    }> = [
      // Analgesik & Antipiretik (termasuk multi-batch untuk demo FEFO)
      {
        kode: 'PCT500',
        barcode: '899000100001',
        nama: 'Paracetamol 500 mg',
        kategori: 'generik',
        golongan: 'bebas',
        satuan: 'strip',
        harga: 10000,
        min: 20,
        pbf: pbf1Id,
        batches: [
          { suffix: '01', beli: 6200, stok: 25, exp: tglTambahHari(45) },
          { suffix: '02', beli: 6500, stok: 60, exp: tglTambahHari(240) },
          { suffix: '03', beli: 6500, stok: 80, exp: tglTambahHari(540) },
        ],
      },
      {
        kode: 'PAN500',
        barcode: '899000100008',
        nama: 'Panadol Extra',
        kategori: 'paten',
        golongan: 'bebas',
        satuan: 'strip',
        harga: 14000,
        min: 15,
        pbf: pbf2Id,
        batches: [{ suffix: '01', beli: 10500, stok: 90, exp: tglTambahHari(420) }],
      },
      {
        kode: 'IBU400',
        barcode: '899000100011',
        nama: 'Ibuprofen 400 mg',
        kategori: 'generik',
        golongan: 'bebas_terbatas',
        satuan: 'strip',
        harga: 9000,
        min: 15,
        pbf: pbf1Id,
        batches: [{ suffix: '01', beli: 5500, stok: 75, exp: tglTambahHari(365) }],
      },
      {
        kode: 'ASM500',
        barcode: '899000100012',
        nama: 'Asam Mefenamat 500 mg',
        kategori: 'generik',
        golongan: 'keras',
        satuan: 'strip',
        harga: 12000,
        min: 15,
        pbf: pbf1Id,
        batches: [{ suffix: '01', beli: 7800, stok: 65, exp: tglTambahHari(480) }],
      },
      {
        kode: 'NDK50',
        barcode: '899000100013',
        nama: 'Natrium Diklofenak 50 mg',
        kategori: 'generik',
        golongan: 'keras',
        satuan: 'strip',
        harga: 11000,
        min: 10,
        pbf: pbf1Id,
        batches: [{ suffix: '01', beli: 7000, stok: 50, exp: tglTambahHari(510) }],
      },

      // Antibiotik (termasuk multi-batch & near-expired)
      {
        kode: 'AMX500',
        barcode: '899000100002',
        nama: 'Amoxicillin 500 mg',
        kategori: 'generik',
        golongan: 'keras',
        satuan: 'strip',
        harga: 15000,
        min: 15,
        pbf: pbf1Id,
        batches: [
          { suffix: '01', beli: 9800, stok: 20, exp: tglTambahHari(60) },
          { suffix: '02', beli: 10000, stok: 70, exp: tglTambahHari(450) },
        ],
      },
      {
        kode: 'CEF500',
        barcode: '899000100010',
        nama: 'Cefadroxil 500 mg',
        kategori: 'generik',
        golongan: 'keras',
        satuan: 'strip',
        harga: 24000,
        min: 10,
        pbf: pbf1Id,
        batches: [{ suffix: '01', beli: 17000, stok: 50, exp: tglTambahHari(300) }],
      },
      {
        kode: 'CIP500',
        barcode: '899000100014',
        nama: 'Ciprofloxacin 500 mg',
        kategori: 'generik',
        golongan: 'keras',
        satuan: 'strip',
        harga: 20000,
        min: 10,
        pbf: pbf1Id,
        batches: [{ suffix: '01', beli: 13500, stok: 45, exp: tglTambahHari(390) }],
      },
      {
        kode: 'AZT500',
        barcode: '899000100015',
        nama: 'Azithromycin 500 mg',
        kategori: 'generik',
        golongan: 'keras',
        satuan: 'strip',
        harga: 42000,
        min: 8,
        pbf: pbf2Id,
        batches: [{ suffix: '01', beli: 31000, stok: 30, exp: tglTambahHari(500) }],
      },

      // Antihipertensi & Kardiovaskular & Metabolik
      {
        kode: 'AML05',
        barcode: '899000100016',
        nama: 'Amlodipine 5 mg',
        kategori: 'generik',
        golongan: 'keras',
        satuan: 'strip',
        harga: 12000,
        min: 15,
        pbf: pbf1Id,
        batches: [
          { suffix: '01', beli: 7500, stok: 30, exp: tglTambahHari(75) },
          { suffix: '02', beli: 7800, stok: 80, exp: tglTambahHari(540) },
        ],
      },
      {
        kode: 'CAP25',
        barcode: '899000100017',
        nama: 'Captopril 25 mg',
        kategori: 'generik',
        golongan: 'keras',
        satuan: 'strip',
        harga: 8000,
        min: 15,
        pbf: pbf1Id,
        batches: [{ suffix: '01', beli: 4800, stok: 70, exp: tglTambahHari(460) }],
      },
      {
        kode: 'SIM20',
        barcode: '899000100018',
        nama: 'Simvastatin 20 mg',
        kategori: 'generik',
        golongan: 'keras',
        satuan: 'strip',
        harga: 16000,
        min: 10,
        pbf: pbf2Id,
        batches: [{ suffix: '01', beli: 10500, stok: 55, exp: tglTambahHari(400) }],
      },
      {
        kode: 'MET500',
        barcode: '899000100019',
        nama: 'Metformin 500 mg',
        kategori: 'generik',
        golongan: 'keras',
        satuan: 'strip',
        harga: 9500,
        min: 15,
        pbf: pbf1Id,
        batches: [{ suffix: '01', beli: 6000, stok: 85, exp: tglTambahHari(520) }],
      },
      {
        kode: 'ALL100',
        barcode: '899000100020',
        nama: 'Allopurinol 100 mg',
        kategori: 'generik',
        golongan: 'keras',
        satuan: 'strip',
        harga: 9000,
        min: 12,
        pbf: pbf1Id,
        batches: [{ suffix: '01', beli: 5500, stok: 60, exp: tglTambahHari(430) }],
      },

      // Maag & Saluran Cerna
      {
        kode: 'ANT01',
        barcode: '899000100004',
        nama: 'Antasida Doen',
        kategori: 'generik',
        golongan: 'bebas',
        satuan: 'strip',
        harga: 6000,
        min: 20,
        pbf: pbf1Id,
        batches: [{ suffix: '01', beli: 3500, stok: 120, exp: tglTambahHari(410) }],
      },
      {
        kode: 'OMZ20',
        barcode: '899000100006',
        nama: 'Omeprazole 20 mg',
        kategori: 'generik',
        golongan: 'keras',
        satuan: 'strip',
        harga: 18000,
        min: 10,
        pbf: pbf2Id,
        batches: [{ suffix: '01', beli: 12000, stok: 60, exp: tglTambahHari(380) }],
      },
      {
        kode: 'LAN30',
        barcode: '899000100021',
        nama: 'Lansoprazole 30 mg',
        kategori: 'generik',
        golongan: 'keras',
        satuan: 'strip',
        harga: 22000,
        min: 10,
        pbf: pbf2Id,
        batches: [{ suffix: '01', beli: 15000, stok: 40, exp: tglTambahHari(340) }],
      },
      {
        kode: 'PRO01',
        barcode: '899000100022',
        nama: 'Promag Tablet',
        kategori: 'paten',
        golongan: 'bebas',
        satuan: 'strip',
        harga: 10500,
        min: 20,
        pbf: pbf2Id,
        batches: [{ suffix: '01', beli: 7800, stok: 95, exp: tglTambahHari(470) }],
      },
      {
        kode: 'ORL01',
        barcode: '899000100023',
        nama: 'Oralit Sachet',
        kategori: 'generik',
        golongan: 'bebas',
        satuan: 'sachet',
        harga: 2500,
        min: 30,
        pbf: pbf1Id,
        batches: [{ suffix: '01', beli: 1400, stok: 140, exp: tglTambahHari(600) }],
      },

      // Batuk, Flu & Alergi
      {
        kode: 'OBH100',
        barcode: '899000100003',
        nama: 'OBH Combi 100 ml',
        kategori: 'paten',
        golongan: 'bebas_terbatas',
        satuan: 'botol',
        harga: 22000,
        min: 10,
        pbf: pbf2Id,
        batches: [
          { suffix: '01', beli: 15000, stok: 12, exp: tglTambahHari(25) },
          { suffix: '02', beli: 15500, stok: 40, exp: tglTambahHari(320) },
        ],
      },
      {
        kode: 'CTM04',
        barcode: '899000100005',
        nama: 'CTM 4 mg',
        kategori: 'generik',
        golongan: 'bebas_terbatas',
        satuan: 'strip',
        harga: 4000,
        min: 25,
        pbf: pbf1Id,
        batches: [{ suffix: '01', beli: 2000, stok: 150, exp: tglTambahHari(550) }],
      },
      {
        kode: 'CTZ10',
        barcode: '899000100024',
        nama: 'Cetirizine 10 mg',
        kategori: 'generik',
        golongan: 'keras',
        satuan: 'strip',
        harga: 10000,
        min: 15,
        pbf: pbf1Id,
        batches: [{ suffix: '01', beli: 6000, stok: 80, exp: tglTambahHari(490) }],
      },
      {
        kode: 'AMB30',
        barcode: '899000100025',
        nama: 'Ambroxol 30 mg',
        kategori: 'generik',
        golongan: 'keras',
        satuan: 'strip',
        harga: 7500,
        min: 15,
        pbf: pbf1Id,
        batches: [{ suffix: '01', beli: 4200, stok: 75, exp: tglTambahHari(440) }],
      },
      {
        kode: 'PSE30',
        barcode: '899000100009',
        nama: 'Rhinos SR',
        kategori: 'paten',
        golongan: 'prekursor',
        satuan: 'strip',
        harga: 45000,
        min: 5,
        pbf: pbf2Id,
        batches: [{ suffix: '01', beli: 33000, stok: 30, exp: tglTambahHari(395) }],
      },

      // Vitamin, Suplemen & Topikal
      {
        kode: 'VITC500',
        barcode: '899000100007',
        nama: 'Vitamin C 500 mg',
        kategori: 'paten',
        golongan: 'bebas',
        satuan: 'botol',
        harga: 35000,
        min: 10,
        pbf: pbf2Id,
        batches: [{ suffix: '01', beli: 25000, stok: 40, exp: tglTambahHari(620) }],
      },
      {
        kode: 'VITD1000',
        barcode: '899000100026',
        nama: 'Vitamin D3 1000 IU',
        kategori: 'paten',
        golongan: 'bebas',
        satuan: 'strip',
        harga: 28000,
        min: 10,
        pbf: pbf2Id,
        batches: [{ suffix: '01', beli: 19500, stok: 45, exp: tglTambahHari(580) }],
      },
      {
        kode: 'BET30',
        barcode: '899000100027',
        nama: 'Betadine Antiseptik 30 ml',
        kategori: 'paten',
        golongan: 'bebas',
        satuan: 'botol',
        harga: 26000,
        min: 10,
        pbf: pbf2Id,
        batches: [{ suffix: '01', beli: 18500, stok: 35, exp: tglTambahHari(650) }],
      },
      {
        kode: 'HDC01',
        barcode: '899000100028',
        nama: 'Hydrocortisone 2,5% Salep 5 g',
        kategori: 'generik',
        golongan: 'keras',
        satuan: 'tube',
        harga: 13000,
        min: 8,
        pbf: pbf1Id,
        batches: [{ suffix: '01', beli: 8500, stok: 8, exp: tglTambahHari(55) }],
      },
    ];

    const hariIni = Jam.hariIniWib();
    const periode = hariIni.slice(0, 7);
    const waktu = Jam.sekarang().toISO();
    let totalPersediaan = 0;

    const batchMutasi: Array<{ batchId: number; barangId: number; jumlah: number }> = [];

    for (const b of daftarBarang) {
      const brgRes = await client.query<{ id: string }>(
        `INSERT INTO barang
          (apotek_id, kode, barcode, nama, kategori, golongan, satuan, harga_jual, stok_minimum, pemasok_utama_id)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)
         RETURNING id`,
        [apotekId, b.kode, b.barcode, b.nama, b.kategori, b.golongan, b.satuan, b.harga, b.min, b.pbf],
      );
      const barangId = Number(brgRes.rows[0]!.id);

      for (const bt of b.batches) {
        const batchRes = await client.query<{ id: string }>(
          `INSERT INTO batch_barang
            (apotek_id, barang_id, nomor_batch, tanggal_kedaluwarsa, harga_beli, stok)
           VALUES ($1, $2, $3, $4, $5, $6)
           RETURNING id`,
          [apotekId, barangId, `${b.kode}-${bt.suffix}`, bt.exp, bt.beli, bt.stok],
        );
        const batchId = Number(batchRes.rows[0]!.id);
        totalPersediaan += bt.beli * bt.stok;
        batchMutasi.push({ batchId, barangId, jumlah: bt.stok });
      }
    }

    const nomorJu = await buatNomorDokumen(client, apotekId, 'JU', hariIni);
    const jRes = await client.query<{ id: string }>(
      `INSERT INTO jurnal (apotek_id, nomor, tanggal, periode, jenis, keterangan, dibuat_oleh)
       VALUES ($1, $2, $3, $4, 'saldo_awal', 'Saldo awal demo', $5)
       RETURNING id`,
      [apotekId, nomorJu, hariIni, periode, pemilikId],
    );
    const jurnalId = Number(jRes.rows[0]!.id);

    for (const m of batchMutasi) {
      await client.query(
        `INSERT INTO mutasi_stok
          (apotek_id, batch_id, barang_id, jenis, jumlah, waktu, sumber_tipe, sumber_id,
           nomor_dokumen, keterangan, pengguna_id, sisa_batch_setelah)
         VALUES ($1, $2, $3, 'saldo_awal', $4, $5, 'jurnal', $6, $7, 'Saldo awal demo', $8, $9)`,
        [apotekId, m.batchId, m.barangId, m.jumlah, waktu, jurnalId, nomorJu, pemilikId, m.jumlah],
      );
    }

    const akunRes = await client.query<{ id: string; kode: string }>(
      `SELECT id, kode FROM akun WHERE kode IN ('1110', '1140', '3110')`,
    );
    const petaAkun = new Map(akunRes.rows.map((r) => [r.kode, Number(r.id)]));

    const kasAwal = 10_000_000;
    const modalAwal = kasAwal + totalPersediaan;

    await client.query(
      `INSERT INTO baris_jurnal (apotek_id, jurnal_id, akun_id, debit, kredit) VALUES
       ($1, $2, $3, $4, 0),
       ($1, $2, $5, $6, 0),
       ($1, $2, $7, 0, $8)`,
      [
        apotekId,
        jurnalId,
        petaAkun.get('1110'),
        kasAwal,
        petaAkun.get('1140'),
        totalPersediaan,
        petaAkun.get('3110'),
        modalAwal,
      ],
    );

    await client.query('COMMIT');
    console.log('Seed demo selesai untuk apotek DEMO1 (sandi semua akun: Demo12345).');
  } catch (err) {
    await client.query('ROLLBACK');
    throw err;
  } finally {
    client.release();
  }
}

const isMain = process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url);
if (isMain) {
  jalankanSeedDemo()
    .then(async () => {
      await tutupSemuaPool();
      process.exit(0);
    })
    .catch(async (err) => {
      console.error('Seed demo gagal:', err);
      await tutupSemuaPool();
      process.exit(1);
    });
}
