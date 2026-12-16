#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

echo "=== 1/6 Mengambil 56 screenshot aplikasi + koordinat langkah.json ==="
(cd "$ROOT_DIR/mobile" && flutter test tool/manual_book_capture_test.dart --reporter=expanded)

echo "=== 2/6 Menganotasi gambar (kotak tombol, nomor, panah, perbesaran, HASIL) ==="
(cd "$ROOT_DIR/mobile" && flutter test tool/anotasi_manual_test.dart --reporter=expanded)

echo "=== 3/6 Menyusun MANUAL-BOOK-PHARMAPOS.md & ekstrak Lampiran F otomatis ==="
node "$ROOT_DIR/tool/manual_book/susun_manual_md.mjs"

echo "=== 4/6 Membangun file Microsoft Word (.docx) berhyperlink & bookmark ==="
node "$ROOT_DIR/tool/manual_book/bangun_docx.mjs"

echo "=== 5/6 Membangun file PDF 2-tahap (tautan + nomor halaman + outline) & 4 Kartu Ringkas ==="
(cd "$ROOT_DIR/mobile" && flutter test tool/bangun_pdf_manual_test.dart --reporter=expanded)

echo "=== 6/6 Menjalankan seluruh pemeriksaan otomatis (cek_semua.mjs + cek_teks.mjs) ==="
node "$ROOT_DIR/tool/manual_book/cek_semua.mjs"
node "$ROOT_DIR/tool/manual_book/cek_teks.mjs"

echo "=== SELESAI! Seluruh file manual terverifikasi di docs/manual/ ==="
