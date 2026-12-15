# Buku Panduan Pengguna (Manual Book) — PharmaPOS

**Versi Aplikasi**: 1.0.0  
**Target Pengguna**: Pemilik Apotek (Owner), Apoteker Penanggung Jawab (APA), Staf Gudang, dan Kasir  
**Platform**: Android (APK), Web, serta Backend Server (PostgreSQL + Fastify)

---

## Daftar Isi

1. [Tentang PharmaPOS](#1-tentang-pharmapos)
2. [Instalasi & Memulai Pertama Kali](#2-instalasi--memulai-pertama-kali)
3. [Panduan Peran: Kasir](#3-panduan-peran-kasir)
4. [Panduan Peran: Apoteker (APA)](#4-panduan-peran-apoteker-apa)
5. [Panduan Peran: Staf Gudang](#5-panduan-peran-staf-gudang)
6. [Panduan Peran: Pemilik (Owner)](#6-panduan-peran-pemilik-owner)
7. [Pengaturan Pajak Indonesia & Riwayat Tarif](#7-pengaturan-pajak-indonesia--riwayat-tarif)
8. [Cadangan Data, Reset Demo & Migrasi ke Server](#8-cadangan-data-reset-demo--migrasi-ke-server)
9. [Tanya Jawab & Pemecahan Masalah (FAQ)](#9-tanya-jawab--pemecahan-masalah-faq)

---

## 1. Tentang PharmaPOS

**PharmaPOS** adalah aplikasi kasir (Point of Sale), manajemen stok berbasis **FEFO** (*First Expired, First Out*), verifikasi resep & interaksi obat, akuntansi otomatis, dan perpajakan apotek Indonesia.

### Dua Mode Operasional
| Mode | Keterangan | Cocok Untuk |
|---|---|---|
| **Mode Lokal (Offline)** | Seluruh data tersimpan langsung di perangkat (SQLite) tanpa perlu internet atau server. | Uji coba cepat, apotek 1 perangkat, atau area dengan internet tidak stabil. |
| **Mode Server (Online)** | Terhubung ke server backend (PostgreSQL) secara real-time untuk banyak perangkat sekaligus. | Apotek dengan beberapa kasir, gudang, apoteker, dan pemantauan pemilik dari jarak jauh. |

### Empat Peran Pengguna (RBAC)
1. **Kasir**: Melayani penjualan, memindai barcode, memproses pembayaran (Tunai, QRIS, Debit, Transfer), mencetak/membagikan struk, dan menebus resep terverifikasi.
2. **Apoteker (APA)**: Memeriksa interaksi obat berbasis AI, memverifikasi/menolak resep, mengesahkan pengurangan stok, serta memantau obat golongan khusus & near-expired.
3. **Staf Gudang**: Mengelola master obat, menerima barang/faktur PBF, melakukan stok opname, membuat surat pesanan (SP), dan mengajukan pengurangan stok rusak/kedaluwarsa.
4. **Pemilik (Owner)**: Memantau dasbor, laporan operasional, laporan keuangan (Neraca Saldo, Laba Rugi, Buku Besar), laporan pajak (PPN & PPh Final), mengatur tarif pajak, mengunggah QRIS, mengelola pengguna, dan mencadangkan data.

---

## 2. Instalasi & Memulai Pertama Kali

### 2.1 Memasang APK di Android / BlueStacks
1. Siapkan berkas `PharmaPOS-v1.0.0.apk`.
2. **Di HP Android**: salin berkas APK ke HP, ketuk berkas tersebut, izinkan *Instal dari sumber tidak dikenal* bila diminta, lalu ketuk **Instal**.
3. **Di BlueStacks / Emulator PC**: cukup *drag-and-drop* berkas `PharmaPOS-v1.0.0.apk` ke jendela BlueStacks.
4. **Upgrade dari versi lama**: Anda **tidak perlu menghapus (uninstall)** aplikasi lama. Saat APK baru dibuka, basis data lokal otomatis bermigrasi ke skema terbaru tanpa menghapus transaksi, stok, maupun akun yang sudah ada.

### 2.2 Pilihan Saat Membuka Aplikasi Pertama Kali
Pada layar awal **Pilih Mode**, tersedia tiga opsi:
1. **Coba Demo (1 Ketukan)**: Langsung menyiapkan *Apotek Sehat Sentosa* lengkap dengan data simulasi 3 bulan terakhir (42 obat, transaksi, resep, PO, jurnal, laporan keuangan & pajak) beserta 4 akun demo.
2. **Mulai Apotek Baru (Mode Lokal)**: Membuat apotek kosong milik Anda sendiri (cukup isi nama apotek dan akun Pemilik).
3. **Hubungkan ke Server**: Masukkan alamat URL server (mis. `https://server-apotek-anda.com/api/v1`) lalu masuk menggunakan akun yang terdaftar di server.

<p align="center">
  <img src="gambar/01_pilih_mode.png" alt="Layar Pilih Mode PharmaPOS" width="320" />
  <img src="gambar/02_masuk.png" alt="Layar Masuk PharmaPOS" width="320" />
</p>
<p align="center"><em>Gambar 2.1 — Layar Pilih Mode Awal (kiri) dan Layar Masuk dengan tombol Masuk Cepat Demo (kanan).</em></p>

### 2.3 Akun Demo Bawaan (Mode Demo)
Pada layar **Masuk**, jika basis data berisi data demo, tersedia chip **Masuk cepat sebagai** untuk mengisi username & kata sandi otomatis:

| Peran | Username | Kata Sandi |
|---|---|---|
| **Pemilik (Owner)** | `pemilik1` | `Demo12345` |
| **Apoteker (APA)** | `apoteker1` | `Demo12345` |
| **Staf Gudang** | `gudang1` | `Demo12345` |
| **Kasir** | `kasir1` | `Demo12345` |

---

## 3. Panduan Peran: Kasir

### 3.1 Mengenal Logo & Warna Golongan Obat
Di daftar barang Kasir, setiap obat dilengkapi logo resmi warna BPOM dan lencana golongan agar Kasir tidak keliru saat melayani pelanggan:

| Golongan | Logo | Warna Lencana | Aturan Penyerahan |
|---|---|---|---|
| **Obat Bebas** | Lingkaran **Hijau** | Hijau | Dapat dibeli langsung tanpa resep. |
| **Obat Bebas Terbatas** | Lingkaran **Biru** | Biru | Dapat dibeli langsung dengan informasi peringatan. |
| **Obat Keras** | Lingkaran **Merah** bertuliskan **K** | Merah | **Wajib resep dokter.** |
| **Prekursor** | Lingkaran **Oranye** bertuliskan **K** | Kuning/Oranye | **Wajib resep dokter** & tercatat di laporan golongan khusus. |
| **Psikotropika** | Lingkaran **Merah** bertuliskan **K** | Merah | **Wajib resep dokter** & pengawasan ketat. |
| **Narkotika** | Lingkaran Putih berpalang **+** Merah | Merah | **Wajib resep dokter** & pengawasan khusus. |

Gunakan chip filter di atas daftar barang (**Semua**, **Obat Bebas**, **Obat Keras**, **Lainnya**) atau kolom pencarian (nama obat, kode, atau tombol **Pindai Barcode**).

<p align="center">
  <img src="gambar/03_kasir_daftar_obat.png" alt="Daftar Obat Kasir dengan Logo Golongan" width="320" />
  <img src="gambar/05_kasir_keranjang_pkp.png" alt="Keranjang Kasir dan Pratinjau Struk PKP" width="320" />
</p>
<p align="center"><em>Gambar 3.1 — Daftar barang Kasir dengan logo resmi warna golongan BPOM (kiri) dan Keranjang Bawah + Pratinjau Struk PKP (kanan).</em></p>

### 3.2 Transaksi Penjualan Obat Bebas
1. Ketuk obat pada daftar (atau pindai barcode). Obat masuk ke keranjang dan bilah ringkasan muncul di bagian bawah layar (*"Lihat Keranjang"*).
2. Ketuk **Lihat Keranjang** untuk melihat daftar item, ubah jumlah (`+`/`-`), atau melihat pratinjau struk (termasuk rincian DPP & PPN jika apotek berstatus PKP).
3. Ketuk **Bayar Rp ...** untuk membuka panel pembayaran.
4. Pilih metode pembayaran:
   - **Tunai**: ketik uang diterima atau gunakan tombol pecahan cepat, kembalian dihitung otomatis, lalu ketuk **Selesaikan Pembayaran**.
   - **QRIS / E-Wallet**: gambar QRIS apotek (yang diunggah Owner di Pengaturan) tampil otomatis beserta nominal tagihan; setelah pelanggan membayar, ketuk **Pembayaran Sudah Diterima**.
   - **Debit**: pilih bank EDC, isi nomor referensi/approval, lalu konfirmasi.
   - **Transfer**: tampil info rekening bank apotek, isi nama pengirim/referensi, lalu konfirmasi.
5. Setelah berhasil, layar struk digital muncul. Anda bisa menekan **Cetak Struk** (printer Bluetooth 58mm), **Bagikan Struk**, atau **Transaksi Baru**.

### 3.3 Transaksi Obat Keras / Wajib Resep
1. Saat Kasir mengetuk obat golongan **Keras**, **Prekursor**, **Psikotropika**, atau **Narkotika** sementara data resep belum terisi, aplikasi langsung menampilkan dialog **"Obat keras wajib dengan resep dokter"** dengan 3 pilihan:
   - **Pilih Resep Terverifikasi**: membuka daftar resep yang sudah diverifikasi Apoteker (*Siap Ditebus*). Memilih resep akan otomatis memasukkan seluruh obat beserta data resep ke keranjang.
   - **Isi Data Resep**: memasukkan obat ke keranjang dan langsung membuka formulir **Data Resep Dokter** (Nomor Resep, Nama Dokter, Nama Pasien, Tanggal Resep).
   - **Batal**: membatalkan penambahan obat.
2. Selama keranjang berisi obat wajib resep dan data resep belum lengkap, tombol **Bayar** otomatis dinonaktifkan disertai peringatan nama obat dan tombol cepat **Isi Data Resep Sekarang**.

<p align="center">
  <img src="gambar/04_kasir_dialog_obat_keras.png" alt="Dialog Obat Keras Wajib Resep Dokter" width="320" />
</p>
<p align="center"><em>Gambar 3.2 — Dialog konfirmasi otomatis saat Kasir memilih obat keras tanpa resep dokter.</em></p>

### 3.4 Menahan Transaksi, Riwayat & Mode Offline
- **Tahan Transaksi**: di dalam keranjang, ketuk **Tahan** jika pelanggan ingin menambah belanjaan nanti. Lanjutkan kapan saja melalui tab **Ditahan**.
- **Riwayat Penjualan**: buka tab **Riwayat** untuk melihat KPI harian, menyaring berdasarkan tanggal atau metode bayar, mengetuk transaksi untuk melihat detail batch FEFO, serta **Cetak Ulang** atau **Bagikan Struk**.
- **Antrean Offline (Mode Server)**: jika internet terputus saat pembayaran tunai, transaksi masuk ke antrean lokal (penanda *"Data katalog dari cache (offline)"*) dan akan tersinkronisasi otomatis saat koneksi kembali.

---

## 4. Panduan Peran: Apoteker (APA)

### 4.1 Cek Interaksi Obat (AI) & Verifikasi Resep
1. Buka tab **Cek AI / Resep**.
2. Isi identitas pasien (Nama Pasien, Usia, Nama Dokter, Nomor Resep, Alergi/Kondisi bila ada) dan tambahkan daftar obat yang diresepkan beserta dosis dan jumlahnya.
3. Ketuk **Analisis Interaksi** untuk memeriksa potensi interaksi antarobat (tingkat rendah, sedang, tinggi, beserta mekanisme dan saran klinis).
4. Pilih tindak lanjut:
   - **Verifikasi & Kirim ke Kasir**: resep berstatus **Siap Ditebus** dan langsung muncul di banner *Resep Terverifikasi Siap Ditebus* pada layar Kasir.
   - **Tolak Resep**: catat alasan penolakan klinis (mis. interaksi mayor / kontraindikasi).
5. Buka tab **Riwayat Resep** untuk meninjau kembali detail obat terstruktur, status (*Siap Ditebus*, *Sudah Ditebus*, *Ditolak*), dan hasil analisis interaksi.

<p align="center">
  <img src="gambar/06_apoteker_cek_ai.png" alt="Layar Cek Interaksi Obat AI Apoteker" width="320" />
</p>
<p align="center"><em>Gambar 4.1 — Layar Cek Interaksi Obat AI pada peran Apoteker (APA).</em></p>

### 4.2 Pengesahan Pengurangan Stok
1. Buka tab **Pengesahan** untuk melihat pengajuan pengurangan stok dari Staf Gudang (barang rusak, kedaluwarsa, atau retur ke PBF).
2. Ketuk item untuk meninjau daftar batch, jumlah, nilai kerugian, dan **foto bukti lampiran**.
3. Ketuk **Setujui** (stok berkurang & jurnal kerugian/retur tercatat otomatis) atau **Tolak** dengan alasan.

### 4.3 Pemantauan Kedaluwarsa & Obat Golongan Khusus
- Pantau daftar batch mendekati kedaluwarsa (**Near-Expired**) dan obat menipis (**Defekta**) pada tab **Peringatan / Stok**.
- Laporan mutasi obat golongan khusus (Prekursor, Psikotropika, Narkotika) tersedia untuk keperluan pelaporan SIPNAP/BPOM.

---

## 5. Panduan Peran: Staf Gudang

### 5.1 Master Barang, Stok Awal & Import CSV
1. Buka tab **Stok Obat** di menu Gudang.
2. Ketuk tombol **+ Tambah Barang** untuk membuka formulir barang baru:
   - Kode barang dapat diisi otomatis, mendukung pindai barcode, golongan obat, kategori, satuan, lokasi rak, harga beli referensi, harga jual (dengan estimasi margin otomatis dan peringatan bila harga jual ≤ harga beli), serta opsional **Stok Awal** (langsung membentuk batch pertama + jurnal saldo awal persediaan).
3. Ketuk barang mana saja untuk melihat daftar **Batch Aktif** (urut FEFO), **Ubah** data barang, atau **Nonaktifkan** barang.
4. Untuk input massal, gunakan fitur **Import Barang (CSV)** dengan pratinjau validasi per baris sebelum disimpan.

### 5.2 Penerimaan Barang (Faktur PBF)
1. Buka tab **Penerimaan**.
2. Pilih **Pemasok (PBF)** (status PKP pemasok otomatis terbaca), masukkan **Nomor Faktur** (sistem otomatis memperingatkan bila nomor faktur pernah dicatat), dan **Tanggal Faktur**.
3. Tambahkan baris obat beserta **Nomor Batch**, **Tanggal Kedaluwarsa**, **Jumlah**, dan **Harga Beli** (pilih opsi harga *sebelum PPN* atau *sudah termasuk PPN*).
4. Unggah **Foto Faktur** (Galeri/Kamera).
5. Ringkasan faktur menampilkan Subtotal, PPN Faktur, dan Total Tagihan PBF:
   - Jika **Apotek PKP + PBF PKP**: PPN dicatat sebagai **PPN Masukan (1150)** yang dapat dikreditkan.
   - Jika **Apotek Non-PKP + PBF PKP**: PPN otomatis **dikapitalisasi** ke nilai Persediaan (`1140`) & harga perolehan batch (dasar HPP FEFO).
6. Ketuk **Simpan Penerimaan**. Stok batch bertambah dan utang PBF (`2110`) tercatat otomatis.

<p align="center">
  <img src="gambar/07_gudang_penerimaan.png" alt="Layar Penerimaan Barang Staf Gudang" width="320" />
</p>
<p align="center"><em>Gambar 5.1 — Layar Penerimaan Barang / Faktur PBF & Stok pada peran Staf Gudang.</em></p>

### 5.3 Stok Opname, Pengajuan Pengurangan & Surat Pesanan
- **Stok Opname**: buka tab **Opname**, masukkan jumlah fisik tiap batch, ketuk **Tinjau Selisih**, lalu **Simpan Opname** (jurnal penyesuaian stok otomatis terbentuk).
- **Pengajuan Pengurangan**: buka menu **Pengajuan**, pilih barang & batch, masukkan jumlah, alasan (*Kedaluwarsa*, *Rusak*, *Retur PBF*, dll.), unggah foto bukti, lalu ajukan agar disahkan Apoteker.
- **Surat Pesanan (SP)**: buat draf SP ke pemasok, tandatangani, dan bagikan ke PBF.

---

## 6. Panduan Peran: Pemilik (Owner)

### 6.1 Beranda Pemilik Interaktif
Di layar **Beranda**, setiap kartu metrik bersifat interaktif (dapat diketuk untuk melihat rinciannya):
- **Omzet Hari Ini** → membuka Riwayat Penjualan terfilter hari ini.
- **Laba Bulan Ini** → membuka Laporan Laba Rugi bulan berjalan.
- **Grafik Penjualan 7 Hari** → membuka rincian tabel penjualan harian.
- **Distribusi Metode Pembayaran** → membuka Riwayat Penjualan terfilter metode bayar.
- **Aksi Cepat Pemilik**: pintasan ke Laporan Pajak, Utang PBF, Buku Besar, Aset Tetap & Anggaran, AI Insight, Pengaturan, dan Pengguna.

<p align="center">
  <img src="gambar/08_owner_beranda.png" alt="Dashboard Pemilik PharmaPOS" width="320" />
  <img src="gambar/09_owner_keuangan.png" alt="Laporan Keuangan Laba Rugi dan Neraca Saldo" width="320" />
</p>
<p align="center"><em>Gambar 6.1 — Beranda Pemilik interaktif (kiri) dan Laporan Keuangan Laba Rugi / Neraca Saldo (kanan).</em></p>

### 6.2 Laporan Operasional & AI Insight
- **Laporan Operasional**: Omzet per periode, Margin per Kategori, Produk Fast & Slow Moving, Defekta, dan Golongan Khusus.
- **AI Insight & Demand Forecast**: prediksi kebutuhan stok minggu depan untuk 6 obat terlaris 30 hari terakhir beserta rekomendasi jumlah restok.
- **Apotek Pantau & Laporan Bulanan**: melihat daftar apotek dan status laporan bulanan (*Draf* / *Terbit*).

### 6.3 Keuangan & Akuntansi Otomatis
Setiap transaksi penjualan, penerimaan PO, opname, pengurangan stok, beban, dan pajak otomatis membentuk jurnal berpasangan (debit = kredit):
- **Neraca Saldo**: kumulatif lintas bulan (saldo terbawa otomatis ke bulan berikutnya, tampil neto satu sisi, ketuk baris akun untuk langsung membuka **Buku Besar**).
- **Laba Rugi**: merinci Pendapatan, HPP, Laba Kotor, Beban Operasional, Beban PPh Final, dan Laba Bersih.
- **Menu Lanjutan**: **Jurnal Manual**, **Saldo Awal**, **Utang Pemasok PBF** (dan pelunasan utang), **Aset Tetap & Penyusutan**, **Anggaran Bulanan**, serta **Tutup Periode** (mengunci periode agar transaksi/tarif lampau tidak dapat diubah).

### 6.4 Pengaturan Apotek, QRIS & Rekening Bank
Buka menu **Pengaturan**:
1. **Identitas & Struk**: ubah nama apotek, batas hari *Near-Expired*, tanggal laporan bulanan, kepala struk, dan kaki struk.
2. **QRIS Pembayaran**:
   - Ketuk **Unggah Gambar QRIS**, pilih **Galeri** atau **Kamera** (format PNG/JPG/WebP, maksimal 5 MB).
   - Setelah berhasil, pratinjau QRIS besar tampil bersama status *"QRIS aktif di layar pembayaran Kasir"*.
   - Tersedia tombol **Ganti QRIS** dan **Hapus QRIS** (dengan dialog konfirmasi).
3. **Rekening Bank Transfer**: pilih nama bank, isi nomor rekening (8–16 digit), dan atas nama rekening.
4. **Manajemen Pengguna**: buka menu **Pengguna** untuk menambah akun pegawai baru, mengaktifkan/menonaktifkan akun, atau mereset kata sandi.

<p align="center">
  <img src="gambar/12_owner_pengaturan_qris.png" alt="Pengaturan Apotek dan Pratinjau QRIS Aktif" width="320" />
</p>
<p align="center"><em>Gambar 6.2 — Layar Pengaturan Apotek menampilkan pratinjau QRIS aktif, tombol Ganti/Hapus QRIS, dan Rekening Bank.</em></p>

---

## 7. Pengaturan Pajak Indonesia & Riwayat Tarif

PharmaPOS dirancang sesuai ketentuan perpajakan apotek Indonesia dan mendukung penyesuaian tarif di masa depan tanpa perlu mengubah kode aplikasi.

### 7.1 Konfigurasi Status Pajak di Pengaturan
Di menu **Pengaturan → Pajak & Apoteker Penanggung Jawab**:
- **Status PKP**: aktifkan bila apotek memungut PPN, lalu isi **NPWP 16 digit** (format 15 digit lama tetap diterima dengan catatan peringatan) dan Nama PKP.
- **Harga Jual Sudah Termasuk PPN**: disarankan **Aktif** untuk apotek ritel agar harga di rak sama dengan total yang dibayar pelanggan.
- **PPh Final UMKM**: aktifkan dan pilih bentuk usaha:
  - **Orang Pribadi**: bebas pajak untuk omzet kumulatif sampai Rp 500 juta/tahun (sesuai acuan tarif aktif).
  - **PT Perorangan / Badan**: dikenakan tarif PPh Final atas seluruh omzet bruto (tanpa PPN).
- **Data APJ**: isi Nama Apoteker Penanggung Jawab dan Nomor SIPA (tampil pada dokumen/struk bila diperlukan).

### 7.2 Mengatur Tarif & Riwayat Pajak (`Atur Tarif & Riwayat Pajak`)
Ketuk tombol **Atur Tarif & Riwayat Pajak** di menu Pengaturan:
- **Kartu Tarif Aktif**: menampilkan tarif PPN aktif (acuan bawaan: **12% × DPP Nilai Lain 11/12 = efektif 11%**, *PMK 131/2024*) dan PPh Final UMKM aktif (acuan bawaan: **0,5%**, *PP 20/2026*).
- **Tambah Tarif Baru**: pilih jenis (**PPN** atau **PPh Final UMKM**), isi persentase tarif, pembilang/penyebut DPP (tersedia preset *11/12* dan *1/1 Penuh*) atau batas omzet OP/UMKM, tanggal **Berlaku Mulai**, dan **Dasar Hukum**. Kotak **Pratinjau** otomatis menghitung contoh nominal pajak secara langsung.
- **Keamanan Riwayat**:
  - Transaksi lama menyimpan *snapshot* tarif saat transaksi terjadi, sehingga **struk dan laporan lama tidak pernah berubah** saat tarif baru ditambahkan.
  - Tarif yang sudah/sedang berlaku tidak dapat diubah atau dihapus; hanya jadwal tarif **masa depan** yang memiliki tombol **Ubah** dan **Hapus**.
  - Sistem menolak penambahan tarif pada periode yang sudah ditutup.
- **Kembalikan ke Acuan Bawaan**: menambahkan kembali tarif acuan bawaan berlaku mulai hari ini tanpa menghapus riwayat lama.

### 7.3 Laporan Pajak Bulanan
Buka **Keuangan → Laporan Pajak Bulanan** (pilih bulan dengan panah `<` / `>`):
- **Kartu PPN**: menampilkan Omzet Kena PPN, Total DPP Nilai Lain, PPN Keluaran, PPN Masukan, serta PPN Kurang/Lebih Bayar, dilengkapi tombol **Catat Jurnal Kompensasi PPN**.
- **Kartu PPh Final UMKM**: menampilkan Omzet Bruto Bulan Ini, Omzet Kumulatif Tahun Berjalan, Dasar Pengenaan, PPh Terutang, dan tombol **Catat Jurnal PPh Final**.
- **Peringatan Batas Omzet UMKM**: banner peringatan otomatis muncul saat omzet kumulatif tahun berjalan mencapai **80%** (kuning) dan **100%** (merah) dari batas UMKM (Rp 4,8 Miliar/tahun).

<p align="center">
  <img src="gambar/10_owner_laporan_pajak.png" alt="Laporan Pajak Bulanan PPN dan PPh Final" width="320" />
  <img src="gambar/11_owner_tarif_pajak.png" alt="Atur Tarif dan Riwayat Pajak Dinamis" width="320" />
</p>
<p align="center"><em>Gambar 7.1 — Laporan Pajak Bulanan PPN & PPh Final UMKM (kiri) dan Layar Atur Tarif & Riwayat Pajak Dinamis (kanan).</em></p>

---

## 8. Cadangan Data, Reset Demo & Migrasi ke Server

Pada Mode Lokal, buka **Pengaturan → Kartu Mode Lokal** (khusus Owner):
- **Cadangkan Data (`.pharmapos`)**: mengekspor seluruh isi database lokal ke satu berkas `.pharmapos` untuk disimpan ke Google Drive, WhatsApp, atau komputer.
- **Pulihkan Data (`.pharmapos`)**: mengembalikan seluruh data dari berkas cadangan.
- **Isi Ulang Data Demo (3 Bulan)**: menghapus data lama lalu membuat ulang simulasi 3 bulan penuh (otomatis menyegarkan cache katalog Kasir).
- **Hapus Data Contoh**: membersihkan seluruh data simulasi (meminta konfirmasi ketik `HAPUS`) agar Anda bisa mulai mencatat data apotek asli.
- **Hubungkan ke Server**: memigrasikan data Mode Lokal ke server PostgreSQL bila apotek sudah siap beroperasi multi-perangkat.

---

## 9. Tanya Jawab & Pemecahan Masalah (FAQ)

**1. Kenapa gambar QRIS tidak muncul di Kasir?**
- Pastikan Owner sudah mengunggah gambar QRIS di **Pengaturan → Pembayaran** dan melihat status *"QRIS aktif di layar pembayaran Kasir"*.
- Pastikan format gambar adalah **PNG, JPG, atau WebP** dengan ukuran **maksimal 5 MB**.
- Jika di Kasir muncul pesan gambar gagal dimuat, ketuk tombol **Muat Ulang QRIS**.

**2. Kenapa tombol Bayar di Kasir tidak bisa ditekan?**
- Periksa apakah di keranjang ada obat berlogo **Merah "K" (Obat Keras)**, **Prekursor**, **Psikotropika**, atau **Narkotika**. Ketuk **Isi Data Resep Sekarang** di dalam keranjang atau pilih resep terverifikasi dari Apoteker.
- Periksa juga apakah stok salah satu obat tidak mencukupi.

**3. Printer Bluetooth struk tidak mencetak?**
- Pastikan Bluetooth HP aktif, printer thermal 58mm sudah di-*pair* di pengaturan Bluetooth Android, lalu pilih perangkat printer di menu **Akun / Pengaturan Printer**.

**4. Lupa kata sandi akun Kasir / Gudang / Apoteker?**
- Pemilik (Owner) dapat mereset kata sandi pegawai kapan saja melalui menu **Pengguna → ikon titik tiga (⋮) → Reset Kata Sandi**.

**5. Muncul tulisan "Data katalog dari cache (offline)" di Kasir?**
- Artinya Mode Server sedang kehilangan koneksi internet sehingga Kasir sementara membaca daftar obat dari penyimpanan perangkat. Begitu koneksi pulih, tarik/cari ulang untuk kembali memakai data server terbaru.
