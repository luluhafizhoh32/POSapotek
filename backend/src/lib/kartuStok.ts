/**
 * Logika murni Kartu Stok & Pemeriksaan Integritas Mutasi Stok
 * (identik dengan mobile/lib/data/logika/kartu_stok_logika.dart).
 */

export const DAFTAR_JENIS_MUTASI_KANONIK = [
  'saldo_awal',
  'penerimaan',
  'penjualan',
  'opname_kurang',
  'opname_lebih',
  'pengurangan',
  'retur_pbf',
  'migrasi_saldo',
] as const;

export type JenisMutasiStok = (typeof DAFTAR_JENIS_MUTASI_KANONIK)[number];

export function labelJenisMutasi(jenis: string): string {
  switch (jenis) {
    case 'saldo_awal':
      return 'Saldo Awal';
    case 'penerimaan':
      return 'Penerimaan';
    case 'penjualan':
      return 'Penjualan';
    case 'opname_kurang':
      return 'Opname Kurang';
    case 'opname_lebih':
      return 'Opname Lebih';
    case 'pengurangan':
      return 'Pengurangan';
    case 'retur_pbf':
      return 'Retur PBF';
    case 'migrasi_saldo':
      return 'Migrasi Saldo';
    default:
      return jenis;
  }
}

export interface BatchIntegritasInput {
  batch_id: number;
  barang_id: number;
  nomor_batch: string;
  nama_barang: string;
  stok: number;
}

export interface MutasiIntegritasInput {
  id: number;
  batch_id: number;
  jumlah: number;
  waktu: string;
  sisa_batch_setelah: number | null;
}

export interface KetidakcocokanStok {
  batch_id: number;
  barang_id: number;
  nomor_batch: string;
  nama_barang: string;
  stok_batch: number;
  jumlah_mutasi: number;
  sisa_mutasi_terakhir: number | null;
  selisih: number;
  alasan: string;
}

/**
 * Memeriksa untuk setiap batch:
 * 1) SUM(mutasi_stok.jumlah) == batch_barang.stok
 * 2) sisa_batch_setelah mutasi terakhir (jika ada) == batch_barang.stok
 */
export function periksaIntegritasStok(
  batches: BatchIntegritasInput[],
  mutasi: MutasiIntegritasInput[],
): KetidakcocokanStok[] {
  const perBatch = new Map<number, MutasiIntegritasInput[]>();
  for (const m of mutasi) {
    const arr = perBatch.get(m.batch_id) ?? [];
    arr.push(m);
    perBatch.set(m.batch_id, arr);
  }

  const hasil: KetidakcocokanStok[] = [];
  for (const b of batches) {
    const daftar = [...(perBatch.get(b.batch_id) ?? [])].sort((a, c) => a.id - c.id);

    let sumMutasi = 0;
    for (const m of daftar) sumMutasi += m.jumlah;
    const terakhir = daftar.length > 0 ? daftar[daftar.length - 1]! : null;
    const sisaTerakhir = terakhir?.sisa_batch_setelah ?? null;

    const sumBeda = sumMutasi !== b.stok;
    const sisaBeda = sisaTerakhir !== null && sisaTerakhir !== b.stok;

    if (sumBeda || sisaBeda) {
      const alasan: string[] = [];
      if (sumBeda) {
        alasan.push(`Jumlah mutasi (${sumMutasi}) != stok batch (${b.stok})`);
      }
      if (sisaBeda) {
        alasan.push(`Sisa mutasi terakhir (${sisaTerakhir}) != stok batch (${b.stok})`);
      }
      hasil.push({
        batch_id: b.batch_id,
        barang_id: b.barang_id,
        nomor_batch: b.nomor_batch,
        nama_barang: b.nama_barang,
        stok_batch: b.stok,
        jumlah_mutasi: sumMutasi,
        sisa_mutasi_terakhir: sisaTerakhir,
        selisih: b.stok - sumMutasi,
        alasan: alasan.join('; '),
      });
    }
  }
  return hasil;
}

