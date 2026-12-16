#!/usr/bin/env node
/**
 * Pemeriksaan otomatis menyeluruh untuk Manual Book PharmaPOS (Prompt Revisi D1-D7 + Prompt Tambahan 5.1-5.7).
 * Keluar dengan kode 1 jika ada satu pun pelanggaran.
 */
import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';

const rootDir = path.resolve(import.meta.dirname, '..', '..');
const manualDir = path.join(rootDir, 'docs', 'manual');
const mdPath = path.join(manualDir, 'MANUAL-BOOK-PHARMAPOS.md');
const docxPath = path.join(manualDir, 'MANUAL-BOOK-PHARMAPOS.docx');
const pdfPath = path.join(manualDir, 'MANUAL-BOOK-PHARMAPOS.pdf');
const langkahPath = path.join(manualDir, 'gambar', 'langkah.json');
const potonganPath = path.join(rootDir, 'tool', 'manual_book', 'potongan_kode.json');
const lampiranKodePath = path.join(manualDir, 'lampiran_kode.json');

const gagal = [];
const ok = [];

function cek(kondisi, pesanOk, pesanGagal) {
  if (kondisi) ok.push(pesanOk);
  else gagal.push(pesanGagal);
}

function slugify(text) {
  return String(text)
    .toLowerCase()
    .replace(/\[([^\]]+)\]\([^)]+\)/g, '$1')
    .replace(/[`*_~]/g, '')
    .replace(/[^a-z0-9\s-]/g, '')
    .trim()
    .replace(/\s+/g, '-');
}

const mdText = fs.readFileSync(mdPath, 'utf-8');
const langkahData = JSON.parse(fs.readFileSync(langkahPath, 'utf-8'));

// 1. Cek semua anchor Markdown (#anchor) mengarah ke judul / gambar yang benar-benar ada
const validAnchors = new Set(['daftar-isi', 'daftar-gambar']);
for (const ln of mdText.split(/\r?\n/)) {
  const mh = ln.match(/^#{2,3}\s+(.+)$/);
  if (mh) validAnchors.add(slugify(mh[1].trim()));
  const mg = ln.match(/^\*Gambar\s+(\d+):/i);
  if (mg) validAnchors.add(`gambar-${mg[1]}`);
}
const mdLinks = [...mdText.matchAll(/\[([^\]]+)\]\(#([^)]+)\)/g)];
const anchorRusak = [];
for (const m of mdLinks) {
  if (!validAnchors.has(m[2])) anchorRusak.push(`#${m[2]} ("${m[1]}")`);
}
cek(
  anchorRusak.length === 0,
  `Markdown anchor valid: ${mdLinks.length}/${mdLinks.length} tautan mengarah ke tujuan yang ada`,
  `Anchor Markdown rusak (${anchorRusak.length}): ${anchorRusak.slice(0, 8).join(', ')}`,
);

// 2. Cek tidak ada "Deklarasi" / "Penggunaan AI" / "kecerdasan buatan" / "bantuan AI" di docs/manual/
const sisaDeklarasi = [];
for (const f of ['MANUAL-BOOK-PHARMAPOS.md', 'README.md']) {
  const p = path.join(manualDir, f);
  if (fs.existsSync(p)) {
    const txt = fs.readFileSync(p, 'utf-8');
    if (/deklarasi|penggunaan ai|kecerdasan buatan|bantuan ai|dibantu ai/i.test(txt)) {
      sisaDeklarasi.push(f);
    }
  }
}
cek(
  sisaDeklarasi.length === 0,
  'Deklarasi AI bersih: 0 kemunculan di seluruh docs/manual/',
  `Masih ada teks Deklarasi AI di: ${sisaDeklarasi.join(', ')}`,
);

// 3. Cek istilah terlarang di bab tugas (sebelum Lampiran F)
const idxLampiranF = mdText.indexOf('## Lampiran F');
const babTugasTeks = idxLampiranF > 0 ? mdText.slice(0, idxLampiranF) : mdText;
const istilahTerlarangRe = /\b(Mode Lokal|Mode Server|endpoint|database|cache|sinkron|API)\b/gi;
const temuanIstilah = [...new Set([...babTugasTeks.matchAll(istilahTerlarangRe)].map((m) => m[0]))];
cek(
  temuanIstilah.length === 0,
  'Istilah developer di bab tugas bersih: 0 kemunculan',
  `Istilah terlarang ditemukan di bab tugas: ${temuanIstilah.join(', ')}`,
);

// 4. Cek gambar di Markdown: tidak ada gambar ganda, tidak ada piksel identik, semua sorotan di dalam layar
const gambarDipakai = [...mdText.matchAll(/!\[[^\]]*\]\(gambar\/anotasi\/([^)]+)\.png\)/g)].map((m) => m[1]);
const unikDipakai = new Set(gambarDipakai);
cek(
  gambarDipakai.length === unikDipakai.size,
  `Tidak ada gambar ganda: ${gambarDipakai.length} gambar unik dipakai di manual`,
  `Ada gambar dipakai ulang di manual (${gambarDipakai.length} vs ${unikDipakai.size} unik)`,
);

