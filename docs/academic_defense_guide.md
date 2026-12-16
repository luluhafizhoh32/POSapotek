# PharmaPOS — Panduan Presentasi & Demonstrasi Sidang (Academic Defense Guide)

Panduan ini disusun untuk membantu presentasi dan sesi tanya-jawab sidang aplikasi **PharmaPOS** secara meyakinkan, terstruktur, dan berbasis bukti kode & basis data nyata.

---

## 1. Jawaban Kunci Pertanyaan Penguji: "Di Mana Sistem FEFO-nya? Bukan Cuma Mengurutkan Tanggal?"

Jika dosen penguji bertanya *"Letak sistem FEFO-nya di mana? Ini mah tinggal mengurutkan mana yang kedaluwarsa lebih dulu"*, jawab secara terstruktur melalui **4 lapisan yang saling mengunci dari rak sampai jurnal**:

1. **Lapisan Aturan & Penguncian Transaksi (Engine)**:
   - Fungsi `alokasiStokFefo` (`mobile/lib/data/logika/fefo_logika.dart` dan `backend/src/modul/penjualan/layanan.ts` dengan `SELECT ... FOR UPDATE`) secara otomatis memblokir batch kedaluwarsa (`tanggal_kedaluwarsa < hariIni`) dan mengalokasikan lintas batch berdasarkan `tanggal_kedaluwarsa ASC, id ASC`.
   - Saat pratinjau di keranjang (`POST /penjualan/pratinjau-fefo`), sistem menerbitkan token **`versi_alokasi`**. Jika stok berubah sebelum pembayaran selesai, penyimpanan ditolak dengan **HTTP `409 ALOKASI_BERUBAH`** dan stok tidak berubah sampai kasir mengonfirmasi instruksi terbaru.
2. **Lapisan Tindakan Fisik di Rak (Kasir & Gudang)**:
   - **Kasir**: di bawah setiap item keranjang muncul instruksi eksplisit (*"Ambil: 10 dari Batch AMX2410A · ED 15 Mar 2027 · Rak A2"*), lengkap dengan pewarnaan oranye (≤ 90 hari) dan merah (≤ 30 hari), opsi cetak **Lembar Ambil Barang**, serta mode opsional **Wajib Pindai Batch** yang membaca **GS1 DataMatrix / GS1-128** (`(01)` GTIN, `(10)` batch, `(17)` ED `YYMMDD`).
   - **Override Terkendali**: jika kemasan batch FEFO rusak atau tidak ditemukan di rak, kasir tidak bisa diam-diam mengambil batch lain — wajib memilih alasan, otomatis tercatat di `jejak_audit`, memicu **notifikasi ke Apoteker**, dan menandai batch yang hilang dengan **`perlu_cek_opname = true`** di layar Stok Opname berikutnya.
   - **Gudang**: saat menerima PO baru (`POST /penerimaan`), sistem otomatis membandingkan ED batch baru dengan stok lama dan memberi instruksi fisik penataan rak (*"Letakkan DI DEPAN Batch X. Batch ini harus keluar lebih dulu"* atau *"Letakkan di belakang Batch X"*).
3. **Lapisan Bukti & Kepatuhan Regulasi (Permenkes 73/2016)**:
   - Setiap perubahan stok di Mode Server maupun Mode Lokal wajib melewati tabel **`mutasi_stok`** yang **append-only** (dikunci trigger database `BEFORE UPDATE / BEFORE DELETE`).
   - Halaman **Kartu Stok** (`GET /kartu-stok`) menampilkan saldo awal periode, setiap baris masuk/keluar/sisa berjalan, lencana **`FEFO ✓`** atau **`Bukan FEFO`** + alasan, pemeriksaan integritas otomatis (`GET /stok/integritas`), serta ekspor **PDF resmi** (kop apotek + tanda tangan petugas & APJ) dan **CSV**.
   - **Laporan Kepatuhan FEFO** (`GET /laporan/kepatuhan-fefo`) mengukur persentase kepatuhan kasir dan mendaftar seluruh penyimpangan.
