---
paths:
  - "backend/src/**/*.ts"
  - "backend/migrations/**/*.sql"
---

# Aturan backend

- Setiap rute memakai `[autentikasi, izinkanPeran([...])]`. Daftar perannya mengikuti tabel hak akses PRD bab 4 (KF-116).
- Masukan divalidasi dengan skema Zod `.strict()`. Isian yang diterima skema harus benar-benar tersimpan.
- Akses tabel ber-RLS hanya lewat `withApotek`. Nilai dikirim sebagai parameter `$1`, tidak disambung ke teks SQL.
- Di dalam transaksi, jangan menelan galat SQL dengan `.catch(() => {})`. PostgreSQL membatalkan seluruh transaksi setelah satu perintah gagal.
- Notifikasi ke satu peran dikirim dengan `kirimNotifikasiKePeran`. Jenis baru harus ditambahkan pada `notifikasi_jenis_check` lewat migrasi.
- Galat yang dikenal memakai `GalatAplikasi` dengan kode dari `lib/galat.ts`. Pesannya tidak menyebut nama tabel atau SQL.
- Waktu diambil dari `Jam`, bukan `new Date()`, supaya dapat diuji.
