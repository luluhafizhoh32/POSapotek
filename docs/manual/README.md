# Manual Book Bergambar PharmaPOS

Folder ini berisi seluruh keluaran resmi Buku Panduan Pengguna PharmaPOS yang dibangun otomatis dari tampilan aplikasi terbaru.

## Daftar File Utama

- `MANUAL-BOOK-PHARMAPOS.docx` — Versi Microsoft Word siap cetak A4 (sampul berlogo, daftar isi, daftar gambar, 36 tangkapan layar beranotasi, kotak Perhatian/Tips/Info, nomor halaman otomatis).
- `MANUAL-BOOK-PHARMAPOS.pdf` — Versi PDF siap cetak A4 dengan isi yang sama.
- `MANUAL-BOOK-PHARMAPOS.md` — Sumber teks Markdown yang dapat disunting.
- `kartu-ringkas/` — 4 lembar **Kartu Ringkas 1 Halaman A4** siap cetak & tempel:
  - `kartu-ringkas-kasir.pdf`
  - `kartu-ringkas-apoteker.pdf`
  - `kartu-ringkas-gudang.pdf`
  - `kartu-ringkas-owner.pdf`
- `gambar/mentah/` — 36 tangkapan layar asli tanpa anotasi (`412×915 dp`, `824×1830 px`).
- `gambar/anotasi/` — 36 tangkapan layar beranotasi (kotak oranye, lingkaran bernomor, panah, panel perbesaran).
- `gambar/langkah.json` — Koordinat otomatis setiap elemen UI yang disorot.

> Manual versi lama tetap tersimpan aman di `docs/arsip/`.

## Cara Memperbarui Manual (1 Perintah)

Setiap kali tampilan aplikasi PharmaPOS berubah, jalankan satu perintah berikut dari folder utama proyek:

- **Windows (Command Prompt / PowerShell):**
  ```bat
  tool\manual_book\buat_manual.bat
  ```
- **macOS / Linux / Git Bash:**
  ```bash
  bash tool/manual_book/buat_manual.sh
  ```

Perintah tersebut otomatis:
1. Mengambil ulang seluruh 36 screenshot aplikasi terbaru + `langkah.json`.
2. Menganotasi seluruh gambar ke `docs/manual/gambar/anotasi/`.
3. Memeriksa bahwa seluruh label tombol/menu bertanda **tebal** di Markdown 100% cocok dengan teks di `mobile/lib/`.
4. Membangun ulang `MANUAL-BOOK-PHARMAPOS.docx`.
5. Membangun ulang `MANUAL-BOOK-PHARMAPOS.pdf` dan 4 PDF di `kartu-ringkas/`.
