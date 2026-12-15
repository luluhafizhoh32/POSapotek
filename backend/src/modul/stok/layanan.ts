import { z } from 'zod';
import { withApotek } from '../../db/withApotek.js';
import { GalatAplikasi } from '../../lib/galat.js';
import { Jam } from '../../lib/jam.js';
import {
  bangunKartuStok,
  DAFTAR_JENIS_MUTASI_KANONIK,
  periksaIntegritasStok,
} from '../../lib/kartuStok.js';

export const skemaQueryKartuStok = z.object({
  barang_id: z.coerce.number().int().positive(),
  batch_id: z.coerce.number().int().positive().optional(),
  dari: z
    .string()
    .regex(/^\d{4}-\d{2}-\d{2}$/)
    .optional(),
  sampai: z
    .string()
    .regex(/^\d{4}-\d{2}-\d{2}$/)
    .optional(),
  jenis: z.enum(DAFTAR_JENIS_MUTASI_KANONIK).optional(),
  halaman: z.coerce.number().int().min(1).default(1),
});

export async function periksaIntegritasStokLayanan(apotekId: number) {
  return withApotek(apotekId, async (client) => {
    const batchRes = await client.query<{
      id: string;
      barang_id: string;
      nomor_batch: string;
      nama_barang: string;
      stok: number;
    }>(
      `SELECT bb.id, bb.barang_id, bb.nomor_batch, bb.stok, b.nama AS nama_barang
       FROM batch_barang bb
       JOIN barang b ON b.id = bb.barang_id
       ORDER BY bb.id ASC`,
    );

    const mutasiRes = await client.query<{
      id: string;
      batch_id: string;
      jumlah: number;
      waktu: Date;
      sisa_batch_setelah: number | null;
    }>(
      `SELECT id, batch_id, jumlah, waktu, sisa_batch_setelah
       FROM mutasi_stok
       ORDER BY waktu ASC, id ASC`,
    );

    const tidakCocok = periksaIntegritasStok(
      batchRes.rows.map((r) => ({
        batch_id: Number(r.id),
        barang_id: Number(r.barang_id),
        nomor_batch: r.nomor_batch,
        nama_barang: r.nama_barang,
        stok: Number(r.stok),
      })),
      mutasiRes.rows.map((r) => ({
        id: Number(r.id),
        batch_id: Number(r.batch_id),
        jumlah: Number(r.jumlah),
        waktu: Jam.keIsoWib(r.waktu),
        sisa_batch_setelah:
          r.sisa_batch_setelah === null || r.sisa_batch_setelah === undefined
            ? null
            : Number(r.sisa_batch_setelah),
      })),
    );

    return {
      status: tidakCocok.length === 0 ? 'cocok' : 'tidak_cocok',
      total_batch: batchRes.rows.length,
      jumlah_tidak_cocok: tidakCocok.length,
      batch_tidak_cocok: tidakCocok,
    };
  });
}