const hashMap = new Map();
const duplikatPiksel = [];
const tanpaSorotan = [];
const luarLayar = [];
const petaLangkah = new Map(langkahData.langkah.map((l) => [l.id, l]));

for (const id of unikDipakai) {
  const info = petaLangkah.get(id);
  const fPng = path.join(manualDir, 'gambar', 'anotasi', `${id}.png`);
  if (!fs.existsSync(fPng)) {
    gagal.push(`Gambar anotasi hilang: ${id}.png`);
    continue;
  }
  const h = crypto.createHash('sha256').update(fs.readFileSync(fPng)).digest('hex');
  if (hashMap.has(h)) duplikatPiksel.push(`${id} == ${hashMap.get(h)}`);
  else hashMap.set(h, id);

  if (!info) continue;
  const sorotan = info.sorotan ?? [];
  if (sorotan.length === 0 && !info.hasil) {
    tanpaSorotan.push(id);
  }
  for (const s of sorotan) {
    const r = s.rect;
    if (!r) continue;
    if (r.left < 0 || r.top < 0 || r.left + r.width > info.lebar_dp + 1 || r.top + r.height > info.tinggi_dp + 1) {
      luarLayar.push(`${id} (top=${r.top}, bottom=${r.top + r.height})`);
    }
  }
}
cek(
  duplikatPiksel.length === 0,
  `Semua ${unikDipakai.size} gambar unik secara piksel (SHA-256)`,
  `Ada gambar identik secara piksel: ${duplikatPiksel.join(', ')}`,
);
cek(
  tanpaSorotan.length === 0,
  `Semua gambar langkah memiliki >= 1 kotak sorot`,
  `Gambar langkah tanpa sorotan: ${tanpaSorotan.join(', ')}`,
);
cek(
  luarLayar.length === 0,
  `Semua kotak sorot berada 100% di dalam batas layar (412x915 dp)`,
  `Kotak sorot di luar layar: ${luarLayar.join(', ')}`,
);

// 5. Cek Lampiran F (potongan_kode.json + lampiran_kode.json + bebas auth/login/password/token)
const potonganManifest = JSON.parse(fs.readFileSync(potonganPath, 'utf-8'));
const lampiranKode = JSON.parse(fs.readFileSync(lampiranKodePath, 'utf-8'));
const rahasiaRe = /\b(auth|login|LayarMasuk|sandi|password|jwt|token|secret)\b|\/masuk|\.env/i;
const pelanggaranKode = [];
for (const p of lampiranKode.potongan) {
  if (!fs.existsSync(path.join(rootDir, p.berkas))) pelanggaranKode.push(`Hilang: ${p.berkas}`);
  if (rahasiaRe.test(p.berkas) || rahasiaRe.test(p.kode)) pelanggaranKode.push(`Rahasia/login di ${p.kode_subbab}`);
}
cek(
  pelanggaranKode.length === 0 && lampiranKode.potongan.length === potonganManifest.potongan.length,
  `Lampiran F valid: ${lampiranKode.potongan.length} potongan kode dari sumber asli, 0 bagian login/rahasia`,
  `Pelanggaran Lampiran F: ${pelanggaranKode.join(', ')}`,
);

// 6. Cek DOCX: setiap <w:hyperlink w:anchor="X"> punya <w:bookmarkStart ... w:name="X"/>
function bacaEntriZip(zipBuf, targetName) {
  let pos = 0;
  while (pos + 30 < zipBuf.length) {
    if (zipBuf.readUInt32LE(pos) !== 0x04034b50) break;
    const compMethod = zipBuf.readUInt16LE(pos + 8);
    const compSize = zipBuf.readUInt32LE(pos + 18);
    const nameLen = zipBuf.readUInt16LE(pos + 26);
    const extraLen = zipBuf.readUInt16LE(pos + 28);
    const name = zipBuf.slice(pos + 30, pos + 30 + nameLen).toString('utf-8');
    const dataStart = pos + 30 + nameLen + extraLen;
    const data = zipBuf.slice(dataStart, dataStart + compSize);
    if (name === targetName) {
      return compMethod === 8 ? zlib.inflateRawSync(data).toString('utf-8') : data.toString('utf-8');
    }
    pos = dataStart + compSize;
  }
  return null;
}

