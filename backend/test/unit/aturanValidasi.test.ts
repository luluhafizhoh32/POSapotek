import { describe, expect, it } from 'vitest';
import {
  zAlasan,
  zBarcode,
  zKode,
  zKataSandi,
  zNama,
  zNomorBatch,
  zNomorRekening,
  zReferensiEdc,
  zRupiah,
  zTelepon,
  zUsername,
  zUsia,
} from '../../src/lib/aturanValidasi.js';

describe('aturanValidasi.ts (Zod terpusat Tahap 3)', () => {
  it('zUsia menolak string dan nilai > 120', () => {
    expect(zUsia.safeParse('12tg').success).toBe(false);
    expect(zUsia.safeParse(121).success).toBe(false);
    expect(zUsia.safeParse(-1).success).toBe(false);
    expect(zUsia.safeParse(0).success).toBe(true);
    expect(zUsia.safeParse(52).success).toBe(true);
  });

  it('zNama menerima gelar dr., Sp.PD dan menolak angka', () => {
    expect(zNama.parse('  dr.  Cintya,  Sp.PD ')).toBe('dr. Cintya, Sp.PD');
    expect(zNama.safeParse('Budi 123').success).toBe(false);
    expect(zNama.safeParse('Ab').success).toBe(false);
  });

  it('zTelepon menormalisasi +62 menjadi 08 dan menolak format salah', () => {
    expect(zTelepon.parse('+628123456789')).toBe('08123456789');
    expect(zTelepon.safeParse('0211234567').success).toBe(false);
    expect(zTelepon.safeParse('08123').success).toBe(false);
  });

  it('zKataSandi wajib >= 8 char huruf & angka', () => {
    expect(zKataSandi.safeParse('abcdefgh').success).toBe(false);
    expect(zKataSandi.safeParse('12345678').success).toBe(false);
    expect(zKataSandi.safeParse('Demo12345').success).toBe(true);
  });

  it('zKode, zBarcode, zNomorBatch, zRupiah, zUsername, zAlasan, zNomorRekening, zReferensiEdc', () => {
    expect(zKode.parse('pct-500')).toBe('PCT-500');
    expect(zKode.safeParse('a').success).toBe(false);

    expect(zBarcode.safeParse('899000100001').success).toBe(true);
    expect(zBarcode.safeParse('1234').success).toBe(false);

    expect(zNomorBatch.parse('b261207-01')).toBe('B261207-01');
    expect(zRupiah.safeParse(0).success).toBe(false);
    expect(zRupiah.safeParse(15000).success).toBe(true);
    expect(zRupiah.safeParse(1_000_000_000).success).toBe(false);

    expect(zUsername.parse('Kasir_01')).toBe('kasir_01');
    expect(zUsername.safeParse('ab').success).toBe(false);

    expect(zAlasan.safeParse('rusak').success).toBe(false);
    expect(zAlasan.safeParse('Kemasan rusak terkena air').success).toBe(true);

    expect(zNomorRekening.parse('104-20-08912')).toBe('1042008912');
    expect(zReferensiEdc.parse('appr482910')).toBe('APPR482910');
    expect(zReferensiEdc.safeParse('123').success).toBe(false);
  });
});
