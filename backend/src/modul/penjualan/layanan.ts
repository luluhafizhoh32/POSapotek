import { z } from 'zod';
import { withApotek } from '../../db/withApotek.js';
import { catatAudit, catatAuditGagal } from '../../lib/audit.js';
import type { KonteksPengguna } from '../../lib/authMiddleware.js';
import { GalatAplikasi } from '../../lib/galat.js';
import { hitungHashPermintaan } from '../../lib/idempotensi.js';
import { Jam } from '../../lib/jam.js';
import { buatNomorDokumen } from '../../lib/nomor.js';
import { hitungPpn } from '../../lib/pajak.js';
import { ambilTarifAktifDiClient } from '../pajak/layanan.js';
import { keUangBulat } from '../../lib/uang.js';
import { skemaJumlah, skemaPaginasi, skemaTanggal, skemaUang } from '../../lib/validasi.js';
import { ambilPetaAkun, buatJurnalDiClient } from '../akuntansi/layanan.js';

export const penjualanHooksUji = {
  setelahKurangiStok: null as null | (() => void),
};

export const skemaPratinjauPenjualan = z
  .object({
    baris: z
      .array(
        z
          .object({
            barang_id: z.number().int().positive(),
            jumlah: skemaJumlah,
            batch_dipilih_id: z.number().int().positive().nullable().optional(),
            alasan_bukan_fefo: z.string().trim().max(250).nullable().optional(),
          })
          .strict(),
      )
      .min(1)
      .max(100),
    versi_alokasi: z.string().trim().max(500).nullable().optional(),
  })
  .strict();

export const skemaSimpanPenjualan = z
  .object({
    baris: z
      .array(
        z
          .object({
            barang_id: z.number().int().positive(),
            jumlah: skemaJumlah,
            batch_dipilih_id: z.number().int().positive().nullable().optional(),
            alasan_bukan_fefo: z.string().trim().max(250).nullable().optional(),
          })
          .strict(),
      )
      .min(1)
      .max(100),
    versi_alokasi: z.string().trim().max(500).nullable().optional(),
    cara_bayar: z.enum(['tunai', 'qris', 'debit', 'transfer', 'ewallet']),
    uang_diterima: skemaUang.nullable().optional(),
    pembayaran_nontunai_id: z.string().uuid().nullable().optional(),
    konfirmasi_nontunai: z.boolean().optional(),
    referensi_pembayaran: z.string().trim().max(120).nullable().optional(),
    bank_edc: z.string().trim().max(80).nullable().optional(),
    waktu_perangkat: z.string().trim().optional().nullable(),
    resep_terverifikasi_id: z.number().int().positive().nullable().optional(),
  })
  .strict();

export const skemaDaftarPenjualan = skemaPaginasi.extend({
  tanggal_dari: skemaTanggal.optional(),
  tanggal_sampai: skemaTanggal.optional(),
  kasir_id: z.coerce.number().int().positive().optional(),
  cara_bayar: z.enum(['tunai', 'qris', 'debit', 'transfer', 'ewallet']).optional(),
});

function pastikanBarangTidakGanda(baris: Array<{ barang_id: number }>) {
  const seen = new Set<number>();
  for (const b of baris) {
    if (seen.has(b.barang_id)) {
      throw new GalatAplikasi('VALIDASI_GAGAL', {
        baris: [`barang_id ${b.barang_id} tidak boleh ganda.`],
      });
    }
    seen.add(b.barang_id);
  }
}

export async function pratinjauFefoLayanan(
  apotekId: number,
  input: z.infer<typeof skemaPratinjauPenjualan>,
) {
  pastikanBarangTidakGanda(input.baris);
  const hariIni = Jam.hariIniWib();

  return withApotek(apotekId, async (client) => {
    const tglKiniMs = new Date(`${hariIni}T00:00:00Z`).getTime();
    const items = [];
    const fragmenVersi: string[] = [];
    let semuaCukup = true;

    const barisTerurut = [...input.baris].sort((a, b) => a.barang_id - b.barang_id);
    for (const it of barisTerurut) {
      const brgRes = await client.query<{
        id: string;
        kode: string;
        nama: string;
        satuan: string;
        lokasi_rak: string | null;
      }>(`SELECT id, kode, nama, satuan, lokasi_rak FROM barang WHERE id = $1`, [it.barang_id]);
      const brg = brgRes.rows[0];
      if (!brg) continue;

      const btRes = await client.query<{
        id: string;
        nomor_batch: string;
        tanggal_kedaluwarsa: Date | string;
        stok: number;
      }>(
        `SELECT id, nomor_batch, tanggal_kedaluwarsa, stok
         FROM batch_barang
         WHERE barang_id = $1 AND stok > 0
         ORDER BY tanggal_kedaluwarsa ASC, id ASC`,
        [it.barang_id],
      );

      let sisa = it.jumlah;
      const pengambilan = [];
      let adaAktif = false;
      let adaKedaluwarsa = false;

      for (const b of btRes.rows) {
        const edIso = Jam.keTanggalWib(b.tanggal_kedaluwarsa);
        if (edIso <= hariIni) {
          adaKedaluwarsa = true;
          continue;
        }
        adaAktif = true;
        if (sisa > 0) {
          const ambil = Math.min(sisa, b.stok);
          const edMs = new Date(`${edIso}T00:00:00Z`).getTime();
          const sisaHari = Math.round((edMs - tglKiniMs) / 86_400_000);
          pengambilan.push({
            batch_id: Number(b.id),
            nomor_batch: b.nomor_batch,
            tanggal_kedaluwarsa: edIso,
            sisa_hari: sisaHari,
            jumlah: ambil,
            lokasi_rak: brg.lokasi_rak,
          });
          sisa -= ambil;
        }
      }

      let statusItem = 'cukup';
      if (sisa > 0) {
        semuaCukup = false;
        statusItem = !adaAktif && adaKedaluwarsa ? 'semua_batch_kedaluwarsa' : 'stok_tidak_cukup';
      }

      const bagian = pengambilan.map((p) => `${p.batch_id}=${p.jumlah}`).join('+');
      fragmenVersi.push(`${it.barang_id}:${bagian}`);

      items.push({
        barang_id: Number(brg.id),
        kode: brg.kode,
        nama_barang: brg.nama,
        satuan: brg.satuan,
        lokasi_rak: brg.lokasi_rak,
        jumlah_diminta: it.jumlah,
        status: statusItem,
        pengambilan,
        semua_batch_tersedia: btRes.rows.map((b) => {
          const edIso = Jam.keTanggalWib(b.tanggal_kedaluwarsa);
          return {
            batch_id: Number(b.id),
            nomor_batch: b.nomor_batch,
            tanggal_kedaluwarsa: edIso,
            stok: b.stok,
            kedaluwarsa: edIso <= hariIni,
          };
        }),
      });
    }

    return {
      versi_alokasi: `fefo-${fragmenVersi.join('|')}`,
      semua_cukup: semuaCukup,
      item: items,
    };
  });
}

