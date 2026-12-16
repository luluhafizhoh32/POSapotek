#!/usr/bin/env node
/**
 * Pembangun file Microsoft Word (.docx) siap cetak A4 dari docs/manual/MANUAL-BOOK-PHARMAPOS.md
 * Fitur:
 * - Sampul berlogo PharmaPOS
 * - Gaya Heading1/Heading2/Heading3 bawaan Word + bookmark setiap bab, tugas, dan gambar
 * - Tautan <w:hyperlink w:anchor="..."> yang bisa diklik di Daftar Isi, Daftar Gambar, dan rujukan silang
 * - Kotak Perhatian / Tips / Info berwarna
 * - Blok kode monospace Consolas bernomor baris untuk Lampiran F (Potongan Source Code)
 * - Header & Footer dengan nomor halaman otomatis (PAGE / NUMPAGES)
 *
 * Jalankan: node tool/manual_book/bangun_docx.mjs
 */
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';

const rootDir = path.resolve(import.meta.dirname, '..', '..');
const manualDir = path.join(rootDir, 'docs', 'manual');
const mdPath = path.join(manualDir, 'MANUAL-BOOK-PHARMAPOS.md');
const outPath = path.join(manualDir, 'MANUAL-BOOK-PHARMAPOS.docx');
const logoPath = path.join(rootDir, 'mobile', 'assets', 'ikon', 'PharmaPOS-logo-ikon-2048.png');

const mdText = fs.readFileSync(mdPath, 'utf-8');

