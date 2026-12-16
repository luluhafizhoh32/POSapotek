@echo off
setlocal
echo === 1/6 Mengambil 56 screenshot aplikasi + koordinat langkah.json ===
cd /d "%~dp0..\..\mobile"
call flutter.bat test tool/manual_book_capture_test.dart --reporter=expanded
if errorlevel 1 exit /b 1

echo === 2/6 Menganotasi gambar (kotak tombol, nomor, panah, perbesaran, HASIL) ===
call flutter.bat test tool/anotasi_manual_test.dart --reporter=expanded
if errorlevel 1 exit /b 1

echo === 3/6 Menyusun MANUAL-BOOK-PHARMAPOS.md & ekstrak Lampiran F otomatis ===
cd /d "%~dp0..\.."
node tool/manual_book/susun_manual_md.mjs
if errorlevel 1 exit /b 1

echo === 4/6 Membangun file Microsoft Word (.docx) berhyperlink & bookmark ===
node tool/manual_book/bangun_docx.mjs
if errorlevel 1 exit /b 1

echo === 5/6 Membangun file PDF 2-tahap (tautan + nomor halaman + outline) & 4 Kartu Ringkas ===
cd /d "%~dp0..\..\mobile"
call flutter.bat test tool/bangun_pdf_manual_test.dart --reporter=expanded
if errorlevel 1 exit /b 1

echo === 6/6 Menjalankan seluruh pemeriksaan otomatis (cek_semua.mjs + cek_teks.mjs) ===
cd /d "%~dp0..\.."
node tool/manual_book/cek_semua.mjs
if errorlevel 1 exit /b 1
node tool/manual_book/cek_teks.mjs
if errorlevel 1 exit /b 1

echo === SELESAI! Seluruh file manual terverifikasi di docs\manual\ ===
