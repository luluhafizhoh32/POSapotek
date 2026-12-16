# PharmaPOS — Kamus Basis Data (PostgreSQL 16 & SQLite Mode Lokal)

Dokumen ini merangkum tabel inti yang digunakan bersama oleh **Mode Server** (`backend/migrations/0001_skema.sql` s.d. `0016_mutasi_stok_kartu_stok.sql`) dan **Mode Lokal** (`mobile/lib/data/lokal/mesin_lokal_db.dart`, skema versi **v5**).

---

## 1. Identitas, Pengaturan & Pengguna

### 1.1 `apotek` & `pengaturan_apotek`
- `apotek`: `id`, `uuid`, `kode`, `nama`, `alamat`, `telepon`, `aktif`, `dibuat_pada`.
- `pengaturan_apotek`:
  - `apotek_id` (PK), `batas_near_expired_hari` (default 90), `laporan_bulanan_tanggal` (default 3)
  - Struk & Pembayaran: `kepala_struk`, `kaki_struk`, `qris_lampiran_id`, `bank_nama`, `bank_nomor_rekening`, `bank_atas_nama`
  - Pajak (PMK 131/2024 & PP 20/2026): `status_pkp`, `npwp`, `nama_pkp`, `harga_termasuk_ppn`, `tarif_ppn_persen`, `dpp_pembilang`, `dpp_penyebut`, `tanggal_berlaku_ppn`, `pph_final_aktif`, `bentuk_usaha`, `nama_apj`, `nomor_sipa`
  - FEFO Fisik (Migrasi 0016 / v5): **`wajib_pindai_batch`** (`BOOLEAN` / `INTEGER`, default `false`/`0`) — mewajibkan kasir memindai barcode batch (GS1 DataMatrix/GS1-128) atau konfirmasi batch sebelum membayar.

### 1.2 `pengguna`
- `id`, `uuid`, `apotek_id`, `username` (UNIQUE), `nama_lengkap`, `kata_sandi_hash`, `peran` (`pemilik`, `apa`, `staf_gudang`, `kasir`), `aktif`, `wajib_ganti_sandi`, `dibuat_pada`.

---

## 2. Master Barang, Pemasok & Batch FEFO

### 2.1 `pemasok`
- `id`, `uuid`, `apotek_id`, `kode`, `nama`, `nama_kontak`, `telepon`, `alamat`, `status_pkp` (default `true` untuk PBF), `aktif`.

### 2.2 `barang`
- `id`, `uuid`, `apotek_id`, `kode` (UNIQUE), `barcode` (UNIQUE), `nama`, `kategori`, `golongan` (`bebas`, `bebas_terbatas`, `keras`, `prekursor`, `psikotropika`, `narkotika`), `satuan`, `harga_jual`, `stok_minimum`, `pemasok_utama_id`, `lokasi_rak`, `aktif`.

### 2.3 `batch_barang`
| Kolom | Tipe (PG / SQLite) | Keterangan |
|---|---|---|
| `id` | `BIGSERIAL` / `INTEGER PK` | ID unik batch |
| `apotek_id` | `BIGINT` / `INTEGER` | Isolasi tenant / RLS |
| `barang_id` | `BIGINT` / `INTEGER FK` | Relasi ke `barang.id` |
| `nomor_batch` | `TEXT` | Nomor batch pabrikan (misal `AMX2410A`) |
| `tanggal_kedaluwarsa` | `DATE` / `TEXT (YYYY-MM-DD)` | Kunci pengurutan FEFO (`ORDER BY tanggal_kedaluwarsa ASC, id ASC`) |
| `harga_beli` | `BIGINT` / `INTEGER` | Harga perolehan per satuan (dasar HPP per batch) |
| `stok` | `INTEGER CHECK (stok >= 0)` | Sisa stok batch terkini; di Mode Lokal hanya boleh diubah lewat `MesinLokalDb.ubahStokBatch` |
| `perlu_cek_opname` | `BOOLEAN` / `INTEGER` (default `false`/`0`) | Ditandai otomatis `true` bila kasir melakukan override FEFO dengan alasan *"Batch FEFO tidak ditemukan di rak"* |

---

