import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { describe, expect, it } from 'vitest';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const kontrakPath = path.resolve(__dirname, '../../../shared/kontrak_respons.json');

describe('Kontrak Respons Bersama (shared/kontrak_respons.json)', () => {
  it('memuat kontrak valid untuk seluruh endpoint utama backend & lokal', () => {
    expect(fs.existsSync(kontrakPath)).toBe(true);
    const kontrak = JSON.parse(fs.readFileSync(kontrakPath, 'utf-8')) as {
      versi: number;
      endpoints: Record<string, unknown>;
    };
    expect(kontrak.versi).toBeGreaterThanOrEqual(1);
    const kunci = Object.keys(kontrak.endpoints);
    expect(kunci).toContain('GET /ringkasan');
    expect(kunci).toContain('GET /ai/insight');
    expect(kunci).toContain('GET /laporan-keuangan/neraca-saldo');
    expect(kunci).toContain('GET /laporan-keuangan/laba-rugi');
    expect(kunci).toContain('GET /laporan/defekta');
    expect(kunci).toContain('GET /anggaran');
    expect(kunci).toContain('GET /aset-tetap');
  });
});
