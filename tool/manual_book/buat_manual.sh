#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

echo "=== 1/5 Mengambil 36 screenshot aplikasi + koordinat langkah.json ==="
(cd "$ROOT_DIR/mobile" && flutter test tool/manual_book_capture_test.dart --reporter=expanded)

echo "=== 2/5 Menganotasi gambar (kotak sorotan, nomor, panah, perbesaran) ==="
(cd "$ROOT_DIR/mobile" && flutter test tool/anotasi_manual_test.dart --reporter=expanded)

echo "=== 3/5 Memeriksa kecocokan label tombol/menu di manual vs kode aplikasi ==="
node "$ROOT_DIR/tool/manual_book/cek_teks.mjs"

echo "=== 4/5 Membangun file Microsoft Word (.docx) ==="
node "$ROOT_DIR/tool/manual_book/bangun_docx.mjs"

echo "=== 5/5 Membangun file PDF manual lengkap & 4 Kartu Ringkas PDF ==="
(cd "$ROOT_DIR/mobile" && flutter test tool/bangun_pdf_manual_test.dart --reporter=expanded)

echo "=== SELESAI! Seluruh file manual tersedia di docs/manual/ ==="
