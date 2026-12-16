# Buku Panduan Pengguna PharmaPOS

**Aplikasi Kasir, Stok Obat (FEFO), dan Keuangan Apotek**

- **Versi Aplikasi:** 1.0.0
- **Tanggal Pembaruan:** 16 Desember 2026
- **Peran Pengguna:** Kasir · Apoteker (APA) · Staf Gudang · Pemilik Apotek (Owner)
- **Format Dokumen:** Markdown, Microsoft Word (`.docx`), dan PDF (`.pdf`) siap cetak A4

---

## Daftar Isi

1. [Cara Membaca Panduan Ini](#cara-membaca-panduan-ini)
2. [Mengenal PharmaPOS dalam 1 Halaman](#mengenal-pharmapos-dalam-1-halaman)
3. [Bab 1 — Memulai Aplikasi](#bab-1--memulai-aplikasi)
4. [Bab 2 — Panduan Kasir](#bab-2--panduan-kasir)
5. [Bab 3 — Panduan Apoteker (APA)](#bab-3--panduan-apoteker-apa)
6. [Bab 4 — Panduan Staf Gudang](#bab-4--panduan-staf-gudang)
7. [Bab 5 — Panduan Pemilik Apotek (Owner)](#bab-5--panduan-pemilik-apotek-owner)
8. [Bab 6 — Kartu Stok & Kepatuhan FEFO](#bab-6--kartu-stok--kepatuhan-fefo)
9. [Bab 7 — Jika Ada Masalah (Tanya Jawab Singkat)](#bab-7--jika-ada-masalah-tanya-jawab-singkat)
10. [Lampiran A — Daftar Istilah Penting](#lampiran-a--daftar-istilah-penting)
11. [Lampiran B — Daftar Akun Demo](#lampiran-b--daftar-akun-demo)
12. [Lampiran C — Arti Logo Golongan Obat](#lampiran-c--arti-logo-golongan-obat)
13. [Lampiran D — Arti Warna Peringatan di Aplikasi](#lampiran-d--arti-warna-peringatan-di-aplikasi)
14. [Lampiran E — Kartu Ringkas 1 Halaman per Peran](#lampiran-e--kartu-ringkas-1-halaman-per-peran)
15. [Lampiran F — Deklarasi Penggunaan AI](#lampiran-f--deklarasi-penggunaan-ai)

---

## Daftar Gambar

| No | Nama Gambar | Keterangan Singkat |
|---|---|---|
| Gambar 1 | `01_mulai_coba_demo.png` | Layar awal memilih tombol Coba Demo |
| Gambar 2 | `02_masuk_akun.png` | Layar Masuk dan pilihan akun demo |
| Gambar 3 | `03_kasir_mengenal.png` | Mengenal 4 bagian utama layar Kasir POS |
| Gambar 4 | `04_kasir_pilih_obat_bebas.png` | Menyaring Obat Bebas dan menambah barang |
| Gambar 5 | `05_kasir_bilah_keranjang.png` | Membuka bilah keranjang belanja di bawah layar |
| Gambar 6 | `06_kasir_keranjang_fefo_bayar.png` | Instruksi ambil batch FEFO, PPN 12%, dan tombol Bayar |
| Gambar 7 | `07_kasir_pilih_qris.png` | Memilih metode bayar QRIS / E-Wallet |
| Gambar 8 | `08_kasir_panel_qris.png` | Menampilkan kode QRIS apotek kepada pelanggan |
| Gambar 9 | `09_kasir_bayar_tunai.png` | Mengetuk tombol Pembayaran Sudah Diterima |
| Gambar 10 | `10_kasir_struk_berhasil.png` | Struk digital dan Lembar Ambil Barang FEFO |
| Gambar 11 | `11_kasir_ketuk_obat_keras.png` | Memilih obat keras berlogo K merah |
| Gambar 12 | `12_kasir_dialog_obat_keras.png` | Kotak peringatan obat keras wajib resep dokter |
| Gambar 13 | `13_kasir_riwayat.png` | Tab Riwayat penjualan hari ini |
| Gambar 14 | `14_kasir_ditahan.png` | Tab Ditahan untuk transaksi yang dijeda |
| Gambar 15 | `15_kasir_akun.png` | Tab Akun Kasir dan tombol keluar |
| Gambar 16 | `16_apa_mengenal_pengesahan.png` | Mengenal layar Pengesahan Resep Apoteker |
| Gambar 17 | `17_apa_cek_ai.png` | Layar Cek Interaksi Obat (AI) |
| Gambar 18 | `18_apa_near_expired.png` | Daftar obat mendekati tanggal kedaluwarsa |
| Gambar 19 | `19_apa_lainnya.png` | Menu Lainnya milik Apoteker |
| Gambar 20 | `20_gudang_mengenal_stok.png` | Mengenal layar Stok Barang milik Staf Gudang |
| Gambar 21 | `21_gudang_tab_fefo.png` | Tab FEFO dan saran penataan rak terdepan |
| Gambar 22 | `22_gudang_penerimaan.png` | Layar Penerimaan Barang dari pemasok (PBF) |
| Gambar 23 | `23_gudang_opname.png` | Layar Stok Opname fisik gudang |
| Gambar 24 | `24_gudang_pengajuan.png` | Layar Pengajuan Pemesanan (Defekta) |
| Gambar 25 | `25_gudang_lainnya.png` | Menu Lainnya milik Staf Gudang |
| Gambar 26 | `26_owner_beranda.png` | Mengenal Beranda Pemilik Apotek |
| Gambar 27 | `27_owner_laporan.png` | Laporan penjualan dan omzet harian |
| Gambar 28 | `28_owner_keuangan.png` | Laporan keuangan dan laba rugi apotek |
| Gambar 29 | `29_owner_ai_insight.png` | Layar AI Insight untuk prediksi stok |
| Gambar 30 | `30_owner_lainnya.png` | Menu Lainnya milik Pemilik Apotek |
| Gambar 31 | `31_kartu_stok.png` | Kartu Stok Obat sesuai standar pemeriksaan apotek |
| Gambar 32 | `32_kepatuhan_fefo.png` | Laporan Kepatuhan FEFO dan batch perlu cek opname |
| Gambar 33 | `33_owner_laporan_pajak.png` | Laporan Pajak Bulanan (PPN dan PPh Final UMKM) |
| Gambar 34 | `34_owner_tarif_pajak.png` | Pengaturan Tarif dan Riwayat Pajak Dinamis |
| Gambar 35 | `35_owner_pengaturan_qris.png` | Pengaturan QRIS Statis dan Rekening Bank |
| Gambar 36 | `36_owner_pengaturan_wajib_pindai.png` | Pengaturan Wajib Pindai Batch saat Penjualan |

---

## Cara Membaca Panduan Ini

Panduan ini disusun agar mudah diikuti oleh petugas apotek yang baru pertama kali memakai PharmaPOS.

- **Teks tebal** seperti **Bayar** atau **Riwayat** adalah nama tombol atau menu persis seperti di layar HP Anda.
- **Kotak oranye dan panah** pada gambar menandai bagian yang perlu Anda ketuk.
- **Lingkaran merah bernomor (1, 2, 3, 4)** menjelaskan bagian-bagian penting pada layar baru.
- **Kotak Perbesaran** memperbesar tulisan kecil agar mudah Anda baca, seperti instruksi nomor batch obat.
- Kata kerja perintah yang dipakai selalu konsisten:
  - **Ketuk**: sentuh sekali dengan jari.
  - **Ketik**: masukkan huruf atau angka lewat papan ketik HP.
  - **Geser**: usap layar ke atas, bawah, kiri, atau kanan.
  - **Pilih**: tentukan satu pilihan dari daftar.
  - **Tunggu**: diam sebentar sampai layar selesai memuat.

> **⚠ Perhatian:** Kotak kuning menandai aturan penting agar tidak salah melayani obat atau salah mencatat stok.

> **💡 Tips:** Kotak hijau berisi cara cepat yang membantu pekerjaan harian Anda lebih ringan.

> **ℹ Info:** Kotak biru berisi penjelasan singkat tentang cara kerja aplikasi.

---

## Mengenal PharmaPOS dalam 1 Halaman

PharmaPOS membagi akses layar sesuai tugas masing-masing petugas agar pekerjaan rapi dan aman.

| Peran | Siapa Penggunanya | Tugas Utama di PharmaPOS |
|---|---|---|
| **Kasir** | Petugas meja depan | Melayani pembelian obat, membaca instruksi ambil batch FEFO, menerima pembayaran Tunai/QRIS/Debit/Transfer, dan mencetak struk. |
| **Apoteker (APA)** | Apoteker Penanggung Jawab | Mengesahkan resep obat keras, mengecek keamanan interaksi obat, dan memantau obat mendekati kedaluwarsa. |
| **Staf Gudang** | Petugas stok & penerimaan | Mencatat barang datang dari pemasok (PBF), menata rak sesuai urutan kedaluwarsa (FEFO), melakukan stok opname, dan mengajukan pemesanan obat habis. |
| **Pemilik (Owner)** | Pemilik apotek | Memantau omzet harian, laba rugi, laporan pajak (PPN & PPh Final), kepatuhan FEFO, serta mengatur QRIS dan aturan kasir. |

### Dua Mode Penggunaan PharmaPOS

1. **Mode Lokal (di HP saja):** Semua data tersimpan di HP Anda dan bisa langsung dipakai tanpa internet. Cocok untuk latihan, demo, atau apotek dengan 1 HP.
2. **Mode Server Kantor:** Beberapa HP kasir, gudang, dan apoteker terhubung ke satu komputer server apotek melalui Wi-Fi.

> **💡 Tips:** Jika Anda baru belajar, pilih tombol **Coba Demo** terlebih dahulu. Aplikasi otomatis mengisi data contoh apotek selama 3 bulan lengkap dengan stok obat dan transaksi.

---

## Bab 1 — Memulai Aplikasi

### Tugas 1.1 — Memilih Mode Demo untuk Pertama Kali

**Tujuan:** Menyiapkan data contoh apotek agar Anda bisa langsung mencoba semua menu PharmaPOS.  
**Sebelum mulai:** Aplikasi PharmaPOS sudah terpasang di HP Android Anda.

1. **Ketuk** tombol **Coba Demo** pada layar pertama saat aplikasi dibuka.
   - *Hasil:* Aplikasi menyiapkan data contoh apotek secara otomatis, lalu berpindah ke layar **Masuk**.

![Gambar 1 — Layar awal memilih tombol Coba Demo](gambar/anotasi/01_mulai_coba_demo.png)
*Gambar 1: Ketuk tombol Coba Demo yang ditandai kotak oranye untuk langsung berlatih memakai data contoh.*

> **ℹ Info:** Anda hanya perlu memilih mode ini satu kali di awal. Setelah itu, aplikasi akan langsung membuka layar **Masuk**.

**Selesai jika:** Layar **Masuk** dengan logo PharmaPOS sudah muncul di HP Anda.  
**Jika ada masalah:** Jika layar tidak berpindah setelah 10 detik, tutup lalu buka kembali aplikasi PharmaPOS.

---

### Tugas 1.2 — Masuk ke Akun Sesuai Peran Anda

**Tujuan:** Masuk ke tampilan kerja sesuai peran (Kasir, Apoteker, Staf Gudang, atau Pemilik).  
**Sebelum mulai:** Anda sudah berada di layar **Masuk** dan mengetahui username serta kata sandi akun Anda.

1. **Ketik** nama pengguna Anda di kolom **Username / ID Pegawai** (bagian bernomor **1**).
2. **Ketik** kata sandi Anda di kolom **Kata sandi** (bagian bernomor **2**).
3. **Ketuk** tombol **Masuk** di bawah kolom kata sandi.
   - *Hasil:* Layar utama sesuai peran Anda terbuka dan menu navigasi tampil di bagian bawah layar.

![Gambar 2 — Layar Masuk dan pilihan akun demo](gambar/anotasi/02_masuk_akun.png)
*Gambar 2: Isi kolom nomor 1 dan 2, atau ketuk salah satu tombol peran di area nomor 3 untuk masuk cepat saat latihan.*

> **💡 Tips:** Saat memakai Mode Demo, Anda cukup mengetuk salah satu tombol di area nomor **3** (**Kasir**, **Apoteker**, **Gudang**, atau **Owner**), lalu ketuk **Masuk**.

**Selesai jika:** Nama peran Anda tampil di sudut kanan atas layar (misalnya `KASIR` atau `OWNER`).  
**Jika ada masalah:** Jika muncul pesan salah sandi, ketuk tulisan **Tampilkan** di kanan kolom kata sandi untuk memeriksa ketikan huruf besar dan kecil.

---

## Bab 2 — Panduan Kasir

### Mengenal Layar Kasir

Sebelum melayani pembeli, kenali dulu 4 bagian utama layar Kasir berikut ini:

![Gambar 3 — Mengenal 4 bagian utama layar Kasir POS](gambar/anotasi/03_kasir_mengenal.png)
*Gambar 3: Empat bagian utama layar Kasir beserta perbesaran kartu obat yang menampilkan logo golongan hijau.*

- **Bagian 1 — Kotak Pencarian & Pindai:** Ketik nama obat di sini, atau ketuk **Pindai** untuk membaca barcode kemasan dengan kamera HP.
- **Bagian 2 — Penyaring Golongan:** Ketuk **Semua**, **Obat Bebas**, atau **Obat Keras** untuk menyaring daftar barang dengan cepat.
- **Bagian 3 — Daftar Obat & Tombol Tambah:** Setiap kartu menampilkan logo golongan obat, nama obat, sisa stok, harga jual, dan tombol **+** untuk memasukkan ke keranjang.
- **Bagian 4 — Menu Navigasi Bawah:** Berpindah cepat antara tab **Penjualan**, **Riwayat**, **Ditahan**, dan **Akun**.

---

### Tugas 2.1 — Melayani Pembelian Obat Bebas & Membaca Instruksi FEFO

**Tujuan:** Memasukkan obat bebas ke keranjang dan mengambil stok dari batch yang paling cepat kedaluwarsa.  
**Sebelum mulai:** Anda sudah masuk sebagai **Kasir** dan berada di tab **Penjualan**.

1. **Ketuk** penyaring **Obat Bebas** di bawah judul **Daftar Barang**, lalu **ketuk** kartu obat yang dibeli pelanggan (contoh: Antasida Doen Kunyah).
   - *Hasil:* Jumlah obat bertambah menjadi `1` dan bilah keranjang hijau muncul di bagian bawah layar.

![Gambar 4 — Menyaring Obat Bebas dan menambah barang](gambar/anotasi/04_kasir_pilih_obat_bebas.png)
*Gambar 4: Ketuk tombol tambah pada kartu obat bebas yang diminta pelanggan.*

2. **Ketuk** bilah keranjang hijau di bagian bawah layar untuk memeriksa isi belanjaan.
   - *Hasil:* Panel **Keranjang** terbuka dari bawah layar.

![Gambar 5 — Membuka bilah keranjang belanja di bawah layar](gambar/anotasi/05_kasir_bilah_keranjang.png)
*Gambar 5: Bilah keranjang hijau menampilkan jumlah barang dan total sementara.*

3. **Baca** kotak instruksi hijau bertuliskan **Ambil: 1 dari Batch ... · ED ...** (lihat kotak Perbesaran pada Gambar 6), lalu ambil obat fisik di rak sesuai nomor batch tersebut.
4. **Ketuk** tombol **Bayar** di bagian bawah panel **Keranjang**.
   - *Hasil:* Panel pilihan metode pembayaran terbuka.

![Gambar 6 — Instruksi ambil batch FEFO, PPN 12%, dan tombol Bayar](gambar/anotasi/06_kasir_keranjang_fefo_bayar.png)
*Gambar 6: Ambil obat dari rak sesuai nomor batch pada kotak hijau (diperbesar), periksa rincian PPN 12%, lalu ketuk Bayar.*

> **⚠ Perhatian:** Selalu ambil obat dari batch yang disarankan PharmaPOS (metode FEFO — tanggal kedaluwarsa terdekat keluar lebih dulu). Ini mencegah obat kedaluwarsa menumpuk di rak.

**Selesai jika:** Panel **Pembayaran** terbuka dengan total belanja yang sesuai.  
**Jika ada masalah:** Jika stok fisik batch yang disarankan ternyata habis di rak, laporkan ke Staf Gudang untuk dicek pada Stok Opname.

---

### Tugas 2.2 — Menerima Pembayaran QRIS & Mencetak Struk

**Tujuan:** Menyelesaikan pembayaran pelanggan secara non-tunai (QRIS) dan menampilkan struk digital.  
**Sebelum mulai:** Anda sudah berada di panel **Pembayaran** dari Tugas 2.1.

1. **Ketuk** tombol **QRIS / E-Wallet** pada daftar metode pembayaran.
   - *Hasil:* Gambar kode QRIS milik apotek tampil besar di tengah layar.

![Gambar 7 — Memilih metode bayar QRIS / E-Wallet](gambar/anotasi/07_kasir_pilih_qris.png)
*Gambar 7: Ketuk pilihan QRIS / E-Wallet jika pelanggan membayar dengan dompet digital atau m-banking.*

2. **Tunjukkan** layar HP kepada pelanggan agar memindai kode QRIS sebesar nominal yang tertera.
   - *Hasil:* Pelanggan menyelesaikan transfer dan menunjukkan bukti berhasil di HP mereka.

![Gambar 8 — Menampilkan kode QRIS apotek kepada pelanggan](gambar/anotasi/08_kasir_panel_qris.png)
*Gambar 8: Pastikan nominal transfer pelanggan sama persis dengan angka total di atas kode QRIS.*

> **⚠ Perhatian:** Pastikan uang benar-benar sudah masuk di mutasi rekening atau layar bukti transfer pelanggan sebelum Anda mengetuk tombol konfirmasi.

3. **Ketuk** tombol **Pembayaran Sudah Diterima** di bagian paling bawah.
   - *Hasil:* Transaksi tersimpan, stok FEFO berkurang otomatis, dan layar **Struk Digital** tampil.

![Gambar 9 — Mengetuk tombol Pembayaran Sudah Diterima](gambar/anotasi/09_kasir_bayar_tunai.png)
*Gambar 9: Ketuk Pembayaran Sudah Diterima setelah pembayaran pelanggan terkonfirmasi.*

4. **Periksa** struk digital serta bagian **Lembar Ambil Barang** (nomor **1**), lalu **ketuk** **Cetak Struk** jika printer Bluetooth terhubung, atau **ketuk** **Transaksi Baru** (nomor **2**) untuk melayani pembeli berikutnya.
   - *Hasil:* Keranjang kembali kosong dan layar siap melayani pelanggan berikutnya.

![Gambar 10 — Struk digital dan Lembar Ambil Barang FEFO](gambar/anotasi/10_kasir_struk_berhasil.png)
*Gambar 10: Bagian nomor 1 menampilkan Lembar Ambil Barang sesuai batch FEFO; ketuk nomor 2 (Transaksi Baru) untuk kembali ke kasir.*

> **💡 Tips:** Jika pelanggan membayar tunai, pilih metode **Tunai**, ketuk **Uang pas** untuk nominal pas, lalu selesaikan pembayaran.

**Selesai jika:** Muncul tulisan **Penjualan berhasil disimpan.** dan tanda **Stok FEFO otomatis dikurangi**.  
**Jika ada masalah:** Jika gambar QRIS belum muncul, minta Pemilik Apotek mengunggah gambar QRIS di menu **Pengaturan Apotek** (lihat Bab 5).

---

### Tugas 2.3 — Melayani Pembelian Obat Keras (Wajib Resep Dokter)

**Tujuan:** Memastikan setiap penjualan obat keras (logo huruf K merah) tercatat bersama data resep dokter.  
**Sebelum mulai:** Pelanggan membawa resep dokter asli atau resep yang sudah disahkan Apoteker.

1. **Ketuk** penyaring **Obat Keras**, lalu **ketuk** kartu obat keras yang diminta (contoh: Amoxicillin 500 mg).
   - *Hasil:* Muncul kotak peringatan **Obat keras wajib dengan resep dokter**.

![Gambar 11 — Memilih obat keras berlogo K merah](gambar/anotasi/11_kasir_ketuk_obat_keras.png)
*Gambar 11: Obat keras ditandai lingkaran merah dengan huruf K di sebelah kiri nama obat.*

2. **Pilih** salah satu dari dua tombol pada kotak dialog:
   - **Ketuk** **Pilih Resep Terverifikasi** (nomor **1**) jika Apoteker sudah mengesahkan resep pasien di aplikasi.
   - **Ketuk** **Isi Data Resep** (nomor **2**) untuk mengetik Nomor Resep, Nama Dokter, Nama Pasien, dan Tanggal Resep secara langsung.
   - *Hasil:* Setelah data resep dipilih atau diisi, obat masuk ke keranjang dan tombol **Bayar** aktif kembali.

![Gambar 12 — Kotak peringatan obat keras wajib resep dokter](gambar/anotasi/12_kasir_dialog_obat_keras.png)
*Gambar 12: Pilih resep yang sudah diverifikasi Apoteker (nomor 1) atau isi data resep manual (nomor 2).*

> **⚠ Perhatian:** Tanpa data resep dokter, tombol bayar akan terkunci otomatis. Jangan pernah menjual obat keras tanpa resep dokter yang sah.

**Selesai jika:** Data resep terlampir di keranjang dan pembayaran dapat diproses seperti biasa.  
**Jika ada masalah:** Jika pelanggan tidak membawa resep dokter, ketuk **Batal** dan arahkan pelanggan untuk berkonsultasi dengan Apoteker atau dokter terlebih dahulu.

---

### Tugas 2.4 — Melihat Riwayat Penjualan, Transaksi Ditahan, & Keluar Akun

**Tujuan:** Mengecek transaksi hari ini, melanjutkan belanja yang sempat dijeda, dan keluar akun saat ganti shift.

1. **Ketuk** tab **Riwayat** di menu bawah untuk melihat daftar penjualan hari ini beserta nomor fakturnya.
   - *Hasil:* Daftar transaksi hari ini tampil berurutan dari yang paling baru.

![Gambar 13 — Tab Riwayat penjualan hari ini](gambar/anotasi/13_kasir_riwayat.png)
*Gambar 13: Ketuk salah satu baris transaksi pada tab Riwayat untuk melihat detail atau mencetak ulang struk.*

2. **Ketuk** tab **Ditahan** jika Anda sebelumnya menekan **Tahan** karena pelanggan masih mengambil barang tambahan.
   - *Hasil:* Daftar belanjaan yang dijeda tampil dan siap dilanjutkan kapan saja.

![Gambar 14 — Tab Ditahan untuk transaksi yang dijeda](gambar/anotasi/14_kasir_ditahan.png)
*Gambar 14: Tab Ditahan menyimpan keranjang sementara tanpa mengganggu antrean pembeli lain.*

3. **Ketuk** tab **Akun** di pojok kanan bawah saat shift Anda selesai, lalu ketuk tombol keluar akun.
   - *Hasil:* Akun Anda keluar dengan aman dan layar kembali ke halaman **Masuk** untuk petugas shift berikutnya.

![Gambar 15 — Tab Akun Kasir dan tombol keluar](gambar/anotasi/15_kasir_akun.png)
*Gambar 15: Periksa nama petugas yang sedang aktif dan atur printer Bluetooth dari tab Akun.*

**Selesai jika:** Anda dapat memeriksa ulang transaksi hari ini dan keluar akun dengan rapi saat pergantian shift.  
**Jika ada masalah:** Jika daftar **Riwayat** kosong, geser layar ke bawah untuk menyegarkan data.

---

## Bab 3 — Panduan Apoteker (APA)

### Mengenal Layar Pengesahan Resep

Saat masuk sebagai **Apoteker**, layar utama langsung menampilkan daftar resep masuk yang memerlukan pemeriksaan klinis.

![Gambar 16 — Mengenal layar Pengesahan Resep Apoteker](gambar/anotasi/16_apa_mengenal_pengesahan.png)
*Gambar 16: Empat bagian utama layar Apoteker — daftar antrean resep dan menu navigasi bawah.*

- **Bagian 1 — Pengesahan Resep:** Menampilkan resep pasien yang menunggu persetujuan atau sudah disahkan.
- **Bagian 2 — Tab Cek AI:** Membuka alat bantu cek interaksi antar-obat dalam satu resep.
- **Bagian 3 — Tab Near-Expired:** Memantau daftar batch obat yang mendekati tanggal kedaluwarsa.
- **Bagian 4 — Tab Lainnya:** Membuka menu tambahan seperti Kartu Stok dan Kepatuhan FEFO.

---

### Tugas 3.1 — Mengecek Interaksi Obat (Cek AI) & Obat Near-Expired

**Tujuan:** Memastikan kombinasi obat dalam resep aman bagi pasien dan menindaklanjuti obat yang mendekati kedaluwarsa.  
**Sebelum mulai:** Anda sudah masuk menggunakan akun **Apoteker**.

1. **Ketuk** tab **Cek AI** di menu navigasi bawah.
   - *Hasil:* Layar pemeriksaan interaksi obat terbuka untuk memeriksa kombinasi obat pasien.

![Gambar 17 — Layar Cek Interaksi Obat (AI)](gambar/anotasi/17_apa_cek_ai.png)
*Gambar 17: Gunakan tab Cek AI untuk mendeteksi potensi interaksi berbahaya antar-obat.*

> **⚠ Perhatian:** Hasil **Cek AI** adalah alat bantu klinis. Keputusan akhir pengesahan resep tetap berada pada pertimbangan profesional Apoteker Penanggung Jawab.

2. **Ketuk** tab **Near-Expired** di menu navigasi bawah untuk melihat daftar batch obat yang akan segera kedaluwarsa.
   - *Hasil:* Daftar batch tampil berurutan dari tanggal kedaluwarsa yang paling dekat.

![Gambar 18 — Daftar obat mendekati tanggal kedaluwarsa](gambar/anotasi/18_apa_near_expired.png)
*Gambar 18: Prioritaskan penjualan, retur ke pemasok, atau karantina untuk batch bertanda peringatan merah/kuning.*

3. **Ketuk** tab **Lainnya** di pojok kanan bawah untuk mengakses **Kartu Stok Obat**, **Laporan Kepatuhan FEFO**, dan menu profil akun.
   - *Hasil:* Daftar menu tambahan Apoteker tampil lengkap.

![Gambar 19 — Menu Lainnya milik Apoteker](gambar/anotasi/19_apa_lainnya.png)
*Gambar 19: Dari tab Lainnya, Apoteker dapat membuka Kartu Stok dan memantau kedisiplinan FEFO.*

**Selesai jika:** Resep berisiko sudah diperiksa dan daftar obat mendekati kedaluwarsa sudah terpantau.  
**Jika ada masalah:** Jika daftar resep belum muncul, geser layar ke bawah untuk memuat ulang data terbaru.

---

## Bab 4 — Panduan Staf Gudang

### Mengenal Layar Stok & Tab FEFO (Penataan Rak)

Saat masuk sebagai **Gudang**, Anda langsung melihat ringkasan stok seluruh obat beserta menu gudang di bagian bawah.

![Gambar 20 — Mengenal layar Stok Barang milik Staf Gudang](gambar/anotasi/20_gudang_mengenal_stok.png)
*Gambar 20: Layar Stok Barang menampilkan jumlah stok per obat, penyaring tab FEFO, dan navigasi gudang.*

- **Bagian 1 — Pencarian & Penyaring Stok:** Cari obat tertentu atau saring stok yang menipis.
- **Bagian 2 — Tab FEFO:** Menampilkan urutan batch berdasarkan kedaluwarsa terdekat beserta saran penataan rak terdepan.
- **Bagian 3 — Daftar Kartu Obat:** Menampilkan nama obat, kode, total stok, dan lokasi rak.
- **Bagian 4 — Navigasi Bawah Gudang:** Berpindah cepat ke **Stok**, **Terima**, **Opname**, **Pesan**, dan **Lainnya**.

---

### Tugas 4.1 — Menata Rak dengan Tab FEFO

**Tujuan:** Memastikan obat yang paling cepat kedaluwarsa selalu diletakkan di bagian depan rak agar mudah diambil Kasir.  
**Sebelum mulai:** Anda sudah masuk sebagai **Gudang** dan berada di tab **Stok**.

1. **Ketuk** tab **FEFO** di bagian atas layar **Stok**.
   - *Hasil:* Daftar batch obat tampil urut dari tanggal kedaluwarsa paling dekat beserta lokasi raknya.

![Gambar 21 — Tab FEFO dan saran penataan rak terdepan](gambar/anotasi/21_gudang_tab_fefo.png)
*Gambar 21: Pindahkan kotak obat dari urutan teratas daftar FEFO ke posisi paling depan di rak apotek.*

> **💡 Tips:** Lakukan pengecekan tab **FEFO** setiap kali barang baru datang agar stok baru (ED lebih lama) diletakkan di bagian belakang rak.

**Selesai jika:** Susunan fisik obat di rak sesuai dengan urutan tanggal kedaluwarsa terdekat di tab **FEFO**.  
**Jika ada masalah:** Jika lokasi rak masih kosong (`-`), lengkapi kode rak agar Kasir lebih cepat menemukan obat.

---

### Tugas 4.2 — Mencatat Penerimaan Barang, Stok Opname, & Pengajuan Pemesanan

**Tujuan:** Mencatat barang masuk dari pemasok (PBF), mencocokkan stok fisik, dan mengajukan pemesanan obat yang menipis.  
**Sebelum mulai:** Siapkan faktur dari pemasok (PBF) beserta fisik dus obat yang diterima.

1. **Ketuk** tab **Terima** di menu navigasi bawah untuk mencatat penerimaan barang baru.
   - *Hasil:* Formulir penerimaan barang terbuka untuk mengisi pemasok, nomor faktur, nomor batch, tanggal kedaluwarsa, dan jumlah.

![Gambar 22 — Layar Penerimaan Barang dari pemasok (PBF)](gambar/anotasi/22_gudang_penerimaan.png)
*Gambar 22: Pastikan nomor batch dan tanggal kedaluwarsa (ED) diketik persis seperti yang tercetak pada kemasan obat.*

2. **Ketuk** tab **Opname** saat Anda melakukan penghitungan stok fisik di rak dan gudang.
   - *Hasil:* Daftar obat beserta stok catatan aplikasi tampil siap dibandingkan dengan hasil hitungan fisik Anda.

![Gambar 23 — Layar Stok Opname fisik gudang](gambar/anotasi/23_gudang_opname.png)
*Gambar 23: Isi jumlah hitungan fisik sebenarnya; jika ada selisih, tambahkan catatan alasan yang jelas.*

3. **Ketuk** tab **Pesan** untuk melihat daftar obat yang stoknya menipis (**Defekta**) dan membuat pengajuan pemesanan ke pemasok.
   - *Hasil:* Daftar obat yang perlu segera dipesan ulang tampil beserta saran jumlah pesan.

![Gambar 24 — Layar Pengajuan Pemesanan (Defekta)](gambar/anotasi/24_gudang_pengajuan.png)
*Gambar 24: Gunakan daftar pengajuan ini agar obat laris tidak sampai kosong saat dibutuhkan pasien.*

4. **Ketuk** tab **Lainnya** di pojok kanan bawah untuk membuka **Kartu Stok Obat**, **Laporan Kepatuhan FEFO**, dan menu akun gudang.
   - *Hasil:* Menu tambahan Staf Gudang tampil lengkap.

![Gambar 25 — Menu Lainnya milik Staf Gudang](gambar/anotasi/25_gudang_lainnya.png)
*Gambar 25: Ketuk Kartu Stok Obat atau Laporan Kepatuhan FEFO dari tab Lainnya kapan pun diperlukan.*

**Selesai jika:** Setiap barang masuk sudah tercatat batch dan tanggal kedaluwarsanya, dan selisih opname sudah dilaporkan.  
**Jika ada masalah:** Jika tanggal kedaluwarsa di kemasan hanya menulis bulan dan tahun (misal `05/2028`), masukkan hari terakhir bulan tersebut (`31-05-2028`).

---

## Bab 5 — Panduan Pemilik Apotek (Owner)

### Mengenal Beranda Pemilik

Layar **Beranda** merangkum kesehatan usaha apotek Anda dalam satu pandangan cepat.

![Gambar 26 — Mengenal Beranda Pemilik Apotek](gambar/anotasi/26_owner_beranda.png)
*Gambar 26: Empat area utama Beranda Pemilik — ringkasan omzet, peringatan stok, dan menu navigasi bawah.*

- **Bagian 1 — Kartu Ringkasan Hari Ini:** Menampilkan total omzet penjualan dan jumlah transaksi hari ini.
- **Bagian 2 — Peringatan Cepat:** Menampilkan jumlah obat stok menipis (Defekta) dan obat mendekati kedaluwarsa.
- **Bagian 3 — Tab Laporan & Keuangan:** Membuka rincian penjualan, laba rugi, dan kas apotek.
- **Bagian 4 — Tab Lainnya:** Membuka **Kartu Stok Obat**, **Laporan Kepatuhan FEFO**, **Laporan Pajak**, dan **Pengaturan Apotek**.

---

### Tugas 5.1 — Memantau Laporan Penjualan, Keuangan, & AI Insight

**Tujuan:** Mengecek perkembangan omzet, laba bersih, dan rekomendasi stok secara berkala.  
**Sebelum mulai:** Anda sudah masuk menggunakan akun **Owner**.

1. **Ketuk** tab **Laporan** di menu bawah untuk melihat grafik penjualan, omzet per periode, dan obat terlaris.
   - *Hasil:* Laporan penjualan harian hingga bulanan tampil lengkap beserta rincian metode pembayaran.

![Gambar 27 — Laporan penjualan dan omzet harian](gambar/anotasi/27_owner_laporan.png)
*Gambar 27: Gunakan tab Laporan untuk membandingkan penjualan Tunai, QRIS, Debit, dan Transfer.*

2. **Ketuk** tab **Keuangan** untuk melihat laporan laba rugi, harga pokok penjualan, beban operasional, dan utang pemasok.
   - *Hasil:* Ringkasan laba kotor dan laba bersih apotek tampil otomatis.

![Gambar 28 — Laporan keuangan dan laba rugi apotek](gambar/anotasi/28_owner_keuangan.png)
*Gambar 28: Tab Keuangan membantu Anda memantau keuntungan bersih apotek setiap bulan.*

3. **Ketuk** tab **AI Insight** untuk melihat perkiraan kebutuhan stok obat beberapa minggu ke depan berdasarkan riwayat penjualan.
   - *Hasil:* Daftar obat yang diprediksi cepat habis tampil beserta saran jumlah belanja.

![Gambar 29 — Layar AI Insight untuk prediksi stok](gambar/anotasi/29_owner_ai_insight.png)
*Gambar 29: Manfaatkan AI Insight untuk mencegah kehabisan obat laris saat musim ramai.*

**Selesai jika:** Anda sudah memeriksa omzet, laba bersih, dan daftar saran stok bulan ini.  
**Jika ada masalah:** Jika angka hari ini masih `Rp0`, pastikan sudah ada transaksi hari ini atau ubah rentang tanggal ke bulan berjalan.

---

### Tugas 5.2 — Mengelola Laporan Pajak & Tarif Pajak Dinamis

**Tujuan:** Memeriksa rekap PPN dan PPh Final UMKM bulanan serta menyesuaikan tarif pajak jika aturan pemerintah berubah.  
**Sebelum mulai:** Anda sudah masuk sebagai **Owner**.

1. **Ketuk** tab **Lainnya** di pojok kanan bawah layar Pemilik.
   - *Hasil:* Daftar menu pengelolaan apotek tampil lengkap.

![Gambar 30 — Menu Lainnya milik Pemilik Apotek](gambar/anotasi/30_owner_lainnya.png)
*Gambar 30: Dari tab Lainnya, Anda dapat membuka Kartu Stok, Kepatuhan FEFO, Laporan Pajak, dan Pengaturan Apotek.*

2. **Ketuk** menu **Laporan Pajak** untuk melihat rekap PPN Keluaran dan perhitungan PPh Final UMKM 0,5% pada bulan berjalan.
   - *Hasil:* Rincian pajak bulanan tampil lengkap beserta dasar hukum yang berlaku.

![Gambar 31 — Laporan Pajak Bulanan (PPN dan PPh Final UMKM)](gambar/anotasi/33_owner_laporan_pajak.png)
*Gambar 31: Laporan Pajak merangkum dasar pengenaan pajak (DPP), PPN 12%, dan estimasi PPh Final UMKM.*

3. Untuk memperbarui tarif pajak di masa depan, buka **Pengaturan Apotek** lalu **ketuk** tombol **Atur Tarif & Riwayat Pajak**.
   - *Hasil:* Layar tarif pajak aktif dan riwayat perubahan tarif tampil.

![Gambar 32 — Pengaturan Tarif dan Riwayat Pajak Dinamis](gambar/anotasi/34_owner_tarif_pajak.png)
*Gambar 32: Jika peraturan pajak berubah, Anda cukup menambah tarif baru tanpa perlu menunggu pembaruan aplikasi.*

> **ℹ Info:** Secara bawaan, PharmaPOS sudah menyiapkan aturan PPN PMK 131/2024 (12% dengan DPP 11/12 = efektif 11%) dan PPh Final UMKM 0,5%.

**Selesai jika:** Rekap pajak bulanan sudah sesuai dengan status PKP/Non-PKP apotek Anda.  
**Jika ada masalah:** Jika apotek Anda belum berstatus PKP, matikan sakelar **Status PKP (Pengusaha Kena Pajak)** di **Pengaturan Apotek** agar PPN tidak tampil di struk pembeli.

---

### Tugas 5.3 — Mengatur QRIS Statis, Rekening Bank, & Wajib Pindai Batch

**Tujuan:** Menampilkan kode QRIS resmi apotek di layar Kasir dan mengaktifkan aturan wajib pindai batch saat penjualan.  
**Sebelum mulai:** Siapkan foto gambar QRIS resmi apotek di galeri HP Anda.

1. Dari tab **Lainnya**, **ketuk** menu **Pengaturan Apotek**, lalu **geser** layar ke bawah hingga bagian **Pembayaran Non-Tunai (QRIS & Transfer)**.
   - *Hasil:* Bagian unggah gambar QRIS dan kolom nomor rekening bank tampil di layar.

![Gambar 33 — Pengaturan QRIS Statis dan Rekening Bank](gambar/anotasi/35_owner_pengaturan_qris.png)
*Gambar 33: Ketuk Ganti QRIS untuk memilih gambar QRIS dari galeri HP, lalu isi nama bank dan nomor rekening apotek.*

2. **Geser** lagi ke bagian bawah hingga terlihat sakelar **Wajib pindai batch saat penjualan**, lalu aktifkan jika Anda ingin Kasir wajib memindai atau mengonfirmasi batch FEFO sebelum tombol Bayar aktif.
3. **Ketuk** tombol **Simpan Semua Pengaturan** di bagian paling bawah layar.
   - *Hasil:* Muncul pesan pengaturan berhasil disimpan dan langsung berlaku untuk seluruh Kasir.

![Gambar 34 — Pengaturan Wajib Pindai Batch saat Penjualan](gambar/anotasi/36_owner_pengaturan_wajib_pindai.png)
*Gambar 34: Aktifkan sakelar Wajib pindai batch saat penjualan (ditandai kotak oranye) untuk pengawasan FEFO lebih ketat.*

> **⚠ Perhatian:** Jangan lupa mengetuk tombol **Simpan Semua Pengaturan** setelah mengubah QRIS, pajak, atau sakelar wajib pindai agar perubahan tidak hilang.

**Selesai jika:** Status hijau **QRIS aktif di layar pembayaran Kasir.** tampil dan pengaturan tersimpan.  
**Jika ada masalah:** Jika gambar QRIS gagal diunggah, pastikan ukuran file gambar di bawah 2 MB dan berformat JPG atau PNG.

---

## Bab 6 — Kartu Stok & Kepatuhan FEFO

### Tugas 6.1 — Membuka dan Mengunduh Kartu Stok Obat (PDF / CSV)

**Tujuan:** Melihat riwayat keluar-masuk setiap obat per batch dan mencetak Kartu Stok untuk arsip atau pemeriksaan Dinas Kesehatan / BPOM.  
**Sebelum mulai:** Masuk sebagai **Owner**, **Apoteker**, atau **Gudang**, lalu buka tab **Lainnya** dan ketuk **Kartu Stok Obat**.

1. **Ketuk** tombol **Ganti** di kanan atas jika ingin memilih nama obat lain, lalu atur rentang tanggal dan penyaring batch sesuai kebutuhan.
2. **Periksa** bagian **Saldo awal periode** (nomor **3**) dan tanda hijau **Sesuai FEFO** (nomor **4**) pada setiap transaksi keluar.
3. **Ketuk** **Unduh PDF** (nomor **1**) untuk dokumen siap cetak ber-kop apotek, atau **Unduh CSV** (nomor **2**) untuk dibuka di Excel.
   - *Hasil:* File Kartu Stok tersimpan di HP dan siap dicetak atau dibagikan.

![Gambar 35 — Kartu Stok Obat sesuai standar pemeriksaan apotek](gambar/anotasi/31_kartu_stok.png)
*Gambar 35: Bagian 1 & 2 untuk mengunduh laporan; bagian 3 menampilkan saldo awal periode; bagian 4 menandai kepatuhan FEFO.*

> **ℹ Info:** Format Kartu Stok PDF sudah mencantumkan nama apotek, nama APJ, nomor SIPA, nomor batch, tanggal kedaluwarsa, masuk, keluar, sisa, dan nama petugas sesuai standar Permenkes 73/2016.

**Selesai jika:** File PDF atau CSV Kartu Stok berhasil dibuat dan angkanya cocok dengan stok akhir obat.  
**Jika ada masalah:** Jika nama APJ atau nomor SIPA di kop PDF masih kosong, lengkapi dulu di menu **Pengaturan Apotek**.

---

### Tugas 6.2 — Memantau Laporan Kepatuhan FEFO

**Tujuan:** Mengetahui seberapa disiplin tim mengambil batch kedaluwarsa terdekat dan melihat daftar batch yang perlu dicek opname.  
**Sebelum mulai:** Dari tab **Lainnya**, **ketuk** menu **Laporan Kepatuhan FEFO**.

1. **Periksa** angka persentase kepatuhan FEFO di bagian atas layar.
2. **Geser** ke bawah untuk melihat daftar transaksi yang mengambil batch non-FEFO beserta alasannya, serta daftar batch yang ditandai perlu cek opname.
   - *Hasil:* Pemilik dan Apoteker segera tahu rak mana yang perlu dirapikan ulang oleh Staf Gudang.

![Gambar 36 — Laporan Kepatuhan FEFO dan batch perlu cek opname](gambar/anotasi/32_kepatuhan_fefo.png)
*Gambar 36: Pantau persentase kepatuhan FEFO secara rutin agar tidak ada obat yang terlewat kedaluwarsa.*

**Selesai jika:** Setiap batch yang ditandai perlu cek opname sudah ditindaklanjuti pada jadwal Stok Opname.  
**Jika ada masalah:** Jika tingkat kepatuhan FEFO turun di bawah 95%, ajak Staf Gudang menata ulang rak depan mengikuti urutan tab **FEFO**.

---

## Bab 7 — Jika Ada Masalah (Tanya Jawab Singkat)

| Masalah yang Terjadi | Penyebab Paling Sering | Cara Mengatasi |
|---|---|---|
| Muncul pesan **Username atau kata sandi salah** | Huruf besar/kecil keliru atau ada spasi di akhir | Ketuk **Tampilkan** di kolom kata sandi, periksa kembali ketikan Anda, lalu ketuk **Masuk**. |
| Tombol **Bayar** tidak bisa diketuk saat menjual obat | Ada **Obat Keras** di keranjang tetapi data resep belum diisi | Ketuk **Isi Resep** di atas keranjang, lengkapi nomor resep, nama dokter, dan pasien, lalu simpan. |
| Gambar **QRIS** tidak muncul di layar Kasir | Pemilik belum mengunggah foto QRIS apotek | Minta Pemilik membuka **Lainnya** → **Pengaturan Apotek**, unggah gambar QRIS, lalu ketuk **Simpan Semua Pengaturan**. |
| Muncul pesan **Tidak ada koneksi internet atau server tidak merespons** | HP terputus dari Wi-Fi server kantor (pada Mode Server) | Periksa sambungan Wi-Fi HP Anda. Jika memakai **Mode Lokal**, aplikasi tetap berjalan normal tanpa internet. |
| Stok fisik di rak tidak sama dengan angka di aplikasi | Ada obat rusak, hilang, atau belum dicatat penerimaannya | Lakukan **Stok Opname** di akun Gudang dan tulis alasan selisihnya dengan jelas. |
| Struk tidak keluar dari printer Bluetooth | Printer belum dinyalakan atau belum dipilih di tab **Akun** | Nyalakan printer thermal, aktifkan Bluetooth HP, lalu pilih nama printer pada tab **Akun**. |

---

## Lampiran A — Daftar Istilah Penting

| Istilah | Arti Sederhana untuk Sehari-hari |
|---|---|
| **FEFO** (*First Expired, First Out*) | Aturan mengeluarkan obat yang tanggal kedaluwarsanya paling dekat terlebih dahulu. |
| **Batch** | Kode kelompok produksi obat yang tercetak di kemasan atau strip obat. |
| **ED** (*Expired Date*) | Tanggal kedaluwarsa; batas waktu terakhir obat aman digunakan pasien. |
| **Near-Expired** | Obat yang sudah mendekati tanggal kedaluwarsa (misalnya kurang dari 90 hari lagi). |
| **Defekta** | Daftar obat yang stoknya sudah menipis atau habis dan perlu segera dipesan lagi. |
| **Stok Opname** | Kegiatan menghitung jumlah fisik obat di rak lalu mencocokkannya dengan catatan aplikasi. |
| **PBF** (*Pedagang Besar Farmasi*) | Perusahaan pemasok resmi tempat apotek membeli stok obat. |
| **Kartu Stok** | Catatan riwayat keluar-masuk satu jenis obat dari waktu ke waktu beserta sisa stoknya. |
| **QRIS** | Kode kotak yang dipindai pelanggan memakai aplikasi dompet digital atau m-banking untuk membayar. |
| **PKP** | Pengusaha Kena Pajak; apotek yang memungut PPN dan mencantumkan NPWP pada struk. |
| **PPN** | Pajak Pertambahan Nilai (tarif acuan 12% dengan DPP 11/12 sesuai PMK 131/2024). |
| **PPh Final UMKM** | Pajak penghasilan usaha kecil sebesar 0,5% dari omzet bulanan (tidak dibebankan ke struk pembeli). |
| **SIPA** | Surat Izin Praktik Apoteker milik Apoteker Penanggung Jawab (APJ). |

---

## Lampiran B — Daftar Akun Demo

Akun berikut tersedia otomatis saat Anda memilih **Coba Demo** di layar awal:

| Peran | Username | Kata Sandi | Kegunaan Latihan |
|---|---|---|---|
| **Kasir** | `kasir1` | `Demo12345` | Latihan melayani pembeli, FEFO, QRIS, resep, dan cetak struk |
| **Apoteker (APA)** | `apoteker1` | `Demo12345` | Latihan pengesahan resep, cek interaksi AI, dan near-expired |
| **Staf Gudang** | `gudang1` | `Demo12345` | Latihan tab FEFO, penerimaan barang, opname, dan defekta |
| **Pemilik (Owner)** | `pemilik1` | `Demo12345` | Latihan memantau omzet, laba rugi, pajak, QRIS, dan pengaturan |

---

## Lampiran C — Arti Logo Golongan Obat

| Tampilan Logo | Golongan Obat | Aturan Penjualan di Kasir |
|---|---|---|
| Lingkaran **Hijau** bergaris tepi hitam | **Obat Bebas** | Boleh dijual langsung tanpa resep dokter. |
| Lingkaran **Biru** bergaris tepi hitam | **Obat Bebas Terbatas** | Boleh dijual tanpa resep dengan perhatian aturan pakai pada kemasan. |
| Lingkaran **Merah** dengan huruf **K** hitam | **Obat Keras** | **Wajib resep dokter.** Aplikasi otomatis meminta data resep sebelum bisa dibayar. |

---

## Lampiran D — Arti Warna Peringatan di Aplikasi

| Warna | Arti di Layar PharmaPOS | Tindakan Petugas |
|---|---|---|
| **Hijau** | Aman / Berhasil / Sesuai FEFO | Lanjutkan pekerjaan seperti biasa. |
| **Kuning / Oranye** | Peringatan (stok mulai menipis atau mendekati kedaluwarsa) | Segera jadwalkan pemesanan atau prioritaskan penjualan. |
| **Merah** | Bahaya / Wajib perhatian (obat keras, stok habis, kedaluwarsa sangat dekat, atau selisih) | Hentikan sejenak, periksa aturan resep atau lapor ke Apoteker/Pemilik. |
| **Biru** | Informasi / Catatan tambahan | Baca sebagai panduan pendukung. |

---

## Lampiran E — Kartu Ringkas 1 Halaman per Peran

Tersedia 4 lembar **Kartu Ringkas** ukuran A4 (1 halaman per peran) yang dapat langsung dicetak dan ditempel di meja kasir, meja apoteker, rak gudang, dan ruang pemilik:

1. **Kasir:** `docs/manual/kartu-ringkas/kartu-ringkas-kasir.pdf`
2. **Apoteker (APA):** `docs/manual/kartu-ringkas/kartu-ringkas-apoteker.pdf`
3. **Staf Gudang:** `docs/manual/kartu-ringkas/kartu-ringkas-gudang.pdf`
4. **Pemilik Apotek (Owner):** `docs/manual/kartu-ringkas/kartu-ringkas-owner.pdf`

---

## Lampiran F — Deklarasi Penggunaan AI

Buku panduan pengguna PharmaPOS ini disusun oleh **[nama tim]** dengan bantuan alat kecerdasan buatan (AI) untuk merapikan struktur kalimat ramah pemula, mengotomatisasi pengambilan tangkapan layar aplikasi, serta membantu penyusunan tata letak dokumen cetak. Seluruh alur kerja apotek, verifikasi kesesuaian tombol pada aplikasi, kepatuhan aturan obat keras dan FEFO, serta keakuratan materi akhir telah diperiksa dan dipertanggungjawabkan sepenuhnya oleh **[nama tim]**.
