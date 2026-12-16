#!/usr/bin/env node
/**
 * Memeriksa kecocokan nama tombol/menu bercetak tebal di docs/manual/MANUAL-BOOK-PHARMAPOS.md
 * terhadap teks nyata pada kode sumber mobile/lib/.
 */
import fs from 'node:fs';
import path from 'node:path';

const ROOT = path.resolve(process.cwd());
const MD_PATH = path.join(ROOT, 'docs', 'manual', 'MANUAL-BOOK-PHARMAPOS.md');
const LIB_DIR = path.join(ROOT, 'mobile', 'lib');

function kumpulkanDart(dir, hasil = []) {
  for (const ent of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, ent.name);
    if (ent.isDirectory()) kumpulkanDart(p, hasil);
    else if (ent.name.endsWith('.dart')) hasil.push(p);
  }
  return hasil;
}

if (!fs.existsSync(MD_PATH)) {
  console.error('Manual belum ditemukan:', MD_PATH);
  process.exit(1);
}

const semuaKode = kumpulkanDart(LIB_DIR)
  .map((f) => fs.readFileSync(f, 'utf8'))
  .join('\n');

const md = fs.readFileSync(MD_PATH, 'utf8');

// Hanya periksa teks tebal yang langsung mengikuti kata kerja aksi UI
// (Ketuk, Pilih, Tekan, tombol, tab, menu, sakelar)
const polaAksi = /(?:Ketuk|Pilih|Tekan|tombol|tab|menu|sakelar|ikon)\s+(?:tombol\s+|tab\s+|menu\s+|chip\s+|pilihan\s+)?\*\*([^*\n]{2,50})\*\*/gi;

const ditemukan = new Set();
let m;
while ((m = polaAksi.exec(md)) !== null) {
  const teks = m[1].trim();
  // Abaikan contoh dinamis berisi "..." atau angka nominal spesifik seperti "Bayar Rp48.500"
  if (teks.includes('…') || teks.includes('...') || /Rp\s*\d/.test(teks)) continue;
  ditemukan.add(teks);
}

const cocok = [];
const tidakCocok = [];
for (const label of [...ditemukan].sort()) {
  if (semuaKode.includes(label)) {
    cocok.push(label);
  } else {
    tidakCocok.push(label);
  }
}

console.log(`Total label tombol/menu diperiksa : ${ditemukan.size}`);
console.log(`Cocok persis di mobile/lib        : ${cocok.length}`);
console.log(`Tidak ditemukan persis            : ${tidakCocok.length}`);
if (tidakCocok.length > 0) {
  console.log('\nDaftar label yang perlu dicek:');
  for (const t of tidakCocok) {
    console.log(`  - ${t}`);
  }
  process.exitCode = 1;
} else {
  console.log('\nSemua label tombol/menu 100% cocok dengan kode aplikasi!');
}