export async function pratinjauPenjualanLayanan(
  apotekId: number,
  input: z.infer<typeof skemaPratinjauPenjualan>,
) {
  pastikanBarangTidakGanda(input.baris);
  const hariIni = Jam.hariIniWib();

  return withApotek(apotekId, async (client) => {
    const hasilBaris: Array<{
      barang_id: number;
      kode: string;
      nama: string;
      satuan: string;
      jumlah: number;
      harga_satuan: number;
      subtotal: number;
      status: 'ok' | 'stok_tidak_cukup' | 'semua_batch_kedaluwarsa' | 'barang_nonaktif';
      stok_tersedia: number;
    }> = [];

    let total = 0;
    let dapatDisimpan = true;

    for (const item of input.baris) {
      const brgRes = await client.query<{
        id: string;
        kode: string;
        nama: string;
        satuan: string;
        harga_jual: string;
        aktif: boolean;
      }>(`SELECT id, kode, nama, satuan, harga_jual, aktif FROM barang WHERE id = $1`, [
        item.barang_id,
      ]);
      const brg = brgRes.rows[0];
      if (!brg) {
        throw new GalatAplikasi('TIDAK_DITEMUKAN', { barang_id: item.barang_id });
      }

      const stokRes = await client.query<{ tersedia: string; kedaluwarsa: string }>(
        `SELECT
           COALESCE(SUM(stok) FILTER (WHERE tanggal_kedaluwarsa > $2::date), 0) AS tersedia,
           COALESCE(SUM(stok) FILTER (WHERE tanggal_kedaluwarsa <= $2::date), 0) AS kedaluwarsa
         FROM batch_barang
         WHERE barang_id = $1`,
        [item.barang_id, hariIni],
      );
      const stokTersedia = Number(stokRes.rows[0]?.tersedia ?? 0);
      const stokKedaluwarsa = Number(stokRes.rows[0]?.kedaluwarsa ?? 0);
      const hargaSatuan = keUangBulat(brg.harga_jual);
      const subtotal = item.jumlah * hargaSatuan;

      let status: 'ok' | 'stok_tidak_cukup' | 'semua_batch_kedaluwarsa' | 'barang_nonaktif' = 'ok';
      if (!brg.aktif) {
        status = 'barang_nonaktif';
      } else if (stokTersedia === 0 && stokKedaluwarsa > 0) {
        status = 'semua_batch_kedaluwarsa';
      } else if (stokTersedia < item.jumlah) {
        status = 'stok_tidak_cukup';
      }

      if (status === 'ok') {
        total += subtotal;
      } else {
        dapatDisimpan = false;
      }

      hasilBaris.push({
        barang_id: item.barang_id,
        kode: brg.kode,
        nama: brg.nama,
        satuan: brg.satuan,
        jumlah: item.jumlah,
        harga_satuan: hargaSatuan,
        subtotal,
        status,
        stok_tersedia: stokTersedia,
      });
    }

    return {
      baris: hasilBaris,
      total,
      dapat_disimpan: dapatDisimpan,
    };
  });
}

async function formatPenjualanLengkap(
  client: import('pg').PoolClient,
  penjualanId: number,
  sertakanHpp: boolean,
) {
  const pRes = await client.query<{
    id: string;
    nomor: string;
    waktu: Date;
    kasir_id: string;
    kasir_nama: string;
    cara_bayar: 'tunai' | 'qris' | 'transfer';
    total: string;
    total_hpp: string;
    dpp_nilai_lain: string;
    ppn_nominal: string;
    status_pkp_saat_transaksi: boolean;
    uang_diterima: string | null;
    kembalian: string | null;
    referensi_pembayaran: string | null;
    bank_edc: string | null;
  }>(
    `SELECT p.id, p.nomor, p.waktu, p.kasir_id, u.nama_lengkap AS kasir_nama,
            p.cara_bayar, p.total, p.total_hpp,
            COALESCE(p.dpp_nilai_lain, 0) AS dpp_nilai_lain,
            COALESCE(p.ppn_nominal, 0) AS ppn_nominal,
            COALESCE(p.status_pkp_saat_transaksi, FALSE) AS status_pkp_saat_transaksi,
            p.uang_diterima, p.kembalian,
            p.referensi_pembayaran, p.bank_edc
     FROM penjualan p
     JOIN pengguna u ON u.id = p.kasir_id
     WHERE p.id = $1`,
    [penjualanId],
  );
  const p = pRes.rows[0];
  if (!p) throw new GalatAplikasi('TIDAK_DITEMUKAN');

  const barisRes = await client.query<{
    id: string;
    barang_id: string;
    kode: string;
    nama: string;
    satuan: string;
    jumlah: number;
    harga_satuan: string;
    subtotal: string;
  }>(
    `SELECT bp.id, bp.barang_id, b.kode, b.nama, b.satuan, bp.jumlah, bp.harga_satuan, bp.subtotal
     FROM baris_penjualan bp
     JOIN barang b ON b.id = bp.barang_id
     WHERE bp.penjualan_id = $1
     ORDER BY bp.id ASC`,
    [penjualanId],
  );

  const baris = [];
  for (const b of barisRes.rows) {
    const pengRes = await client.query<{
      batch_id: string;
      nomor_batch: string;
      tanggal_kedaluwarsa: Date | string;
      jumlah: number;
      harga_beli_satuan: string;
    }>(
      `SELECT pb.batch_id, bb.nomor_batch, bb.tanggal_kedaluwarsa, pb.jumlah, pb.harga_beli_satuan
       FROM pengambilan_batch pb
       JOIN batch_barang bb ON bb.id = pb.batch_id
       WHERE pb.baris_penjualan_id = $1
       ORDER BY pb.id ASC`,
      [b.id],
    );

    baris.push({
      barang_id: Number(b.barang_id),
      kode: b.kode,
      nama: b.nama,
      satuan: b.satuan,
      jumlah: b.jumlah,
      harga_satuan: keUangBulat(b.harga_satuan),
      subtotal: keUangBulat(b.subtotal),
      pengambilan: pengRes.rows.map((pgRow) => ({
        batch_id: Number(pgRow.batch_id),
        nomor_batch: pgRow.nomor_batch,
        tanggal_kedaluwarsa: Jam.keTanggalWib(pgRow.tanggal_kedaluwarsa),
        jumlah: pgRow.jumlah,
        ...(sertakanHpp ? { harga_beli: keUangBulat(pgRow.harga_beli_satuan) } : {}),
      })),
    });
  }

  return {
    id: Number(p.id),
    nomor: p.nomor,
    waktu: Jam.keIsoWib(p.waktu),
    kasir: {
      id: Number(p.kasir_id),
      nama_lengkap: p.kasir_nama,
    },
    cara_bayar: p.cara_bayar,
    total: keUangBulat(p.total),
    subtotal_harga_jual: keUangBulat(p.total) - keUangBulat(p.ppn_nominal),
    dpp_nilai_lain: keUangBulat(p.dpp_nilai_lain),
    ppn_nominal: keUangBulat(p.ppn_nominal),
    status_pkp_saat_transaksi: Boolean(p.status_pkp_saat_transaksi),
    ...(sertakanHpp ? { total_hpp: keUangBulat(p.total_hpp) } : {}),
    uang_diterima: p.uang_diterima !== null ? keUangBulat(p.uang_diterima) : null,
    kembalian: p.kembalian !== null ? keUangBulat(p.kembalian) : null,
    referensi_pembayaran: p.referensi_pembayaran,
    bank_edc: p.bank_edc,
    baris,
  };
}

