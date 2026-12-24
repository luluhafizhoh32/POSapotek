# PharmaPOS — Aturan Bisnis: FEFO dari Rak sampai Jurnal & Pembayaran QRIS

Dokumen ini mendeskripsikan implementasi teknis **sesuai skema basis data dan kode sumber sebenarnya** di PharmaPOS (Mode Server PostgreSQL 16 + Fastify dan Mode Lokal SQLite/Drift).

---

## 1. Alur FEFO dari Rak sampai Jurnal

```mermaid
flowchart LR
  A["Penerimaan PO (Gudang)<br/>POST /penerimaan"] --> B["Saran Penataan Rak<br/>ED lebih dekat -> DI DEPAN<br/>ED lebih jauh -> di belakang"]
  B --> C["Keranjang Kasir<br/>POST /penjualan/pratinjau-fefo"]
  C --> D["Instruksi Ambil Batch<br/>Batch, ED, Rak + versi_alokasi"]
  D --> E{"Wajib Pindai Batch?<br/>GS1 DataMatrix / GS1-128"}
  E -- "Sesuai FEFO" --> F["Simpan Penjualan<br/>POST /penjualan"]
  E -- "Bukan FEFO" --> G["Override Terkendali<br/>Alasan Wajib + Notif APJ<br/>+ perlu_cek_opname"]
  G --> F
  F --> H["Pengurangan batch_barang.stok<br/>+ INSERT mutasi_stok (append-only)"]
  H --> I["Kartu Stok (Permenkes 73/2016)<br/>GET /kartu-stok + PDF/CSV"]
  H --> J["Jurnal Otomatis HPP per Batch<br/>5110 (D) / 1140 (K)"]
```

### 1.1 Landasan Regulasi Farmasi
Sesuai **Permenkes No. 73 Tahun 2016** tentang Standar Pelayanan Kefarmasian di Apotek dan **CDOB**:
1. Pengeluaran obat wajib mengutamakan **tanggal kedaluwarsa terdekat** (*First Expired, First Out* / FEFO), bukan sekadar urutan masuk.
2. Obat wajib diblokir dari penjualan sejak tanggal kedaluwarsanya. Hari terakhir yang boleh dijual adalah sehari sebelumnya.
3. Apotek wajib menyelenggarakan **Kartu Stok** (manual atau elektronik) yang memuat nama obat, tanggal, nomor dokumen, nomor batch, tanggal kedaluwarsa, jumlah masuk, jumlah keluar, sisa berjalan, dan paraf/petugas.

### 1.2 Algoritma Alokasi FEFO (`alokasiStokFefo`)
Sumber kebenaran algoritma berada di:
- **Mode Lokal**: `mobile/lib/data/logika/fefo_logika.dart` (`alokasiStokFefo`)
- **Mode Server**: `backend/src/modul/penjualan/layanan.ts` (`pratinjauFefoLayanan` & `simpanPenjualanLayanan` dengan `SELECT ... FOR UPDATE`)

Langkah alokasi untuk permintaan kuantitas `Q` pada `barang_id`:
1. Ambil seluruh batch aktif dari tabel **`batch_barang`**:
   ```sql
   SELECT id, nomor_batch, tanggal_kedaluwarsa, harga_beli, stok
   FROM batch_barang
   WHERE barang_id = $1 AND stok > 0 AND tanggal_kedaluwarsa > $2::date
   ORDER BY tanggal_kedaluwarsa ASC, id ASC
   FOR UPDATE;
   ```
2. Lakukan iterasi dari batch dengan `tanggal_kedaluwarsa` paling dekat (tie-breaker: `id ASC`):
   - Ambil `ambil = min(sisa, batch.stok)`.
   - Catat ke **`pengambilan_batch`** (`batch_id`, `jumlah`, `harga_beli_satuan`, `bukan_fefo`, `alasan_bukan_fefo`).
   - Kurangi `batch_barang.stok` dan catat ke **`mutasi_stok`** (`jenis = 'penjualan'`, `jumlah = -ambil`, `sisa_batch_setelah`, `nomor_dokumen`, `pengguna_id`).
   - Hitung HPP akurat berdasarkan `harga_beli` masing-masing batch yang benar-benar keluar → jurnal otomatis **`5110` HPP (Debit) / `1140` Persediaan Obat (Kredit)**.

### 1.3 Pratinjau FEFO & Proteksi Perubahan Stok (`ALOKASI_BERUBAH`)
- Sebelum pembayaran, keranjang Kasir memanggil **`POST /api/v1/penjualan/pratinjau-fefo`** (read-only) untuk menampilkan instruksi fisik di bawah setiap item:
  > *Ambil: 10 dari Batch AMX2410A · ED 15 Mar 2027 · Rak A2 · 5 dari Batch AMX2502B · ED 20 Des 2027 · Rak A2*