export function slugify(text) {
  return String(text)
    .toLowerCase()
    .replace(/\[([^\]]+)\]\([^)]+\)/g, '$1')
    .replace(/[`*_~]/g, '')
    .replace(/[^a-z0-9\s-]/g, '')
    .trim()
    .replace(/\s+/g, '-');
}

// ---------- Penulis ZIP minimal (DEFLATE, valid untuk MS Word OOXML) ----------
const crcTable = new Uint32Array(256);
for (let n = 0; n < 256; n++) {
  let c = n;
  for (let k = 0; k < 8; k++) c = (c & 1) ? (0xedb88320 ^ (c >>> 1)) : (c >>> 1);
  crcTable[n] = c >>> 0;
}
function crc32(buf) {
  let c = 0xffffffff;
  for (let i = 0; i < buf.length; i++) c = crcTable[(c ^ buf[i]) & 0xff] ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
}
function buildZip(entries) {
  const localParts = [];
  const centralParts = [];
  let offset = 0;
  for (const { name, data } of entries) {
    const nameBuf = Buffer.from(name, 'utf-8');
    const rawBuf = Buffer.isBuffer(data) ? data : Buffer.from(data, 'utf-8');
    const compBuf = zlib.deflateRawSync(rawBuf);
    const crc = crc32(rawBuf);

    const lh = Buffer.alloc(30);
    lh.writeUInt32LE(0x04034b50, 0);
    lh.writeUInt16LE(20, 4);
    lh.writeUInt16LE(0, 6);
    lh.writeUInt16LE(8, 8);
    lh.writeUInt16LE(0, 10);
    lh.writeUInt16LE(0, 12);
    lh.writeUInt32LE(crc, 14);
    lh.writeUInt32LE(compBuf.length, 18);
    lh.writeUInt32LE(rawBuf.length, 22);
    lh.writeUInt16LE(nameBuf.length, 26);
    lh.writeUInt16LE(0, 28);
    localParts.push(lh, nameBuf, compBuf);

    const ch = Buffer.alloc(46);
    ch.writeUInt32LE(0x02014b50, 0);
    ch.writeUInt16LE(20, 4);
    ch.writeUInt16LE(20, 6);
    ch.writeUInt16LE(0, 8);
    ch.writeUInt16LE(8, 10);
    ch.writeUInt16LE(0, 12);
    ch.writeUInt16LE(0, 14);
    ch.writeUInt32LE(crc, 16);
    ch.writeUInt32LE(compBuf.length, 20);
    ch.writeUInt32LE(rawBuf.length, 24);
    ch.writeUInt16LE(nameBuf.length, 28);
    ch.writeUInt16LE(0, 30);
    ch.writeUInt16LE(0, 32);
    ch.writeUInt16LE(0, 34);
    ch.writeUInt16LE(0, 36);
    ch.writeUInt32LE(0, 38);
    ch.writeUInt32LE(offset, 42);
    centralParts.push(ch, nameBuf);

    offset += lh.length + nameBuf.length + compBuf.length;
  }
  const centralSize = centralParts.reduce((s, b) => s + b.length, 0);
  const eocd = Buffer.alloc(22);
  eocd.writeUInt32LE(0x06054b50, 0);
  eocd.writeUInt16LE(0, 4);
  eocd.writeUInt16LE(0, 6);
  eocd.writeUInt16LE(entries.length, 8);
  eocd.writeUInt16LE(entries.length, 10);
  eocd.writeUInt32LE(centralSize, 12);
  eocd.writeUInt32LE(offset, 16);
  eocd.writeUInt16LE(0, 20);

  return Buffer.concat([...localParts, ...centralParts, eocd]);
}

function escXml(s) {
  return String(s)
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&apos;');
}

function pngDimensions(buf) {
  return { w: buf.readUInt32BE(16), h: buf.readUInt32BE(20) };
}

let nextBookmarkId = 1;
const createdBookmarks = new Set();
let internalLinkCount = 0;

function sanitizeBookmarkName(name) {
  // Word bookmark names: max 40 chars, alphanumeric + underscore, start with letter
  let clean = String(name).replace(/[^a-zA-Z0-9_]/g, '_');
  if (!/^[a-zA-Z]/.test(clean)) clean = `bm_${clean}`;
  return clean.slice(0, 40);
}

function wrapBookmark(innerXml, rawAnchor) {
  if (!rawAnchor) return innerXml;
  const bmName = sanitizeBookmarkName(rawAnchor);
  if (createdBookmarks.has(bmName)) return innerXml;
  createdBookmarks.add(bmName);
  const id = nextBookmarkId++;
  return `<w:bookmarkStart w:id="${id}" w:name="${bmName}"/>${innerXml}<w:bookmarkEnd w:id="${id}"/>`;
}

function renderInlinePlain(text, baseOpts = {}) {
  const tokens = [];
  const regex = /(\*\*[^*]+\*\*|\*[^*]+\*|`[^`]+`)/g;
  let last = 0;
  let m;
  while ((m = regex.exec(text)) !== null) {
    if (m.index > last) tokens.push({ text: text.slice(last, m.index) });
    const raw = m[0];
    if (raw.startsWith('**')) tokens.push({ text: raw.slice(2, -2), bold: true });
    else if (raw.startsWith('*')) tokens.push({ text: raw.slice(1, -1), italic: true });
    else if (raw.startsWith('`')) tokens.push({ text: raw.slice(1, -1), code: true });
    last = m.index + raw.length;
  }
  if (last < text.length) tokens.push({ text: text.slice(last) });

  return tokens
    .map((t) => {
      const rPr = [];
      const font = t.code ? 'Consolas' : (baseOpts.font ?? 'Segoe UI');
      rPr.push(`<w:rFonts w:ascii="${font}" w:hAnsi="${font}" w:cs="${font}"/>`);
      if (t.bold || baseOpts.bold) rPr.push('<w:b/>');
      if (t.italic || baseOpts.italic) rPr.push('<w:i/>');
      if (baseOpts.underline) rPr.push('<w:u w:val="single"/>');
      if (t.code) {
        rPr.push('<w:color w:val="047857"/>');
        rPr.push('<w:shd w:val="clear" w:color="auto" w:fill="ECFDF5"/>');
        rPr.push(`<w:sz w:val="${baseOpts.size ? baseOpts.size - 2 : 18}"/>`);
      } else {
        if (baseOpts.color) rPr.push(`<w:color w:val="${baseOpts.color}"/>`);
        if (baseOpts.size) rPr.push(`<w:sz w:val="${baseOpts.size}"/>`);
      }
      return `<w:r><w:rPr>${rPr.join('')}</w:rPr><w:t xml:space="preserve">${escXml(t.text)}</w:t></w:r>`;
    })
    .join('');
}

// Render inline Markdown termasuk hyperlink internal [Teks](#anchor) -> <w:hyperlink w:anchor="...">
function renderRuns(text, baseOpts = {}) {
  const linkRe = /\[([^\]]+)\]\(#([^)]+)\)/g;
  let last = 0;
  let out = '';
  let m;
  while ((m = linkRe.exec(text)) !== null) {
    if (m.index > last) {
      out += renderInlinePlain(text.slice(last, m.index), baseOpts);
    }
    const label = m[1];
    const anchor = sanitizeBookmarkName(m[2]);
    internalLinkCount++;
    out += `<w:hyperlink w:anchor="${anchor}" w:history="1">${renderInlinePlain(label, {
      ...baseOpts,
      color: '047857',
      underline: true,
    })}</w:hyperlink>`;
    last = m.index + m[0].length;
  }
  if (last < text.length) {
    out += renderInlinePlain(text.slice(last), baseOpts);
  }
  return out;
}

function paragraph(innerXml, opts = {}) {
  const pPr = [];
  if (opts.style) pPr.push(`<w:pStyle w:val="${opts.style}"/>`);
  if (opts.align) pPr.push(`<w:jc w:val="${opts.align}"/>`);
  if (opts.before != null || opts.after != null || opts.line != null) {
    pPr.push(
      `<w:spacing${opts.before != null ? ` w:before="${opts.before}"` : ''}${opts.after != null ? ` w:after="${opts.after}"` : ''}${opts.line != null ? ` w:line="${opts.line}" w:lineRule="auto"` : ''}/>`,
    );
  }
  if (opts.indentLeft != null) {
    pPr.push(`<w:ind w:left="${opts.indentLeft}"${opts.hanging != null ? ` w:hanging="${opts.hanging}"` : ''}/>`);
  }
  if (opts.borderBottom) {
    pPr.push(`<w:pBdr><w:bottom w:val="single" w:sz="10" w:space="4" w:color="${opts.borderBottom}"/></w:pBdr>`);
  }
  if (opts.keepNext) pPr.push('<w:keepNext/>');
  if (opts.pageBreakBefore) pPr.push('<w:pageBreakBefore/>');
  return `<w:p>${pPr.length ? `<w:pPr>${pPr.join('')}</w:pPr>` : ''}${innerXml}</w:p>`;
}

// ---------- Media tracking ----------
const mediaFiles = [];
let nextRelId = 20;
let nextDocPrId = 1;

function addImageAbs(fullPath) {
  const buf = fs.readFileSync(fullPath);
  const { w, h } = pngDimensions(buf);
  const ext = path.extname(fullPath).slice(1).toLowerCase() || 'png';
  const fileName = `image${mediaFiles.length + 1}.${ext}`;
  const rId = `rId${nextRelId++}`;
  mediaFiles.push({ rId, zipPath: `word/media/${fileName}`, target: `media/${fileName}`, buf, w, h });
  return { rId, w, h };
}

function imageDrawingRun(img, widthInches, borderHex = 'CBD5E1') {
  const cx = Math.round(widthInches * 914400);
  const cy = Math.round((cx * img.h) / img.w);
  const id = nextDocPrId++;
  const lineXml = borderHex
    ? `<a:ln w="9525"><a:solidFill><a:srgbClr val="${borderHex}"/></a:solidFill></a:ln>`
    : '<a:ln><a:noFill/></a:ln>';
  return `<w:r><w:drawing><wp:inline distT="0" distB="0" distL="0" distR="0" xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing"><wp:extent cx="${cx}" cy="${cy}"/><wp:docPr id="${id}" name="Gambar ${id}"/><wp:cNvGraphicFramePr><a:graphicFrameLocks xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" noChangeAspect="1"/></wp:cNvGraphicFramePr><a:graphic xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main"><a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture"><pic:pic xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture"><pic:nvPicPr><pic:cNvPr id="${id}" name="Gambar ${id}"/><pic:cNvPicPr/></pic:nvPicPr><pic:blipFill><a:blip r:embed="${img.rId}" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"/><a:stretch><a:fillRect/></a:stretch></pic:blipFill><pic:spPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="${cx}" cy="${cy}"/></a:xfrm><a:prstGeom prst="rect"><a:avLst/></a:prstGeom>${lineXml}</pic:spPr></pic:pic></a:graphicData></a:graphic></wp:inline></w:drawing></w:r>`;
}

function renderCallout(text) {
  let fill = 'EFF6FF';
  let border = '2563EB';
  let textColor = '1E3A8A';
  if (text.includes('Perhatian')) {
    fill = 'FEF3C7';
    border = 'D97706';
    textColor = '78350F';
  } else if (text.includes('Tips')) {
    fill = 'ECFDF5';
    border = '059669';
    textColor = '065F46';
  }
  const totalW = 9638;
  return `<w:tbl><w:tblPr><w:tblW w:w="${totalW}" w:type="dxa"/><w:tblBorders><w:top w:val="single" w:sz="4" w:color="${border}"/><w:bottom w:val="single" w:sz="4" w:color="${border}"/><w:left w:val="single" w:sz="24" w:color="${border}"/><w:right w:val="single" w:sz="4" w:color="${border}"/></w:tblBorders></w:tblPr><w:tblGrid><w:gridCol w:w="${totalW}"/></w:tblGrid><w:tr><w:tc><w:tcPr><w:tcW w:w="${totalW}" w:type="dxa"/><w:shd w:val="clear" w:color="auto" w:fill="${fill}"/><w:tcMar><w:top w:w="110" w:type="dxa"/><w:bottom w:w="110" w:type="dxa"/><w:left w:w="180" w:type="dxa"/><w:right w:w="160" w:type="dxa"/></w:tcMar></w:tcPr>${paragraph(
    renderRuns(text, { color: textColor, size: 20 }),
    { before: 0, after: 0, line: 270 },
  )}</w:tc></w:tr></w:tbl>${paragraph('', { before: 0, after: 80 })}`;
}

function renderCodeBlock(codeLines) {
  const totalW = 9638;
  const paras = codeLines
    .map((ln) =>
      paragraph(
        `<w:r><w:rPr><w:rFonts w:ascii="Consolas" w:hAnsi="Consolas" w:cs="Consolas"/><w:sz w:val="17"/><w:color w:val="0F172A"/></w:rPr><w:t xml:space="preserve">${escXml(ln)}</w:t></w:r>`,
        { before: 0, after: 0, line: 230 },
      ),
    )
    .join('');
  return `<w:tbl><w:tblPr><w:tblW w:w="${totalW}" w:type="dxa"/><w:tblBorders><w:top w:val="single" w:sz="4" w:color="CBD5E1"/><w:bottom w:val="single" w:sz="4" w:color="CBD5E1"/><w:left w:val="single" w:sz="16" w:color="047857"/><w:right w:val="single" w:sz="4" w:color="CBD5E1"/></w:tblBorders></w:tblPr><w:tblGrid><w:gridCol w:w="${totalW}"/></w:tblGrid><w:tr><w:tc><w:tcPr><w:tcW w:w="${totalW}" w:type="dxa"/><w:shd w:val="clear" w:color="auto" w:fill="F8FAFC"/><w:tcMar><w:top w:w="100" w:type="dxa"/><w:bottom w:w="100" w:type="dxa"/><w:left w:w="140" w:type="dxa"/><w:right w:w="120" w:type="dxa"/></w:tcMar></w:tcPr>${paras}</w:tc></w:tr></w:tbl>${paragraph('', { before: 0, after: 100 })}`;
}

function renderTable(rows) {
  const colCount = rows[0].length;
  const totalTwips = 9638;
  const colW = Math.floor(totalTwips / colCount);
  const grid = Array.from({ length: colCount }, () => `<w:gridCol w:w="${colW}"/>`).join('');

  const trs = rows
    .map((cells, rIdx) => {
      const isHeader = rIdx === 0;
      const fill = isHeader ? '047857' : (rIdx % 2 === 0 ? 'F8FAFC' : 'FFFFFF');
      const tds = cells
        .map((cell) => {
          const textRuns = renderRuns(cell.trim(), {
            bold: isHeader,
            color: isHeader ? 'FFFFFF' : '1E293B',
            size: isHeader ? 20 : 19,
          });
          return `<w:tc><w:tcPr><w:tcW w:w="${colW}" w:type="dxa"/><w:shd w:val="clear" w:color="auto" w:fill="${fill}"/><w:tcMar><w:top w:w="80" w:type="dxa"/><w:bottom w:w="80" w:type="dxa"/><w:left w:w="110" w:type="dxa"/><w:right w:w="110" w:type="dxa"/></w:tcMar></w:tcPr>${paragraph(textRuns, { before: 0, after: 0, line: 260 })}</w:tc>`;
        })
        .join('');
      return `<w:tr>${isHeader ? '<w:trPr><w:tblHeader/></w:trPr>' : ''}${tds}</w:tr>`;
    })
    .join('');

  return `<w:tbl><w:tblPr><w:tblW w:w="${totalTwips}" w:type="dxa"/><w:tblBorders><w:top w:val="single" w:sz="6" w:color="CBD5E1"/><w:bottom w:val="single" w:sz="6" w:color="CBD5E1"/><w:left w:val="single" w:sz="6" w:color="CBD5E1"/><w:right w:val="single" w:sz="6" w:color="CBD5E1"/><w:insideH w:val="single" w:sz="4" w:color="E2E8F0"/><w:insideV w:val="single" w:sz="4" w:color="E2E8F0"/></w:tblBorders></w:tblPr><w:tblGrid>${grid}</w:tblGrid>${trs}</w:tbl>${paragraph('', { before: 0, after: 100 })}`;
}

// ---------- Bangun Isi Dokumen (Sampul + Konten Markdown) ----------
const bodyParts = [];

// Halaman Sampul
bodyParts.push(paragraph('', { before: 320, after: 160 }));
if (fs.existsSync(logoPath)) {
  const logoImg = addImageAbs(logoPath);
  bodyParts.push(paragraph(imageDrawingRun(logoImg, 1.35, null), { align: 'center', before: 120, after: 200 }));
}
bodyParts.push(
  `<w:tbl><w:tblPr><w:tblW w:w="9638" w:type="dxa"/><w:tblBorders><w:top w:val="none"/><w:bottom w:val="none"/><w:left w:val="none"/><w:right w:val="none"/></w:tblBorders></w:tblPr><w:tblGrid><w:gridCol w:w="9638"/></w:tblGrid><w:tr><w:tc><w:tcPr><w:tcW w:w="9638" w:type="dxa"/><w:shd w:val="clear" w:color="auto" w:fill="047857"/><w:tcMar><w:top w:w="340" w:type="dxa"/><w:bottom w:w="340" w:type="dxa"/><w:left w:w="340" w:type="dxa"/><w:right w:w="340" w:type="dxa"/></w:tcMar></w:tcPr>${paragraph(
    renderRuns('BUKU PANDUAN PENGGUNA (MANUAL BOOK)', { bold: true, color: 'A7F3D0', size: 22 }),
    { align: 'center', before: 0, after: 90 },
  )}${paragraph(
    renderRuns('PharmaPOS', { bold: true, color: 'FFFFFF', size: 56 }),
    { align: 'center', before: 0, after: 90 },
  )}${paragraph(
    renderRuns('Aplikasi Kasir, Stok Obat (FEFO), dan Keuangan Apotek', { color: 'ECFDF5', size: 26 }),
    { align: 'center', before: 0, after: 0 },
  )}</w:tc></w:tr></w:tbl>`,
);
bodyParts.push(paragraph('', { before: 220, after: 100 }));
bodyParts.push(
  paragraph(
    renderRuns('Panduan Bergambar Langkah demi Langkah untuk Pengguna Awam', { bold: true, color: '0F172A', size: 26 }),
    { align: 'center', before: 100, after: 180 },
  ),
);
bodyParts.push(
  renderTable([
    ['Informasi Dokumen', 'Keterangan'],
    ['Versi Aplikasi', 'PharmaPOS v1.0.0'],
    ['Tanggal Pembaruan', '16 Desember 2026'],
    ['Peran Pengguna', 'Kasir · Apoteker (APA) · Staf Gudang · Pemilik Apotek (Owner)'],
    ['Cakupan Panduan', 'Memulai, Kasir & FEFO, Apoteker (Pengesahan & Cek AI), Gudang, Pemilik, Pengaturan & Kartu Stok, Lampiran Kode'],
  ]),
);

const lines = mdText.split(/\r?\n/);
let i = 0;
let skipHeaderMeta = true;
let firstH2 = true;

while (i < lines.length) {
  const line = lines[i];
  const trimmed = line.trim();

  if (trimmed === '' || trimmed === '---') {
    i++;
    continue;
  }

  if (skipHeaderMeta && trimmed.startsWith('# ')) {
    skipHeaderMeta = false;
    i++;
    while (
      i < lines.length &&
      (lines[i].trim() === '' ||
        lines[i].trim().startsWith('**Aplikasi') ||
        lines[i].trim().startsWith('- **Versi') ||
        lines[i].trim().startsWith('- **Tanggal') ||
        lines[i].trim().startsWith('- **Peran') ||
        lines[i].trim().startsWith('- **Format') ||
        lines[i].trim() === '---')
    ) {
      i++;
    }
    continue;
  }

  // Blok kode fenced (```dart / ```sql / ```typescript)
  if (trimmed.startsWith('```')) {
    const codeLines = [];
    i++;
    while (i < lines.length && !lines[i].trim().startsWith('```')) {
      codeLines.push(lines[i]);
      i++;
    }
    i++; // tutup ```
    if (codeLines.length > 0) {
      bodyParts.push(renderCodeBlock(codeLines));
    }
    continue;
  }

  // Gambar Markdown
  const imgMatch = trimmed.match(/^!\[([^\]]*)\]\(([^)]+)\)$/);
  if (imgMatch) {
    const altText = imgMatch[1].trim();
    const relSrc = imgMatch[2].trim();
    const absSrc = path.join(manualDir, relSrc);
    if (fs.existsSync(absSrc)) {
      const img = addImageAbs(absSrc);
      bodyParts.push(
        paragraph(imageDrawingRun(img, 2.85, 'CBD5E1'), {
          align: 'center',
          before: 130,
          after: 50,
          keepNext: true,
        }),
      );
      if (i + 1 < lines.length && lines[i + 1].trim().startsWith('*Gambar ')) {
        i++;
        const cap = lines[i].trim().replace(/^\*|\*$/g, '');
        const gNum = cap.match(/^Gambar\s+(\d+)/i);
        const bmAnchor = gNum ? `gambar-${gNum[1]}` : null;
        bodyParts.push(
          paragraph(wrapBookmark(renderRuns(cap, { italic: true, color: '475569', size: 18 }), bmAnchor), {
            align: 'center',
            before: 0,
            after: 160,
          }),
        );
      } else if (altText) {
        bodyParts.push(
          paragraph(renderRuns(altText, { italic: true, color: '475569', size: 18 }), {
            align: 'center',
            before: 0,
            after: 160,
          }),
        );
      }
    }
    i++;
    continue;
  }

  // Heading 2 -> Word Heading2 + bookmark
  if (trimmed.startsWith('## ')) {
    const title = trimmed.slice(3).trim();
    const bm = slugify(title);
    const shouldBreak =
      firstH2 ||
      title.startsWith('Bab ') ||
      title === 'Daftar Gambar' ||
      title === 'Cara Membaca Panduan Ini' ||
      title === 'Mengenal PharmaPOS dalam 1 Halaman' ||
      title.startsWith('Lampiran A') ||
      title.startsWith('Lampiran F');
    firstH2 = false;
    bodyParts.push(
      paragraph(wrapBookmark(renderRuns(title, { bold: true, color: '047857', size: 30 }), bm), {
        style: 'Heading2',
        before: shouldBreak ? 60 : 260,
        after: 110,
        borderBottom: 'A7F3D0',
        keepNext: true,
        pageBreakBefore: shouldBreak,
      }),
    );
    i++;
    continue;
  }

  // Heading 3 -> Word Heading3 + bookmark
  if (trimmed.startsWith('### ')) {
    const title = trimmed.slice(4).trim();
    const bm = slugify(title);
    bodyParts.push(
      paragraph(wrapBookmark(renderRuns(title, { bold: true, color: '0F172A', size: 24 }), bm), {
        style: 'Heading3',
        before: 200,
        after: 70,
        keepNext: true,
      }),
    );
    i++;
    continue;
  }

  // Callout blockquote
  if (trimmed.startsWith('> ')) {
    const quoteLines = [];
    while (i < lines.length && lines[i].trim().startsWith('> ')) {
      quoteLines.push(lines[i].trim().slice(2));
      i++;
    }
    bodyParts.push(renderCallout(quoteLines.join(' ')));
    continue;
  }

  // Tabel Markdown
  if (trimmed.startsWith('|')) {
    const tableRows = [];
    while (i < lines.length && lines[i].trim().startsWith('|')) {
      const rowLine = lines[i].trim();
      if (!/^\|[\s\-:|]+\|$/.test(rowLine)) {
        const cells = rowLine.replace(/^\|/, '').replace(/\|$/, '').split('|');
        tableRows.push(cells);
      }
      i++;
    }
    if (tableRows.length > 0) bodyParts.push(renderTable(tableRows));
    continue;
  }

  // Daftar bernomor
  const numMatch = trimmed.match(/^(\d+)\.\s+(.*)$/);
  if (numMatch) {
    bodyParts.push(
      paragraph(
        renderRuns(`${numMatch[1]}.  `, { bold: true, color: '047857', size: 21 }) +
          renderRuns(numMatch[2], { color: '1E293B', size: 21 }),
        { before: 50, after: 45, line: 274, indentLeft: 360, hanging: 360 },
      ),
    );
    i++;
    continue;
  }

  // Bullet list
  const bulletMatch = line.match(/^(\s*)-\s+(.*)$/);
  if (bulletMatch) {
    const isSub = bulletMatch[1].length >= 2;
    const bulletChar = isSub ? '◦  ' : '•  ';
    bodyParts.push(
      paragraph(
        renderRuns(bulletChar, { bold: true, color: '059669', size: 20 }) +
          renderRuns(bulletMatch[2].trim(), { color: '1E293B', size: 20 }),
        { before: 28, after: 36, line: 268, indentLeft: isSub ? 720 : 360, hanging: 240 },
      ),
    );
    i++;
    continue;
  }

  // Paragraf biasa
  bodyParts.push(
    paragraph(renderRuns(trimmed, { color: '1E293B', size: 21 }), {
      before: 36,
      after: 72,
      line: 274,
    }),
  );
  i++;
}

