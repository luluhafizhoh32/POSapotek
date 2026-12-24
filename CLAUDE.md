# CLAUDE.md — PharmaPOS

Aplikasi kasir dan akuntansi apotek. Backend: Fastify, TypeScript, PostgreSQL 16. Aplikasi: Flutter, Riverpod, Drift/SQLite.

## Sumber kebenaran

1. Kebutuhan (KF-), aturan bisnis (AB-), dan hak akses bab 4: `docs/05-prd/PRD.md`
2. Aturan FEFO dan QRIS: `docs/business_rules_fefo_qris.md`
3. Token desain: `docs/10-ui/tokens.css`
4. Susunan sistem: `docs/architecture.md`

`database/schema.sql` adalah rancangan awal untuk MySQL dan tidak dipakai. Skema yang berlaku ada di `backend/migrations/`.
Baca bagian PRD yang disebut pada perintah, tidak perlu seluruh berkas.

## Lapisan

| Lapisan | Letak | Boleh | Tidak boleh |
| --- | --- | --- | --- |
| Presentasi | `mobile/lib/fitur/*/tampilan` | menampilkan, memanggil repositori | menghitung jurnal, pajak, atau FEFO |
| Rute (API) | `backend/src/modul/*/rute.ts` | cek peran, validasi Zod, bentuk respons | SQL dan aturan bisnis baru |
| Layanan | `backend/src/modul/*/layanan.ts` | aturan bisnis, SQL lewat `withApotek` | membaca `request` atau `reply` |
| Domain murni | `backend/src/lib`, `mobile/lib/data/logika` | hitungan pajak, uang, kartu stok | akses basis data dan jaringan |

`modul/ai/rute.ts`, `modul/operasionalV2/rute.ts`, dan `modul/keuanganLanjutan/rute.ts` masih memuat SQL. Itu utang teknis, bukan contoh.

Aplikasi punya dua mode. Mode server memakai backend. Mode lokal memakai `mobile/lib/data/lokal/adapter_lokal_pos.dart`.
Aturan bisnis yang berubah di satu mode harus diperiksa di mode satunya.

## Kaidah akuntansi yang tidak boleh dilanggar

- Nilai uang adalah bilangan bulat rupiah. Lewatkan ke `keUangBulat`, jangan menyimpan pecahan.
- Total debit sama dengan total kredit pada setiap jurnal (AB-15).
- Penjualan, stok, mutasi, dan jurnal tersimpan dalam satu transaksi `withApotek` (AB-06, KF-106).
- Jurnal, mutasi stok, dan jejak audit hanya-sisip. Koreksi dicatat sebagai jurnal baru (AB-16).
- Harga jual, harga beli, dan tarif pajak disimpan pada baris transaksi, bukan dibaca ulang dari data induk.
- Nomor dokumen hanya dari `buatNomorDokumen`.

## Kaidah apotek

- Stok keluar mengikuti FEFO dan batch kedaluwarsa ditolak (AB-01).
- Obat keras, narkotika, psikotropika, dan prekursor wajib memakai resep yang disetujui apoteker (AB-02).
- AI hanya memberi peringatan. AI tidak menyetujui resep, SP, atau pengurangan stok (AB-03).
- Pengaju tidak boleh mengesahkan pengajuannya sendiri (AB-14).

## Perintah

Jalankan dari `backend/`:

- Uji semua: `npm test`
- Uji satu kebutuhan: `npx vitest run test/kebutuhan/kf-104-fefo.test.ts`
- Periksa tipe: `npm run lint`
- Migrasi: `npm run migrate`

Jalankan dari `mobile/`: `flutter test` dan `flutter analyze`.

## Alur kerja

1. Satu kebutuhan KF- untuk satu putaran.
2. Tulis pengujian dari kriteria DIBERIKAN–KETIKA–MAKA di `backend/test/kebutuhan/`, lalu berhenti untuk ditelaah.
3. Tulis kode setelah pengujian disetujui.
4. Jangan melemahkan pengujian supaya lolos. Bila uji lama bertentangan dengan PRD, jelaskan dan tunggu keputusan.
5. Pesan commit menyebut nomor kebutuhan, misalnya `fix(resep): KF-124 ...`.

## Larangan

- Jangan membaca atau menampilkan isi `.env`.
- Jangan memakai data nyata klien. Data contoh ada di `shared/skenario_demo.json` dan `backend/test/bantu/apotekUji.ts`.
- Jangan menambah pustaka tanpa persetujuan kelompok.
- Jangan mengubah migrasi yang sudah ada. Buat migrasi bernomor berikutnya.
- Jangan membuat fungsi ubah atau hapus untuk penjualan, jurnal, dan mutasi stok.
- Jangan mengerjakan fitur di PRD bab 5.2.
- Jangan ikut meng-commit `backend/node_modules/`.