export async function kartuStokLayanan(
  apotekId: number,
  q: z.infer<typeof skemaQueryKartuStok>,
) {
  return withApotek(apotekId, async (client) => {
    const brgRes = await client.query<{
      id: string;
      kode: string;
      nama: string;
      golongan: string;
      satuan: string;
      lokasi_rak: string | null;
    }>(
      `SELECT id, kode, nama, golongan, satuan, lokasi_rak
       FROM barang WHERE id = $1`,
      [q.barang_id],
    );
    const brg = brgRes.rows[0];
    if (!brg) {
      throw new GalatAplikasi('TIDAK_DITEMUKAN');
    }

    const batchRes = await client.query<{
      id: string;
      nomor_batch: string;
      tanggal_kedaluwarsa: Date | string;
      stok: number;
      perlu_cek_opname: boolean;
    }>(
      `SELECT id, nomor_batch, tanggal_kedaluwarsa, stok,
              COALESCE(perlu_cek_opname, false) AS perlu_cek_opname
       FROM batch_barang
       WHERE barang_id = $1
       ORDER BY tanggal_kedaluwarsa ASC, id ASC`,
      [q.barang_id],
    );

    const batches = batchRes.rows.map((r) => ({
      id: Number(r.id),
      nomor_batch: r.nomor_batch,
      tanggal_kedaluwarsa: Jam.keTanggalWib(r.tanggal_kedaluwarsa),
      stok: Number(r.stok),
      perlu_cek_opname: Boolean(r.perlu_cek_opname),
    }));

    if (q.batch_id && !batches.some((b) => b.id === q.batch_id)) {
      throw new GalatAplikasi('TIDAK_DITEMUKAN');
    }

    const filterBatches = q.batch_id
      ? batches.filter((b) => b.id === q.batch_id)
      : batches;

    const stokSistemSaatIni = filterBatches.reduce((acc, b) => acc + b.stok, 0);
    const batchAktif = batches.filter((b) => b.stok > 0);
    const edTerdekat = batchAktif.length > 0 ? batchAktif[0]!.tanggal_kedaluwarsa : null;

    const mutasiRes = await client.query<{
      id: string;
      batch_id: string;
      nomor_batch: string;
      tanggal_kedaluwarsa: Date | string;
      jenis: string;
      jumlah: number;
      waktu: Date;
      sumber_tipe: string | null;
      sumber_id: string | null;
      nomor_dokumen: string | null;
      keterangan: string | null;
      pengguna_nama: string | null;
      sisa_batch_setelah: number | null;
      bukan_fefo: boolean;
      alasan_bukan_fefo: string | null;
    }>(
      `SELECT ms.id, ms.batch_id, bb.nomor_batch, bb.tanggal_kedaluwarsa,
              ms.jenis, ms.jumlah, ms.waktu, ms.sumber_tipe, ms.sumber_id,
              ms.nomor_dokumen, ms.keterangan, u.nama_lengkap AS pengguna_nama,
              ms.sisa_batch_setelah, COALESCE(ms.bukan_fefo, false) AS bukan_fefo,
              ms.alasan_bukan_fefo
       FROM mutasi_stok ms
       JOIN batch_barang bb ON bb.id = ms.batch_id
       LEFT JOIN pengguna u ON u.id = ms.pengguna_id
       WHERE ms.barang_id = $1
         ${q.batch_id ? 'AND ms.batch_id = $2' : ''}
       ORDER BY ms.waktu ASC, ms.id ASC`,
      q.batch_id ? [q.barang_id, q.batch_id] : [q.barang_id],
    );

    const integritas = periksaIntegritasStok(
      filterBatches.map((b) => ({
        batch_id: b.id,
        barang_id: q.barang_id,
        nomor_batch: b.nomor_batch,
        nama_barang: brg.nama,
        stok: b.stok,
      })),
      mutasiRes.rows.map((r) => ({
        id: Number(r.id),
        batch_id: Number(r.batch_id),
        jumlah: Number(r.jumlah),
        waktu: Jam.keIsoWib(r.waktu),
        sisa_batch_setelah:
          r.sisa_batch_setelah === null || r.sisa_batch_setelah === undefined
            ? null
            : Number(r.sisa_batch_setelah),
      })),
    );

    const hasil = bangunKartuStok({
      semuaMutasi: mutasiRes.rows.map((r) => ({
        id: Number(r.id),
        batch_id: Number(r.batch_id),
        nomor_batch: r.nomor_batch,
        tanggal_kedaluwarsa: Jam.keTanggalWib(r.tanggal_kedaluwarsa),
        jenis: r.jenis,
        jumlah: Number(r.jumlah),
        waktu: Jam.keIsoWib(r.waktu),
        sumber_tipe: r.sumber_tipe,
        sumber_id: r.sumber_id ? Number(r.sumber_id) : null,
        nomor_dokumen: r.nomor_dokumen,
        keterangan: r.keterangan,
        pengguna: r.pengguna_nama,
        bukan_fefo: Boolean(r.bukan_fefo),
        alasan_bukan_fefo: r.alasan_bukan_fefo,
      })),
      dari: q.dari ?? null,
      sampai: q.sampai ?? null,
      jenisFilter: q.jenis ?? null,
      stokSistemSaatIni,
      integritasCocok: integritas.length === 0,
    });

    return {
      barang: {
        id: Number(brg.id),
        kode: brg.kode,
        nama: brg.nama,
        golongan: brg.golongan,
        satuan: brg.satuan,
        lokasi_rak: brg.lokasi_rak,
      },
      ringkasan: {
        stok_sistem: stokSistemSaatIni,
        jumlah_batch_aktif: batchAktif.length,
        ed_terdekat: edTerdekat,
      },
      batches,
      periode: {
        dari: q.dari ?? null,
        sampai: q.sampai ?? null,
      },
      ...hasil,
    };
  });
}