// ---------- Header & Footer ----------
const headerXml = `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:hdr xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
  <w:p>
    <w:pPr><w:jc w:val="right"/><w:pBdr><w:bottom w:val="single" w:sz="4" w:space="4" w:color="E2E8F0"/></w:pBdr></w:pPr>
    <w:r><w:rPr><w:rFonts w:ascii="Segoe UI" w:hAnsi="Segoe UI"/><w:color w:val="64748B"/><w:sz w:val="17"/></w:rPr><w:t>Buku Panduan Pengguna PharmaPOS · v1.0.0</w:t></w:r>
  </w:p>
</w:hdr>`;

const footerXml = `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:ftr xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
  <w:p>
    <w:pPr><w:jc w:val="center"/><w:pBdr><w:top w:val="single" w:sz="4" w:space="4" w:color="E2E8F0"/></w:pBdr></w:pPr>
    <w:r><w:rPr><w:rFonts w:ascii="Segoe UI" w:hAnsi="Segoe UI"/><w:color w:val="64748B"/><w:sz w:val="17"/></w:rPr><w:t xml:space="preserve">PharmaPOS — Panduan Pengguna Apotek   |   Halaman </w:t></w:r>
    <w:r><w:fldChar w:fldCharType="begin"/></w:r>
    <w:r><w:instrText xml:space="preserve"> PAGE </w:instrText></w:r>
    <w:r><w:fldChar w:fldCharType="separate"/></w:r>
    <w:r><w:rPr><w:rFonts w:ascii="Segoe UI" w:hAnsi="Segoe UI"/><w:color w:val="0F172A"/><w:b/><w:sz w:val="17"/></w:rPr><w:t>1</w:t></w:r>
    <w:r><w:fldChar w:fldCharType="end"/></w:r>
    <w:r><w:rPr><w:rFonts w:ascii="Segoe UI" w:hAnsi="Segoe UI"/><w:color w:val="64748B"/><w:sz w:val="17"/></w:rPr><w:t xml:space="preserve"> dari </w:t></w:r>
    <w:r><w:fldChar w:fldCharType="begin"/></w:r>
    <w:r><w:instrText xml:space="preserve"> NUMPAGES </w:instrText></w:r>
    <w:r><w:fldChar w:fldCharType="separate"/></w:r>
    <w:r><w:rPr><w:rFonts w:ascii="Segoe UI" w:hAnsi="Segoe UI"/><w:color w:val="0F172A"/><w:b/><w:sz w:val="17"/></w:rPr><w:t>1</w:t></w:r>
    <w:r><w:fldChar w:fldCharType="end"/></w:r>
  </w:p>
</w:ftr>`;

