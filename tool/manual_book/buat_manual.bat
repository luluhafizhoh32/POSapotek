@echo off
setlocal
echo === 1/5 Mengambil 36 screenshot aplikasi + koordinat langkah.json ===
cd /d "%~dp0..\..\mobile"
call flutter.bat test tool/manual_book_capture_test.dart --reporter=expanded
if errorlevel 1 exit /b 1

echo === 2/5 Menganotasi gambar (kotak sorotan, nomor, panah, perbesaran) ===
call flutter.bat test tool/anotasi_manual_test.dart --reporter=expanded
if errorlevel 1 exit /b 1

echo === 3/5 Memeriksa kecocokan label tombol/menu di manual vs kode aplikasi ===
cd /d "%~dp0..\.."
node tool/manual_book/cek_teks.mjs
if errorlevel 1 exit /b 1

echo === 4/5 Membangun file Microsoft Word (.docx) ===
node tool/manual_book/bangun_docx.mjs
if errorlevel 1 exit /b 1

echo === 5/5 Membangun file PDF manual lengkap & 4 Kartu Ringkas PDF ===
cd /d "%~dp0..\..\mobile"
call flutter.bat test tool/bangun_pdf_manual_test.dart --reporter=expanded
if errorlevel 1 exit /b 1

echo === SELESAI! Seluruh file manual tersedia di docs\manual\ ===
