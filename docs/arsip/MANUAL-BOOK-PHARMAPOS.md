# Buku Panduan Pengguna (Manual Book) — PharmaPOS

**Versi Aplikasi**: 1.0.0  
**Target Pengguna**: Pemilik Apotek (Owner), Apoteker Penanggung Jawab (APA), Staf Gudang, dan Kasir  
**Platform**: Android (APK / BlueStacks), Web, serta Backend Server (PostgreSQL + Fastify)

---

## Daftar Isi

1. [Tentang PharmaPOS & Peta Navigasi Peran](#1-tentang-pharmapos--peta-navigasi-peran)
2. [Instalasi, Upgrade & Memulai Pertama Kali](#2-instalasi-upgrade--memulai-pertama-kali)
3. [Panduan Lengkap Peran Kasir](#3-panduan-lengkap-peran-kasir)
4. [Panduan Lengkap Peran Apoteker (APA)](#4-panduan-lengkap-peran-apoteker-apa)
5. [Panduan Lengkap Peran Staf Gudang](#5-panduan-lengkap-peran-staf-gudang)
6. [Panduan Lengkap Peran Pemilik (Owner)](#6-panduan-lengkap-peran-pemilik-owner)
7. [Pengaturan Pajak Indonesia, Riwayat Tarif & Laporan Pajak](#7-pengaturan-pajak-indonesia-riwayat-tarif--laporan-pajak)
8. [Cadangan Data, Reset Demo & Migrasi ke Server](#8-cadangan-data-reset-demo--migrasi-ke-server)
9. [Tanya Jawab & Pemecahan Masalah (FAQ)](#9-tanya-jawab--pemecahan-masalah-faq)

---

## 1. Tentang PharmaPOS & Peta Navigasi Peran

**PharmaPOS** adalah aplikasi kasir (Point of Sale), manajemen persediaan berbasis **FEFO** (*First Expired, First Out*), verifikasi resep & interaksi obat berbasis AI, pembukuan akuntansi otomatis (jurnal berpasangan), serta pelaporan pajak apotek Indonesia.

### 1.1 Dua Mode Operasional
| Mode | Cara Kerja | Cocok Untuk |
|---|---|---|
| **Mode Lokal (Offline)** | Seluruh data tersimpan langsung di basis data SQLite di perangkat tanpa memerlukan internet atau server. | Uji coba cepat, apotek 1 perangkat, atau operasional di area dengan internet tidak stabil. |
| **Mode Server (Online)** | Terhubung ke server backend (PostgreSQL) secara real-time untuk banyak perangkat sekaligus. | Apotek dengan beberapa kasir, staf gudang, apoteker, dan pemantauan pemilik dari jarak jauh. |

### 1.2 Peta Navigasi Bawah (*Bottom Navigation Bar*) untuk 4 Peran
Setiap peran memiliki menu navigasi bawah (*bottom bar*) yang berbeda sesuai hak aksesnya (RBAC):

| Peran | Menu Navigasi Bawah (Kiri → Kanan) | Isi Menu **Lainnya** |
|---|---|---|
| **Kasir** | **Penjualan** · **Riwayat** · **Ditahan** · **Akun** | *(Semua menu utama langsung di bar bawah)* |
| **Apoteker (APA)** | **Pengesahan** · **Cek AI** · **Near-expired** · **Lainnya** | **Kartu Stok**, **Kepatuhan FEFO**, Stok & Barang, Notifikasi, Akun |
| **Staf Gudang** | **Penerimaan** · **Opname** · **Pengajuan** · **Lainnya** | **Kartu Stok**, Surat Pesanan (SP), Defekta, Notifikasi, Akun |
| **Pemilik (Owner)** | **Beranda** · **Laporan** · **Keuangan** · **AI Insight** · **Lainnya** | **Kartu Stok**, **Kepatuhan FEFO**, Pengguna, Pengaturan, Jejak Audit, Notifikasi, Akun |

---

## 2. Instalasi, Upgrade & Memulai Pertama Kali

### 2.1 Memasang atau Meng-upgrade APK di Android / BlueStacks
1. Siapkan berkas `PharmaPOS-v1.0.0.apk`.
2. **Di HP Android**: salin berkas APK ke penyimpanan HP, ketuk berkas tersebut, aktifkan *Izinkan instalasi dari sumber tidak dikenal* bila diminta, lalu ketuk **Instal**.
3. **Di BlueStacks (PC/Laptop)**: buka BlueStacks lalu *drag-and-drop* (seret dan lepas) berkas `PharmaPOS-v1.0.0.apk` langsung ke layar BlueStacks.
4. **Upgrade dari versi lama (Data Tetap Aman)**: Anda **tidak perlu menghapus (uninstall)** aplikasi sebelumnya. Begitu APK versi terbaru dibuka, sistem otomatis menaikkan skema database lokal (`v1 → v5`), membuat buku besar `mutasi_stok` beserta backfill `migrasi_saldo` untuk seluruh batch lama, sambil mempertahankan seluruh data transaksi, stok, resep, dan akun yang sudah ada.

### 2.2 Memilih Mode pada Layar Awal (*Pilih Mode*)
Saat aplikasi dibuka pertama kali, tampil layar **Pilih Mode** dengan 3 pilihan utama:
1. **Coba Demo (1 Ketukan)**: membuat apotek contoh (*Apotek Sehat Sentosa*) berisi data simulasi 3 bulan penuh (42 obat, ~5.300 transaksi, ~580 resep, faktur PBF, opname, beban operasional, jurnal akuntansi, dan pajak) lengkap dengan 4 akun demo.
2. **Mulai Apotek Baru (Mode Lokal)**: mengisi nama apotek, alamat, telepon, dan membuat akun Pemilik (Owner) untuk memulai dari nol.
3. **Hubungkan ke Server**: memasukkan alamat URL backend (mis. `https://api.apotekanda.com/api/v1`) untuk terhubung ke Mode Server.

### 2.3 Layar Masuk (*Login*) & Akun Demo Bawaan
Pada layar **Masuk**, ketik **Username / ID Pegawai** dan **Kata sandi**, lalu ketuk **Masuk**. Jika basis data berisi data demo, tersedia tombol cepat **Masuk cepat sebagai** (`Kasir`, `Apoteker`, `Gudang`, `Owner`) untuk mengisi kredensial otomatis:

| Peran | Username | Kata Sandi | Hak Akses Utama |
|---|---|---|---|
| **Pemilik (Owner)** | `pemilik1` | `Demo12345` | Dasbor, Laporan, Keuangan, Pajak, Pengaturan, QRIS, Pengguna, Audit |
| **Apoteker (APA)** | `apoteker1` | `Demo12345` | Cek Interaksi AI, Verifikasi Resep, Pengesahan Stok, Near-Expired |
| **Staf Gudang** | `gudang1` | `Demo12345` | Stok Obat, Form Barang, Penerimaan PO, Opname, Pengajuan, SP |
| **Kasir** | `kasir1` | `Demo12345` | Kasir POS, Pembayaran, Resep Siap Tebus, Ditahan, Riwayat, Struk |

<p align="center">
  <img src="gambar/01_pilih_mode.png" alt="Layar Pilih Mode PharmaPOS" width="310" />
  <img src="gambar/02_masuk.png" alt="Layar Masuk PharmaPOS" width="310" />
</p>
<p align="center"><em>Gambar 2.1 — Layar Pilih Mode Awal (kiri) dan Layar Masuk dengan tombol Masuk Cepat Demo (kanan).</em></p>

---

## 3. Panduan Lengkap Peran Kasir

Menu navigasi bawah Kasir terdiri dari 4 tab: **Penjualan**, **Riwayat**, **Ditahan**, dan **Akun**. Di pojok kanan atas layar Penjualan terdapat ikon **Lonceng Notifikasi** untuk melihat pemberitahuan terbaru.

### 3.1 Tab Penjualan — Mengenal Daftar Obat & Logo Golongan BPOM
Di bagian atas terdapat kolom pencarian (*"Cari obat atau pindai barcode"*), tombol **Pindai** (membuka kamera pemindai barcode), dan 4 chip filter golongan: **Semua**, **Obat Bebas**, **Obat Keras**, dan **Lainnya**.

Setiap baris obat menampilkan nama obat, satuan, sisa stok, harga jual, tombol **+**, serta **logo resmi warna golongan BPOM** dan lencana golongan:

| Golongan | Logo Resmi | Warna Lencana | Aturan Penyerahan di Kasir |
|---|---|---|---|
| **Obat Bebas** | Lingkaran **Hijau** berpinggir hitam | Hijau | Dapat langsung masuk keranjang tanpa resep. |
| **Obat Bebas Terbatas** | Lingkaran **Biru** berpinggir hitam | Biru | Dapat langsung masuk keranjang tanpa resep. |
| **Obat Keras** | Lingkaran **Merah** bertuliskan **K** | Merah | **Wajib resep dokter** (muncul dialog konfirmasi). |
| **Prekursor** | Lingkaran **Oranye** bertuliskan **K** | Kuning/Oranye | **Wajib resep dokter** & masuk laporan golongan khusus. |
| **Psikotropika** | Lingkaran **Merah** bertuliskan **K** | Merah | **Wajib resep dokter** & pengawasan ketat. |
| **Narkotika** | Lingkaran Putih berpalang **+** Merah | Merah | **Wajib resep dokter** & pengawasan khusus. |

<p align="center">
  <img src="gambar/03_kasir_daftar_obat.png" alt="Daftar Barang Kasir dengan Navigasi Bawah" width="310" />
  <img src="gambar/04_kasir_dialog_obat_keras.png" alt="Dialog Obat Keras Wajib Resep Dokter" width="310" />
</p>
<p align="center"><em>Gambar 3.1 — Tab Penjualan Kasir dengan logo golongan BPOM & navigasi bawah (kiri) dan dialog otomatis saat mengetuk obat keras tanpa resep (kanan).</em></p>

### 3.2 Menangani Obat Keras / Wajib Resep di Kasir
1. Saat Kasir mengetuk obat golongan **Keras**, **Prekursor**, **Psikotropika**, atau **Narkotika** sementara data resep belum diisi, aplikasi **langsung menampilkan dialog**: *"Obat keras wajib dengan resep dokter"*.
2. Pilih salah satu dari 3 tindakan:
   - **Pilih Resep Terverifikasi**: membuka daftar *Resep Siap Tebus* yang sudah diperiksa oleh Apoteker. Memilih satu resep akan otomatis memasukkan seluruh obat beserta nomor resep, nama dokter, dan nama pasien ke keranjang.
   - **Isi Data Resep**: memasukkan obat ke keranjang lalu langsung membuka formulir **Data Resep Dokter** (*Nomor Resep*, *Nama Dokter*, *Nama Pasien*, *Tanggal Resep*).
   - **Batal**: menutup dialog tanpa memasukkan obat.
3. Jika obat wajib resep berada di keranjang tetapi data resep dihapus atau belum dilengkapi, tombol **Bayar** di dalam keranjang akan otomatis **nonaktif** (*"Lengkapi Data Resep untuk Bayar"*) disertai peringatan nama obat dan tombol cepat **Isi Data Resep Sekarang**.

### 3.3 Keranjang Bawah, Instruksi Ambil Batch FEFO, Pindai Batch & Panel Pembayaran
1. Setelah memilih obat, bilah ringkasan muncul di bagian bawah di atas menu navigasi (**Jumlah item · Total Rp ... · Lihat Keranjang**).
2. Ketuk **Lihat Keranjang** untuk melihat:
   - **Instruksi Ambil Batch (FEFO)**: di bawah setiap obat otomatis muncul petunjuk fisik pengambilan batch paling dekat kedaluwarsanya, contoh:
     > **Ambil:** 10 dari **Batch AMX2410A** · ED 15 Mar 2027 · Rak A2 · 5 dari **Batch AMX2502B** · ED 20 Des 2027 · Rak A2
     - Warna **Hijau/Teal**: ED > 90 hari.
     - Warna **Oranye**: ED ≤ 90 hari (prioritas keluar segera).
     - Warna **Merah**: ED ≤ 30 hari (kritis, segera keluarkan).
   - **Konfirmasi Fisik (bila pengaturan *Wajib pindai batch saat penjualan* diaktifkan Owner)**:
     - Setiap baris obat menampilkan tombol **Pindai Batch** (membaca barcode **GS1 DataMatrix** & **GS1-128** untuk AI `(01)` GTIN, `(10)` nomor batch, dan `(17)` tanggal kedaluwarsa `YYMMDD`), tombol **Pilih Manual** (untuk kemasan tanpa barcode batch), serta kotak centang *"Sudah diambil sesuai batch"*.
     - Jika kasir memindai/memilih batch selain batch FEFO pertama, muncul peringatan **"Bukan batch FEFO. Ambil Batch ... lebih dulu."** dengan dua pilihan: **Ambil yang benar** atau **Gunakan batch ini** (wajib memilih alasan: *Kemasan batch FEFO rusak*, *Permintaan dokter/pasien*, atau *Batch FEFO tidak ditemukan di rak*). Batch kedaluwarsa dan batch milik obat lain otomatis ditolak.
     - Tombol **Bayar** tetap nonaktif (*"Konfirmasi Semua Batch FEFO Dulu"*) sampai seluruh item terkonfirmasi.
   - Menambah (`+`) atau mengurangi (`-`) jumlah item, menekan **Tahan**, mengisi **Resep**, melihat **Pratinjau Struk 1:1** (lengkap dengan *Subtotal*, *DPP Nilai Lain*, *PPN*, dan *TOTAL* jika PKP), atau **Kosongkan Keranjang**.
3. Ketuk **Bayar Rp ...** untuk membuka **Panel Pembayaran** dengan 4 metode (**Tunai**, **QRIS / E-Wallet**, **Debit EDC**, **Transfer Bank**).
   - **Proteksi Perubahan Stok (`Stok Batch Berubah`)**: jika saat kasir sedang memproses pembayaran ada transaksi lain yang mengurangi batch yang sama, sistem otomatis menolak penyimpanan tanpa memotong stok dan menampilkan dialog **"Stok batch berubah. Ambil sesuai instruksi terbaru"** beserta daftar batch pengganti. Kasir cukup memeriksa dan menekan **Konfirmasi & Lanjutkan**.
4. Setelah pembayaran berhasil, tampil **Struk Digital** dengan tombol **Cetak Struk** (printer thermal Bluetooth 58mm), **Bagikan**, **Cetak Lembar Ambil Barang (FEFO)** (daftar obat, jumlah, batch, ED, dan rak untuk petugas rak belakang), serta **Transaksi Baru**.

<p align="center">
  <img src="gambar/05_kasir_keranjang_pkp.png" alt="Keranjang Kasir dengan Instruksi Ambil Batch FEFO dan Pratinjau Struk PKP" width="310" />
  <img src="gambar/06_kasir_panel_bayar_qris.png" alt="Panel Pembayaran QRIS di Kasir" width="310" />
</p>
<p align="center"><em>Gambar 3.2 — Keranjang Bawah dengan Instruksi Ambil Batch FEFO & Pratinjau Struk PKP (kiri) dan Panel Pembayaran QRIS menampilkan QRIS apotek (kanan).</em></p>

### 3.4 Tab Riwayat, Tab Ditahan & Tab Akun Kasir
- **Tab Riwayat**: menampilkan kartu KPI omzet & jumlah transaksi, pemilih rentang tanggal, filter metode bayar (*Semua*, *Tunai*, *QRIS*, *Debit*, *Transfer*), dan kolom cari nomor struk/nama obat. Ketuk salah satu transaksi untuk melihat detail item, nomor batch FEFO yang keluar, serta tombol **Cetak Ulang Struk** dan **Bagikan Struk**.
- **Tab Ditahan**: menampilkan daftar transaksi yang ditahan. Ketuk **Lanjutkan** untuk mengembalikan item ke keranjang Kasir, atau ikon tempat sampah untuk menghapus.
- **Tab Akun**: menampilkan profil akun aktif, pengaturan **Printer Bluetooth Thermal 58mm** (pindai & pilih perangkat printer, tes cetak), **Ganti Kata Sandi**, dan tombol **Keluar**.

<p align="center">
  <img src="gambar/07_kasir_riwayat.png" alt="Tab Riwayat Penjualan Kasir" width="210" />
  <img src="gambar/08_kasir_ditahan.png" alt="Tab Transaksi Ditahan Kasir" width="210" />
  <img src="gambar/09_kasir_akun.png" alt="Tab Akun dan Pengaturan Printer Kasir" width="210" />
</p>
<p align="center"><em>Gambar 3.3 — Tab Riwayat Penjualan (kiri), Tab Transaksi Ditahan (tengah), dan Tab Akun / Printer Bluetooth (kanan).</em></p>

---

## 4. Panduan Lengkap Peran Apoteker (APA)

Menu navigasi bawah Apoteker terdiri dari 4 tab: **Pengesahan**, **Cek AI**, **Near-expired**, dan **Lainnya** (*Stok & Barang*, *Notifikasi*, *Akun*).

### 4.1 Tab Pengesahan (Persetujuan Pengurangan Stok)
1. Menampilkan daftar pengajuan pengurangan stok dari Staf Gudang beserta kartu filter status (**Menunggu**, **Disetujui**, **Ditolak**).
2. Ketuk pengajuan berstatus **Menunggu** untuk membuka halaman detail:
   - Periksa daftar barang, nomor batch, jumlah yang diajukan, alasan (*Kedaluwarsa*, *Rusak*, *Retur PBF*, *Lainnya*), estimasi nilai kerugian, dan **foto bukti lampiran**.
3. Ketuk **Setujui** (stok batch otomatis dikurangi dan jurnal penyesuaian/kerugian langsung tercatat) atau **Tolak** (wajib mengisi alasan penolakan).
4. Aturan keamanan: pengesah tidak boleh sama dengan pembuat pengajuan (*separation of duties*).

### 4.2 Tab Cek AI (Cek Interaksi Obat & Verifikasi Resep)
1. **Tab Input Resep**:
   - Isi data pasien (*Nama Pasien*, *Usia* dalam tahun/bulan, *Alergi/Kondisi*), *Nomor Resep*, dan *Nama Dokter*.
   - Tambahkan satu atau beberapa obat dari katalog beserta dosis/aturan pakai dan jumlahnya.
   - Ketuk **Cek Interaksi AI**: sistem memeriksa potensi interaksi antarobat (tingkat **Rendah**, **Sedang**, **Tinggi**) lengkap dengan penjelasan mekanisme dan saran klinis.
   - Pilih **Simpan & Verifikasi Resep** (status menjadi *Siap Ditebus* dan langsung muncul di layar Kasir) atau **Tolak Resep** (mencatat resep yang ditolak demi keselamatan pasien).
2. **Tab Riwayat Resep**:
   - Menyaring riwayat resep berdasarkan status (*Siap Ditebus*, *Sudah Ditebus*, *Ditolak*).
   - Ketuk resep untuk melihat detail lengkap obat terstruktur dan peringatan interaksi AI.

### 4.3 Tab Near-expired, Kartu Stok & Kepatuhan FEFO (Menu Lainnya APA)
- **Tab Near-expired**: memantau daftar batch yang **Sudah Kedaluwarsa** (merah) dan **Mendekati Kedaluwarsa** (kuning, sesuai batas hari di Pengaturan, bawaan 90 hari) beserta nilai persediaan berisiko dan tombol cepat **Kartu Stok** pada setiap batch.
- **Tab Lainnya → Kartu Stok**: memeriksa riwayat keluar-masuk obat (Permenkes 73/2016) per obat atau per batch, melihat tanda **`FEFO ✓`** / **`Bukan FEFO`**, memeriksa kecocokan integritas stok, serta mengunduh **PDF resmi** (dilengkapi kolom tanda tangan Petugas Gudang & APJ) maupun **CSV**.
- **Tab Lainnya → Kepatuhan FEFO**: memantau persentase kepatuhan kasir terhadap urutan FEFO, daftar seluruh penyimpangan beserta alasannya, serta daftar batch yang dilaporkan *"tidak ditemukan di rak"* untuk ditindaklanjuti pada opname berikutnya. Setiap penyimpangan FEFO di kasir juga otomatis mengirim pemberitahuan ke **Notifikasi** Apoteker.
- **Tab Lainnya → Stok & Barang**, **Notifikasi**, dan **Akun**.

<p align="center">
  <img src="gambar/10_apa_pengesahan.png" alt="Tab Pengesahan Apoteker" width="210" />
  <img src="gambar/11_apa_cek_ai.png" alt="Tab Cek Interaksi AI Apoteker" width="210" />
  <img src="gambar/12_apa_near_expired.png" alt="Tab Near-expired Apoteker" width="210" />
</p>
<p align="center"><em>Gambar 4.1 — Peran Apoteker (APA): Tab Pengesahan (kiri), Tab Cek AI Interaksi Obat (tengah), dan Tab Near-expired (kanan).</em></p>

---

## 5. Panduan Lengkap Peran Staf Gudang

Menu navigasi bawah Staf Gudang terdiri dari 4 tab: **Penerimaan**, **Opname**, **Pengajuan**, dan **Lainnya** (*Surat Pesanan (SP)*, *Defekta*, *Notifikasi*, *Akun*).

### 5.1 Tab Penerimaan (Sub-tab: Stok, FEFO, Penerimaan)
Di bagian atas layar Gudang terdapat 3 sub-tab utama (**Stok**, **FEFO**, **Penerimaan**) dan 4 kartu KPI cepat (*Stok Menipis*, *Mendekati ED*, *Pengajuan Menunggu*, *Penerimaan Hari Ini*):
1. **Sub-tab Stok & Tombol `+ Tambah Barang`**:
   - Menampilkan seluruh katalog obat dengan pencarian nama/kode dan dropdown **Filter Golongan**.
   - Ketuk tombol mengambang **`+ Tambah Barang`** untuk menambah obat baru: kode otomatis, tombol pindai barcode, nama, golongan, kategori, satuan, lokasi rak, harga beli referensi, harga jual (menghitung **estimasi margin %** otomatis + peringatan jika harga jual ≤ harga beli), dan opsi **Stok Awal** (langsung membuat batch + jurnal persediaan `1140`/`3110`).
   - Ketuk kartu obat untuk melihat **Detail Barang & Daftar Batch Aktif**, membuka **Kartu Stok** obat tersebut, mengubah data (**Ubah**), atau menonaktifkan obat (**Nonaktifkan**).
   - Mendukung **Import Barang (CSV)** secara massal dari menu Pengaturan / Master Barang dengan pratinjau validasi per baris.
2. **Sub-tab FEFO**: menampilkan banner panduan *"Urutan ini dipakai otomatis oleh kasir. Batch nomor 1 diletakkan paling depan di rak"*, lengkap dengan urutan keluar (`Keluar ke-1`, `ke-2`, dst.), ED, sisa hari, stok, **lokasi rak**, tombol **Kartu Stok**, dan tombol pengajuan pengurangan/retur untuk batch mendekati/lewat ED.
3. **Sub-tab Penerimaan (Input Faktur PBF & Saran Penataan Rak FEFO)**:
   - Pilih **Pemasok (PBF)** (tersedia tombol `+ Tambah Pemasok` baru lengkap dengan status PKP pemasok).
   - Isi **Nomor Faktur** (otomatis memeriksa duplikasi nomor faktur untuk pemasok yang sama) dan **Tanggal Faktur**.
   - Tambah baris barang: pilih obat, ketik **Nomor Batch**, **Tanggal Kedaluwarsa**, **Jumlah**, dan **Harga Beli** (pilih apakah harga *sebelum PPN* atau *sudah termasuk PPN*).
   - Unggah **Foto Faktur** dari Galeri atau Kamera.
   - Setelah disimpan, layar ringkasan hasil otomatis menampilkan **Saran Penataan Rak FEFO** per obat:
     - Jika ED batch baru lebih jauh dari stok lama: *"Letakkan di belakang Batch X (ED ...)"*.
     - Jika ED batch baru justru **lebih dekat** dari stok lama: *"Letakkan DI DEPAN Batch X (ED ...). Batch ini harus keluar lebih dulu."*
     - Tersedia tombol **Salin Lembar Penataan Rak** untuk dicetak/diberikan ke petugas rak.
   - Sistem otomatis menghitung **PPN Masukan** (dikreditkan ke akun `1150` jika Apotek PKP + PBF PKP) atau **kapitalisasi PPN ke Persediaan & HPP batch** (jika Apotek Non-PKP + PBF PKP), lalu mencatat **Utang PBF (`2110`)**.
   - Ketuk **Riwayat Penerimaan** di bawah untuk meninjau faktur lama beserta foto fakturnya.

### 5.2 Tab Opname (Stok Opname Terurut FEFO)
1. Menampilkan daftar seluruh batch berstok **terurut FEFO per obat** beserta lokasi rak. Batch yang pernah dilaporkan kasir *"tidak ditemukan di rak"* saat penyimpangan FEFO otomatis diberi lencana merah **"Dilaporkan tidak ditemukan di rak — wajib cek!"**.
2. Masukkan **Jumlah Fisik** hasil penghitungan nyata di rak (atau ketuk **Sesuai**; draf tersimpan otomatis meski Anda berpindah tab).
3. Ketuk **Tinjau Selisih** untuk melihat ringkasan batch yang lebih atau kurang beserta nilai rupiah selisihnya.
4. Ketuk **Simpan Opname**: selisih lebih langsung dicatat ke `mutasi_stok` (`opname_lebih`), sedangkan selisih kurang otomatis membentuk **Pengajuan Pengurangan** untuk disahkan Apoteker (`opname_kurang`).

### 5.3 Tab Pengajuan & Tab Lainnya Gudang
- **Tab Pengajuan**: ketuk **`+ Ajukan Pengurangan`** untuk melaporkan stok rusak, kedaluwarsa, atau retur ke PBF. Pilih obat, pilih batch, masukkan jumlah, pilih alasan, unggah **foto bukti**, lalu kirim untuk disahkan Apoteker.
- **Tab Lainnya**:
  - **Kartu Stok**: memeriksa riwayat mutasi masuk/keluar/sisa obat per obat atau per batch dan mengunduh PDF/CSV.
  - **Surat Pesanan (SP)**: membuat draf SP ke pemasok PBF, menandatangani, dan membagikan ke PBF.
  - **Defekta**: daftar obat yang stok totalnya ≤ stok minimum (termasuk stok habis `0`) agar segera dipesan ulang.
  - **Notifikasi** & **Akun**.

<p align="center">
  <img src="gambar/13_gudang_penerimaan.png" alt="Tab Penerimaan dan Stok Gudang" width="310" />
  <img src="gambar/14_gudang_opname.png" alt="Tab Stok Opname Gudang" width="310" />
</p>
<p align="center"><em>Gambar 5.1 — Peran Staf Gudang: Tab Penerimaan / Stok Obat + tombol Tambah Barang (kiri) dan Tab Stok Opname (kanan).</em></p>

<p align="center">
  <img src="gambar/15_gudang_pengajuan.png" alt="Tab Pengajuan Pengurangan Stok" width="310" />
  <img src="gambar/16_gudang_lainnya.png" alt="Tab Lainnya Gudang" width="310" />
</p>
<p align="center"><em>Gambar 5.2 — Tab Pengajuan Pengurangan Stok (kiri) dan Tab Lainnya berisi Surat Pesanan, Defekta, Notifikasi, dan Akun (kanan).</em></p>

---

## 6. Panduan Lengkap Peran Pemilik (Owner)

Menu navigasi bawah Pemilik terdiri dari 5 tab: **Beranda**, **Laporan**, **Keuangan**, **AI Insight**, dan **Lainnya** (*Pengguna*, *Pengaturan*, *Jejak Audit*, *Notifikasi*, *Akun*).

### 6.1 Tab Beranda (Dashboard Pemilik Interaktif)
Seluruh kartu metrik di Beranda dapat diketuk untuk langsung membuka rinciannya:
- **Omzet Hari Ini** → membuka Riwayat Penjualan terfilter tanggal hari ini.
- **Laba Bulan Ini** → langsung membuka Laporan Laba Rugi bulan berjalan.
- **Pengajuan / Near-Expired / Defekta** → membuka daftar masing-masing untuk tindak lanjut cepat.
- **Grafik Penjualan 7 Hari Terakhir** → ketuk *Lihat detail* untuk membuka tabel omzet per hari.
- **Distribusi Metode Pembayaran** (*Tunai*, *QRIS*, *Debit*, *Transfer*, *E-Wallet*) → ketuk salah satu metode untuk melihat daftar transaksinya.

### 6.2 Tab Laporan (Laporan Penjualan & Operasional)
Menyajikan analisis performa apotek berdasarkan periode yang dipilih:
- **Omzet & Transaksi**: total penjualan, HPP, dan laba kotor.
- **Margin per Kategori**: perbandingan omzet dan persentase margin (*Generik*, *Paten*, *OTC*, *Alkes*, dll.).
- **Produk Fast-Moving & Slow-Moving**: obat paling laris vs obat yang perputarannya lambat.
- **Defekta & Laporan Golongan Khusus**: pantauan stok kritis dan mutasi obat golongan khusus (Prekursor/Psikotropika/Narkotika), dilengkapi tombol **Bagikan / Ekspor CSV**.

### 6.3 Tab Keuangan (Akuntansi Otomatis)
Terdiri dari 3 sub-tab: **Neraca Saldo**, **Laba Rugi**, dan **Lanjutan**:
- **Neraca Saldo**: menampilkan saldo kumulatif lintas bulan (terbawa dari bulan sebelumnya, tampil neto pada 1 sisi Debit atau Kredit, selalu seimbang). Ketuk baris akun mana saja untuk langsung membuka **Buku Besar** akun tersebut.
- **Laba Rugi**: merinci Pendapatan Usaha, HPP, Laba Kotor, seluruh Beban Operasional (`5210`–`5290`), Beban PPh Final (`5310`), hingga Laba Bersih & persentase margin.
- **Sub-tab Lanjutan**: pintasan ke **Laporan Pajak Bulanan**, **Buku Besar**, **Jurnal Manual** (catat beban sewa/listrik/gaji/lainnya), **Saldo Awal**, **Utang Pemasok PBF** (daftar faktur belum lunas & catat pelunasan), **Aset Tetap & Penyusutan**, **Anggaran Bulanan**, **Tutup Periode**, serta **Apotek Pantau & Laporan Bulanan**.

### 6.4 Tab AI Insight & Tab Lainnya Owner
- **Tab AI Insight**: menampilkan **Demand Forecast** (prediksi kebutuhan stok 7 hari ke depan untuk 6 obat terlaris 30 hari terakhir + saran jumlah pesan) serta ringkasan distribusi metode bayar.
- **Tab Lainnya**:
  - **Kartu Stok**: audit mutasi stok per obat/per batch sesuai Permenkes 73/2016, dilengkapi pemeriksaan integritas otomatis (*Σ mutasi = stok batch*), detail dokumen sumber saat baris diketuk, serta ekspor **PDF resmi** & **CSV**.
  - **Kepatuhan FEFO**: persentase kepatuhan pengeluaran FEFO per periode, daftar penyimpangan + alasan kasir, dan daftar batch yang perlu dicek saat opname.
  - **Pengguna**: menampilkan kartu filter *Aktif* / *Nonaktif*, tambah pegawai baru, aktifkan/nonaktifkan akun, dan **Reset Kata Sandi**.
  - **Pengaturan**: profil apotek, kepala/kaki struk, **Unggah/Ganti/Hapus QRIS**, rekening bank transfer, **Pajak & APJ**, tombol **Atur Tarif & Riwayat Pajak**, sakelar **Wajib pindai batch saat penjualan**, dan **Kartu Mode Lokal** (Cadangkan/Pulihkan/Demo).
  - **Jejak Audit**: catatan seluruh aktivitas penting (transaksi, penyimpangan FEFO, perubahan pengaturan, perubahan tarif pajak, pengesahan stok) yang tidak dapat dihapus.
  - **Notifikasi** & **Akun**.

<p align="center">
  <img src="gambar/25_kartu_stok.png" alt="Layar Kartu Stok Obat Permenkes 73/2016" width="210" />
  <img src="gambar/26_laporan_kepatuhan_fefo.png" alt="Laporan Kepatuhan FEFO Owner dan Apoteker" width="210" />
  <img src="gambar/27_pengaturan_wajib_pindai.png" alt="Pengaturan Wajib Pindai Batch saat Penjualan" width="210" />
</p>
<p align="center"><em>Gambar 6.3 — Kartu Stok Permenkes 73/2016 (kiri), Laporan Kepatuhan FEFO (tengah), dan Pengaturan Wajib Pindai Batch saat Penjualan (kanan).</em></p>

<p align="center">
  <img src="gambar/17_owner_beranda.png" alt="Tab Beranda Pemilik" width="310" />
  <img src="gambar/18_owner_laporan.png" alt="Tab Laporan Operasional Pemilik" width="310" />
</p>
<p align="center"><em>Gambar 6.1 — Peran Pemilik: Tab Beranda Interaktif (kiri) dan Tab Laporan Operasional (kanan) dengan 5 menu navigasi bawah.</em></p>

<p align="center">
  <img src="gambar/19_owner_keuangan.png" alt="Tab Keuangan Laba Rugi dan Neraca Saldo" width="210" />
  <img src="gambar/20_owner_ai_insight.png" alt="Tab AI Insight dan Demand Forecast" width="210" />
  <img src="gambar/21_owner_lainnya.png" alt="Tab Lainnya Pemilik" width="210" />
</p>
<p align="center"><em>Gambar 6.2 — Tab Keuangan (kiri), Tab AI Insight & Demand Forecast (tengah), dan Tab Lainnya Pemilik (kanan).</em></p>

---

## 7. Pengaturan Pajak Indonesia, Riwayat Tarif & Laporan Pajak

### 7.1 Mengunggah QRIS & Mengatur Status Pajak di Pengaturan
Buka **Lainnya → Pengaturan**:
1. **Unggah QRIS**: ketuk **Unggah Gambar QRIS** → pilih **Galeri** atau **Kamera** (PNG/JPG/WebP, maks 5 MB). Setelah sukses, gambar QRIS tampil besar dengan status hijau *"QRIS aktif di layar pembayaran Kasir"* serta tombol **Ganti QRIS** dan **Hapus QRIS**.
2. **Rekening Transfer**: pilih bank, isi nomor rekening (8–16 digit), dan atas nama rekening.
3. **Status PKP & NPWP**: aktifkan **Status PKP** bila apotek memungut PPN, isi **NPWP 16 digit** (format 15 digit lama tetap diterima dengan peringatan), Nama PKP, dan pilih apakah **Harga Jual Sudah Termasuk PPN** (disarankan aktif untuk ritel).
4. **PPh Final UMKM**: aktifkan dan pilih bentuk usaha (**PT Perorangan / Badan** atau **Orang Pribadi** bebas pajak s.d. Rp 500 juta/tahun).
5. **APJ & SIPA**: isi Nama Apoteker Penanggung Jawab dan Nomor SIPA, lalu ketuk **Simpan Pengaturan**.

<p align="center">
  <img src="gambar/24_owner_pengaturan_qris.png" alt="Pengaturan Apotek dan Pratinjau QRIS Aktif" width="310" />
</p>
<p align="center"><em>Gambar 7.1 — Layar Pengaturan Apotek menampilkan pratinjau QRIS aktif, tombol Ganti QRIS / Hapus QRIS, dan pengaturan rekening.</em></p>

### 7.2 Mengatur Tarif & Riwayat Pajak Dinamis
Ketuk **Atur Tarif & Riwayat Pajak** di bagian Pajak pada layar Pengaturan:
- **Kartu Tarif Aktif**: menampilkan tarif PPN yang berlaku hari ini (acuan bawaan: **12% × DPP Nilai Lain 11/12 = efektif 11%**, *PMK 131/2024*) dan PPh Final UMKM aktif (acuan bawaan: **0,5%**, *PP 20/2026*).
- **Tambah Tarif Baru**: pilih **PPN** (0–25%, preset DPP *11/12* atau *1/1 Penuh*) atau **PPh Final UMKM** (0–5%, batas bebas OP, batas omzet UMKM), pilih tanggal **Berlaku Mulai**, isi **Dasar Hukum**, dan lihat hasil simulasi langsung pada kotak **Pratinjau**.
- **Perlindungan Riwayat & Struk Lama**:
  - Setiap transaksi menyimpan *snapshot* tarif pada tanggal transaksi, sehingga **struk & laporan masa lalu tidak pernah berubah** saat tarif baru ditambahkan.
  - Hanya jadwal tarif **masa depan** yang bisa diubah atau dihapus; sistem juga menolak penambahan tarif pada periode akuntansi yang sudah ditutup.
- **Kembalikan ke Acuan Bawaan**: menambahkan kembali tarif acuan bawaan berlaku mulai hari ini tanpa menghapus riwayat lama.

### 7.3 Laporan Pajak Bulanan
Buka **Keuangan → Lanjutan → Laporan Pajak Bulanan** (geser bulan dengan panah `<` / `>`):
- **Kartu PPN**: menampilkan *Omzet Kena PPN*, *Total DPP Nilai Lain*, *PPN Keluaran*, *PPN Masukan (Faktur PBF)*, *PPN Kurang/Lebih Bayar*, dan tombol **Catat Jurnal Kompensasi PPN**.
- **Kartu PPh Final UMKM**: menampilkan *Omzet Bruto Bulan Ini*, *Omzet Kumulatif Tahun Berjalan*, *Dasar Pengenaan*, *PPh Final Terutang*, dan tombol **Catat Jurnal PPh Final**.
- **Peringatan Otomatis Batas Omzet UMKM**: banner kuning muncul saat omzet kumulatif mencapai **80%** dan banner merah saat mencapai **100%** dari batas UMKM (Rp 4,8 Miliar/tahun).

<p align="center">
  <img src="gambar/22_owner_laporan_pajak.png" alt="Laporan Pajak Bulanan PPN dan PPh Final" width="310" />
  <img src="gambar/23_owner_tarif_pajak.png" alt="Layar Atur Tarif dan Riwayat Pajak" width="310" />
</p>
<p align="center"><em>Gambar 7.2 — Laporan Pajak Bulanan PPN & PPh Final UMKM (kiri) dan Layar Atur Tarif & Riwayat Pajak Dinamis (kanan).</em></p>

---

## 8. Cadangan Data, Reset Demo & Migrasi ke Server

Pada Mode Lokal, buka **Lainnya → Pengaturan** lalu gulir ke **Kartu Mode Lokal**:
- **Cadangkan Data (`.pharmapos`)**: mengekspor seluruh database lokal ke 1 berkas `.pharmapos` agar bisa disimpan ke Google Drive, WhatsApp, atau PC.
- **Pulihkan Data (`.pharmapos`)**: mengembalikan seluruh data dari berkas cadangan `.pharmapos`.
- **Isi Ulang Data Demo (3 Bulan)**: menghapus data lama lalu membuat ulang simulasi 3 bulan penuh (otomatis menyegarkan cache katalog Kasir).
- **Hapus Data Contoh**: membersihkan seluruh data simulasi (meminta konfirmasi ketik `HAPUS`) untuk mulai mencatat data apotek asli.
- **Hubungkan ke Server**: memigrasikan data lokal ke server backend PostgreSQL saat apotek siap beroperasi multi-perangkat.

---

## 9. Tanya Jawab & Pemecahan Masalah (FAQ)

**1. Kenapa gambar QRIS tidak muncul di Kasir?**
- Pastikan Pemilik sudah mengunggah gambar QRIS di **Lainnya → Pengaturan** hingga muncul status hijau *"QRIS aktif di layar pembayaran Kasir"*.
- Pastikan format gambar **PNG, JPG, atau WebP** dengan ukuran **maksimal 5 MB**.
- Bila gambar gagal dimuat di panel pembayaran Kasir, ketuk tombol **Muat Ulang QRIS**.

**2. Kenapa tombol Bayar di Kasir nonaktif?**
- Periksa apakah keranjang berisi obat berlogo **Merah "K" (Obat Keras)**, **Prekursor**, **Psikotropika**, atau **Narkotika**. Ketuk **Isi Data Resep Sekarang** di dalam keranjang atau pilih resep terverifikasi dari Apoteker.
- Periksa juga apakah jumlah item melebihi sisa stok yang tersedia.

**3. Printer Bluetooth struk tidak mencetak?**
- Pastikan Bluetooth HP aktif dan printer thermal 58mm sudah di-*pair* di pengaturan Bluetooth Android, lalu pilih perangkat printer di tab **Akun → Pengaturan Printer**.

**4. Lupa kata sandi akun Kasir / Gudang / Apoteker?**
- Pemilik (Owner) dapat mereset kata sandi pegawai kapan saja melalui **Lainnya → Pengguna → ikon titik tiga (⋮) → Reset Kata Sandi**.

**5. Muncul tulisan "Data katalog dari cache (offline)" di Kasir?**
- Pada Mode Server, artinya koneksi internet sedang terputus sehingga Kasir sementara membaca daftar obat dari penyimpanan perangkat. Begitu internet pulih, cari ulang atau tarik layar untuk kembali memuat data server terbaru.

**6. Muncul dialog "Stok batch berubah. Ambil sesuai instruksi terbaru" di Kasir?**
- Artinya antara saat obat masuk keranjang dan saat tombol bayar ditekan, ada transaksi lain (kasir lain atau pengesahan pengurangan) yang telah mengurangi batch yang sama sehingga alokasi FEFO bergeser ke batch berikutnya.
- **Solusi**: stok belum terpotong. Baca daftar batch terbaru yang muncul pada dialog, pastikan kemasan yang diambil dari rak sesuai dengan batch terbaru tersebut, lalu ketuk **Konfirmasi & Lanjutkan**.

**7. Muncul peringatan "Bukan batch FEFO. Ambil Batch ... lebih dulu." saat pindai/pilih batch?**
- Artinya kemasan yang diambil kasir memiliki tanggal kedaluwarsa lebih jauh dibandingkan batch FEFO yang masih tersedia di rak.
- **Solusi**: ketuk **Ambil yang benar** lalu ambil batch dengan ED terdekat sesuai arahan. Jika batch FEFO memang tidak bisa dipakai (mis. kemasan rusak, permintaan khusus dokter/pasien, atau tidak ditemukan di rak), ketuk **Gunakan batch ini** dan pilih alasan yang sesuai — kejadian ini akan otomatis tercatat di audit, Laporan Kepatuhan FEFO, dan mengirim notifikasi ke Apoteker.

**8. Muncul peringatan merah "Kartu stok tidak cocok dengan stok sistem!" pada layar Kartu Stok?**
- Artinya jumlah akumulasi buku besar `mutasi_stok` berbeda dengan sisa stok pada salah satu batch (misalnya akibat gangguan data lama sebelum aktivasi kartu stok).
- **Solusi**: ketuk tombol **Buka Stok Opname** pada peringatan tersebut untuk menghitung fisik rak dan menyelaraskan kembali saldo sistem secara resmi melalui pengesahan Apoteker.
