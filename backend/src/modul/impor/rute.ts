import crypto from 'node:crypto';
import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import { withApotek } from '../../db/withApotek.js';
import { catatAudit } from '../../lib/audit.js';
import { autentikasi, izinkanPeran } from '../../lib/authMiddleware.js';
import { GalatAplikasi } from '../../lib/galat.js';
import { validasiZod } from '../../lib/validasi.js';

const skemaBarisTabel = z.array(z.record(z.string(), z.unknown())).default([]);

const skemaTabelImpor = z.object({
  apotek: skemaBarisTabel,
  pemasok: skemaBarisTabel,
  barang: skemaBarisTabel,
  batch_barang: skemaBarisTabel,
  penjualan: skemaBarisTabel,
  baris_penjualan: skemaBarisTabel,
  jurnal: skemaBarisTabel,
  baris_jurnal: skemaBarisTabel,
  resep_terverifikasi: skemaBarisTabel,
});

const skemaImporDataLokal = z.object({
  checksum_sha256: z.string().optional(),
  paket: z
    .object({
      format: z.string().optional(),
      versi_skema: z.number().int().positive().optional(),
      dibuat_pada: z.string().optional(),
      tabel: skemaTabelImpor,
    })
    .optional(),
  tabel: skemaTabelImpor.optional(),
});

function keInt(v: unknown, def = 0): number {
  const n = Number(v);
  return Number.isFinite(n) ? Math.trunc(n) : def;
}

function keUuidValid(v: unknown): string {
  const s = typeof v === 'string' ? v.trim() : '';
  if (/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(s)) {
    return s;
  }
  return crypto.randomUUID();
}