- Pratinjau menghasilkan token **`versi_alokasi`** (`fefo-<barangId>:<batchId>=<qty>+...`).
- Saat `POST /api/v1/penjualan` dijalankan, server/adapter menghitung ulang alokasi di dalam transaksi. Jika stok berubah karena transaksi lain sehingga hasil alokasi berbeda dari `versi_alokasi`, transaksi ditolak dengan **HTTP `409 ALOKASI_BERUBAH`** beserta alokasi terbaru — **stok tidak berubah sebelum kasir mengonfirmasi instruksi terbaru**.

### 1.4 Konfirmasi Fisik (Pindai GS1) & Penyimpangan FEFO Terkendali
- Pemilik dapat mengaktifkan pengaturan **`wajib_pindai_batch`** (*"Wajib pindai batch saat penjualan"*).
- Pemindai mendukung **GS1 DataMatrix** dan **GS1-128** (`mobile/lib/data/logika/gs1_parser.dart`), membaca AI `(01)` GTIN, `(10)` nomor batch (panjang variabel + pemisah FNC1/GS `\x1D`), dan `(17)` tanggal kedaluwarsa `YYMMDD` (termasuk hari `00` = akhir bulan).
- Jika kasir memindai/memilih batch selain batch FEFO pertama:
  - Batch kedaluwarsa → ditolak (`422 BATCH_KEDALUWARSA`).
  - Batch milik obat lain → ditolak (`400 BATCH_OBAT_LAIN`).
  - Batch valid lain dari obat yang sama → wajib memilih alasan (*"Kemasan batch FEFO rusak"*, *"Permintaan dokter/pasien"*, *"Batch FEFO tidak ditemukan di rak"*). Sistem mencatat `bukan_fefo = true` pada `pengambilan_batch` & `mutasi_stok`, menulis `jejak_audit` (`penjualan.override_fefo`), mengirim **notifikasi ke Apoteker**, dan menandai batch FEFO yang dilewati dengan **`perlu_cek_opname = true`** bila alasannya *"tidak ditemukan di rak"*.

### 1.5 Buku Besar Mutasi Stok Append-Only & Integritas
- Tabel **`mutasi_stok`** bersifat *append-only* di kedua mode:
  - PostgreSQL: trigger `hanya_sisip` (`BEFORE UPDATE OR DELETE`).
  - SQLite Mode Lokal: trigger `trg_mutasi_stok_hanya_sisip_update` & `trg_mutasi_stok_hanya_sisip_delete` (pengecualian hapus hanya aktif sementara lewat flag internal `_izin_hapus_mutasi` saat reset data demo / pemulihan cadangan).
- Delapan jenis mutasi kanonik: `saldo_awal`, `penerimaan`, `penjualan`, `opname_kurang`, `opname_lebih`, `pengurangan`, `retur_pbf`, `migrasi_saldo`.
- Endpoint **`GET /api/v1/stok/integritas`** memverifikasi dua invarian pada seluruh batch:
  1. `SUM(mutasi_stok.jumlah) == batch_barang.stok`
  2. `sisa_batch_setelah` mutasi terakhir == `batch_barang.stok`.

### 1.6 Penataan Rak Gudang & Status Kedaluwarsa
- Saat **`POST /api/v1/penerimaan`** disimpan, sistem mengembalikan **`saran_penataan`** per batch baru: jika ED lebih dekat daripada batch aktif yang ada, gudang diarahkan meletakkan **DI DEPAN**; jika lebih jauh, **di belakang**.
- Penandaan warna kedaluwarsa: **Hijau** (> 90 hari), **Oranye** (≤ 90 hari), **Merah** (≤ 30 hari / kedaluwarsa).

---

## 2. Pembayaran QRIS Statis & Non-Tunai

1. Owner mengunggah gambar **QRIS statis resmi apotek** melalui `Pengaturan → Pembayaran` (`POST /api/v1/lampiran` jenis `qris`, disimpan di `pengaturan_apotek.qris_lampiran_id`).
2. Saat Kasir memilih **QRIS / E-Wallet**, aplikasi menampilkan gambar QRIS statis milik apotek dengan tombol muat ulang jika gagal.
3. Untuk **Debit (EDC)** dan **Transfer Bank**, kasir mencatat bank EDC / rekening tujuan dan nomor referensi pembayaran (`penjualan.referensi_pembayaran`, `penjualan.bank_edc`).
4. Jurnal otomatis mencatat penerimaan non-tunai ke akun **`1120` Bank / QRIS** (Debit), sementara tunai ke **`1110` Kas** (Debit).