export interface BarisMutasiKartuInput {
  id: number;
  batch_id: number;
  nomor_batch: string;
  tanggal_kedaluwarsa: string;
  jenis: string;
  jumlah: number;
  waktu: string;
  sumber_tipe?: string | null;
  sumber_id?: number | null;
  nomor_dokumen?: string | null;
  keterangan?: string | null;
  pengguna?: string | null;
  bukan_fefo?: boolean;
  alasan_bukan_fefo?: string | null;
}

export interface BarisKartuStok {
  id: number;
  tanggal: string;
  waktu: string;
  jenis: string;
  label_jenis: string;
  nomor_dokumen: string;
  keterangan: string;
  batch: {
    id: number;
    nomor_batch: string;
    tanggal_kedaluwarsa: string;
  };
  masuk: number;
  keluar: number;
  sisa: number;
  pengguna: string;
  sumber_tipe: string | null;
  sumber_id: number | null;
  sesuai_fefo: boolean;
  alasan_bukan_fefo: string | null;
}

export interface HasilKartuStok {
  saldo_awal_periode: number;
  baris: BarisKartuStok[];
  saldo_akhir_periode: number;
  stok_sistem_saat_ini: number;
  status_integritas: 'cocok' | 'tidak_cocok';
}

function ambilTanggalIso(waktu: string): string {
  return waktu.length >= 10 ? waktu.slice(0, 10) : waktu;
}

export function bangunKartuStok(params: {
  semuaMutasi: BarisMutasiKartuInput[];
  dari?: string | null;
  sampai?: string | null;
  jenisFilter?: string | null;
  stokSistemSaatIni: number;
  integritasCocok: boolean;
}): HasilKartuStok {
  const { semuaMutasi, dari, sampai, jenisFilter, stokSistemSaatIni, integritasCocok } = params;
  const urut = [...semuaMutasi].sort((a, b) => {
    const cmp = a.waktu.localeCompare(b.waktu);
    return cmp !== 0 ? cmp : a.id - b.id;
  });

  let saldoAwal = 0;
  const dalamPeriode: BarisMutasiKartuInput[] = [];

  for (const m of urut) {
    const tgl = ambilTanggalIso(m.waktu);
    if (dari && tgl < dari) {
      saldoAwal += m.jumlah;
      continue;
    }
    if (sampai && tgl > sampai) {
      continue;
    }
    dalamPeriode.push(m);
  }

  let sisaBerjalan = saldoAwal;
  const baris: BarisKartuStok[] = [];

  for (const m of dalamPeriode) {
    sisaBerjalan += m.jumlah;
    if (jenisFilter && m.jenis !== jenisFilter) continue;
    baris.push({
      id: m.id,
      tanggal: ambilTanggalIso(m.waktu),
      waktu: m.waktu,
      jenis: m.jenis,
      label_jenis: labelJenisMutasi(m.jenis),
      nomor_dokumen: m.nomor_dokumen?.trim() ? m.nomor_dokumen.trim() : '-',
      keterangan: m.keterangan?.trim() ? m.keterangan.trim() : labelJenisMutasi(m.jenis),
      batch: {
        id: m.batch_id,
        nomor_batch: m.nomor_batch,
        tanggal_kedaluwarsa: m.tanggal_kedaluwarsa,
      },
      masuk: m.jumlah > 0 ? m.jumlah : 0,
      keluar: m.jumlah < 0 ? -m.jumlah : 0,
      sisa: sisaBerjalan,
      pengguna: m.pengguna?.trim() ? m.pengguna.trim() : 'Sistem',
      sumber_tipe: m.sumber_tipe ?? null,
      sumber_id: m.sumber_id ?? null,
      sesuai_fefo: !m.bukan_fefo,
      alasan_bukan_fefo: m.alasan_bukan_fefo ?? null,
    });
  }

  return {
    saldo_awal_periode: saldoAwal,
    baris,
    saldo_akhir_periode: sisaBerjalan,
    stok_sistem_saat_ini: stokSistemSaatIni,
    status_integritas: integritasCocok ? 'cocok' : 'tidak_cocok',
  };
}