const documentXml = `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
  <w:body>
    ${bodyParts.join('\n    ')}
    <w:sectPr>
      <w:headerReference w:type="default" r:id="rId2"/>
      <w:footerReference w:type="default" r:id="rId3"/>
      <w:titlePg/>
      <w:pgSz w:w="11906" w:h="16838"/>
      <w:pgMar w:top="1134" w:right="1134" w:bottom="1134" w:left="1134" w:header="567" w:footer="567" w:gutter="0"/>
    </w:sectPr>
  </w:body>
</w:document>`;

const stylesXml = `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
  <w:docDefaults>
    <w:rPrDefault>
      <w:rPr>
        <w:rFonts w:ascii="Segoe UI" w:hAnsi="Segoe UI" w:cs="Segoe UI"/>
        <w:sz w:val="21"/>
        <w:color w:val="1E293B"/>
      </w:rPr>
    </w:rPrDefault>
  </w:docDefaults>
  <w:style w:type="paragraph" w:styleId="Heading1">
    <w:name w:val="heading 1"/>
    <w:pPr><w:outlineLvl w:val="0"/></w:pPr>
    <w:rPr><w:b/><w:color w:val="047857"/><w:sz w:val="36"/></w:rPr>
  </w:style>
  <w:style w:type="paragraph" w:styleId="Heading2">
    <w:name w:val="heading 2"/>
    <w:pPr><w:outlineLvl w:val="1"/></w:pPr>
    <w:rPr><w:b/><w:color w:val="047857"/><w:sz w:val="30"/></w:rPr>
  </w:style>
  <w:style w:type="paragraph" w:styleId="Heading3">
    <w:name w:val="heading 3"/>
    <w:pPr><w:outlineLvl w:val="2"/></w:pPr>
    <w:rPr><w:b/><w:color w:val="0F172A"/><w:sz w:val="24"/></w:rPr>
  </w:style>
  <w:style w:type="character" w:styleId="Hyperlink">
    <w:name w:val="Hyperlink"/>
    <w:rPr><w:color w:val="047857"/><w:u w:val="single"/></w:rPr>
  </w:style>
</w:styles>`;

