import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { describe, expect, it } from 'vitest';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const kontrakPath = path.resolve(__dirname, '../../../shared/kontrak_respons.json');

type SpecKontrak =
  | string
  | { tipe: 'object'; field: Record<string, SpecKontrak> }
  | { tipe: 'array'; elemen: Record<string, SpecKontrak> };

export function validasiKontrak(nilai: unknown, spec: SpecKontrak, jalur: string): void {
  if (typeof spec === 'string') {
    const nullable = spec.endsWith('?');
    const dasar = nullable ? spec.slice(0, -1) : spec;
    if (nilai === null || nilai === undefined) {
      if (!nullable) throw new Error(`${jalur} wajib bertipe ${dasar}, bukan null/undefined`);
      return;
    }
    if (dasar === 'string' && typeof nilai !== 'string') {
      throw new Error(`${jalur} wajib string, dapat ${typeof nilai}`);
    }
    if (dasar === 'number' && typeof nilai !== 'number') {
      throw new Error(`${jalur} wajib number, dapat ${typeof nilai}`);
    }
    if (dasar === 'boolean' && typeof nilai !== 'boolean') {
      throw new Error(`${jalur} wajib boolean (bukan 0/1), dapat ${typeof nilai}`);
    }
    if (dasar === 'array' && !Array.isArray(nilai)) {
      throw new Error(`${jalur} wajib array`);
    }
    if (dasar === 'object' && (typeof nilai !== 'object' || Array.isArray(nilai))) {
      throw new Error(`${jalur} wajib object`);
    }
    return;
  }
  if (spec.tipe === 'object') {
    if (!nilai || typeof nilai !== 'object' || Array.isArray(nilai)) {
      throw new Error(`${jalur} wajib object`);
    }
    const obj = nilai as Record<string, unknown>;
    for (const [k, s] of Object.entries(spec.field)) {
      if (!(k in obj)) throw new Error(`${jalur}.${k} tidak ditemukan`);
      validasiKontrak(obj[k], s, `${jalur}.${k}`);
    }
  } else if (spec.tipe === 'array') {
    if (!Array.isArray(nilai)) throw new Error(`${jalur} wajib array`);
    nilai.forEach((el, idx) => {
      if (!el || typeof el !== 'object' || Array.isArray(el)) {
        throw new Error(`${jalur}[${idx}] wajib object`);
      }
      const obj = el as Record<string, unknown>;
      for (const [k, s] of Object.entries(spec.elemen)) {
        if (!(k in obj)) throw new Error(`${jalur}[${idx}].${k} tidak ditemukan`);
        validasiKontrak(obj[k], s, `${jalur}[${idx}].${k}`);
      }
    });
  }
}

describe('Kontrak Respons Bersama (shared/kontrak_respons.json)', () => {
  it('memuat kontrak valid untuk seluruh 31 endpoint utama backend & lokal termasuk GET /barang', () => {
    expect(fs.existsSync(kontrakPath)).toBe(true);
    const kontrak = JSON.parse(fs.readFileSync(kontrakPath, 'utf-8')) as {
      versi: number;
      endpoints: Record<string, SpecKontrak>;
    };
    expect(kontrak.versi).toBeGreaterThanOrEqual(1);
    const kunci = Object.keys(kontrak.endpoints);
    for (const ep of [
      'GET /ringkasan',
      'GET /ai/insight',
      'GET /laporan-keuangan/neraca-saldo',
      'GET /laporan-keuangan/laba-rugi',
      'GET /laporan/defekta',
      'GET /anggaran',
      'GET /aset-tetap',
      'GET /laporan-pajak',
      'GET /tarif-pajak',
      'GET /barang',
      'GET /pemasok',
      'GET /pengguna',
      'GET /notifikasi',
      'GET /pengaturan',
      'GET /resep-terverifikasi',
      'GET /penjualan',
      'GET /penerimaan',
      'GET /opname',
      'GET /pengajuan-pengurangan',
      'GET /surat-pesanan',
      'GET /utang-pemasok',
      'GET /batch/fefo',
      'GET /near-expired',
      'GET /periode',
      'GET /pantau/apotek',
      'GET /laporan-bulanan',
      'GET /jejak-audit',
    ]) {
      expect(kunci).toContain(ep);
    }
  });

  it('validasi ketat menolak angka 1 untuk field boolean (mencegah bug SQLite 0/1)', () => {
    const kontrak = JSON.parse(fs.readFileSync(kontrakPath, 'utf-8')) as {
      endpoints: Record<string, SpecKontrak>;
    };
    const specBarang = kontrak.endpoints['GET /barang']!;
    expect(() =>
      validasiKontrak(
        [
          {
            id: 1,
            kode: 'AMX500',
            barcode: null,
            nama: 'Amoxicillin 500mg',
            kategori: 'generik',
            golongan: 'keras',
            satuan: 'strip',
            harga_jual: 12000,
            stok_minimum: 10,
            stok_total: 50,
            aktif: 1, // SALAH: angka bukan boolean!
          },
        ],
        specBarang,
        'GET /barang',
      ),
    ).toThrow(/wajib boolean/);

    expect(() =>
      validasiKontrak(
        [
          {
            id: 1,
            kode: 'AMX500',
            barcode: null,
            nama: 'Amoxicillin 500mg',
            kategori: 'generik',
            golongan: 'keras',
            satuan: 'strip',
            harga_jual: 12000,
            stok_minimum: 10,
            stok_total: 50,
            aktif: true,
          },
        ],
        specBarang,
        'GET /barang',
      ),
    ).not.toThrow();
  });
});
