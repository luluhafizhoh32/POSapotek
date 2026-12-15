import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { describe, expect, it } from 'vitest';
import { bangunKartuStok, periksaIntegritasStok } from '../../src/lib/kartuStok.js';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const fixturePath = path.resolve(__dirname, '../../../shared/fixture_kartu_stok.json');

describe('Kartu Stok & Integritas (Fixture Bersama Dart & TypeScript)', () => {
  const fixture = JSON.parse(fs.readFileSync(fixturePath, 'utf8'));

  it('periksaIntegritasStok cocok untuk seluruh kasus di fixture', () => {
    for (const kasus of fixture.integritas) {
      const hasil = periksaIntegritasStok(kasus.batches, kasus.mutasi);
      expect(hasil.length, `Kasus ${kasus.nama}`).toBe(kasus.jumlah_tidak_cocok);
    }
  });

  it('bangunKartuStok menghitung saldo awal periode & sisa berjalan persis sama dengan Dart', () => {
    const ks = fixture.kartu_stok;
    const hasil = bangunKartuStok({
      semuaMutasi: ks.mutasi,
      dari: ks.dari,
      sampai: ks.sampai,
      stokSistemSaatIni: ks.stok_sistem_saat_ini,
      integritasCocok: true,
    });
    expect(hasil.saldo_awal_periode).toBe(ks.diharapkan.saldo_awal_periode);
    expect(hasil.saldo_akhir_periode).toBe(ks.diharapkan.saldo_akhir_periode);
    expect(hasil.baris.map((b) => b.sisa)).toEqual(ks.diharapkan.sisa_per_baris);
    expect(hasil.status_integritas).toBe('cocok');
  });
});
