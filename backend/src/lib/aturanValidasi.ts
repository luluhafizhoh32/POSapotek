import { z } from 'zod';

/**
 * Skema validasi terpusat POSapotek (Tahap 3).
 * Batas min/max dan pola karakter harus sama persis dengan mobile/lib/inti/aturan_isian.dart.
 */

export const rapikanSpasi = (s: string) => s.trim().replace(/\s+/g, ' ');

export const zNama = z
  .string()
  .transform(rapikanSpasi)
  .refine((v) => v.length >= 3 && v.length <= 100, {
    message: 'Nama harus antara 3–100 karakter.',
  })
  .refine((v) => /^[a-zA-ZÀ-ÿ\s.,'-]+$/.test(v), {
    message: 'Nama tidak boleh mengandung angka atau simbol aneh.',
  });

export const zUsia = z
  .number({ invalid_type_error: 'Usia harus berupa angka.' })
  .int('Usia harus bilangan bulat.')
  .min(0, 'Usia minimal 0.')
  .max(120, 'Usia maksimal 120 tahun.');

export const zSatuanUsia = z.enum(['tahun', 'bulan'], {
  errorMap: () => ({ message: "Satuan usia harus 'tahun' atau 'bulan'." }),
});

export const zTelepon = z
  .string()
  .transform((raw) => {
    let s = raw.trim();
    if (s.startsWith('+62')) s = `0${s.slice(3)}`;
    else if (s.startsWith('628')) s = `0${s.slice(2)}`;
    return s.replace(/[^0-9]/g, '');
  })
  .refine((v) => /^08\d{8,11}$/.test(v), {
    message: 'Nomor telepon harus 10–13 digit dan diawali 08.',
  });

export const zKode = z
  .string()
  .transform((v) => v.trim().toUpperCase())
  .refine((v) => v.length >= 2 && v.length <= 20, {
    message: 'Kode harus antara 2–20 karakter.',
  })
  .refine((v) => /^[A-Z0-9-]+$/.test(v), {
    message: 'Kode hanya boleh huruf, angka, dan tanda hubung.',
  });

export const zBarcode = z
  .string()
  .trim()
  .refine((v) => /^\d{8,14}$/.test(v), {
    message: 'Barcode harus 8–14 digit angka.',
  });

export const zNomorBatch = z
  .string()
  .transform((v) => v.trim().toUpperCase())
  .refine((v) => v.length >= 3 && v.length <= 30, {
    message: 'Nomor batch harus antara 3–30 karakter.',
  })
  .refine((v) => /^[A-Z0-9-]+$/.test(v), {
    message: 'Nomor batch hanya boleh huruf, angka, dan tanda hubung.',
  });

export const zNomorFaktur = z
  .string()
  .transform((v) => v.trim().toUpperCase())
  .refine((v) => v.length >= 3 && v.length <= 40, {
    message: 'Nomor faktur harus antara 3–40 karakter.',
  })
  .refine((v) => /^[A-Z0-9\-/.]+$/.test(v), {
    message: 'Nomor faktur hanya boleh huruf, angka, -, /, atau titik.',
  });

export const zNamaBarang = z
  .string()
  .transform(rapikanSpasi)
  .refine((v) => v.length >= 3 && v.length <= 120, {
    message: 'Nama barang harus antara 3–120 karakter.',
  })
  .refine((v) => /^[a-zA-Z0-9À-ÿ\s.,\-/()%]+$/.test(v), {
    message: 'Nama barang mengandung karakter tidak diizinkan.',
  });

export const zJumlah = z
  .number({ invalid_type_error: 'Jumlah harus berupa angka.' })
  .int('Jumlah harus bilangan bulat.')
  .min(1, 'Jumlah minimal 1.')
  .max(99_999, 'Jumlah maksimal 99.999.');

export const zJumlahOpname = z
  .number({ invalid_type_error: 'Jumlah fisik harus berupa angka.' })
  .int('Jumlah fisik harus bilangan bulat.')
  .min(0, 'Jumlah fisik minimal 0.')
  .max(99_999, 'Jumlah fisik maksimal 99.999.');

export const zRupiah = z
  .number({ invalid_type_error: 'Nominal harus berupa angka.' })
  .int('Nominal harus bilangan bulat tanpa desimal.')
  .min(1, 'Nominal minimal Rp1.')
  .max(999_999_999, 'Nominal maksimal Rp999.999.999.');

export const zRupiahBolehNol = z
  .number({ invalid_type_error: 'Nominal harus berupa angka.' })
  .int('Nominal harus bilangan bulat tanpa desimal.')
  .min(0, 'Nominal tidak boleh negatif.')
  .max(999_999_999, 'Nominal maksimal Rp999.999.999.');

export const zKataSandi = z
  .string()
  .min(8, 'Kata sandi minimal 8 karakter.')
  .max(64, 'Kata sandi maksimal 64 karakter.')
  .refine((v) => /[a-zA-Z]/.test(v) && /[0-9]/.test(v), {
    message: 'Kata sandi wajib mengandung kombinasi huruf dan angka.',
  });

export const zUsername = z
  .string()
  .transform((v) => v.trim().toLowerCase())
  .refine((v) => v.length >= 4 && v.length <= 30, {
    message: 'Username harus antara 4–30 karakter.',
  })
  .refine((v) => /^[a-z0-9._]+$/.test(v), {
    message: 'Username hanya boleh huruf kecil, angka, titik, atau garis bawah.',
  });

export const zCatatan = z
  .string()
  .transform(rapikanSpasi)
  .refine((v) => v.length <= 250, {
    message: 'Catatan maksimal 250 karakter.',
  });

export const zAlasan = z
  .string()
  .transform(rapikanSpasi)
  .refine((v) => v.length >= 10 && v.length <= 500, {
    message: 'Alasan harus antara 10–500 karakter.',
  });

export const zNomorRekening = z
  .string()
  .transform((v) => v.replace(/[^0-9]/g, ''))
  .refine((v) => v.length >= 8 && v.length <= 16, {
    message: 'Nomor rekening harus 8–16 digit angka.',
  });

export const zReferensiEdc = z
  .string()
  .transform((v) => v.trim().toUpperCase())
  .refine((v) => /^[A-Z0-9]{6,20}$/.test(v), {
    message: 'Nomor approval / referensi EDC harus 6–20 karakter huruf/angka.',
  });