## 3. Buku Besar Mutasi Stok (Kartu Stok — Append-Only)

### 3.1 `mutasi_stok` (Migrasi `0016` / Lokal v5)
| Kolom | Tipe | Keterangan |
|---|---|---|
| `id` | `BIGSERIAL` / `INTEGER PK` | Urutan penyisipan kanonik |
| `apotek_id` | `BIGINT` / `INTEGER` | ID apotek |
| `batch_id` | `BIGINT` / `INTEGER FK` | Relasi ke `batch_barang.id` |
| `barang_id` | `BIGINT` / `INTEGER FK` | Relasi ke `barang.id` |
| `jenis` | `TEXT CHECK` | 8 jenis kanonik: `saldo_awal`, `penerimaan`, `penjualan`, `opname_kurang`, `opname_lebih`, `pengurangan`, `retur_pbf`, `migrasi_saldo` |
| `jumlah` | `INTEGER CHECK (jumlah <> 0)` | Bertanda: positif (`+`) untuk masuk, negatif (`-`) untuk keluar |
| `waktu` | `TIMESTAMPTZ` / `TEXT ISO` | Waktu kejadian mutasi |
| `sumber_tipe` | `TEXT` | `penjualan`, `penerimaan`, `pengajuan`, `opname`, `barang`, `jurnal`, `migrasi`, `impor` |
| `sumber_id` | `BIGINT` / `INTEGER` | ID dokumen sumber (untuk navigasi klik baris Kartu Stok) |
| `nomor_dokumen` | `TEXT` | Nomor transaksi/faktur/pengajuan/opname |
| `keterangan` | `TEXT` | Deskripsi mutasi (termasuk alasan jika bukan FEFO) |
| `pengguna_id` | `BIGINT` / `INTEGER FK` | Petugas yang menjalankan aksi |
| `sisa_batch_setelah` | `INTEGER CHECK (>= 0)` | Snapshot stok batch sesaat setelah mutasi untuk pemeriksaan integritas |
| `bukan_fefo` | `BOOLEAN` / `INTEGER` | `true` bila pengeluaran menyimpang dari urutan FEFO |
| `alasan_bukan_fefo` | `TEXT` | Alasan wajib penyimpangan FEFO |

**Pengamanan Append-Only**:
- PostgreSQL: trigger `hanya_sisip` (`BEFORE UPDATE OR DELETE ON mutasi_stok`) + `REVOKE UPDATE ON mutasi_stok FROM pos_app`.
- SQLite Mode Lokal: trigger `trg_mutasi_stok_hanya_sisip_update` & `trg_mutasi_stok_hanya_sisip_delete` (hanya mengizinkan `DELETE` saat flag internal `_izin_hapus_mutasi.aktif = 1` pada reset data demo / pemulihan cadangan).

---

## 4. Transaksi Penjualan, Penerimaan, Opname, Pengajuan & Akuntansi

- **`penjualan`**, **`baris_penjualan`**, **`pengambilan_batch`**: menyimpan transaksi kasir, snapshot tarif PPN (`tarif_ppn_persen`, `dpp_pembilang`, `dpp_penyebut`, `dasar_hukum_ppn`), data resep, serta rincian batch keluar per item (`pengambilan_batch.bukan_fefo`, `pengambilan_batch.alasan_bukan_fefo`).
- **`penerimaan_barang`** (PG) / **`penerimaan`** (SQLite) & **`baris_penerimaan`**: penerimaan PO dari PBF beserta PPN masukan dan snapshot tarif pajak.
- **`opname`**, **`baris_opname`**, **`pengajuan_pengurangan`**, **`baris_pengajuan`**: stok opname dan persetujuan pengurangan/retur oleh Apoteker (APA).
- **`resep_terverifikasi`**: resep terstruktur hasil pemeriksaan interaksi AI oleh Apoteker.
- **`akun`**, **`jurnal`** (append-only), **`baris_jurnal`** (append-only + trigger `jurnal_seimbang`), **`periode_akuntansi`**, **`tarif_pajak`**, **`utang_pemasok`**, **`aset_tetap`**, **`anggaran`**, **`surat_pesanan`**, **`lampiran`**, **`notifikasi`**, **`jejak_audit`** (append-only).