export async function simpanPenjualanLayanan(
  pengguna: KonteksPengguna,
  kunciIdempoten: string,
  input: z.infer<typeof skemaSimpanPenjualan>,
) {
  pastikanBarangTidakGanda(input.baris);

  if (input.cara_bayar === 'tunai') {
    if (input.uang_diterima === null || input.uang_diterima === undefined || input.pembayaran_nontunai_id) {
      throw new GalatAplikasi('VALIDASI_GAGAL', {
        uang_diterima: ['Pembayaran tunai wajib mengisi uang_diterima dan tanpa pembayaran_nontunai_id.'],
      });
    }
  } else {
    if (input.uang_diterima !== null && input.uang_diterima !== undefined) {
      throw new GalatAplikasi('VALIDASI_GAGAL', {
        uang_diterima: ['Pembayaran nontunai tidak mengisi uang_diterima.'],
      });
    }
    const pakaiManual = input.konfirmasi_nontunai === true;
    if (!input.pembayaran_nontunai_id && !pakaiManual) {
      throw new GalatAplikasi('VALIDASI_GAGAL', {
        pembayaran_nontunai_id: ['Pembayaran nontunai wajib mengisi pembayaran_nontunai_id atau konfirmasi_nontunai.'],
      });
    }
    if (pakaiManual && input.cara_bayar === 'debit') {
      if (!input.bank_edc || !input.referensi_pembayaran) {
        throw new GalatAplikasi('VALIDASI_GAGAL', {
          referensi_pembayaran: ['Pembayaran Debit EDC wajib mengisi nama bank dan nomor referensi/approval.'],
        });
      }
    }
    if (pakaiManual && input.cara_bayar === 'transfer') {
      if (!input.referensi_pembayaran) {
        throw new GalatAplikasi('VALIDASI_GAGAL', {
          referensi_pembayaran: ['Pembayaran Transfer wajib mengisi nama pengirim atau nomor referensi.'],
        });
      }
    }
  }

  const hashPermintaan = hitungHashPermintaan(input as unknown as Record<string, unknown>);
  const sekarang = Jam.sekarang();
  const hariIni = Jam.hariIniWib();
  const sertakanHpp = pengguna.peran === 'apa' || pengguna.peran === 'pemilik';

  try {
    return await withApotek(pengguna.apotekId, async (client) => {
      // 1. Cek kunci idempoten
      const cekIdemp = await client.query<{ id: string; hash_permintaan: string }>(
        `SELECT id, hash_permintaan FROM penjualan WHERE kunci_idempoten = $1`,
        [kunciIdempoten],
      );
      if (cekIdemp.rows[0]) {
        if (cekIdemp.rows[0].hash_permintaan !== hashPermintaan) {
          throw new GalatAplikasi('KUNCI_IDEMPOTEN_BENTROK');
        }
        const data = await formatPenjualanLengkap(client, Number(cekIdemp.rows[0].id), sertakanHpp);
        return { replay: true, data };
      }

      // 2-4. Muat barang & kunci batch FEFO berurutan berdasarkan barang_id (hindari deadlock)
      const barisTerurut = [...input.baris].sort((a, b) => a.barang_id - b.barang_id);
      const barisDitolak: Array<{ barang_id: number; status: string; stok_tersedia: number }> = [];

      interface RencanaBaris {
        barangId: number;
        namaBarang: string;
        jumlah: number;
        hargaSatuan: number;
        subtotal: number;
        pengambilan: Array<{
          batchId: number;
          nomorBatch: string;
          jumlah: number;
          hargaBeli: number;
          bukanFefo: boolean;
          alasanBukanFefo: string | null;
          batchDilewatiId: number | null;
        }>;
      }
      const rencana: RencanaBaris[] = [];
      const fragmenVersi: string[] = [];
      let adaOverride = false;

      let butuhResep = false;
      for (const item of barisTerurut) {
        const brgRes = await client.query<{
          id: string;
          nama: string;
          harga_jual: string;
          aktif: boolean;
          golongan: string;
        }>(`SELECT id, nama, harga_jual, aktif, golongan FROM barang WHERE id = $1`, [item.barang_id]);
        const brg = brgRes.rows[0];
        if (!brg) {
          throw new GalatAplikasi('TIDAK_DITEMUKAN', { barang_id: item.barang_id });
        }
        if (
          brg.golongan === 'keras' ||
          brg.golongan === 'narkotika' ||
          brg.golongan === 'psikotropika' ||
          brg.golongan === 'prekursor'
        ) {
          butuhResep = true;
        }

        if (!brg.aktif) {
          barisDitolak.push({
            barang_id: item.barang_id,
            status: 'barang_nonaktif',
            stok_tersedia: 0,
          });
          continue;
        }

        const batchRes = await client.query<{
          id: string;
          nomor_batch: string;
          tanggal_kedaluwarsa: Date | string;
          stok: number;
          harga_beli: string;
        }>(
          `SELECT id, nomor_batch, tanggal_kedaluwarsa, stok, harga_beli
           FROM batch_barang
           WHERE barang_id = $1 AND stok > 0 AND tanggal_kedaluwarsa > $2::date
           ORDER BY tanggal_kedaluwarsa ASC, id ASC
           FOR UPDATE`,
          [item.barang_id, hariIni],
        );

        let stokTersedia = 0;
        let sisa = item.jumlah;
        const pengambilan: RencanaBaris['pengambilan'] = [];

        const batchPertamaId = batchRes.rows.length > 0 ? Number(batchRes.rows[0]!.id) : null;
        if (item.batch_dipilih_id && item.batch_dipilih_id !== batchPertamaId) {
          adaOverride = true;
          const cekPilih = await client.query<{
            id: string;
            nomor_batch: string;
            tanggal_kedaluwarsa: Date | string;
            stok: number;
            harga_beli: string;
          }>(
            `SELECT id, nomor_batch, tanggal_kedaluwarsa, stok, harga_beli
             FROM batch_barang WHERE id = $1 AND barang_id = $2 FOR UPDATE`,
            [item.batch_dipilih_id, item.barang_id],
          );
          const btPilih = cekPilih.rows[0];
          if (!btPilih) {
            throw new GalatAplikasi('BATCH_OBAT_LAIN');
          }
          const edPilih = Jam.keTanggalWib(btPilih.tanggal_kedaluwarsa);
          if (edPilih <= hariIni) {
            throw new GalatAplikasi('BATCH_KEDALUWARSA');
          }
          if (!item.alasan_bukan_fefo || item.alasan_bukan_fefo.trim().length === 0) {
            throw new GalatAplikasi('ALASAN_OVERRIDE_WAJIB');
          }
          if (btPilih.stok < item.jumlah) {
            barisDitolak.push({
              barang_id: item.barang_id,
              status: 'stok_tidak_cukup',
              stok_tersedia: btPilih.stok,
            });
            continue;
          }
          pengambilan.push({
            batchId: Number(btPilih.id),
            nomorBatch: btPilih.nomor_batch,
            jumlah: item.jumlah,
            hargaBeli: keUangBulat(btPilih.harga_beli),
            bukanFefo: true,
            alasanBukanFefo: item.alasan_bukan_fefo.trim(),
            batchDilewatiId: batchPertamaId,
          });
          sisa = 0;
          stokTersedia = btPilih.stok;
        } else {
          for (const batch of batchRes.rows) {
            stokTersedia += batch.stok;
            if (sisa > 0) {
              const ambil = Math.min(sisa, batch.stok);
              pengambilan.push({
                batchId: Number(batch.id),
                nomorBatch: batch.nomor_batch,
                jumlah: ambil,
                hargaBeli: keUangBulat(batch.harga_beli),
                bukanFefo: false,
                alasanBukanFefo: null,
                batchDilewatiId: null,
              });
              sisa -= ambil;
            }
          }
        }

        if (sisa > 0) {
          let status = 'stok_tidak_cukup';
          if (stokTersedia === 0) {
            const expRes = await client.query<{ cnt: string }>(
              `SELECT count(*) AS cnt FROM batch_barang
               WHERE barang_id = $1 AND stok > 0 AND tanggal_kedaluwarsa <= $2::date`,
              [item.barang_id, hariIni],
            );
            if (Number(expRes.rows[0]?.cnt ?? 0) > 0) {
              status = 'semua_batch_kedaluwarsa';
            }
          }
          barisDitolak.push({
            barang_id: item.barang_id,
            status,
            stok_tersedia: stokTersedia,
          });
          continue;
        }

        const hargaSatuan = keUangBulat(brg.harga_jual);
        const bagian = pengambilan.map((p) => `${p.batchId}=${p.jumlah}`).join('+');
        fragmenVersi.push(`${item.barang_id}:${bagian}`);
        rencana.push({
          barangId: item.barang_id,
          namaBarang: brg.nama,
          jumlah: item.jumlah,
          hargaSatuan,
          subtotal: item.jumlah * hargaSatuan,
          pengambilan,
        });
      }

      if (barisDitolak.length > 0) {
        throw new GalatAplikasi('BARIS_DITOLAK', { baris: barisDitolak });
      }

      let resepTerverifikasiData: {
        id: number;
        nomor_resep: string;
        tanggal_resep: string;
        nama_dokter: string;
        nama_pasien: string;
        catatan_klinis: string | null;
      } | null = null;

      if (butuhResep || input.resep_terverifikasi_id) {
        if (!input.resep_terverifikasi_id) {
          throw new GalatAplikasi('RESEP_BELUM_DIVERIFIKASI');
        }
        const rRes = await client.query<{
          id: string;
          nomor_resep: string;
          tanggal_resep: Date | string | null;
          nama_dokter: string | null;
          nama_pasien: string;
          daftar_obat: Array<{ barang_id?: number | null; nama?: string; jumlah?: string | number }>;
          catatan_klinis: string | null;
          status: string;
          penjualan_id: string | null;
        }>(
          `SELECT id, nomor_resep, tanggal_resep, nama_dokter, nama_pasien,
                  daftar_obat, catatan_klinis, status, penjualan_id
           FROM resep_terverifikasi
           WHERE id = $1
           FOR UPDATE`,
          [input.resep_terverifikasi_id],
        );
        const rRow = rRes.rows[0];
        if (!rRow || rRow.status !== 'siap_ditebus' || rRow.penjualan_id !== null) {
          throw new GalatAplikasi('RESEP_BELUM_DIVERIFIKASI');
        }

        if (butuhResep) {
          const daftarObatResep = Array.isArray(rRow.daftar_obat) ? rRow.daftar_obat : [];
          for (const r of rencana) {
            const brgGolRes = await client.query<{ golongan: string }>(
              `SELECT golongan FROM barang WHERE id = $1`,
              [r.barangId],
            );
            const gol = brgGolRes.rows[0]?.golongan ?? 'bebas';
            if (
              gol !== 'keras' &&
              gol !== 'narkotika' &&
              gol !== 'psikotropika' &&
              gol !== 'prekursor'
            ) {
              continue;
            }
            const cocok = daftarObatResep.find((o) => {
              if (o.barang_id && Number(o.barang_id) === r.barangId) return true;
              const namaResep = String(o.nama ?? '').trim().toLowerCase();
              const namaBrg = r.namaBarang.trim().toLowerCase();
              return namaResep.length > 0 && (namaBrg.includes(namaResep) || namaResep.includes(namaBrg));
            });
            if (!cocok) {
              throw new GalatAplikasi('RESEP_BELUM_DIVERIFIKASI');
            }
            const mQty = String(cocok.jumlah ?? '1').match(/\d+/);
            const maksQty = mQty ? Number(mQty[0]) : 1;
            if (r.jumlah > maksQty) {
              throw new GalatAplikasi('RESEP_BELUM_DIVERIFIKASI');
            }
          }
        }

        resepTerverifikasiData = {
          id: Number(rRow.id),
          nomor_resep: rRow.nomor_resep,
          tanggal_resep: rRow.tanggal_resep ? Jam.keTanggalWib(rRow.tanggal_resep) : hariIni,
          nama_dokter: rRow.nama_dokter ?? '-',
          nama_pasien: rRow.nama_pasien,
          catatan_klinis: rRow.catatan_klinis,
        };
      }

      const versiSekarang = `fefo-${fragmenVersi.join('|')}`;
      if (input.versi_alokasi && !adaOverride && input.versi_alokasi !== versiSekarang) {
        throw new GalatAplikasi('ALOKASI_BERUBAH', {
          versi_alokasi: versiSekarang,
          item: rencana.map((r) => ({
            barang_id: r.barangId,
            nama_barang: r.namaBarang,
            pengambilan: r.pengambilan.map((p) => ({
              batch_id: p.batchId,
              nomor_batch: p.nomorBatch,
              jumlah: p.jumlah,
            })),
          })),
        });
      }

      // Kembalikan urutan asli sesuai input
      const petaRencana = new Map(rencana.map((r) => [r.barangId, r]));
      const rencanaSesuaiInput = input.baris.map((b) => petaRencana.get(b.barang_id)!);

      // 5. Hitung total & HPP
      let total = 0;
      let totalHpp = 0;
      let subtotalItems = 0;
      for (const r of rencanaSesuaiInput) {
        subtotalItems += r.subtotal;
        for (const p of r.pengambilan) {
          totalHpp += p.jumlah * p.hargaBeli;
        }
      }

      // Hitung PPN berdasarkan status PKP apotek & tarif aktif dari tabel `tarif_pajak` pada tanggal transaksi
      const pajakRes = await client.query<{
        status_pkp: boolean;
        harga_termasuk_ppn: boolean;
      }>(
        `SELECT status_pkp, harga_termasuk_ppn
         FROM pengaturan_apotek WHERE apotek_id = $1`,
        [pengguna.apotekId],
      );
      const pajakCfg = pajakRes.rows[0];
      const tarifPpnAktif = await ambilTarifAktifDiClient(client, 'ppn', hariIni);
      const rincianPpn = hitungPpn({
        nominal: subtotalItems,
        statusPkp: Boolean(pajakCfg?.status_pkp),
        hargaTermasukPpn: pajakCfg?.harga_termasuk_ppn !== false,
        tarifPpnPersen: tarifPpnAktif.tarif_persen,
        dppPembilang: tarifPpnAktif.dpp_pembilang ?? 1,
        dppPenyebut: tarifPpnAktif.dpp_penyebut ?? 1,
      });
      total = rincianPpn.total_dibayar;

      // 6. Validasi pembayaran
      let uangDiterima: number | null = null;
      let kembalian: number | null = null;
      let pembayaranId: string | null = null;

      if (input.cara_bayar === 'tunai') {
        uangDiterima = input.uang_diterima!;
        if (uangDiterima < total) {
          throw new GalatAplikasi('UANG_KURANG', { kekurangan: total - uangDiterima });
        }
        kembalian = uangDiterima - total;
      } else if (input.pembayaran_nontunai_id) {
        pembayaranId = input.pembayaran_nontunai_id;
        const payRes = await client.query<{
          id: string;
          cara: string;
          jumlah: string;
          status: string;
        }>(
          `SELECT id, cara, jumlah, status FROM pembayaran_nontunai WHERE id = $1 FOR UPDATE`,
          [pembayaranId],
        );
        const pay = payRes.rows[0];
        if (!pay) {
          throw new GalatAplikasi('TIDAK_DITEMUKAN', { pembayaran_nontunai_id: pembayaranId });
        }
        if (pay.cara !== input.cara_bayar || keUangBulat(pay.jumlah) !== total) {
          throw new GalatAplikasi('PEMBAYARAN_TIDAK_SESUAI');
        }
        if (pay.status !== 'dibayar') {
          throw new GalatAplikasi('PEMBAYARAN_BELUM_DIBAYAR');
        }
        const cekDipakai = await client.query(
          `SELECT 1 FROM penjualan WHERE pembayaran_nontunai_id = $1`,
          [pembayaranId],
        );
        if (cekDipakai.rowCount && cekDipakai.rowCount > 0) {
          throw new GalatAplikasi('PEMBAYARAN_SUDAH_DIPAKAI');
        }
      }

      // 7. Insert penjualan, baris, pengambilan, kurangi stok, mutasi_stok
      const nomor = await buatNomorDokumen(client, pengguna.apotekId, 'PJ', hariIni);
      const waktuIso = sekarang.toISO()!;
      const waktuPerangkatIso = input.waktu_perangkat ?? null;

      const penRes = await client.query<{ id: string }>(
        `INSERT INTO penjualan
          (apotek_id, nomor, kunci_idempoten, hash_permintaan, waktu, waktu_perangkat,
           kasir_id, cara_bayar, total, total_hpp, dpp_nilai_lain, ppn_nominal, status_pkp_saat_transaksi,
           tarif_ppn_persen, dpp_pembilang, dpp_penyebut, dasar_hukum_ppn,
           uang_diterima, kembalian, pembayaran_nontunai_id,
           referensi_pembayaran, bank_edc)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16, $17, $18, $19, $20, $21, $22)
         RETURNING id`,
        [
          pengguna.apotekId,
          nomor,
          kunciIdempoten,
          hashPermintaan,
          waktuIso,
          waktuPerangkatIso,
          pengguna.id,
          input.cara_bayar,
          total,
          totalHpp,
          rincianPpn.dpp_nilai_lain,
          rincianPpn.ppn,
          rincianPpn.status_pkp,
          rincianPpn.tarif_ppn_persen,
          rincianPpn.dpp_pembilang,
          rincianPpn.dpp_penyebut,
          tarifPpnAktif.dasar_hukum,
          uangDiterima,
          kembalian,
          pembayaranId,
          input.referensi_pembayaran ?? null,
          input.bank_edc ?? null,
        ],
      );
      const penjualanId = Number(penRes.rows[0]!.id);

      if (resepTerverifikasiData) {
        await client.query(
          `INSERT INTO resep_penjualan
             (apotek_id, penjualan_id, nomor_resep, tanggal_resep, nama_dokter, nama_pasien, catatan)
           VALUES ($1, $2, $3, $4, $5, $6, $7)`,
          [
            pengguna.apotekId,
            penjualanId,
            resepTerverifikasiData.nomor_resep,
            resepTerverifikasiData.tanggal_resep,
            resepTerverifikasiData.nama_dokter,
            resepTerverifikasiData.nama_pasien,
            resepTerverifikasiData.catatan_klinis,
          ],
        );
        await client.query(
          `UPDATE resep_terverifikasi
           SET status = 'ditebus', penjualan_id = $1, ditebus_pada = $2
           WHERE id = $3`,
          [penjualanId, waktuIso, resepTerverifikasiData.id],
        );
      }

      for (const r of rencanaSesuaiInput) {
        const bpRes = await client.query<{ id: string }>(
          `INSERT INTO baris_penjualan
            (apotek_id, penjualan_id, barang_id, jumlah, harga_satuan, subtotal)
           VALUES ($1, $2, $3, $4, $5, $6)
           RETURNING id`,
          [pengguna.apotekId, penjualanId, r.barangId, r.jumlah, r.hargaSatuan, r.subtotal],
        );
        const barisId = Number(bpRes.rows[0]!.id);

        for (const p of r.pengambilan) {
          await client.query(
            `INSERT INTO pengambilan_batch
              (apotek_id, baris_penjualan_id, batch_id, jumlah, harga_beli_satuan, bukan_fefo, alasan_bukan_fefo)
             VALUES ($1, $2, $3, $4, $5, $6, $7)`,
            [
              pengguna.apotekId,
              barisId,
              p.batchId,
              p.jumlah,
              p.hargaBeli,
              p.bukanFefo,
              p.alasanBukanFefo,
            ],
          );

          const updBatch = await client.query<{ stok: number }>(
            `UPDATE batch_barang SET stok = stok - $1 WHERE id = $2 RETURNING stok`,
            [p.jumlah, p.batchId],
          );
          const sisaSetelah = Number(updBatch.rows[0]?.stok ?? 0);

          await client.query(
            `INSERT INTO mutasi_stok
              (apotek_id, batch_id, barang_id, jenis, jumlah, waktu, sumber_tipe, sumber_id,
               nomor_dokumen, keterangan, pengguna_id, sisa_batch_setelah, bukan_fefo, alasan_bukan_fefo)
             VALUES ($1, $2, $3, 'penjualan', $4, $5, 'penjualan', $6, $7, $8, $9, $10, $11, $12)`,
            [
              pengguna.apotekId,
              p.batchId,
              r.barangId,
              -p.jumlah,
              waktuIso,
              penjualanId,
              nomor,
              p.bukanFefo
                ? `Penjualan ${nomor} [Bukan FEFO: ${p.alasanBukanFefo}]`
                : `Penjualan ${nomor}`,
              pengguna.id,
              sisaSetelah,
              p.bukanFefo,
              p.alasanBukanFefo,
            ],
          );

          if (p.bukanFefo) {
            await catatAudit(client, {
              apotekId: pengguna.apotekId,
              penggunaId: pengguna.id,
              aksi: 'penjualan.override_fefo',
              entitas: 'penjualan',
              entitasId: penjualanId,
              hasil: 'berhasil',
              detail: {
                nomor,
                barang: r.namaBarang,
                batch_dipakai: p.nomorBatch,
                alasan: p.alasanBukanFefo,
              },
            });
            const apaRes = await client.query<{ id: string }>(
              `SELECT id FROM pengguna WHERE apotek_id = $1 AND peran = 'apa' AND aktif = true`,
              [pengguna.apotekId],
            );
            for (const apa of apaRes.rows) {
              await client.query(
                `INSERT INTO notifikasi
                  (apotek_id, penerima_id, jenis, judul, isi, tautan_tipe, tautan_id, dibuat_pada)
                 VALUES ($1, $2, 'override_fefo', 'Penyimpangan FEFO di Kasir', $3, 'penjualan', $4, $5)`,
                [
                  pengguna.apotekId,
                  apa.id,
                  `Penjualan ${nomor} (${r.namaBarang}) memakai batch ${p.nomorBatch} (bukan FEFO). Alasan: ${p.alasanBukanFefo}`,
                  String(penjualanId),
                  waktuIso,
                ],
              );
            }
            if (
              p.batchDilewatiId &&
              (p.alasanBukanFefo ?? '').toLowerCase().includes('tidak ditemukan')
            ) {
              await client.query(
                `UPDATE batch_barang SET perlu_cek_opname = true WHERE id = $1`,
                [p.batchDilewatiId],
              );
            }
          }
        }
      }

      if (process.env['NODE_ENV'] === 'test' && penjualanHooksUji.setelahKurangiStok) {
        penjualanHooksUji.setelahKurangiStok();
      }

      // 8. Jurnal otomatis penjualan (8.1 — memisahkan PPN Keluaran jika PKP)
      const petaAkun = await ambilPetaAkun(client);
      const kodeKasAtauBank = input.cara_bayar === 'tunai' ? '1110' : '1120';
      const pendapatanNeto = total - rincianPpn.ppn;
      const barisJurnal = [
        { akunId: petaAkun.get(kodeKasAtauBank)!.id, debit: total, kredit: 0 },
      ];
      if (pendapatanNeto > 0) {
        barisJurnal.push({ akunId: petaAkun.get('4110')!.id, debit: 0, kredit: pendapatanNeto });
      }
      if (rincianPpn.ppn > 0) {
        barisJurnal.push({ akunId: petaAkun.get('2130')!.id, debit: 0, kredit: rincianPpn.ppn });
      }
      if (totalHpp > 0) {
        barisJurnal.push(
          { akunId: petaAkun.get('5110')!.id, debit: totalHpp, kredit: 0 },
          { akunId: petaAkun.get('1140')!.id, debit: 0, kredit: totalHpp },
        );
      }
      await buatJurnalDiClient(client, {
        apotekId: pengguna.apotekId,
        tanggal: hariIni,
        jenis: 'penjualan',
        keterangan: `Penjualan ${nomor}`,
        sumberTipe: 'penjualan',
        sumberId: penjualanId,
        dibuatOleh: pengguna.id,
        baris: barisJurnal,
      });

      // 9. Audit berhasil
      await catatAudit(client, {
        apotekId: pengguna.apotekId,
        penggunaId: pengguna.id,
        aksi: 'penjualan.simpan',
        entitas: 'penjualan',
        entitasId: penjualanId,
        hasil: 'berhasil',
        detail: { nomor, total, cara_bayar: input.cara_bayar },
      });

      const data = await formatPenjualanLengkap(client, penjualanId, sertakanHpp);
      return { replay: false, data };
    });
  } catch (err) {
    // Tangani balapan kunci idempoten
    if (err instanceof GalatAplikasi && err.kode === 'DUPLIKAT') {
      const cek = await withApotek(pengguna.apotekId, async (client) => {
        const r = await client.query<{ id: string; hash_permintaan: string }>(
          `SELECT id, hash_permintaan FROM penjualan WHERE kunci_idempoten = $1`,
          [kunciIdempoten],
        );
        if (!r.rows[0]) return null;
        if (r.rows[0].hash_permintaan !== hashPermintaan) {
          throw new GalatAplikasi('KUNCI_IDEMPOTEN_BENTROK');
        }
        return formatPenjualanLengkap(client, Number(r.rows[0].id), sertakanHpp);
      });
      if (cek) return { replay: true, data: cek };
    }

    const kodeGalat = err instanceof GalatAplikasi ? err.kode : 'GALAT_INTERNAL';
    await catatAuditGagal({
      apotekId: pengguna.apotekId,
      penggunaId: pengguna.id,
      aksi: 'penjualan.simpan',
      entitas: 'penjualan',
      kodeGalat,
    });
    throw err;
  }
}