4. **Lapisan Akuntansi Persediaan (Jurnal Otomatis)**:
   - Setiap batch dapat memiliki `harga_beli` berbeda. Pengambilan lintas batch menghitung **HPP aktual per batch** dan otomatis menjurnal `5110 Harga Pokok Penjualan (Debit)` terhadap `1140 Persediaan Obat (Kredit)`, menjaga keselarasan fisik rak, kartu stok, dan laporan Laba Rugi / Neraca Saldo.

---

## 2. Skenario Demonstrasi 15 Menit

### Menit 01–03: Arsitektur Dua Mode & Coba Demo
- Jelaskan arsitektur: **Flutter** (Android/Web) + **Mode Lokal** (SQLite/Drift v5, offline mandiri) + **Mode Server** (Fastify + PostgreSQL 16 + RLS multi-tenant).
- Ketuk **Coba Demo (1 Ketukan)** untuk melihat simulasi 3 bulan penuh (~5.300 transaksi, 42 obat, PKP PMK 131/2024, PPh Final PP 20/2026, 100% integritas mutasi stok & neraca seimbang).

### Menit 04–07: FEFO di Kasir (Instruksi Ambil, Obat Keras, & Struk)
1. Masuk sebagai **Kasir** (`kasir1`).
2. Tambahkan obat ber-batch ganda (mis. **Paracetamol** atau **Amoxicillin** — tunjukkan dialog wajib resep untuk obat keras berlogo `K` merah).
3. Buka **Lihat Keranjang**: tunjukkan instruksi **"Ambil: ... dari Batch ... · ED ... · Rak ..."** sebelum pembayaran.
4. Selesaikan pembayaran (Tunai atau QRIS statis apotek) → tunjukkan rincian batch dan tombol **Cetak Lembar Ambil Barang (FEFO)**.

### Menit 08–10: FEFO di Gudang & Kartu Stok
1. Masuk sebagai **Gudang** (`gudang1`).
2. Buka **Tab FEFO**: tunjukkan urutan `Keluar ke-1`, lokasi rak, dan ketuk **Kartu Stok** pada salah satu batch.
3. Di **Kartu Stok**: tunjukkan Saldo Awal, baris penjualan berlabel `FEFO ✓`, Saldo Akhir, ketuk satu baris untuk membuka detail dokumen sumber, dan tunjukkan tombol **Unduh PDF / CSV**.
4. Di **Penerimaan PO**: terima batch baru dengan ED lebih dekat → tunjukkan saran **"Letakkan DI DEPAN"** pada ringkasan hasil.

### Menit 11–13: Apoteker (Cek AI, Pengesahan & Kepatuhan FEFO)
1. Masuk sebagai **Apoteker** (`apoteker1`).
2. Tunjukkan **Cek Interaksi AI** (peringatan interaksi obat) dan **Pengesahan Pengurangan/Opname** (yang langsung memotong stok + menulis `mutasi_stok` + menjurnal kerugian).
3. Buka **Lainnya → Kepatuhan FEFO** untuk meninjau persentase kepatuhan dan batch yang ditandai `perlu_cek_opname`.

### Menit 14–15: Dashboard Owner, Pajak, & Penutup
1. Masuk sebagai **Owner** (`pemilik1`).
2. Tunjukkan Beranda interaktif, Laporan Keuangan (Laba Rugi & Neraca Saldo seimbang), **Laporan Pajak** (PPN 12% DPP 11/12 & PPh Final 0,5%), dan toggle **Wajib pindai batch saat penjualan** di Pengaturan.
3. Tutup dengan menegaskan bahwa seluruh fitur diuji otomatis (unit, kontrak ketat 35 endpoint, migrasi DB lama v1→v5, trigger append-only, uji responsif 320–412px @ 1.3x, dan uji jelajah ganda 4 peran).