const relsEntries = [
  '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>',
  '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/header" Target="header1.xml"/>',
  '<Relationship Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/footer" Target="footer1.xml"/>',
  ...mediaFiles.map(
    (m) => `<Relationship Id="${m.rId}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="${m.target}"/>`,
  ),
];

const documentRelsXml = `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  ${relsEntries.join('\n  ')}
</Relationships>`;

const rootRelsXml = `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>
</Relationships>`;

const contentTypesXml = `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
  <Default Extension="xml" ContentType="application/xml"/>
  <Default Extension="png" ContentType="image/png"/>
  <Default Extension="jpg" ContentType="image/jpeg"/>
  <Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>
  <Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/>
  <Override PartName="/word/header1.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.header+xml"/>
  <Override PartName="/word/footer1.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.footer+xml"/>
</Types>`;

const zipEntries = [
  { name: '[Content_Types].xml', data: contentTypesXml },
  { name: '_rels/.rels', data: rootRelsXml },
  { name: 'word/document.xml', data: documentXml },
  { name: 'word/styles.xml', data: stylesXml },
  { name: 'word/header1.xml', data: headerXml },
  { name: 'word/footer1.xml', data: footerXml },
  { name: 'word/_rels/document.xml.rels', data: documentRelsXml },
  ...mediaFiles.map((m) => ({ name: m.zipPath, data: m.buf })),
];

const docxBuf = buildZip(zipEntries);
fs.writeFileSync(outPath, docxBuf);
console.log(
  `BERHASIL DOCX: ${outPath} (${(docxBuf.length / (1024 * 1024)).toFixed(2)} MB, ${mediaFiles.length} gambar, ${createdBookmarks.size} bookmark, ${internalLinkCount} tautan internal)`,
);
