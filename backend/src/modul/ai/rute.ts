import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import { withApotek } from '../../db/withApotek.js';
import { catatAudit } from '../../lib/audit.js';
import { autentikasi, izinkanPeran } from '../../lib/authMiddleware.js';
import { GalatAplikasi } from '../../lib/galat.js';
import { Jam } from '../../lib/jam.js';
import { buatNomorDokumen } from '../../lib/nomor.js';
import { validasiZod } from '../../lib/validasi.js';
import { zAlasan, zSatuanUsia, zUsia } from '../../lib/aturanValidasi.js';

interface AturanInteraksi {
  obatA: string[];
  obatB: string[];
  judul: string;
  tingkat: 'tinggi' | 'sedang' | 'rendah';
  mekanisme: string;
  saran: string;
}

const __dirnameAi = path.dirname(fileURLToPath(import.meta.url));
const pathAturanInteraksi = path.resolve(
  __dirnameAi,
  '../../../../shared/aturan_interaksi.json',
);
const BASIS_INTERAKSI: AturanInteraksi[] = JSON.parse(
  fs.readFileSync(pathAturanInteraksi, 'utf8'),
) as AturanInteraksi[];

const skemaCekInteraksi = z.object({
  daftar_obat: z.array(z.string().trim().min(1)).min(1).max(30),
  nama_pasien: z.string().trim().optional(),
  dokter: z.string().trim().optional(),
});

function cocokKataKunci(namaObat: string, kataKunci: string[]): boolean {
  const norm = namaObat.toLowerCase();
  return kataKunci.some((k) => norm.includes(k));
}