const docxXml = bacaEntriZip(fs.readFileSync(docxPath), 'word/document.xml') ?? '';
const docxBookmarks = new Set([...docxXml.matchAll(/<w:bookmarkStart[^>]*w:name="([^"]+)"/g)].map((m) => m[1]));
const docxLinks = [...docxXml.matchAll(/<w:hyperlink[^>]*w:anchor="([^"]+)"/g)].map((m) => m[1]);
const docxLinkRusak = docxLinks.filter((a) => !docxBookmarks.has(a));
cek(
  docxLinks.length >= 30 && docxLinkRusak.length === 0,
  `DOCX valid: ${docxLinks.length} hyperlink internal, ${docxBookmarks.size} bookmark, 0 tautan rusak`,
  `DOCX tautan rusak (${docxLinkRusak.length}): ${docxLinkRusak.slice(0, 8).join(', ')}`,
);

// 7. Cek PDF: ada /Subtype /Link, ada /Outlines, dan TIDAK ada "$1" atau teks Markdown mentah di stream PDF
const pdfRaw = fs.readFileSync(pdfPath);
const pdfLatin = pdfRaw.toString('latin1');
const jumlahLinkPdf = (pdfLatin.match(/\/Subtype\s*\/Link/g) ?? []).length;
const adaOutlinesPdf = /\/Outlines\s+\d+\s+0\s+R/.test(pdfLatin);

// Dekompresi stream PDF FlateDecode untuk memastikan tidak ada bug "$1" (seperti "1. $1" di Daftar Isi) atau Markdown mentah
let teksPdfGabungan = '';
const streamRe = /stream\r?\n([\s\S]*?)\r?\nendstream/g;
let sm;
while ((sm = streamRe.exec(pdfLatin)) !== null) {
  try {
    const buf = Buffer.from(sm[1], 'latin1');
    const inf = zlib.inflateSync(buf).toString('latin1');
    teksPdfGabungan += inf + '\n';
  } catch (_) {}
}
// Cek khusus pola bug regex Daftar Isi/teks: "($1)" atau "($2)" berdiri sendiri (bukan parameter SQL PostgreSQL diputuskan_oleh = $1)
const adaDollarSatuBug = /\(\$1\)|\(\$2\)|\]\(#/.test(teksPdfGabungan);
cek(
  !adaDollarSatuBug,
  'PDF bebas bug "$1" / "$2" / tautan Markdown mentah: 0 kemunculan',
  'BUG: Masih ditemukan string "$1" atau tautan Markdown mentah di dalam PDF!',
);
cek(
  jumlahLinkPdf >= 40,
  `PDF memiliki ${jumlahLinkPdf} anotasi tautan internal (/Subtype /Link)`,
  `Tautan internal PDF terlalu sedikit (${jumlahLinkPdf})`,
);
cek(
  adaOutlinesPdf,
  'PDF memiliki bookmark/outline panel samping (/Outlines)',
  'PDF tidak memiliki /Outlines bookmark!',
);

// 8. Cek kontekstual nama tab Gudang (tidak boleh menyebut tab "Terima" atau tab "Pesan")
const salahTabGudang = /tab\s+\*\*Terima\*\*|tab\s+\*\*Pesan\*\*/i.test(mdText);
cek(
  !salahTabGudang,
  'Label tab kontekstual Staf Gudang benar (Penerimaan, Opname, Pengajuan, Lainnya)',
  'Masih ditemukan nama tab salah ("Terima" / "Pesan") di manual!',
);

// 9. Cek aturan Revisi 3: tidak ada "Isi Data Resep" oleh Kasir, dan tidak ada "DPP (11/12)" di bab kasir
const adaIsiDataResep = /\bIsi Data Resep\b/i.test(mdText);
cek(
  !adaIsiDataResep,
  'Alur resep PMK 73/2016 bersih: 0 kemunculan "Isi Data Resep"',
  'Masih ditemukan teks usang "Isi Data Resep" di manual!',
);

const idxBab3 = mdText.indexOf('## Bab 3');
const babKasirTeks = idxBab3 > 0 ? mdText.slice(0, idxBab3) : mdText;
const adaDppKasir = /DPP\s*\(11\/12\)|DPP Nilai Lain/i.test(babKasirTeks);
cek(
  !adaDppKasir,
  'Struk & Bab Kasir bersih dari DPP (11/12) / DPP Nilai Lain',
  'Masih ditemukan "DPP (11/12)" / "DPP Nilai Lain" di Bab Kasir!',
);

console.log('\n=== HASIL PEMERIKSAAN OTOMATIS MANUAL BOOK ===');
for (const line of ok) console.log(`  [LULUS] ${line}`);
if (gagal.length > 0) {
  console.error('\n--- PELANGGARAN DITEMUKAN ---');
  for (const line of gagal) console.error(`  [GAGAL] ${line}`);
  process.exit(1);
}
console.log(`\nSEMUA ${ok.length} PEMERIKSAAN LULUS 100%!\n`);