export const skemaQueryKepatuhanFefo = z.object({
  dari: z
    .string()
    .regex(/^\d{4}-\d{2}-\d{2}$/)
    .optional(),
  sampai: z
    .string()
    .regex(/^\d{4}-\d{2}-\d{2}$/)
    .optional(),
});

export async function laporanKepatuhanFefoLayanan(
  apotekId: number,
  q: z.infer<typeof skemaQueryKepatuhanFefo>,
) {
  return withApotek(apotekId, async (client) => {
    const hariIni = Jam.hariIniWib();
    const dari = q.dari ?? `${hariIni.slice(0, 7)}-01`;
    const sampai = q.sampai ?? hariIni;

    const rowsRes = await client.query<{
      id: string;
      jumlah: number;
      bukan_fefo: boolean;
      alasan_bukan_fefo: string | null;
      nomor_penjualan: string;
      waktu: Date;
      barang_nama: string;
      nomor_batch: string;
      tanggal_kedaluwarsa: Date | string;
      kasir_nama: string | null;
    }>(
      `SELECT pb.id, pb.jumlah, COALESCE(pb.bukan_fefo, false) AS bukan_fefo,
              pb.alasan_bukan_fefo, p.nomor AS nomor_penjualan, p.waktu,
              b.nama AS barang_nama, bb.nomor_batch, bb.tanggal_kedaluwarsa,
              u.nama_lengkap AS kasir_nama
       FROM pengambilan_batch pb
       JOIN baris_penjualan bp ON bp.id = pb.baris_penjualan_id
       JOIN penjualan p ON p.id = bp.penjualan_id
       JOIN barang b ON b.id = bp.barang_id
       JOIN batch_barang bb ON bb.id = pb.batch_id
       LEFT JOIN pengguna u ON u.id = p.kasir_id
       WHERE (p.waktu AT TIME ZONE 'Asia/Jakarta')::date >= $1::date
         AND (p.waktu AT TIME ZONE 'Asia/Jakarta')::date <= $2::date
       ORDER BY p.waktu DESC, pb.id DESC`,
      [dari, sampai],
    );

    const totalPengambilan = rowsRes.rows.length;
    let bukanFefo = 0;
    const daftarPenyimpangan = [];
    for (const r of rowsRes.rows) {
      if (r.bukan_fefo) {
        bukanFefo++;
        daftarPenyimpangan.push({
          id: Number(r.id),
          waktu: Jam.keIsoWib(r.waktu),
          nomor_penjualan: r.nomor_penjualan,
          barang_nama: r.barang_nama,
          nomor_batch: r.nomor_batch,
          tanggal_kedaluwarsa: Jam.keTanggalWib(r.tanggal_kedaluwarsa),
          jumlah: Number(r.jumlah),
          alasan_bukan_fefo: r.alasan_bukan_fefo ?? '-',
          kasir: r.kasir_nama ?? 'Kasir',
        });
      }
    }

    const sesuaiFefo = totalPengambilan - bukanFefo;
    const persen =
      totalPengambilan === 0
        ? 100
        : Number(((sesuaiFefo / totalPengambilan) * 100).toFixed(1));

    const dilewatiRes = await client.query<{
      batch_id: string;
      nomor_batch: string;
      barang_nama: string;
      tanggal_kedaluwarsa: Date | string;
      stok: number;
      perlu_cek_opname: boolean;
    }>(
      `SELECT bb.id AS batch_id, bb.nomor_batch, b.nama AS barang_nama,
              bb.tanggal_kedaluwarsa, bb.stok, COALESCE(bb.perlu_cek_opname, false) AS perlu_cek_opname
       FROM batch_barang bb
       JOIN barang b ON b.id = bb.barang_id
       WHERE COALESCE(bb.perlu_cek_opname, false) = true
       ORDER BY bb.tanggal_kedaluwarsa ASC`,
    );

    return {
      periode: { dari, sampai },
      total_pengambilan: totalPengambilan,
      sesuai_fefo: sesuaiFefo,
      bukan_fefo: bukanFefo,
      persen_kepatuhan: persen,
      daftar_penyimpangan: daftarPenyimpangan,
      batch_sering_dilewati: dilewatiRes.rows.map((r) => ({
        batch_id: Number(r.batch_id),
        nomor_batch: r.nomor_batch,
        barang_nama: r.barang_nama,
        tanggal_kedaluwarsa: Jam.keTanggalWib(r.tanggal_kedaluwarsa),
        stok: Number(r.stok),
        perlu_cek_opname: Boolean(r.perlu_cek_opname),
      })),
    };
  });
}
