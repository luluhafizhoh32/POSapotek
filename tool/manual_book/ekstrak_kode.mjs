#!/usr/bin/env node
/**
 * Mengekstrak otomatis potongan source code untuk Lampiran F dari berkas sumber asli
 * berdasarkan tool/manual_book/potongan_kode.json (tanpa salin manual).
 */
import fs from 'node:fs';
import path from 'node:path';
import { execSync } from 'node:child_process';

const rootDir = path.resolve(import.meta.dirname, '..', '..');
const manifestPath = path.join(rootDir, 'tool', 'manual_book', 'potongan_kode.json');
const outJsonPath = path.join(rootDir, 'docs', 'manual', 'lampiran_kode.json');

const berkasTerlarang = /\b(auth|login|masuk|sandi|password|jwt|token|secret)\b|\.env/i;
const isiTerlarang = /\b(auth|login|LayarMasuk|sandi|password|jwt|token|secret)\b|\/masuk|\.env/i;

export function ekstrakPotonganKode() {
  const manifest = JSON.parse(fs.readFileSync(manifestPath, 'utf-8'));
  let commitHash = 'HEAD';
  try {
    commitHash = execSync('git rev-parse --short HEAD', { cwd: rootDir, encoding: 'utf-8' }).trim();
  } catch (_) {}

  const hasil = [];
  for (const item of manifest.potongan) {
    const absPath = path.join(rootDir, item.berkas);
    if (!fs.existsSync(absPath)) {
      throw new Error(`Berkas sumber tidak ditemukan: ${item.berkas}`);
    }
    if (berkasTerlarang.test(item.berkas)) {
      throw new Error(`PELANGGARAN KEAMANAN: Berkas terlarang untuk Lampiran F: ${item.berkas}`);
    }

    const allLines = fs.readFileSync(absPath, 'utf-8').split(/\r?\n/);
    const mulai = Math.max(1, item.baris_mulai);
    const selesai = Math.min(allLines.length, item.baris_selesai);
    if (mulai > selesai || selesai > allLines.length) {
      throw new Error(`Rentang baris tidak valid (${mulai}-${selesai}) untuk ${item.berkas}`);
    }

    const slice = allLines.slice(mulai - 1, selesai);
    const teksKode = slice.join('\n');
    if (isiTerlarang.test(teksKode)) {
      const cocok = teksKode.match(isiTerlarang);
      throw new Error(
        `PELANGGARAN KEAMANAN: Potongan ${item.kode_subbab} (${item.berkas}) mengandung kata terlarang "${cocok?.[0]}"`,
      );
    }

    hasil.push({
      ...item,
      baris_mulai: mulai,
      baris_selesai: selesai,
      kode: teksKode,
    });
  }

  const payload = {
    commit: commitHash,
    jumlah: hasil.length,
    potongan: hasil,
  };
  fs.mkdirSync(path.dirname(outJsonPath), { recursive: true });
  fs.writeFileSync(outJsonPath, JSON.stringify(payload, null, 2), 'utf-8');
  return payload;
}

if (import.meta.url === `file://${process.argv[1].replace(/\\/g, '/')}` || process.argv[1]?.endsWith('ekstrak_kode.mjs')) {
  const res = ekstrakPotonganKode();
  console.log(`BERHASIL ekstrak ${res.jumlah} potongan kode (commit ${res.commit}) -> ${outJsonPath}`);
}