export async function ruteImpor(app: FastifyInstance): Promise<void> {
  app.post(
    '/impor/data-lokal',
    { preHandler: [autentikasi, izinkanPeran(['pemilik'])] },
    async (request, reply) => {
      const body = validasiZod(skemaImporDataLokal, request.body);
      const tabel = body.paket?.tabel ?? body.tabel;
      if (!tabel) {
        throw new GalatAplikasi('VALIDASI_GAGAL', {
          tabel: ['Paket data lokal (tabel) wajib disertakan.'],
        });
      }

      const pengguna = request.pengguna!;
      const apotekId = pengguna.apotekId;

      const ringkasan = await withApotek(apotekId, async (client) => {
        // Pastikan apotek tujuan di server masih kosong
        const cek = await client.query<{ cnt: string }>(
          `SELECT ((SELECT count(*) FROM barang) + (SELECT count(*) FROM penjualan))::text AS cnt`,
        );
        if (Number(cek.rows[0]?.cnt ?? 0) > 0) {
          throw new GalatAplikasi('APOTEK_SUDAH_BERISI');
        }

        // 1. Perbarui info apotek jika ada
        const apotekLokal = tabel.apotek[0];
        if (apotekLokal && typeof apotekLokal['nama'] === 'string' && apotekLokal['nama'].trim()) {
          await client.query(
            `UPDATE apotek
             SET nama = $1,
                 alamat = COALESCE($2, alamat),
                 telepon = COALESCE($3, telepon)
             WHERE id = $4`,
            [
              String(apotekLokal['nama']).trim(),
              apotekLokal['alamat'] ? String(apotekLokal['alamat']).trim() : null,
              apotekLokal['telepon'] ? String(apotekLokal['telepon']).trim() : null,
              apotekId,
            ],
          );
        }

        // 2. Pemasok
        const petaPemasok = new Map<number, number>();
        for (const p of tabel.pemasok) {
          const oldId = keInt(p['id']);
          const ins = await client.query<{ id: string }>(
            `INSERT INTO pemasok (apotek_id, kode, nama, nama_kontak, telepon, alamat, aktif)
             VALUES ($1, $2, $3, $4, $5, $6, $7)
             RETURNING id`,
            [
              apotekId,
              String(p['kode'] ?? `PBF${oldId}`).trim().toUpperCase(),
              String(p['nama'] ?? 'Pemasok').trim(),
              p['nama_kontak'] ? String(p['nama_kontak']) : null,
              p['telepon'] ? String(p['telepon']) : null,
              p['alamat'] ? String(p['alamat']) : null,
              p['aktif'] === 0 || p['aktif'] === false ? false : true,
            ],
          );
          petaPemasok.set(oldId, Number(ins.rows[0]!.id));
        }

        // 3. Barang
        const petaBarang = new Map<number, number>();
        for (const b of tabel.barang) {
          const oldId = keInt(b['id']);
          const pemasokLama = b['pemasok_utama_id'] != null ? keInt(b['pemasok_utama_id']) : null;
          const pemasokBaru = pemasokLama != null ? (petaPemasok.get(pemasokLama) ?? null) : null;
          const kategori = b['kategori'] === 'paten' ? 'paten' : 'generik';
          const golonganValid = new Set([
            'bebas',
            'bebas_terbatas',
            'keras',
            'narkotika',
            'psikotropika',
            'prekursor',
          ]);
          const golongan = golonganValid.has(String(b['golongan']))
            ? String(b['golongan'])
            : 'bebas';
          const ins = await client.query<{ id: string }>(
            `INSERT INTO barang (
               apotek_id, kode, barcode, nama, kategori, golongan, satuan,
               harga_jual, stok_minimum, pemasok_utama_id, aktif
             )
             VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11)
             RETURNING id`,
            [
              apotekId,
              String(b['kode'] ?? `BRG${oldId}`).trim().toUpperCase(),
              b['barcode'] ? String(b['barcode']).trim() : null,
              String(b['nama'] ?? 'Barang').trim(),
              kategori,
              golongan,
              String(b['satuan'] ?? 'strip').trim(),
              Math.max(1, keInt(b['harga_jual'], 1)),
              Math.max(0, keInt(b['stok_minimum'], 0)),
              pemasokBaru,
              b['aktif'] === 0 || b['aktif'] === false ? false : true,
            ],
          );
          petaBarang.set(oldId, Number(ins.rows[0]!.id));
        }

        // 4. Batch Barang
        let jmlBatch = 0;
        for (const bt of tabel.batch_barang) {
          const barangBaru = petaBarang.get(keInt(bt['barang_id']));
          if (!barangBaru) continue;
          const stokBatch = Math.max(0, keInt(bt['stok'], 0));
          const insBt = await client.query<{ id: string }>(
            `INSERT INTO batch_barang (
               apotek_id, barang_id, nomor_batch, tanggal_kedaluwarsa, harga_beli, stok
             )
             VALUES ($1, $2, $3, $4::date, $5, $6)
             RETURNING id`,
            [
              apotekId,
              barangBaru,
              String(bt['nomor_batch'] ?? `B${jmlBatch + 1}`).trim(),
              String(bt['tanggal_kedaluwarsa'] ?? '2027-12-31').slice(0, 10),
              Math.max(0, keInt(bt['harga_beli'], 0)),
              stokBatch,
            ],
          );
          if (stokBatch > 0) {
            await client.query(
              `INSERT INTO mutasi_stok
                 (apotek_id, batch_id, barang_id, jenis, jumlah, waktu, sumber_tipe, sumber_id,
                  nomor_dokumen, keterangan, pengguna_id, sisa_batch_setelah)
               VALUES ($1, $2, $3, 'migrasi_saldo', $4, NOW(), 'impor', $5, 'IMPOR-LOKAL',
                       'Saldo awal hasil migrasi data lokal', $6, $7)`,
              [
                apotekId,
                Number(insBt.rows[0]!.id),
                barangBaru,
                stokBatch,
                Number(insBt.rows[0]!.id),
                pengguna.id,
                stokBatch,
              ],
            );
          }
          jmlBatch++;
        }

        // 5. Penjualan & Baris Penjualan
        const petaPenjualan = new Map<number, number>();
        for (const pj of tabel.penjualan) {
          const oldId = keInt(pj['id']);
          const total = Math.max(1, keInt(pj['total'], 1));
          const totalHpp = Math.max(0, keInt(pj['total_hpp'], 0));
          const cara = String(pj['cara_bayar'] ?? 'tunai');
          const caraValid = ['tunai', 'qris', 'transfer', 'debit'].includes(cara)
            ? cara
            : 'tunai';
          const uangDiterima =
            caraValid === 'tunai' ? Math.max(total, keInt(pj['uang_diterima'], total)) : null;
          const kembalian = caraValid === 'tunai' ? uangDiterima! - total : null;
          const refBayar =
            caraValid !== 'tunai'
              ? String(pj['referensi_pembayaran'] ?? `IMPOR-${oldId}`)
              : null;
          const ins = await client.query<{ id: string }>(
            `INSERT INTO penjualan (
               apotek_id, nomor, kunci_idempoten, hash_permintaan, waktu,
               kasir_id, cara_bayar, total, total_hpp, uang_diterima, kembalian,
               referensi_pembayaran, bank_edc
             )
             VALUES ($1, $2, $3::uuid, $4, $5::timestamptz, $6, $7, $8, $9, $10, $11, $12, $13)
             RETURNING id`,
            [
              apotekId,
              String(pj['nomor'] ?? `IMP-PJ-${oldId}`),
              keUuidValid(pj['kunci_idempoten'] ?? pj['uuid']),
              crypto.createHash('sha256').update(`impor:${oldId}`).digest('hex'),
              String(pj['waktu'] ?? new Date().toISOString()),
              pengguna.id,
              caraValid,
              total,
              totalHpp,
              uangDiterima,
              kembalian,
              refBayar,
              pj['bank_edc'] ? String(pj['bank_edc']) : null,
            ],
          );
          petaPenjualan.set(oldId, Number(ins.rows[0]!.id));
        }

        for (const bp of tabel.baris_penjualan) {
          const pjBaru = petaPenjualan.get(keInt(bp['penjualan_id']));
          const brgBaru = petaBarang.get(keInt(bp['barang_id']));
          if (!pjBaru || !brgBaru) continue;
          const jumlah = Math.max(1, keInt(bp['jumlah'], 1));
          const hargaSatuan = Math.max(1, keInt(bp['harga_satuan'], 1));
          await client.query(
            `INSERT INTO baris_penjualan (
               apotek_id, penjualan_id, barang_id, jumlah, harga_satuan, subtotal
             )
             VALUES ($1, $2, $3, $4, $5, $6)`,
            [apotekId, pjBaru, brgBaru, jumlah, hargaSatuan, jumlah * hargaSatuan],
          );
        }

        // 6. Jurnal & Baris Jurnal (mapping akun_kode -> akun.id di server)
        const akunRes = await client.query<{ id: string; kode: string }>(
          `SELECT id, kode FROM akun`,
        );
        const petaAkun = new Map<string, number>(
          akunRes.rows.map((r) => [r.kode, Number(r.id)]),
        );
        const jenisJurnalValid = new Set([
          'penjualan',
          'penerimaan',
          'pengurangan',
          'saldo_awal',
          'manual',
          'penyesuaian',
          'penutup',
        ]);
        const petaJurnal = new Map<number, number>();
        for (const j of tabel.jurnal) {
          const oldId = keInt(j['id']);
          const tanggal = String(j['tanggal'] ?? new Date().toISOString()).slice(0, 10);
          const periode = tanggal.slice(0, 7);
          const jenis = jenisJurnalValid.has(String(j['jenis']))
            ? String(j['jenis'])
            : 'manual';
          const ins = await client.query<{ id: string }>(
            `INSERT INTO jurnal (
               apotek_id, nomor, tanggal, periode, jenis, keterangan, dibuat_oleh
             )
             VALUES ($1, $2, $3::date, $4, $5, $6, $7)
             RETURNING id`,
            [
              apotekId,
              String(j['nomor'] ?? `IMP-JR-${oldId}`),
              tanggal,
              periode,
              jenis,
              String(j['keterangan'] ?? 'Impor data lokal'),
              pengguna.id,
            ],
          );
          petaJurnal.set(oldId, Number(ins.rows[0]!.id));
        }

        for (const bj of tabel.baris_jurnal) {
          const jBaru = petaJurnal.get(keInt(bj['jurnal_id']));
          const akunId = petaAkun.get(String(bj['akun_kode'] ?? ''));
          if (!jBaru || !akunId) continue;
          const debit = Math.max(0, keInt(bj['debit'], 0));
          const kredit = Math.max(0, keInt(bj['kredit'], 0));
          if ((debit === 0) === (kredit === 0)) continue;
          await client.query(
            `INSERT INTO baris_jurnal (apotek_id, jurnal_id, akun_id, debit, kredit)
             VALUES ($1, $2, $3, $4, $5)`,
            [apotekId, jBaru, akunId, debit, kredit],
          );
        }

        // 7. Resep Terverifikasi (opsional)
        let jmlResep = 0;
        for (const r of tabel.resep_terverifikasi) {
          const obatRaw = r['daftar_obat_json'] ?? r['daftar_obat'] ?? '[]';
          const obatJson = typeof obatRaw === 'string' ? obatRaw : JSON.stringify(obatRaw);
          await client.query(
            `INSERT INTO resep_terverifikasi (
               apotek_id, nomor_resep, nama_pasien, nama_dokter, daftar_obat,
               tingkat_risiko, catatan_apoteker, status, diverifikasi_oleh
             )
             VALUES ($1, $2, $3, $4, $5::jsonb, $6, $7, $8, $9)`,
            [
              apotekId,
              String(r['nomor_resep'] ?? `IMP-RSP-${jmlResep + 1}`),
              String(r['nama_pasien'] ?? 'Pasien'),
              r['nama_dokter'] ? String(r['nama_dokter']) : null,
              obatJson,
              String(r['tingkat_risiko'] ?? 'aman'),
              r['catatan_apoteker'] ? String(r['catatan_apoteker']) : null,
              ['siap_tebus', 'ditebus', 'ditolak'].includes(String(r['status']))
                ? String(r['status'])
                : 'siap_tebus',
              pengguna.id,
            ],
          );
          jmlResep++;
        }

        const hasil = {
          pemasok: petaPemasok.size,
          barang: petaBarang.size,
          batch_barang: jmlBatch,
          penjualan: petaPenjualan.size,
          jurnal: petaJurnal.size,
          resep_terverifikasi: jmlResep,
        };

        await catatAudit(client, {
          apotekId,
          penggunaId: pengguna.id,
          aksi: 'impor.data_lokal',
          entitas: 'apotek',
          entitasId: String(apotekId),
          hasil: 'berhasil',
          detail: hasil,
        });

        return hasil;
      });

      return reply.status(201).send({
        data: {
          status: 'berhasil',
          ringkasan,
        },
      });
    },
  );
}
