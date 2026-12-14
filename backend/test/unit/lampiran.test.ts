import { describe, expect, it } from 'vitest';
import { deteksiTipeGambar } from '../../src/modul/lampiran/layanan.js';

describe('Validasi berkas lampiran / QRIS (deteksiTipeGambar)', () => {
  it('mendeteksi PNG dari magic bytes', () => {
    const png = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0x00]);
    expect(deteksiTipeGambar(png)).toEqual({ mime: 'image/png', ext: 'png' });
  });

  it('mendeteksi JPEG dari magic bytes', () => {
    const jpg = Buffer.from([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10]);
    expect(deteksiTipeGambar(jpg)).toEqual({ mime: 'image/jpeg', ext: 'jpg' });
  });

  it('menolak berkas bukan gambar (teks/PDF palsu)', () => {
    const teks = Buffer.from('Halo ini bukan gambar PNG');
    expect(deteksiTipeGambar(teks)).toBeNull();
  });
});