export async function daftarPenjualanLayanan(
  pengguna: KonteksPengguna,
  query: z.infer<typeof skemaDaftarPenjualan>,
) {
  const hariIni = Jam.hariIniWib();
  const dari = query.tanggal_dari ?? hariIni;
  const sampai = query.tanggal_sampai ?? hariIni;

  return withApotek(pengguna.apotekId, async (client) => {
    const kondisi: string[] = ['p.waktu >= $1', 'p.waktu <= $2'];
    const params: unknown[] = [`${dari}T00:00:00+07:00`, `${sampai}T23:59:59.999+07:00`];

    if (pengguna.peran === 'kasir') {
      params.push(pengguna.id);
      kondisi.push(`p.kasir_id = $${params.length}`);
    } else if (query.kasir_id) {
      params.push(query.kasir_id);
      kondisi.push(`p.kasir_id = $${params.length}`);
    }

    if (query.cara_bayar) {
      params.push(query.cara_bayar);
      kondisi.push(`p.cara_bayar = $${params.length}`);
    }

    const whereSql = kondisi.join(' AND ');
    const totalRes = await client.query<{ cnt: string }>(
      `SELECT count(*) AS cnt FROM penjualan p WHERE ${whereSql}`,
      params,
    );
    const total = Number(totalRes.rows[0]?.cnt ?? 0);

    const offset = (query.halaman - 1) * query.per_halaman;
    const rowsRes = await client.query<{
      id: string;
      nomor: string;
      waktu: Date;
      kasir_nama: string;
      cara_bayar: string;
      total: string;
      jumlah_baris: string;
    }>(
      `SELECT p.id, p.nomor, p.waktu, u.nama_lengkap AS kasir_nama, p.cara_bayar, p.total,
              count(bp.id) AS jumlah_baris
       FROM penjualan p
       JOIN pengguna u ON u.id = p.kasir_id
       LEFT JOIN baris_penjualan bp ON bp.penjualan_id = p.id
       WHERE ${whereSql}
       GROUP BY p.id, u.nama_lengkap
       ORDER BY p.waktu DESC, p.id DESC
       LIMIT $${params.length + 1} OFFSET $${params.length + 2}`,
      [...params, query.per_halaman, offset],
    );

    return {
      data: rowsRes.rows.map((r) => ({
        id: Number(r.id),
        nomor: r.nomor,
        waktu: Jam.keIsoWib(r.waktu),
        kasir_nama: r.kasir_nama,
        cara_bayar: r.cara_bayar,
        total: keUangBulat(r.total),
        jumlah_baris: Number(r.jumlah_baris),
      })),
      meta: {
        halaman: query.halaman,
        per_halaman: query.per_halaman,
        total,
      },
    };
  });
}

