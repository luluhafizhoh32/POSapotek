# Arsitektur PharmaPOS

Dokumen ini menggambarkan kode yang ada sekarang. Kebutuhan dan aturan bisnis ada di `docs/05-prd/PRD.md`.
`database/schema.sql` adalah rancangan awal untuk MySQL dan tidak dipakai. Skema yang berlaku ada di `backend/migrations/`.

## 1. Susunan sistem

| Bagian | Teknologi | Letak |
| --- | --- | --- |
| Aplikasi | Flutter, Riverpod, Dio, Drift/SQLite | `mobile/` |
| API | Fastify 5, TypeScript, Zod | `backend/src/modul/` |
| Tugas terjadwal | node-cron | `backend/src/worker.ts` |
| Basis data | PostgreSQL 16 dengan row-level security | `backend/migrations/` |

Aplikasi punya dua mode:

- **Mode server**: permintaan dikirim ke API di bawah `/api/v1`.
- **Mode lokal**: permintaan yang sama ditangani `mobile/lib/data/lokal/adapter_lokal_pos.dart` memakai SQLite di perangkat.

Bentuk respons kedua mode dijaga sama lewat `shared/kontrak_respons.json`.

## 2. Lapisan backend

| Lapisan | Letak | Tugas |
| --- | --- | --- |
| Rute | `modul/*/rute.ts` | cek peran, validasi Zod, bentuk respons |
| Layanan | `modul/*/layanan.ts` | aturan bisnis dan SQL lewat `withApotek` |
| Domain murni | `lib/` | uang, pajak, kartu stok, waktu |

`withApotek` membuka satu transaksi dan membatasi data ke apotek pengguna.
Modul `ai`, `operasionalV2`, dan `keuanganLanjutan` masih memuat SQL di berkas rute. Itu utang teknis.

## 3. Alur penjualan

```mermaid
sequenceDiagram
    actor Kasir
    participant App as Aplikasi Flutter
    participant API as POST /api/v1/penjualan
    participant DB as PostgreSQL
    Kasir->>App: pilih obat dan cara bayar
    App->>API: baris, cara bayar, resep bila ada
    API->>DB: mulai transaksi
    API->>DB: cek resep siap ditebus dan pilih batch FEFO
    API->>DB: simpan penjualan, kurangi stok, catat mutasi
    API->>DB: simpan jurnal, tandai resep ditebus, catat audit
    API->>DB: selesai transaksi
    API-->>App: struk
```

Bila satu langkah gagal, seluruh transaksi dibatalkan. Resep hanya berubah menjadi `ditebus` lewat penjualan.

## 4. Penerimaan barang dan PPN

Bila apotek bukan PKP dan pemasoknya PKP, PPN masuk ke harga perolehan batch. Harga per satuan dibulatkan ke rupiah, sehingga nilai batch bisa berbeda sedikit dari total faktur. Akun 1140 dicatat sebesar nilai batch, utang atau kas sebesar total faktur, dan selisihnya masuk ke akun 5140.

## 5. Keamanan

- Kata sandi disimpan sebagai hash argon2. Sesi memakai JWT.
- Setiap rute memeriksa peran lewat `izinkanPeran`.
- Query memakai parameter dan data antar apotek dipisahkan oleh row-level security.
- Rahasia disimpan di `.env` yang tidak dilacak Git. Contohnya ada di `.env.example`.