export async function ruteAi(app: FastifyInstance): Promise<void> {
  // 1. AI Drug Safety Checker (Apoteker / Pemilik / Kasir)
  app.post(
    '/ai/cek-interaksi',
    { preHandler: [autentikasi, izinkanPeran(['apa', 'pemilik', 'kasir'])] },
    async (request, reply) => {
      const body = validasiZod(skemaCekInteraksi, request.body);
      const daftar = body.daftar_obat;
      const peringatan: Array<{
        judul: string;
        tingkat: 'tinggi' | 'sedang' | 'rendah';
        obat_terlibat: string[];
        mekanisme: string;
        saran: string;
      }> = [];

      for (const aturan of BASIS_INTERAKSI) {
        const matchA = daftar.find((o) => cocokKataKunci(o, aturan.obatA));
        const matchB = daftar.find(
          (o) => o !== matchA && cocokKataKunci(o, aturan.obatB),
        );
        if (matchA && matchB) {
          peringatan.push({
            judul: aturan.judul,
            tingkat: aturan.tingkat,
            obat_terlibat: [matchA, matchB],
            mekanisme: aturan.mekanisme,
            saran: aturan.saran,
          });
        }
      }

      const tingkatTertinggi = peringatan.some((p) => p.tingkat === 'tinggi')
        ? 'tinggi'
        : peringatan.some((p) => p.tingkat === 'sedang')
          ? 'sedang'
          : peringatan.length > 0
            ? 'rendah'
            : 'aman';

      return reply.status(200).send({
        data: {
          status_keamanan: tingkatTertinggi,
          jumlah_interaksi: peringatan.length,
          obat_diperiksa: daftar,
          peringatan,
          disclaimer:
            'Hasil AI bersifat pendukung keputusan. Perubahan terapi hanya oleh dokter penulis resep.',
          catatan_klinis:
            peringatan.length === 0
              ? 'Tidak ditemukan interaksi klinis signifikan pada daftar obat ini. Tetap lakukan verifikasi akhir oleh Apoteker.'
              : 'Ditemukan potensi interaksi obat. Keputusan akhir penyerahan atau konfirmasi ke dokter berada di tangan Apoteker Penanggung Jawab (APA).',
        },
      });
    },
  );

  // 2. AI Insight Dashboard: Tren 7 Hari, Distribusi Metode Pembayaran, Demand Forecasting & Analisis ABC
  app.get(
    '/ai/insight',
    { preHandler: [autentikasi, izinkanPeran(['pemilik'])] },
    async (request, reply) => {
      const apotekId = request.pengguna!.apotekId;
      const sekarang = Jam.sekarang();
      const hariIni = sekarang.toISODate()!;
      const awalBulan = `${hariIni.slice(0, 7)}-01`;
      const tujuhHariLalu = sekarang.minus({ days: 6 }).toISODate()!;

      const data = await withApotek(apotekId, async (client) => {
        // Omzet & Laba Bulan Ini
        const ringkasanRes = await client.query<{
          omzet_hari_ini: string;
          trx_hari_ini: string;
          omzet_bulan_ini: string;
          laba_bulan_ini: string;
        }>(
          `SELECT
             COALESCE(SUM(CASE WHEN (waktu AT TIME ZONE 'Asia/Jakarta')::date = $1::date THEN total ELSE 0 END), 0)::text AS omzet_hari_ini,
             COUNT(CASE WHEN (waktu AT TIME ZONE 'Asia/Jakarta')::date = $1::date THEN 1 END)::text AS trx_hari_ini,
             COALESCE(SUM(CASE WHEN (waktu AT TIME ZONE 'Asia/Jakarta')::date >= $2::date THEN total ELSE 0 END), 0)::text AS omzet_bulan_ini,
             COALESCE(SUM(CASE WHEN (waktu AT TIME ZONE 'Asia/Jakarta')::date >= $2::date THEN (total - total_hpp) ELSE 0 END), 0)::text AS laba_bulan_ini
           FROM penjualan`,
          [hariIni, awalBulan],
        );

        // Tren 7 Hari Terakhir
        const trenRes = await client.query<{
          tgl: string;
          omzet: string;
          trx: string;
        }>(
          `SELECT
             to_char((waktu AT TIME ZONE 'Asia/Jakarta')::date, 'YYYY-MM-DD') AS tgl,
             COALESCE(SUM(total), 0)::text AS omzet,
             COUNT(*)::text AS trx
           FROM penjualan
           WHERE (waktu AT TIME ZONE 'Asia/Jakarta')::date >= $1::date
           GROUP BY 1
           ORDER BY 1 ASC`,
          [tujuhHariLalu],
        );
        const petaTren = new Map(trenRes.rows.map((r) => [r.tgl, r]));
        const tren7Hari = [];
        for (let i = 6; i >= 0; i--) {
          const d = sekarang.minus({ days: i });
          const iso = d.toISODate()!;
          const row = petaTren.get(iso);
          tren7Hari.push({
            tanggal: iso,
            label: d.setLocale('id').toFormat('dd/MM'),
            omzet: row ? Number(row.omzet) : 0,
            transaksi: row ? Number(row.trx) : 0,
          });
        }

        // Distribusi 5 Metode Pembayaran
        const bayarRes = await client.query<{ cara_bayar: string; total: string; jumlah: string }>(
          `SELECT cara_bayar, COALESCE(SUM(total), 0)::text AS total, COUNT(*)::text AS jumlah
           FROM penjualan
           WHERE (waktu AT TIME ZONE 'Asia/Jakarta')::date >= $1::date
           GROUP BY cara_bayar`,
          [awalBulan],
        );
        const totalTrxBulan = bayarRes.rows.reduce((acc, r) => acc + Number(r.jumlah), 0);
        const petaBayar = new Map(bayarRes.rows.map((r) => [r.cara_bayar, r]));
        const urutanMetode: Array<{ kode: string; label: string }> = [
          { kode: 'tunai', label: 'Tunai' },
          { kode: 'qris', label: 'QRIS' },
          { kode: 'debit', label: 'Debit' },
          { kode: 'transfer', label: 'Transfer' },
          { kode: 'ewallet', label: 'E-Wallet' },
        ];
        const distribusiPembayaran = urutanMetode.map((m) => {
          const r = petaBayar.get(m.kode);
          const jumlah = r ? Number(r.jumlah) : 0;
          const total = r ? Number(r.total) : 0;
          const persen = totalTrxBulan > 0 ? Math.round((jumlah / totalTrxBulan) * 100) : 0;
          return { kode: m.kode, label: m.label, jumlah, total, persen };
        });

        // AI Demand Forecasting (murni dari rata-rata penjualan nyata 30 hari terakhir)
        const forecastRes = await client.query<{
          id: string;
          nama: string;
          satuan: string;
          stok_total: string;
          terjual_30h_num: string;
        }>(
          `SELECT
             b.id::text AS id,
             b.nama,
             b.satuan,
             COALESCE((SELECT SUM(bb.stok) FROM batch_barang bb WHERE bb.barang_id = b.id), 0)::text AS stok_total,
             COALESCE(SUM(bp.jumlah), 0)::text AS terjual_30h_num
           FROM barang b
           JOIN baris_penjualan bp ON bp.barang_id = b.id
           JOIN penjualan p ON p.id = bp.penjualan_id
           WHERE b.aktif = true
             AND (p.waktu AT TIME ZONE 'Asia/Jakarta')::date >= ($1::date - INTERVAL '30 days')
           GROUP BY b.id, b.nama, b.satuan
           HAVING COALESCE(SUM(bp.jumlah), 0) > 0
           ORDER BY SUM(bp.jumlah) DESC, b.id ASC
           LIMIT 6`,
          [hariIni],
        );

        const forecast = forecastRes.rows.map((r) => {
          const stok = Number(r.stok_total);
          const terjual30 = Number(r.terjual_30h_num);
          const prediksi = Math.max(1, Math.ceil((terjual30 / 30) * 7));
          const rataHarian = Number((terjual30 / 30).toFixed(1));
          const perluRestok = stok < prediksi * 2;
          return {
            barang_id: Number(r.id),
            nama: r.nama,
            satuan: r.satuan,
            stok_saat_ini: stok,
            terjual_30_hari: terjual30,
            rata_harian: rataHarian,
            prediksi_minggu_depan: prediksi,
            rekomendasi: perluRestok
              ? `Segera pesan ulang minimal ${Math.max(1, prediksi * 2 - stok)} ${r.satuan}`
              : 'Stok mencukupi untuk 2 minggu ke depan',
          };
        });

        const ring = ringkasanRes.rows[0]!;
        return {
          ringkasan: {
            omzet_hari_ini: Number(ring.omzet_hari_ini),
            transaksi_hari_ini: Number(ring.trx_hari_ini),
            omzet_bulan_ini: Number(ring.omzet_bulan_ini),
            laba_bulan_ini: Number(ring.laba_bulan_ini),
          },
          tren_7_hari: tren7Hari,
          distribusi_pembayaran: distribusiPembayaran,
          forecast,
        };
      });

      return reply.status(200).send({ data });
    },
  );

  // 3. Asisten AI Obrolan Berbasis Data Nyata (Gemini Adapter + Fallback Tanpa Mengarang)
  const skemaTanyaAi = z.object({
    pertanyaan: z.string().trim().min(2).max(500),
  });

  app.post(
    '/ai/tanya',
    { preHandler: [autentikasi, izinkanPeran(['pemilik', 'apa', 'staf_gudang'])] },
    async (request, reply) => {
      const { pertanyaan } = validasiZod(skemaTanyaAi, request.body);
      const u = request.pengguna!;
      const periode = Jam.hariIniWib().slice(0, 7);
      const awalBulan = `${periode}-01`;

      // Baca-saja data nyata sesuai peran & apotek_id
      const fakta = await withApotek(u.apotekId, async (client) => {
        const penjRes = await client.query<{ omzet: string; hpp: string; trx: string }>(
          `SELECT COALESCE(SUM(total), 0)::text AS omzet,
                  COALESCE(SUM(total_hpp), 0)::text AS hpp,
                  COUNT(*)::text AS trx
           FROM penjualan
           WHERE (waktu AT TIME ZONE 'Asia/Jakarta')::date >= $1::date`,
          [awalBulan],
        );
        const defektaRes = await client.query<{ jumlah: string }>(
          `SELECT COUNT(*)::text AS jumlah FROM barang b
           WHERE b.aktif = true AND b.stok_minimum > 0
             AND COALESCE((SELECT SUM(bb.stok) FROM batch_barang bb WHERE bb.barang_id = b.id), 0) < b.stok_minimum`,
        );
        const neRes = await client.query<{ jumlah: string }>(
          `SELECT COUNT(*)::text AS jumlah FROM batch_barang
           WHERE stok > 0 AND tanggal_kedaluwarsa <= ($1::date + INTERVAL '90 days')`,
          [Jam.hariIniWib()],
        );
        const omzet = Number(penjRes.rows[0]!.omzet);
        const hpp = Number(penjRes.rows[0]!.hpp);
        const tanpaAksesKeuangan = u.peran === 'staf_gudang' || u.peran === 'apa';
        return {
          periode,
          omzet_bulan_ini: tanpaAksesKeuangan ? null : omzet,
          laba_kotor_bulan_ini: tanpaAksesKeuangan ? null : omzet - hpp,
          transaksi_bulan_ini: Number(penjRes.rows[0]!.trx),
          barang_defekta: Number(defektaRes.rows[0]!.jumlah),
          batch_near_expired_90h: Number(neRes.rows[0]!.jumlah),
        };
      });

      const apiKey = process.env.GEMINI_API_KEY?.trim();
      const model = process.env.GEMINI_MODEL?.trim() || 'gemini-2.5-flash';
      let jawaban = '';
      let sumberModel = 'analitik-lokal-postgresql';

      if (apiKey) {
        try {
          const prompt = `Anda adalah Asisten AI PharmaPOS untuk manajemen apotek.
Jawab singkat dalam Bahasa Indonesia hanya berdasarkan DATA NYATA JSON di bawah ini.
JANGAN mengarang angka. Jika data tidak ada, katakan tidak ada data. Jangan menawarkan mengubah data atau memposting jurnal.
DATA NYATA (${periode}): ${JSON.stringify(fakta)}
PERTANYAAN (${u.peran}): ${pertanyaan}`;

          const resp = await fetch(
            `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent?key=${encodeURIComponent(apiKey)}`,
            {
              method: 'POST',
              headers: { 'Content-Type': 'application/json' },
              body: JSON.stringify({
                contents: [{ parts: [{ text: prompt }] }],
              }),
            },
          );
          if (resp.ok) {
            const json = (await resp.json()) as {
              candidates?: Array<{ content?: { parts?: Array<{ text?: string }> } }>;
            };
            const teks = json.candidates?.[0]?.content?.parts?.[0]?.text?.trim();
            if (teks) {
              jawaban = teks;
              sumberModel = model;
            }
          }
        } catch {
          // Fallback ke analitik lokal di bawah
        }
      }

      if (!jawaban) {
        const q = pertanyaan.toLowerCase();
        if (q.includes('laba') || q.includes('omzet') || q.includes('untung')) {
          if (fakta.laba_kotor_bulan_ini === null) {
            jawaban = 'Peran Anda tidak memiliki akses ke angka keuangan/laba.';
          } else if (fakta.transaksi_bulan_ini === 0) {
            jawaban = `Belum ada data penjualan pada periode ${periode}, sehingga omzet dan laba kotor masih Rp 0.`;
          } else {
            jawaban = `Pada periode ${periode}, tercatat ${fakta.transaksi_bulan_ini} transaksi dengan omzet Rp ${fakta.omzet_bulan_ini!.toLocaleString('id-ID')} dan laba kotor Rp ${fakta.laba_kotor_bulan_ini.toLocaleString('id-ID')}.`;
          }
        } else if (q.includes('kedaluwarsa') || q.includes('expired') || q.includes('fefo')) {
          jawaban = `Saat ini terdapat ${fakta.batch_near_expired_90h} batch aktif yang akan kedaluwarsa dalam 90 hari ke depan.`;
        } else if (q.includes('stok') || q.includes('defekta') || q.includes('beli')) {
          jawaban = `Terdapat ${fakta.barang_defekta} barang di bawah stok minimum yang perlu masuk Buku Defekta / Surat Pesanan.`;
        } else {
          jawaban = `Ringkasan data nyata periode ${periode}: ${fakta.transaksi_bulan_ini} transaksi, ${fakta.barang_defekta} barang defekta, dan ${fakta.batch_near_expired_90h} batch mendekati kedaluwarsa.${fakta.omzet_bulan_ini !== null ? ` Omzet bulan ini Rp ${fakta.omzet_bulan_ini.toLocaleString('id-ID')} (laba kotor Rp ${fakta.laba_kotor_bulan_ini!.toLocaleString('id-ID')}).` : ''}`;
        }
      }

      return reply.status(200).send({
        data: {
          jawaban,
          periode,
          sumber: `Database Apotek (${sumberModel})`,
          fakta,
        },
      });
    },
  );

  // 4. Resep Masuk (Kasir) & Resep Terverifikasi (Apoteker) -> Antrean Siap Tebus di Kasir POS
  const skemaTerimaResep = z.object({
    nama_pasien: z.string().trim().min(2).max(160),
    telepon_pasien: z.string().trim().max(30).optional().nullable(),
    lampiran_id: z.string().uuid('Foto resep wajib diunggah.'),
    catatan_kasir: z.string().trim().max(500).optional().nullable(),
  });

  const skemaVerifikasiResep = z.object({
    resep_masuk_id: z.number().int().positive().optional().nullable(),
    nomor_resep: z.string().trim().max(60).optional(),
    nama_dokter: z.string().trim().min(1).max(160),
    sip_dokter: z.string().trim().max(80).optional().nullable(),
    tanggal_resep: z.string().trim().max(20).optional().nullable(),
    nama_pasien: z.string().trim().min(1).max(160),
    usia_pasien: zUsia.nullable().optional(),
    satuan_usia: zSatuanUsia.optional().default('tahun'),
    daftar_obat: z
      .array(
        z.object({
          barang_id: z.number().int().positive().nullable().optional(),
          nama: z.string().trim().min(1).max(200),
          dosis: z.string().trim().max(160).optional().default('Sesuai anjuran dokter'),
          jumlah: z.string().trim().max(60).optional().default('1'),
        }),
      )
      .min(1)
      .max(30),
    peringatan_ai: z.array(z.record(z.unknown())).optional().default([]),
    catatan_klinis: z.string().trim().max(1000).optional().nullable(),
  });

  const skemaDaftarResepQuery = z.object({
    status: z
      .enum(['menunggu_verifikasi', 'siap_ditebus', 'ditebus', 'ditolak', 'batal'])
      .optional(),
  });

  const skemaTolakResep = z.object({
    resep_masuk_id: z.number().int().positive().optional().nullable(),
    nomor_resep: z.string().trim().max(60).optional(),
    nama_dokter: z.string().trim().max(160).optional().default('-'),
    nama_pasien: z.string().trim().min(1).max(160),
    daftar_obat: z
      .array(
        z.object({
          barang_id: z.number().int().positive().nullable().optional(),
          nama: z.string().trim().min(1).max(200),
          dosis: z.string().trim().max(160).optional().default('Sesuai anjuran dokter'),
          jumlah: z.string().trim().max(60).optional().default('1'),
        }),
      )
      .optional()
      .default([]),
    peringatan_ai: z.array(z.record(z.unknown())).optional().default([]),
    catatan_klinis: z.string().trim().max(1000).optional().nullable(),
    alasan_penolakan: zAlasan,
  });

  app.post(
    '/resep-terverifikasi/terima',
    { preHandler: [autentikasi, izinkanPeran(['kasir', 'apa', 'pemilik'])] },
    async (request, reply) => {
      const body = validasiZod(skemaTerimaResep, request.body);
      const u = request.pengguna!;
      const hariIni = Jam.hariIniWib();
      const waktuIso = Jam.sekarang().toISO()!;

      const data = await withApotek(u.apotekId, async (client) => {
        const nomorResep = await buatNomorDokumen(client, u.apotekId, 'RSP', hariIni);
        const ins = await client.query<{
          id: string;
          nomor_resep: string;
          nama_pasien: string;
          telepon_pasien: string | null;
          lampiran_id: string | null;
          catatan_kasir: string | null;
          status: string;
          dikirim_pada: Date;
        }>(
          `INSERT INTO resep_terverifikasi
            (apotek_id, nomor_resep, nama_dokter, nama_pasien, telepon_pasien, lampiran_id, catatan_kasir,
             daftar_obat, peringatan_ai, status, dikirim_oleh, dikirim_pada)
           VALUES ($1, $2, NULL, $3, $4, $5, $6, '[]'::jsonb, '[]'::jsonb, 'menunggu_verifikasi', $7, $8)
           RETURNING id, nomor_resep, nama_pasien, telepon_pasien, lampiran_id, catatan_kasir, status, dikirim_pada`,
          [
            u.apotekId,
            nomorResep,
            body.nama_pasien,
            body.telepon_pasien ?? null,
            body.lampiran_id,
            body.catatan_kasir ?? null,
            u.id,
            waktuIso,
          ],
        );

        const row = ins.rows[0]!;
        await client.query(
          `INSERT INTO notifikasi (apotek_id, jenis, judul, isi, peran_tujuan, dibuat_pada)
           VALUES ($1, 'resep_masuk', $2, $3, 'apa', $4)`,
          [
            u.apotekId,
            `Resep masuk baru (${row.nomor_resep})`,
            `Pasien ${row.nama_pasien} menunggu pengkajian dan verifikasi Apoteker.`,
            waktuIso,
          ],
        ).catch(() => {});

        await catatAudit(client, {
          apotekId: u.apotekId,
          penggunaId: u.id,
          aksi: 'resep.terima',
          entitas: 'resep_terverifikasi',
          entitasId: Number(row.id),
          hasil: 'berhasil',
          detail: {
            nomor_resep: row.nomor_resep,
            nama_pasien: row.nama_pasien,
          },
        });

        return {
          id: Number(row.id),
          nomor_resep: row.nomor_resep,
          nama_pasien: row.nama_pasien,
          telepon_pasien: row.telepon_pasien,
          lampiran_id: row.lampiran_id,
          catatan_kasir: row.catatan_kasir,
          status: row.status,
          dikirim_pada: Jam.keIsoWib(row.dikirim_pada),
        };
      });

      return reply.status(201).send({ data });
    },
  );

  const skemaIdResepParam = z.object({ id: z.coerce.number().int().positive() });

  const skemaTebusResep = z
    .object({
      penjualan_id: z.number().int().positive().optional().nullable(),
    })
    .optional();

  app.post(
    '/resep-terverifikasi',
    { preHandler: [autentikasi, izinkanPeran(['apa', 'pemilik'])] },
    async (request, reply) => {
      const body = validasiZod(skemaVerifikasiResep, request.body);
      if (
        body.usia_pasien !== null &&
        body.usia_pasien !== undefined &&
        body.satuan_usia === 'bulan' &&
        body.usia_pasien > 11
      ) {
        throw new GalatAplikasi('VALIDASI_GAGAL', {
          usia_pasien: ['Usia dalam satuan bulan harus antara 0–11 bulan.'],
        });
      }
      const u = request.pengguna!;
      const hariIni = Jam.hariIniWib();
      const waktuIso = Jam.sekarang().toISO()!;

      const data = await withApotek(u.apotekId, async (client) => {
        let row: {
          id: string;
          nomor_resep: string;
          nama_dokter: string;
          nama_pasien: string;
          daftar_obat: unknown;
          peringatan_ai: unknown;
          catatan_klinis: string | null;
          status: string;
          diverifikasi_pada: Date;
        };

        if (body.resep_masuk_id) {
          const upd = await client.query<typeof row>(
            `UPDATE resep_terverifikasi
             SET nama_dokter = $1,
                 sip_dokter = $2,
                 tanggal_resep = $3,
                 nama_pasien = $4,
                 usia_pasien = $5,
                 satuan_usia = $6,
                 daftar_obat = $7::jsonb,
                 peringatan_ai = $8::jsonb,
                 catatan_klinis = $9,
                 status = 'siap_ditebus',
                 diverifikasi_oleh = $10,
                 diverifikasi_pada = $11
             WHERE id = $12 AND status = 'menunggu_verifikasi'
             RETURNING id, nomor_resep, nama_dokter, nama_pasien, daftar_obat, peringatan_ai, catatan_klinis, status, diverifikasi_pada`,
            [
              body.nama_dokter,
              body.sip_dokter ?? null,
              body.tanggal_resep ?? hariIni,
              body.nama_pasien,
              body.usia_pasien ?? null,
              body.satuan_usia ?? 'tahun',
              JSON.stringify(body.daftar_obat),
              JSON.stringify(body.peringatan_ai),
              body.catatan_klinis ?? null,
              u.id,
              waktuIso,
              body.resep_masuk_id,
            ],
          );
          if (upd.rowCount === 0) throw new GalatAplikasi('STATUS_TIDAK_VALID');
          row = upd.rows[0]!;
        } else {
          const nomorResep =
            body.nomor_resep && body.nomor_resep.length > 0
              ? body.nomor_resep
              : await buatNomorDokumen(client, u.apotekId, 'RSP', hariIni);

          const ins = await client.query<typeof row>(
            `INSERT INTO resep_terverifikasi
              (apotek_id, nomor_resep, nama_dokter, sip_dokter, tanggal_resep, nama_pasien, usia_pasien, satuan_usia, daftar_obat, peringatan_ai, catatan_klinis, status, diverifikasi_oleh, diverifikasi_pada)
             VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9::jsonb, $10::jsonb, $11, 'siap_ditebus', $12, $13)
             RETURNING id, nomor_resep, nama_dokter, nama_pasien, daftar_obat, peringatan_ai, catatan_klinis, status, diverifikasi_pada`,
            [
              u.apotekId,
              nomorResep,
              body.nama_dokter,
              body.sip_dokter ?? null,
              body.tanggal_resep ?? hariIni,
              body.nama_pasien,
              body.usia_pasien ?? null,
              body.satuan_usia ?? 'tahun',
              JSON.stringify(body.daftar_obat),
              JSON.stringify(body.peringatan_ai),
              body.catatan_klinis ?? null,
              u.id,
              waktuIso,
            ],
          );
          row = ins.rows[0]!;
        }

        await client.query(
          `INSERT INTO notifikasi (apotek_id, jenis, judul, isi, peran_tujuan, dibuat_pada)
           VALUES ($1, 'resep_siap', $2, $3, 'kasir', $4)`,
          [
            u.apotekId,
            `Resep siap ditebus (${row.nomor_resep})`,
            `Resep atas nama ${row.nama_pasien} sudah diverifikasi Apoteker dan siap ditebus di Kasir.`,
            waktuIso,
          ],
        ).catch(() => {});

        await catatAudit(client, {
          apotekId: u.apotekId,
          penggunaId: u.id,
          aksi: 'resep.verifikasi',
          entitas: 'resep_terverifikasi',
          entitasId: Number(row.id),
          hasil: 'berhasil',
          detail: {
            nomor_resep: row.nomor_resep,
            nama_dokter: row.nama_dokter,
            nama_pasien: row.nama_pasien,
            jumlah_obat: body.daftar_obat.length,
          },
        });

        return {
          id: Number(row.id),
          nomor_resep: row.nomor_resep,
          nama_dokter: row.nama_dokter,
          nama_pasien: row.nama_pasien,
          daftar_obat: row.daftar_obat,
          peringatan_ai: row.peringatan_ai,
          catatan_klinis: row.catatan_klinis,
          status: row.status,
          diverifikasi_pada: Jam.keIsoWib(row.diverifikasi_pada),
        };
      });

      return reply.status(201).send({ data });
    },
  );

  app.post(
    '/resep-terverifikasi/tolak',
    { preHandler: [autentikasi, izinkanPeran(['apa'])] },
    async (request, reply) => {
      const body = validasiZod(skemaTolakResep, request.body);
      const u = request.pengguna!;
      const hariIni = Jam.hariIniWib();
      const waktuIso = Jam.sekarang().toISO()!;

      const data = await withApotek(u.apotekId, async (client) => {
        let row: {
          id: string;
          nomor_resep: string;
          nama_dokter: string | null;
          nama_pasien: string;
          daftar_obat: unknown;
          peringatan_ai: unknown;
          catatan_klinis: string | null;
          status: string;
          alasan_penolakan: string;
          ditolak_pada: Date;
        };

        if (body.resep_masuk_id) {
          const upd = await client.query<typeof row>(
            `UPDATE resep_terverifikasi
             SET nama_dokter = COALESCE(NULLIF($1, '-'), nama_dokter, '-'),
                 nama_pasien = $2,
                 daftar_obat = $3::jsonb,
                 peringatan_ai = $4::jsonb,
                 catatan_klinis = $5,
                 status = 'ditolak',
                 alasan_penolakan = $6,
                 diverifikasi_oleh = $7,
                 diverifikasi_pada = $8,
                 ditolak_pada = $8
             WHERE id = $9 AND status = 'menunggu_verifikasi'
             RETURNING id, nomor_resep, nama_dokter, nama_pasien, daftar_obat, peringatan_ai, catatan_klinis, status, alasan_penolakan, ditolak_pada`,
            [
              body.nama_dokter ?? '-',
              body.nama_pasien,
              JSON.stringify(body.daftar_obat ?? []),
              JSON.stringify(body.peringatan_ai ?? []),
              body.catatan_klinis ?? null,
              body.alasan_penolakan,
              u.id,
              waktuIso,
              body.resep_masuk_id,
            ],
          );
          if (upd.rowCount === 0) throw new GalatAplikasi('STATUS_TIDAK_VALID');
          row = upd.rows[0]!;
        } else {
          const nomorResep =
            body.nomor_resep && body.nomor_resep.length > 0
              ? body.nomor_resep
              : await buatNomorDokumen(client, u.apotekId, 'RSP', hariIni);

          const ins = await client.query<typeof row>(
            `INSERT INTO resep_terverifikasi
              (apotek_id, nomor_resep, nama_dokter, nama_pasien, daftar_obat, peringatan_ai, catatan_klinis, status, alasan_penolakan, diverifikasi_oleh, diverifikasi_pada, ditolak_pada)
             VALUES ($1, $2, $3, $4, $5::jsonb, $6::jsonb, $7, 'ditolak', $8, $9, $10, $10)
             RETURNING id, nomor_resep, nama_dokter, nama_pasien, daftar_obat, peringatan_ai, catatan_klinis, status, alasan_penolakan, ditolak_pada`,
            [
              u.apotekId,
              nomorResep,
              body.nama_dokter ?? '-',
              body.nama_pasien,
              JSON.stringify(body.daftar_obat ?? []),
              JSON.stringify(body.peringatan_ai ?? []),
              body.catatan_klinis ?? null,
              body.alasan_penolakan,
              u.id,
              waktuIso,
            ],
          );
          row = ins.rows[0]!;
        }

        await client.query(
          `INSERT INTO notifikasi (apotek_id, jenis, judul, isi, peran_tujuan, dibuat_pada)
           VALUES ($1, 'resep_ditolak', $2, $3, 'kasir', $4)`,
          [
            u.apotekId,
            `Resep ditolak Apoteker (${row.nomor_resep})`,
            `Resep pasien ${row.nama_pasien} ditolak: ${row.alasan_penolakan}`,
            waktuIso,
          ],
        ).catch(() => {});

        await catatAudit(client, {
          apotekId: u.apotekId,
          penggunaId: u.id,
          aksi: 'resep.tolak',
          entitas: 'resep_terverifikasi',
          entitasId: Number(row.id),
          hasil: 'berhasil',
          detail: {
            nomor_resep: row.nomor_resep,
            nama_dokter: row.nama_dokter,
            nama_pasien: row.nama_pasien,
            alasan_penolakan: row.alasan_penolakan,
          },
        });

        return {
          id: Number(row.id),
          nomor_resep: row.nomor_resep,
          nama_dokter: row.nama_dokter,
          nama_pasien: row.nama_pasien,
          daftar_obat: row.daftar_obat,
          peringatan_ai: row.peringatan_ai,
          catatan_klinis: row.catatan_klinis,
          status: row.status,
          alasan_penolakan: row.alasan_penolakan,
          ditolak_pada: Jam.keIsoWib(row.ditolak_pada),
        };
      });

      return reply.status(201).send({ data });
    },
  );

  app.get(
    '/resep-terverifikasi',
    { preHandler: [autentikasi, izinkanPeran(['apa', 'kasir', 'pemilik'])] },
    async (request, reply) => {
      const query = validasiZod(skemaDaftarResepQuery, request.query);
      const u = request.pengguna!;

      const data = await withApotek(u.apotekId, async (client) => {
        const params: unknown[] = [];
        const whereSql = query.status
          ? (params.push(query.status), `WHERE r.status = $${params.length}`)
          : '';
        const res = await client.query<{
          id: string;
          nomor_resep: string;
          nama_dokter: string | null;
          sip_dokter: string | null;
          tanggal_resep: Date | string | null;
          nama_pasien: string;
          telepon_pasien: string | null;
          lampiran_id: string | null;
          catatan_kasir: string | null;
          daftar_obat: unknown;
          peringatan_ai: unknown;
          catatan_klinis: string | null;
          status: string;
          alasan_penolakan: string | null;
          nama_apoteker: string | null;
          dikirim_pada: Date | null;
          diverifikasi_pada: Date | null;
          penjualan_id: string | null;
          ditebus_pada: Date | null;
          ditolak_pada: Date | null;
        }>(
          `SELECT r.id, r.nomor_resep, r.nama_dokter, r.sip_dokter, r.tanggal_resep,
                  r.nama_pasien, r.telepon_pasien, r.lampiran_id, r.catatan_kasir,
                  r.daftar_obat, r.peringatan_ai, r.catatan_klinis, r.status, r.alasan_penolakan,
                  p.nama_lengkap AS nama_apoteker, r.dikirim_pada, r.diverifikasi_pada,
                  r.penjualan_id, r.ditebus_pada, r.ditolak_pada
           FROM resep_terverifikasi r
           LEFT JOIN pengguna p ON p.id = r.diverifikasi_oleh
           ${whereSql}
           ORDER BY COALESCE(r.diverifikasi_pada, r.dikirim_pada) DESC, r.id DESC
           LIMIT 50`,
          params,
        );

        return res.rows.map((r) => ({
          id: Number(r.id),
          nomor_resep: r.nomor_resep,
          nama_dokter: r.nama_dokter ?? '',
          sip_dokter: r.sip_dokter,
          tanggal_resep: r.tanggal_resep ? Jam.keTanggalWib(r.tanggal_resep) : null,
          nama_pasien: r.nama_pasien,
          telepon_pasien: r.telepon_pasien,
          lampiran_id: r.lampiran_id,
          catatan_kasir: r.catatan_kasir,
          daftar_obat: r.daftar_obat,
          peringatan_ai: r.peringatan_ai,
          catatan_klinis: r.catatan_klinis,
          status: r.status,
          alasan_penolakan: r.alasan_penolakan,
          nama_apoteker: r.nama_apoteker,
          dikirim_pada: r.dikirim_pada ? Jam.keIsoWib(r.dikirim_pada) : null,
          diverifikasi_pada: r.diverifikasi_pada ? Jam.keIsoWib(r.diverifikasi_pada) : null,
          penjualan_id: r.penjualan_id ? Number(r.penjualan_id) : null,
          ditebus_pada: r.ditebus_pada ? Jam.keIsoWib(r.ditebus_pada) : null,
          ditolak_pada: r.ditolak_pada ? Jam.keIsoWib(r.ditolak_pada) : null,
        }));
      });

      return reply.status(200).send({ data });
    },
  );

  app.post(
    '/resep-terverifikasi/:id/tebus',
    { preHandler: [autentikasi, izinkanPeran(['kasir', 'apa', 'pemilik'])] },
    async (request, reply) => {
      const { id } = validasiZod(skemaIdResepParam, request.params);
      const body = validasiZod(skemaTebusResep, request.body ?? {});
      const u = request.pengguna!;
      const waktuIso = Jam.sekarang().toISO()!;

      const data = await withApotek(u.apotekId, async (client) => {
        const cur = await client.query<{ id: string; nomor_resep: string; status: string }>(
          `SELECT id, nomor_resep, status FROM resep_terverifikasi WHERE id = $1 FOR UPDATE`,
          [id],
        );
        const row = cur.rows[0];
        if (!row) throw new GalatAplikasi('TIDAK_DITEMUKAN');
        if (row.status !== 'siap_ditebus') {
          throw new GalatAplikasi('STATUS_TIDAK_VALID');
        }

        await client.query(
          `UPDATE resep_terverifikasi
           SET status = 'ditebus', penjualan_id = $1, ditebus_pada = $2
           WHERE id = $3`,
          [body?.penjualan_id ?? null, waktuIso, id],
        );

        await catatAudit(client, {
          apotekId: u.apotekId,
          penggunaId: u.id,
          aksi: 'resep.tebus',
          entitas: 'resep_terverifikasi',
          entitasId: id,
          hasil: 'berhasil',
          detail: {
            nomor_resep: row.nomor_resep,
            penjualan_id: body?.penjualan_id ?? null,
          },
        });

        return {
          id,
          nomor_resep: row.nomor_resep,
          status: 'ditebus',
          penjualan_id: body?.penjualan_id ?? null,
          ditebus_pada: Jam.keIsoWib(Jam.sekarang()),
        };
      });

      return reply.status(200).send({ data });
    },
  );
}