export async function ambilPenjualanLayanan(pengguna: KonteksPengguna, id: number) {
  const sertakanHpp = pengguna.peran === 'apa' || pengguna.peran === 'pemilik';

  return withApotek(pengguna.apotekId, async (client) => {
    const cek = await client.query<{ kasir_id: string }>(
      `SELECT kasir_id FROM penjualan WHERE id = $1`,
      [id],
    );
    const row = cek.rows[0];
    if (!row) throw new GalatAplikasi('TIDAK_DITEMUKAN');
    if (pengguna.peran === 'kasir' && Number(row.kasir_id) !== pengguna.id) {
      throw new GalatAplikasi('TIDAK_DITEMUKAN');
    }

    return formatPenjualanLengkap(client, id, sertakanHpp);
  });
}

export async function ambilStrukPenjualanLayanan(pengguna: KonteksPengguna, id: number) {
  return withApotek(pengguna.apotekId, async (client) => {
    const pRes = await client.query<{
      id: string;
      nomor: string;
      waktu: Date;
      kasir_id: string;
      kasir_nama: string;
      cara_bayar: string;
      total: string;
      dpp_nilai_lain: string;
      ppn_nominal: string;
      status_pkp_saat_transaksi: boolean;
      uang_diterima: string | null;
      kembalian: string | null;
      apotek_nama: string;
      apotek_alamat: string | null;
      apotek_telepon: string | null;
      kepala_struk: string;
      kaki_struk: string;
      status_pkp: boolean;
      npwp: string | null;
      nama_pkp: string | null;
      harga_termasuk_ppn: boolean;
      tarif_ppn_persen: number | string | null;
      dpp_pembilang: number | null;
      dpp_penyebut: number | null;
      dasar_hukum_ppn: string | null;
      nama_apj: string | null;
      nomor_sipa: string | null;
    }>(
      `SELECT p.id, p.nomor, p.waktu, p.kasir_id, u.nama_lengkap AS kasir_nama,
              p.cara_bayar, p.total,
              COALESCE(p.dpp_nilai_lain, 0) AS dpp_nilai_lain,
              COALESCE(p.ppn_nominal, 0) AS ppn_nominal,
              COALESCE(p.status_pkp_saat_transaksi, FALSE) AS status_pkp_saat_transaksi,
              p.uang_diterima, p.kembalian,
              a.nama AS apotek_nama, a.alamat AS apotek_alamat, a.telepon AS apotek_telepon,
              pa.kepala_struk, pa.kaki_struk,
              pa.status_pkp, pa.npwp, pa.nama_pkp, pa.harga_termasuk_ppn,
              COALESCE(p.tarif_ppn_persen, pa.tarif_ppn_persen) AS tarif_ppn_persen,
              COALESCE(p.dpp_pembilang, pa.dpp_pembilang) AS dpp_pembilang,
              COALESCE(p.dpp_penyebut, pa.dpp_penyebut) AS dpp_penyebut,
              p.dasar_hukum_ppn,
              pa.nama_apj, pa.nomor_sipa
       FROM penjualan p
       JOIN pengguna u ON u.id = p.kasir_id
       JOIN apotek a ON a.id = p.apotek_id
       JOIN pengaturan_apotek pa ON pa.apotek_id = p.apotek_id
       WHERE p.id = $1`,
      [id],
    );
    const p = pRes.rows[0];
    if (!p) throw new GalatAplikasi('TIDAK_DITEMUKAN');
    if (pengguna.peran === 'kasir' && Number(p.kasir_id) !== pengguna.id) {
      throw new GalatAplikasi('TIDAK_DITEMUKAN');
    }

    const bRes = await client.query<{
      nama: string;
      jumlah: number;
      harga_satuan: string;
      subtotal: string;
    }>(
      `SELECT b.nama, bp.jumlah, bp.harga_satuan, bp.subtotal
       FROM baris_penjualan bp
       JOIN barang b ON b.id = bp.barang_id
       WHERE bp.penjualan_id = $1
       ORDER BY bp.id ASC`,
      [id],
    );

    const resepRes = await client.query<{
      nomor_resep: string;
      nama_pasien: string;
      nama_dokter: string;
    }>(
      `SELECT nomor_resep, nama_pasien, nama_dokter
       FROM resep_penjualan WHERE penjualan_id = $1 LIMIT 1`,
      [id],
    );
    const rsp = resepRes.rows[0];
    const total = keUangBulat(p.total);
    const ppnNominal = keUangBulat(p.ppn_nominal);
    const dppNilaiLain = keUangBulat(p.dpp_nilai_lain);
    const statusPkp = Boolean(p.status_pkp_saat_transaksi) || (Boolean(p.status_pkp) && ppnNominal > 0);

    return {
      apotek: {
        nama: p.apotek_nama,
        alamat: p.apotek_alamat ?? '',
        telepon: p.apotek_telepon ?? '',
        kepala_struk: p.kepala_struk,
        kaki_struk: p.kaki_struk,
        status_pkp: statusPkp,
        ...(statusPkp ? { npwp: p.npwp ?? '', nama_pkp: p.nama_pkp ?? '' } : {}),
        harga_termasuk_ppn: p.harga_termasuk_ppn !== false,
        tarif_ppn_persen: p.tarif_ppn_persen !== null ? Number(p.tarif_ppn_persen) : 12,
        dpp_pembilang: p.dpp_pembilang ?? 11,
        dpp_penyebut: p.dpp_penyebut ?? 12,
        dasar_hukum_ppn: p.dasar_hukum_ppn ?? '',
        nama_apj: p.nama_apj ?? '',
        nomor_sipa: p.nomor_sipa ?? '',
      },
      kepala: p.kepala_struk,
      nomor: p.nomor,
      waktu: Jam.keIsoWib(p.waktu),
      kasir: p.kasir_nama,
      baris: bRes.rows.map((b) => ({
        nama: b.nama,
        jumlah: b.jumlah,
        harga_satuan: keUangBulat(b.harga_satuan),
        subtotal: keUangBulat(b.subtotal),
      })),
      total,
      subtotal_harga_jual: total - ppnNominal,
      dpp_nilai_lain: dppNilaiLain,
      ppn_nominal: ppnNominal,
      status_pkp_saat_transaksi: statusPkp,
      ...(rsp
        ? {
            resep: {
              nomor_resep: rsp.nomor_resep,
              nama_pasien: rsp.nama_pasien,
              nama_dokter: rsp.nama_dokter,
            },
          }
        : {}),
      cara_bayar: p.cara_bayar,
      uang_diterima: p.uang_diterima !== null ? keUangBulat(p.uang_diterima) : null,
      kembalian: p.kembalian !== null ? keUangBulat(p.kembalian) : null,
      kaki: p.kaki_struk,
    };
  });
}
