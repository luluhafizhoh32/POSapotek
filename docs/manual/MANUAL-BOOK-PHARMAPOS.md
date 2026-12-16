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
   - [Dua Cara Penyimpanan Data PharmaPOS](#dua-cara-penyimpanan-data-pharmapos)
3. [Bab 1 — Memulai Aplikasi](#bab-1-memulai-aplikasi)
   - [Tugas 1.1 — Memasang Aplikasi dan Membuka Pertama Kali (Coba Demo)](#tugas-11-memasang-aplikasi-dan-membuka-pertama-kali-coba-demo)
   - [Tugas 1.2 — Masuk ke Akun Sesuai Peran Anda](#tugas-12-masuk-ke-akun-sesuai-peran-anda)
   - [Tugas 1.3 — Mengganti Kata Sandi](#tugas-13-mengganti-kata-sandi)
   - [Tugas 1.4 — Keluar dari Akun saat Ganti Shift](#tugas-14-keluar-dari-akun-saat-ganti-shift)
4. [Persiapan Awal oleh Pemilik (Sebelum Mulai Jualan)](#persiapan-awal-oleh-pemilik-sebelum-mulai-jualan)
   - [Tugas P.1 — Mengisi Profil Apotek, Status PKP, APJ & SIPA](#tugas-p1-mengisi-profil-apotek-status-pkp-apj-sipa)
   - [Tugas P.2 — Mengunggah, Mengganti, atau Menghapus QRIS & Rekening Bank](#tugas-p2-mengunggah-mengganti-atau-menghapus-qris-rekening-bank)
5. [Bab 2 — Panduan Kasir](#bab-2-panduan-kasir)
   - [Mengenal Layar Kasir](#mengenal-layar-kasir)
   - [Tugas 2.1 — Menjual Obat Bebas dan Menerima Pembayaran Tunai](#tugas-21-menjual-obat-bebas-dan-menerima-pembayaran-tunai)
   - [Tugas 2.2 — Menjual dengan Pindai Barcode, Ubah Jumlah, dan Hapus Barang](#tugas-22-menjual-dengan-pindai-barcode-ubah-jumlah-dan-hapus-barang)
   - [Tugas 2.3 — Menahan Transaksi Lalu Melanjutkannya](#tugas-23-menahan-transaksi-lalu-melanjutkannya)
   - [Tugas 2.4 — Menerima Pembayaran QRIS, Debit, dan Transfer](#tugas-24-menerima-pembayaran-qris-debit-dan-transfer)
   - [Tugas 2.5 — Menerima Resep Kertas & Menebus Obat Keras (Wajib Verifikasi Apoteker)](#tugas-25-menerima-resep-kertas-menebus-obat-keras-wajib-verifikasi-apoteker)
   - [Tugas 2.6 — Membaca Instruksi 2 Batch FEFO, Wajib Pindai Batch, dan Riwayat Transaksi](#tugas-26-membaca-instruksi-2-batch-fefo-wajib-pindai-batch-dan-riwayat-transaksi)
6. [Bab 3 — Panduan Apoteker (APA)](#bab-3-panduan-apoteker-apa)
   - [Mengenal Layar Apoteker](#mengenal-layar-apoteker)
   - [Tugas 3.1 — Mengkaji Resep Masuk, Cek Interaksi AI, Verifikasi, atau Tolak](#tugas-31-mengkaji-resep-masuk-cek-interaksi-ai-verifikasi-atau-tolak)
   - [Tugas 3.2 — Mengesahkan, Menolak, atau Mengembalikan Pengurangan Stok dari Gudang](#tugas-32-mengesahkan-menolak-atau-mengembalikan-pengurangan-stok-dari-gudang)
   - [Tugas 3.3 — Memantau Near-expired, Kartu Stok, dan Kepatuhan FEFO](#tugas-33-memantau-near-expired-kartu-stok-dan-kepatuhan-fefo)
7. [Bab 4 — Panduan Staf Gudang](#bab-4-panduan-staf-gudang)
   - [Mengenal Layar Staf Gudang](#mengenal-layar-staf-gudang)
   - [Tugas 4.1 — Menambah Obat Baru (Kode Otomatis) dan Menata Rak Memakai Tab FEFO](#tugas-41-menambah-obat-baru-kode-otomatis-dan-menata-rak-memakai-tab-fefo)
   - [Alur Pembelian ke Pemasok (PBF): Dari Defekta Sampai Lunas](#alur-pembelian-ke-pemasok-pbf-dari-defekta-sampai-lunas)
   - [Tugas 4.2 — Menerima Barang dari PBF (Dari SP / Tanpa SP, Tambah Obat Baru, & Cara Bayar)](#tugas-42-menerima-barang-dari-pbf-dari-sp-tanpa-sp-tambah-obat-baru-cara-bayar)
   - [Tugas 4.3 — Melakukan Stok Opname Fisik](#tugas-43-melakukan-stok-opname-fisik)
   - [Tugas 4.4 — Mengajukan Pengurangan Stok (Rusak / Kedaluwarsa / Retur PBF)](#tugas-44-mengajukan-pengurangan-stok-rusak-kedaluwarsa-retur-pbf)
   - [Tugas 4.5 — Memilih Obat di Defekta, Membuat SP, Tanda Tangan Apoteker, & Bagikan PDF ke PBF](#tugas-45-memilih-obat-di-defekta-membuat-sp-tanda-tangan-apoteker-bagikan-pdf-ke-pbf)
8. [Bab 5 — Panduan Pemilik Apotek (Owner)](#bab-5-panduan-pemilik-apotek-owner)
   - [Tugas 5.1 — Membaca Beranda dan Omzet Hari Ini](#tugas-51-membaca-beranda-dan-omzet-hari-ini)
   - [Tugas 5.2 — Membaca Laporan Operasional dan Mengunduh CSV](#tugas-52-membaca-laporan-operasional-dan-mengunduh-csv)
   - [Tugas 5.3 — Membaca Laba Rugi dan Neraca Saldo](#tugas-53-membaca-laba-rugi-dan-neraca-saldo)
   - [Tugas 5.3b — Memantau & Membayar Utang Usaha (PBF)](#tugas-53b-memantau-membayar-utang-usaha-pbf)
   - [Tugas 5.3c — Mencatat Pengeluaran / Pembelian Lain (Non-Obat)](#tugas-53c-mencatat-pengeluaran-pembelian-lain-non-obat)
   - [Tugas 5.3d — Melakukan Tutup Periode Bulanan](#tugas-53d-melakukan-tutup-periode-bulanan)
   - [Tugas 5.4 — Laporan Pajak Bulanan, Kompensasi PPN, dan PPh Final UMKM](#tugas-54-laporan-pajak-bulanan-kompensasi-ppn-dan-pph-final-umkm)
   - [Tugas 5.5 — Membaca AI Insight dan Bertanya ke Asisten AI](#tugas-55-membaca-ai-insight-dan-bertanya-ke-asisten-ai)
   - [Tugas 5.6 — Mengelola Pengguna dan Melihat Jejak Audit](#tugas-56-mengelola-pengguna-dan-melihat-jejak-audit)
9. [Bab 6 — Pengaturan Apotek & Kartu Stok](#bab-6-pengaturan-apotek-kartu-stok)
   - [Tugas 6.1 — Mengubah Profil Apotek dan Teks Struk](#tugas-61-mengubah-profil-apotek-dan-teks-struk)
   - [Tugas 6.2 — Mengatur Status PKP, NPWP, APJ, SIPA, dan Tarif Pajak Dinamis](#tugas-62-mengatur-status-pkp-npwp-apj-sipa-dan-tarif-pajak-dinamis)
   - [Tugas 6.3 — Mengunggah QRIS dan Mengisi Rekening Bank](#tugas-63-mengunggah-qris-dan-mengisi-rekening-bank)
   - [Tugas 6.4 — Mengaktifkan Wajib Pindai Batch saat Penjualan](#tugas-64-mengaktifkan-wajib-pindai-batch-saat-penjualan)
   - [Tugas 6.5 — Membuka dan Membaca Kartu Stok Obat serta Laporan Kepatuhan FEFO](#tugas-65-membuka-dan-membaca-kartu-stok-obat-serta-laporan-kepatuhan-fefo)
   - [Tugas 6.6 — Mencadangkan Data, Menghapus Data Contoh, dan Menghubungkan ke Server](#tugas-66-mencadangkan-data-menghapus-data-contoh-dan-menghubungkan-ke-server)
10. [Bab 7 — Jika Ada Masalah (Tanya Jawab Singkat)](#bab-7-jika-ada-masalah-tanya-jawab-singkat)
   - [Masalah 7.1 — Username atau Kata Sandi Salah](#masalah-71-username-atau-kata-sandi-salah)
   - [Masalah 7.2 — Gagal Memuat Data atau Koneksi Terputus](#masalah-72-gagal-memuat-data-atau-koneksi-terputus)
   - [Ringkasan Cepat Masalah Lainnya](#ringkasan-cepat-masalah-lainnya)
11. [Lampiran A — Daftar Istilah Penting](#lampiran-a-daftar-istilah-penting)
12. [Lampiran B — Daftar Akun Demo](#lampiran-b-daftar-akun-demo)
13. [Lampiran C — Arti Logo Golongan Obat](#lampiran-c-arti-logo-golongan-obat)
14. [Lampiran D — Arti Warna Peringatan di Aplikasi](#lampiran-d-arti-warna-peringatan-di-aplikasi)
15. [Lampiran E — Kartu Ringkas 1 Halaman per Peran](#lampiran-e-kartu-ringkas-1-halaman-per-peran)
16. [Lampiran F — Potongan Source Code](#lampiran-f-potongan-source-code)
   - [F.1 Alokasi Stok FEFO](#f1-alokasi-stok-fefo)
   - [F.2 Penyusunan Baris Kartu Stok](#f2-penyusunan-baris-kartu-stok)
   - [F.3 Struktur Buku Besar Mutasi Stok (SQL)](#f3-struktur-buku-besar-mutasi-stok-sql)
   - [F.4 Validasi Obat Keras Wajib Resep & Deteksi Stok Batch Berubah](#f4-validasi-obat-keras-wajib-resep-deteksi-stok-batch-berubah)
   - [F.5 Perhitungan PPN (12% x DPP 11/12)](#f5-perhitungan-ppn-12-x-dpp-1112)
   - [F.6 Perhitungan PPh Final UMKM 0,5%](#f6-perhitungan-pph-final-umkm-05)
   - [F.7 Pencocokan Interaksi Obat (Cek AI)](#f7-pencocokan-interaksi-obat-cek-ai)
   - [F.8 Perhitungan Laba Rugi & Neraca Saldo Kumulatif](#f8-perhitungan-laba-rugi-neraca-saldo-kumulatif)
   - [F.9 Parser Barcode Kemasan Obat (GS1)](#f9-parser-barcode-kemasan-obat-gs1)
   - [F.10 Pengesahan Pengurangan Stok oleh Apoteker](#f10-pengesahan-pengurangan-stok-oleh-apoteker)

---

## Daftar Gambar

| No | Gambar | Keterangan |
|---|---|---|
| [Gambar 1](#gambar-1) | `b1_01_mulai_coba_demo.png` | Ketuk tombol Coba Demo pada layar pertama untuk menyiapkan data contoh Apotek Sehat Sentosa |
| [Gambar 2](#gambar-2) | `b1_02_masuk_akun.png` | Isi Username (1) dan Kata sandi (2), atau gunakan tombol peran cepat (3) lalu ketuk Masuk (4) |
| [Gambar 3](#gambar-3) | `b1_03_ganti_sandi.png` | Isi kata sandi lama dan baru (1), lalu ketuk tombol simpan (2) |
| [Gambar 4](#gambar-4) | `b1_04_akun_keluar.png` | Ketuk tombol Keluar pada tab Akun setiap kali selesai shift |
| [Gambar 5](#gambar-5) | `b6_01_pengaturan_profil.png` | Atur Profil & Operasional Apotek, batas near-expired, serta teks kepala dan kaki struk |
| [Gambar 6](#gambar-6) | `b6_04b_pengaturan_simpan_hasil.png` | HASIL: Pesan hijau Pengaturan berhasil disimpan tampil setelah mengetuk Simpan Semua Pengaturan |
| [Gambar 7](#gambar-7) | `b6_04_pengaturan_qris.png` | Kartu QRIS (Unggah / Ganti / Hapus) dan Rekening Bank Apotek di menu Pengaturan |
| [Gambar 8](#gambar-8) | `b2_00_kasir_mengenal.png` | Empat bagian utama layar Kasir: kotak cari (1), penyaring golongan (2), tombol Pindai (3), dan navigasi bawah (4) |
| [Gambar 9](#gambar-9) | `b2_01_cari_paracetamol.png` | Cari Paracetamol 500 mg lalu ketuk kartu obat atau tombol + untuk menambah jumlah |
| [Gambar 10](#gambar-10) | `b2_02_bilah_keranjang.png` | Ketuk Lihat Keranjang untuk memeriksa belanjaan dan instruksi ambil batch |
| [Gambar 11](#gambar-11) | `b2_03_keranjang_fefo_bayar.png` | Periksa instruksi ambil batch FEFO (diperbesar) dan rincian PPN 12%, lalu ketuk tombol Bayar |
| [Gambar 12](#gambar-12) | `b2_04_bayar_tunai.png` | Pada Pembayaran Tunai, ketuk Rp50.000, pastikan Kembalian Rp41.000 sesuai, lalu ketuk Simpan Penjualan |
| [Gambar 13](#gambar-13) | `b2_05_struk_tunai_hasil.png` | HASIL: Struk digital tunai berhasil disimpan beserta tombol Cetak Lembar Ambil Barang (1) dan Transaksi Baru (2) |
| [Gambar 14](#gambar-14) | `b2_06_keranjang_tahan.png` | Ketuk tombol Tahan di bagian atas panel Keranjang untuk menjeda transaksi |
| [Gambar 15](#gambar-15) | `b2_07_dialog_tahan_label.png` | Ketik catatan pelanggan Ibu baju merah lalu ketuk Tahan |
| [Gambar 16](#gambar-16) | `b2_08_tab_ditahan_isi.png` | HASIL: Tab Ditahan menampilkan kartu Ibu baju merah beserta tombol Lanjutkan dan Hapus |
| [Gambar 17](#gambar-17) | `b2_09_pilih_qris.png` | Ketuk pilihan QRIS / E-Wallet jika pelanggan membayar dengan dompet digital atau m-banking |
| [Gambar 18](#gambar-18) | `b2_10_panel_qris_konfirmasi.png` | Tunjukkan kode QRIS kepada pelanggan lalu ketuk Pembayaran Sudah Diterima setelah uang masuk |
| [Gambar 19](#gambar-19) | `b2_13_struk_qris_hasil.png` | HASIL: Struk digital berhasil disimpan untuk pembayaran QRIS |
| [Gambar 20](#gambar-20) | `b2_11_panel_debit.png` | Panel pembayaran Debit dengan kolom nama bank dan nomor persetujuan EDC |
| [Gambar 21](#gambar-21) | `b2_12_panel_transfer.png` | Panel pembayaran Transfer menampilkan rekening resmi apotek dan tombol konfirmasi |
| [Gambar 22](#gambar-22) | `b2_14_ketuk_obat_keras.png` | Pilih penyaring Obat Keras lalu ketuk Amoxicillin 500 mg (logo K merah) |
| [Gambar 23](#gambar-23) | `b2_15_dialog_obat_keras.png` | Dialog wajib verifikasi Apoteker: Terima Resep dari Pelanggan (1) atau Pilih Resep Terverifikasi (2) |
| [Gambar 24](#gambar-24) | `b2_16_terima_resep_pelanggan.png` | Isi Nama Pasien, ambil Foto Resep lewat Kamera/Galeri (1), lalu ketuk Kirim ke Apoteker (2) |
| [Gambar 25](#gambar-25) | `b2_17_kasir_riwayat.png` | Ketuk salah satu baris transaksi hari ini pada tab Riwayat |
| [Gambar 26](#gambar-26) | `b2_18_detail_transaksi_hasil.png` | HASIL: Detail Transaksi menampilkan rincian item, batch terpakai, dan tombol cetak ulang struk |
| [Gambar 27](#gambar-27) | `b3_00_apa_mengenal.png` | Empat tab Apoteker: Pengesahan pengurangan stok (1), Cek AI verifikasi resep (2), Near-expired (3), dan Lainnya (4) |
| [Gambar 28](#gambar-28) | `b3_01_cek_ai_form.png` | Kartu Resep Masuk, formulir kajian resep (dokter, SIP, tanggal, obat), dan tombol Cek Interaksi AI |
| [Gambar 29](#gambar-29) | `b3_03_riwayat_resep.png` | HASIL: Riwayat Resep tersaring berdasarkan status Siap Ditebus (1) dan Ditolak (2) |
| [Gambar 30](#gambar-30) | `b3_04_pengesahan_daftar.png` | Pilih kartu pengajuan berstatus Menunggu pada tab Pengesahan untuk meninjau bukti dari Gudang |
| [Gambar 31](#gambar-31) | `b3_06_near_expired.png` | Pantau sisa hari kedaluwarsa setiap batch pada tab Near-expired |
| [Gambar 32](#gambar-32) | `b3_07_apa_lainnya.png` | Menu Lainnya Apoteker: Kartu Stok (1), Kepatuhan FEFO (2), dan Stok & Barang (3) |
| [Gambar 33](#gambar-33) | `b4_00_gudang_mengenal.png` | Empat tab Staf Gudang: Penerimaan (1), Opname (2), Pengajuan pengurangan stok (3), dan Lainnya (4) |
| [Gambar 34](#gambar-34) | `b4_01_master_barang.png` | Layar Stok & Barang dengan tombol tambah barang (1) dan tab FEFO (2) |
| [Gambar 35](#gambar-35) | `b4_01b_form_barang_kode_otomatis.png` | Formulir Tambah Barang Baru: kolom Kode Barang hanya-baca bertuliskan Dibuat otomatis saat disimpan |
| [Gambar 36](#gambar-36) | `b4_02_penerimaan_form.png` | Tab Penerimaan dengan pilihan Dari/Tanpa Surat Pesanan, Pemasok, Faktur, dan Cara Pembayaran (Tempo/Tunai/Transfer) |
| [Gambar 37](#gambar-37) | `b4_05_opname_isi.png` | Gunakan tombol Tandai Semua Sesuai atau isi angka fisik sebenarnya jika menemukan selisih opname |
| [Gambar 38](#gambar-38) | `b4_06_pengajuan_daftar.png` | Ketuk tombol Ajukan pada tab Pengajuan untuk melaporkan obat rusak, kedaluwarsa, atau retur PBF |
| [Gambar 39](#gambar-39) | `b4_06b_pengajuan_form.png` | Lengkapi formulir Ajukan Pengurangan Stok lalu ketuk Kirim Pengajuan ke Apoteker |
| [Gambar 40](#gambar-40) | `b4_10_gudang_lainnya.png` | Menu Lainnya Gudang: Stok & Barang (1), Kartu Stok (2), Surat Pesanan (3), dan Defekta (4) |
| [Gambar 41](#gambar-41) | `b4_08a_defekta.png` | Daftar Defekta dengan penjelasan awam, kotak centang, dan saran jumlah pesan |
| [Gambar 42](#gambar-42) | `b4_08b_surat_pesanan.png` | HASIL: Layar Surat Pesanan (SP) dengan status, daftar item, tombol Tandatangani Apoteker, dan Bagikan PDF ke PBF |
| [Gambar 43](#gambar-43) | `b5_01_owner_beranda.png` | Beranda Pemilik: kartu Omzet (1), tab Laporan (2), tab Keuangan (3), dan tab Lainnya (4) |
| [Gambar 44](#gambar-44) | `b5_03_owner_laporan.png` | Laporan Operasional dilengkapi tombol Unduh CSV (1) dan pilihan Periode Laporan (2) |
| [Gambar 45](#gambar-45) | `b5_04_keuangan_laba_rugi.png` | Tab Keuangan menampilkan ringkasan Laba Rugi (1) dan akses tab Neraca Saldo (2) |
| [Gambar 46](#gambar-46) | `b5_04b_keuangan_neraca.png` | HASIL: Neraca Saldo kumulatif dengan status Seimbang (Total Debit sama dengan Total Kredit) |
| [Gambar 47](#gambar-47) | `b5_05_utang_usaha.png` | HASIL: Layar Utang Usaha (PBF) menampilkan sisa utang (1), jatuh tempo, dan tombol Bayar (2) |
| [Gambar 48](#gambar-48) | `b5_06_pengeluaran_lain.png` | Menu Catat Pengeluaran / Pembelian Lain (non-obat) dengan kategori beban dan tombol Simpan Pengeluaran |
| [Gambar 49](#gambar-49) | `b5_07_tutup_periode.png` | Layar Tutup Periode menampilkan penjelasan awam, Daftar Periksa (1), dan tombol Tutup Periode (2) |
| [Gambar 50](#gambar-50) | `b5_08_laporan_pajak.png` | Laporan Pajak Bulanan menampilkan perhitungan PPN (1) dan PPh Final UMKM (2) |
| [Gambar 51](#gambar-51) | `b5_09_ai_insight.png` | Tab AI Insight menampilkan prediksi stok 7 hari dan tombol Asisten AI |
| [Gambar 52](#gambar-52) | `b5_10_owner_lainnya.png` | Menu Lainnya Pemilik: Kartu Stok (1), Kepatuhan FEFO (2), Pengguna (3), dan Pengaturan (4) |
| [Gambar 53](#gambar-53) | `b5_10b_pengguna.png` | Kelola Pengguna untuk menambah akun pegawai baru atau menonaktifkan akun lama |
| [Gambar 54](#gambar-54) | `b5_11_jejak_audit.png` | HASIL: Jejak Audit mencatat riwayat setiap tindakan penting beserta waktu dan nama petugasnya |
| [Gambar 55](#gambar-55) | `b6_03_tarif_pajak.png` | Pengaturan Tarif & Riwayat Pajak Dinamis untuk menyesuaikan tarif PPN/PPh saat aturan berubah |
| [Gambar 56](#gambar-56) | `b6_05_pengaturan_wajib_pindai.png` | Aktifkan sakelar Wajib pindai batch saat penjualan untuk pengawasan FEFO lebih ketat |
| [Gambar 57](#gambar-57) | `b6_06_kartu_stok.png` | Kartu Stok Obat: Unduh PDF (1), Unduh CSV (2), Saldo awal periode (3), dan bukti Sesuai FEFO (4) |
| [Gambar 58](#gambar-58) | `b6_06b_kepatuhan_fefo.png` | HASIL: Laporan Kepatuhan FEFO menampilkan persentase kepatuhan dan batch yang perlu cek opname |
| [Gambar 59](#gambar-59) | `b6_09_hubungkan_server.png` | Pilih Hubungkan ke Server pada layar awal jika apotek memakai beberapa HP secara bersama |
| [Gambar 60](#gambar-60) | `b7_01_galat_sandi_salah.png` | Contoh pesan galat saat username atau kata sandi keliru pada layar Masuk |
| [Gambar 61](#gambar-61) | `b7_02_galat_coba_lagi.png` | Contoh layar gagal memuat data beserta tombol Coba Lagi |

---

## Cara Membaca Panduan Ini

Panduan ini disusun agar mudah diikuti oleh petugas apotek yang baru pertama kali memakai PharmaPOS.

- **Teks tebal** seperti **Simpan Penjualan** atau **Riwayat** adalah nama tombol atau menu persis seperti di layar HP Anda.
- **Kotak oranye dan panah** pada gambar menandai area tombol yang perlu Anda ketuk.
- **Lingkaran merah bernomor (1, 2, 3, 4)** menjelaskan bagian-bagian penting pada layar baru.
- **Lencana hijau HASIL** di pojok kanan atas gambar menandai tampilan bukti bahwa langkah Anda sudah berhasil.
- **Kotak Perbesaran** memperbesar tulisan penting seperti instruksi nomor batch obat agar mudah dibaca.
- Kata kerja perintah yang dipakai selalu konsisten: **Ketuk** (sentuh sekali), **Ketik** (isi lewat papan ketik), **Geser** (usap layar), **Pilih** (tentukan dari daftar), dan **Tunggu** (diam sebentar sampai selesai memuat).

> **⚠ Perhatian:** Kotak kuning menandai aturan penting agar tidak salah melayani obat atau salah mencatat stok.

> **💡 Tips:** Kotak hijau berisi cara cepat yang membantu pekerjaan harian Anda lebih ringan.

> **ℹ Info:** Kotak biru berisi penjelasan singkat tentang cara kerja aplikasi.

[↑ Kembali ke Daftar Isi](#daftar-isi)

---

## Mengenal PharmaPOS dalam 1 Halaman

PharmaPOS membagi layar kerja sesuai peran masing-masing petugas agar operasional apotek tertib, aman, dan mudah diaudit.

| Peran | Menu Navigasi Bawah | Tugas Utama di PharmaPOS |
|---|---|---|
| **Kasir** | **Penjualan**, **Riwayat**, **Ditahan**, **Akun** | Melayani obat bebas dan obat keras berresep, mengikuti instruksi ambil batch (FEFO), menahan transaksi, menerima Tunai/QRIS/Debit/Transfer, dan mencetak struk. |
| **Apoteker (APA)** | **Pengesahan**, **Cek AI**, **Near-expired**, **Lainnya** | Mengesahkan pengurangan stok dari Gudang (tab **Pengesahan**), memverifikasi resep & memeriksa interaksi obat (tab **Cek AI**), serta memantau obat mendekati kedaluwarsa. |
| **Staf Gudang** | **Penerimaan**, **Opname**, **Pengajuan**, **Lainnya** | Mencatat barang datang dari pemasok (PBF), melakukan stok opname, mengajukan pengurangan stok (rusak/kedaluwarsa/retur), menata rak FEFO, dan menyusun Defekta/Surat Pesanan. |
| **Pemilik (Owner)** | **Beranda**, **Laporan**, **Keuangan**, **AI Insight**, **Lainnya** | Memantau omzet harian, laba rugi, neraca saldo, laporan pajak (PPN & PPh Final UMKM), prediksi stok, mengelola pegawai, serta mengatur QRIS dan aturan kasir. |

### Dua Cara Penyimpanan Data PharmaPOS

1. **Data tersimpan di HP ini:** Semua catatan penjualan, stok, dan laporan langsung tersimpan di HP Anda tanpa perlu komputer tambahan. Cocok untuk latihan (Coba Demo) atau apotek satu HP.
2. **Terhubung ke server apotek:** Beberapa HP kasir, gudang, apoteker, dan pemilik berbagi data yang sama melalui jaringan Wi-Fi apotek.

[↑ Kembali ke Daftar Isi](#daftar-isi)

---

## Bab 1 — Memulai Aplikasi

### Tugas 1.1 — Memasang Aplikasi dan Membuka Pertama Kali (Coba Demo)

**Tujuan:** Memasang PharmaPOS di HP Android dan menyiapkan data contoh **Apotek Sehat Sentosa** untuk berlatih.  
**Sebelum mulai:** File pemasangan aplikasi PharmaPOS (`.apk`) sudah ada di HP Android Anda.

1. **Ketuk** file aplikasi PharmaPOS di pengelola berkas HP Android Anda. Jika Android meminta izin memasang dari sumber tidak dikenal, aktifkan izinnya, lalu **ketuk** **Instal** dan **tunggu** sampai ikon PharmaPOS muncul di layar utama HP.
2. **Ketuk** ikon PharmaPOS untuk membuka pertama kali, lalu **ketuk** tombol **Coba Demo**.
   - *Hasil:* Aplikasi otomatis menyiapkan data contoh **Apotek Sehat Sentosa** selama 3 bulan lengkap dengan stok obat, transaksi harian, dan laporan, lalu berpindah ke layar **Masuk**.

![Gambar 1 — Ketuk tombol Coba Demo pada layar pertama untuk menyiapkan data contoh Apotek Sehat Sentosa](gambar/anotasi/b1_01_mulai_coba_demo.png)
*Gambar 1: Ketuk tombol Coba Demo pada layar pertama untuk menyiapkan data contoh Apotek Sehat Sentosa*


**Selesai jika:** Layar **Masuk** dengan logo PharmaPOS sudah tampil di HP Anda.  
**Jika ada masalah:** Jika layar tidak berpindah dalam 10 detik, tutup aplikasi lalu buka kembali.

### Tugas 1.2 — Masuk ke Akun Sesuai Peran Anda

**Tujuan:** Masuk ke layar kerja sesuai peran Anda (Kasir, Apoteker, Staf Gudang, atau Pemilik).  
**Sebelum mulai:** Anda sudah berada di layar **Masuk**.

1. **Ketik** nama pengguna di kolom **Username / ID Pegawai** (nomor **1**) dan kata sandi di kolom **Kata sandi** (nomor **2**), misalnya `kasir1` dan `Demo12345`.
2. Untuk latihan cepat, Anda juga dapat mengetuk salah satu tombol peran cepat di nomor **3** (**Kasir**, **Apoteker**, **Gudang**, atau **Owner**), lalu **ketuk** tombol **Masuk** (nomor **4**).
   - *Hasil:* Layar utama sesuai peran Anda terbuka lengkap dengan bilah navigasi bawah.

![Gambar 2 — Isi Username (1) dan Kata sandi (2), atau gunakan tombol peran cepat (3) lalu ketuk Masuk (4)](gambar/anotasi/b1_02_masuk_akun.png)
*Gambar 2: Isi Username (1) dan Kata sandi (2), atau gunakan tombol peran cepat (3) lalu ketuk Masuk (4)*


**Selesai jika:** Nama peran Anda tampil di sudut kanan atas layar (misalnya `KASIR`).  
**Jika ada masalah:** Jika muncul pesan kesalahan sandi, ketuk **Tampilkan** untuk memeriksa huruf besar/kecil (lihat [Bab 7](#bab-7-jika-ada-masalah-tanya-jawab-singkat)).

### Tugas 1.3 — Mengganti Kata Sandi

**Tujuan:** Memperbarui kata sandi akun demi keamanan pergantian petugas.  
**Sebelum mulai:** Anda sudah masuk ke akun Anda dan membuka tab **Akun** (atau **Lainnya** → **Akun**).

1. **Ketuk** menu ganti kata sandi, lalu **ketik** kata sandi lama dan kata sandi baru (minimal 8 karakter) pada kolom yang tersedia (nomor **1**).
2. **Ketuk** tombol simpan perubahan kata sandi (nomor **2**).
   - *Hasil:* Kata sandi baru langsung aktif untuk proses masuk berikutnya.

![Gambar 3 — Isi kata sandi lama dan baru (1), lalu ketuk tombol simpan (2)](gambar/anotasi/b1_03_ganti_sandi.png)
*Gambar 3: Isi kata sandi lama dan baru (1), lalu ketuk tombol simpan (2)*


**Selesai jika:** Muncul pemberitahuan kata sandi berhasil diperbarui.  
**Jika ada masalah:** Pastikan kata sandi baru dan konfirmasinya diketik sama persis.

### Tugas 1.4 — Keluar dari Akun saat Ganti Shift

**Tujuan:** Menutup sesi kerja dengan aman sebelum menyerahkan HP ke petugas shift berikutnya.  
**Sebelum mulai:** Semua transaksi yang sedang berjalan sudah selesai atau ditahan.

1. **Ketuk** tab **Akun** di pojok kanan bawah layar Kasir (atau **Lainnya** → **Akun** pada peran lain).
2. **Ketuk** tombol **Keluar** yang ditandai kotak oranye, lalu setujui kotak konfirmasi keluar.
   - *Hasil:* Akun Anda keluar dengan aman dan aplikasi kembali ke layar **Masuk** ([Gambar 2](#gambar-2)).

![Gambar 4 — Ketuk tombol Keluar pada tab Akun setiap kali selesai shift](gambar/anotasi/b1_04_akun_keluar.png)
*Gambar 4: Ketuk tombol Keluar pada tab Akun setiap kali selesai shift*


**Selesai jika:** Layar **Masuk** tampil kembali dan nama Anda sudah tidak aktif.  
**Jika ada masalah:** Jika tombol tidak merespons, geser layar **Akun** sedikit ke bawah hingga tombol **Keluar** terlihat penuh.

[↑ Kembali ke Daftar Isi](#daftar-isi)

---

## Persiapan Awal oleh Pemilik (Sebelum Mulai Jualan)

> **ℹ Info:** Lakukan persiapan singkat ini **satu kali di awal** pada akun **Pemilik (Owner)** sebelum Kasir mulai melayani pelanggan (terutama agar **QRIS** dan **Rekening Transfer** sudah tampil di layar pembayaran Kasir).

### Tugas P.1 — Mengisi Profil Apotek, Status PKP, APJ & SIPA

**Tujuan:** Mengatur nama apotek, teks struk belanja, status PKP, serta identitas Apoteker Penanggung Jawab (APJ & SIPA).  
**Sebelum mulai:** Masuk sebagai **Owner** (`pemilik1`), ketuk tab **Lainnya** → **Pengaturan**.

1. Pada kartu **Profil & Operasional Apotek**, isi nama apotek, batas peringatan obat mendekati kedaluwarsa, serta kepala/kaki struk.

![Gambar 5 — Atur Profil & Operasional Apotek, batas near-expired, serta teks kepala dan kaki struk](gambar/anotasi/b6_01_pengaturan_profil.png)
*Gambar 5: Atur Profil & Operasional Apotek, batas near-expired, serta teks kepala dan kaki struk*


2. **Geser** ke bagian **Pajak & Apoteker Penanggung Jawab**, atur sakelar **Status PKP**, isi **NPWP**, **Nama Apoteker Penanggung Jawab (APJ)**, dan **Nomor SIPA**, lalu **ketuk** **Simpan Semua Pengaturan**.
   - *Hasil:* Muncul pesan hijau **Pengaturan berhasil disimpan.** di layar.

![Gambar 6 — HASIL: Pesan hijau Pengaturan berhasil disimpan tampil setelah mengetuk Simpan Semua Pengaturan](gambar/anotasi/b6_04b_pengaturan_simpan_hasil.png)
*Gambar 6: HASIL: Pesan hijau Pengaturan berhasil disimpan tampil setelah mengetuk Simpan Semua Pengaturan*


**Selesai jika:** Pesan hijau **Pengaturan berhasil disimpan.** muncul.  
**Jika ada masalah:** Jika ada kolom yang belum valid, aplikasi otomatis menampilkan pesan merah dan menggulir ke kolom yang perlu diperbaiki.

### Tugas P.2 — Mengunggah, Mengganti, atau Menghapus QRIS & Rekening Bank

**Tujuan:** Menampilkan gambar QRIS resmi apotek dan rekening transfer di layar Kasir sebelum transaksi non-tunai dimulai.  
**Sebelum mulai:** Siapkan foto/gambar QRIS apotek di galeri HP (JPG/PNG, maksimal 5 MB).

1. Di layar **Pengaturan**, geser ke kartu **Pembayaran Non-Tunai (QRIS & Transfer)**. Jika belum pernah diunggah, tampil keterangan bahwa **QRIS belum diatur** beserta tombol **Unggah Gambar QRIS**.
2. **Ketuk** **Unggah Gambar QRIS** (atau **Ganti QRIS** untuk mengganti gambar lama, atau **Hapus QRIS** untuk melepas QRIS), pilih sumber **Galeri** atau **Kamera**, pilih gambar QRIS, lalu pastikan pratinjau QRIS tampil jelas.
3. Lengkapi **Nama Bank**, **Nomor Rekening**, dan **Atas Nama**, lalu **ketuk** **Simpan Semua Pengaturan**.
   - *Hasil:* Pesan hijau **Pengaturan berhasil disimpan.** tampil dan QRIS langsung aktif di layar **QRIS / E-Wallet** Kasir ([Tugas 2.4](#tugas-24-menerima-pembayaran-qris-debit-dan-transfer)).

![Gambar 7 — Kartu QRIS (Unggah / Ganti / Hapus) dan Rekening Bank Apotek di menu Pengaturan](gambar/anotasi/b6_04_pengaturan_qris.png)
*Gambar 7: Kartu QRIS (Unggah / Ganti / Hapus) dan Rekening Bank Apotek di menu Pengaturan*


**Selesai jika:** Pratinjau QRIS muncul jelas dan pesan berhasil tampil.  
**Jika ada masalah:** Jika QRIS belum diunggah Pemilik, layar pembayaran QRIS di Kasir akan menampilkan pemberitahuan agar Pemilik mengunggah QRIS di menu **Pengaturan**.

[↑ Kembali ke Daftar Isi](#daftar-isi)

---

## Bab 2 — Panduan Kasir

### Mengenal Layar Kasir

Sebelum melayani pembeli, kenali 4 bagian utama layar Kasir berikut ini:

![Gambar 8 — Empat bagian utama layar Kasir: kotak cari (1), penyaring golongan (2), tombol Pindai (3), dan navigasi bawah (4)](gambar/anotasi/b2_00_kasir_mengenal.png)
*Gambar 8: Empat bagian utama layar Kasir: kotak cari (1), penyaring golongan (2), tombol Pindai (3), dan navigasi bawah (4)*


- **Bagian 1 — Kotak Pencarian:** Ketik nama obat untuk mencari cepat.
- **Bagian 2 — Penyaring Golongan:** Ketuk **Semua**, **Obat Bebas**, atau **Obat Keras** untuk menyaring daftar barang.
- **Bagian 3 — Tombol Pindai:** Memindai barcode kemasan obat dengan kamera HP atau mengetik kode manual.
- **Bagian 4 — Navigasi Bawah:** Berpindah cepat antara **Penjualan**, **Riwayat**, **Ditahan**, dan **Akun**.

### Tugas 2.1 — Menjual Obat Bebas dan Menerima Pembayaran Tunai

**Tujuan:** Melayani pembeli obat bebas (**Paracetamol 500 mg**, 2 strip, Rp9.000) dengan pembayaran tunai **Rp50.000** dan kembalian **Rp41.000**.  
**Sebelum mulai:** Anda sudah masuk sebagai **Kasir** di tab **Penjualan**.

1. **Ketik** `Paracetamol` di kotak pencarian, lalu **ketuk** kartu **Paracetamol 500 mg** dua kali agar jumlahnya menjadi `2` strip (Rp9.000).
   - *Hasil:* Kartu obat menampilkan angka `2` dan bilah keranjang hijau muncul di bawah layar.

![Gambar 9 — Cari Paracetamol 500 mg lalu ketuk kartu obat atau tombol + untuk menambah jumlah](gambar/anotasi/b2_01_cari_paracetamol.png)
*Gambar 9: Cari Paracetamol 500 mg lalu ketuk kartu obat atau tombol + untuk menambah jumlah*


2. **Ketuk** tombol **Lihat Keranjang** pada bilah hijau di bawah layar.
   - *Hasil:* Panel **Keranjang** terbuka menampilkan rincian barang, instruksi ambil batch FEFO, dan perhitungan **PPN 12%**.

![Gambar 10 — Ketuk Lihat Keranjang untuk memeriksa belanjaan dan instruksi ambil batch](gambar/anotasi/b2_02_bilah_keranjang.png)
*Gambar 10: Ketuk Lihat Keranjang untuk memeriksa belanjaan dan instruksi ambil batch*


3. **Baca** kotak instruksi hijau **Ambil: ... dari Batch ... · ED ...** (diperbesar pada gambar) untuk mengambil fisik obat dari batch kedaluwarsa terdekat, lalu **ketuk** tombol **Bayar Rp9.000**.
   - *Hasil:* Panel **Pembayaran** terbuka dengan pilihan metode **Tunai**, **QRIS / E-Wallet**, **Debit**, dan **Transfer**.

![Gambar 11 — Periksa instruksi ambil batch FEFO (diperbesar) dan rincian PPN 12%, lalu ketuk tombol Bayar](gambar/anotasi/b2_03_keranjang_fefo_bayar.png)
*Gambar 11: Periksa instruksi ambil batch FEFO (diperbesar) dan rincian PPN 12%, lalu ketuk tombol Bayar*


4. Pada metode **Tunai**, **ketuk** tombol nominal cepat **Rp50.000** (atau **Uang pas** jika uang pelanggan pas), periksa kotak hijau **Kembalian: Rp41.000**, lalu **ketuk** **Simpan Penjualan**.
   - *Hasil:* Penjualan tersimpan, stok FEFO berkurang otomatis, dan Struk Digital tampil.

![Gambar 12 — Pada Pembayaran Tunai, ketuk Rp50.000, pastikan Kembalian Rp41.000 sesuai, lalu ketuk Simpan Penjualan](gambar/anotasi/b2_04_bayar_tunai.png)
*Gambar 12: Pada Pembayaran Tunai, ketuk Rp50.000, pastikan Kembalian Rp41.000 sesuai, lalu ketuk Simpan Penjualan*


5. **Periksa** struk digital (nomor struk, metode **TUNAI**, **Paracetamol 500 mg (2x) Rp9.000**, **Uang Diterima Rp50.000**, **Kembalian Rp41.000**), **ketuk** **Cetak Lembar Ambil Barang (FEFO)** (nomor **1**) bila perlu, lalu **ketuk** **Transaksi Baru** (nomor **2**).
   - *Hasil:* Keranjang kembali kosong dan siap melayani pembeli berikutnya.

![Gambar 13 — HASIL: Struk digital tunai berhasil disimpan beserta tombol Cetak Lembar Ambil Barang (1) dan Transaksi Baru (2)](gambar/anotasi/b2_05_struk_tunai_hasil.png)
*Gambar 13: HASIL: Struk digital tunai berhasil disimpan beserta tombol Cetak Lembar Ambil Barang (1) dan Transaksi Baru (2)*


> **⚠ Perhatian:** Selalu ambil obat fisik dari nomor batch yang tertulis pada kotak instruksi hijau (metode FEFO) agar obat kedaluwarsa terdekat keluar terlebih dahulu.

**Selesai jika:** Muncul keterangan **Penjualan berhasil disimpan.** dan tanda **Stok FEFO otomatis dikurangi**.  
**Jika ada masalah:** Jika tombol **Simpan Penjualan** belum aktif, pastikan uang diterima yang dimasukkan minimal sama dengan total belanja.

### Tugas 2.2 — Menjual dengan Pindai Barcode, Ubah Jumlah, dan Hapus Barang

**Tujuan:** Memasukkan obat lewat pemindai barcode serta mengubah jumlah atau mengosongkan keranjang.

1. Dari layar Kasir ([Gambar 8](#gambar-8)), **ketuk** tombol **Pindai** (bagian bernomor **3**) lalu arahkan kamera ke barcode kemasan obat, atau pilih ketik kode manual jika kamera tidak membaca kemasan.
2. Untuk mengubah jumlah barang di panel **Keranjang** ([Gambar 11](#gambar-11)), **ketuk** tombol `-` atau `+` di samping nama obat. Untuk membatalkan seluruh isi keranjang, **ketuk** **Kosongkan Keranjang** di bagian bawah panel lalu setujui konfirmasi.
   - *Hasil:* Daftar keranjang dan total rupiah langsung diperbarui otomatis.

**Selesai jika:** Jumlah obat di keranjang sesuai dengan permintaan akhir pembeli.  
**Jika ada masalah:** Jika kamera tidak menyala, izinkan akses kamera pada pengaturan HP Android Anda atau gunakan kotak pencarian nama obat.

### Tugas 2.3 — Menahan Transaksi Lalu Melanjutkannya

**Tujuan:** Menjeda belanjaan pelanggan (**"Ibu baju merah"**) agar antrean di belakang tetap terlayani, lalu melanjutkannya kembali.  
**Sebelum mulai:** Obat milik pelanggan pertama sudah masuk ke keranjang.

1. Buka **Keranjang**, lalu **ketuk** tombol **Tahan** di bagian atas panel.
   - *Hasil:* Kotak dialog **Tahan Transaksi** muncul.

![Gambar 14 — Ketuk tombol Tahan di bagian atas panel Keranjang untuk menjeda transaksi](gambar/anotasi/b2_06_keranjang_tahan.png)
*Gambar 14: Ketuk tombol Tahan di bagian atas panel Keranjang untuk menjeda transaksi*


2. **Ketik** penanda pelanggan agar mudah diingat (contoh: `Ibu baju merah`), lalu **ketuk** tombol **Tahan**.
   - *Hasil:* Keranjang disimpan sementara tanpa memotong stok dan layar Kasir kembali kosong untuk melayani pembeli lain.

![Gambar 15 — Ketik catatan pelanggan Ibu baju merah lalu ketuk Tahan](gambar/anotasi/b2_07_dialog_tahan_label.png)
*Gambar 15: Ketik catatan pelanggan Ibu baju merah lalu ketuk Tahan*


3. Saat pelanggan pertama kembali, **ketuk** tab **Ditahan** di menu bawah (perhatikan angka lencana merah pada ikonnya).
4. **Periksa** kartu **Ibu baju merah**, lalu **ketuk** **Lanjutkan** (atau ketuk **Hapus** jika pelanggan batal membeli).
   - *Hasil:* Seluruh isi belanjaan **Ibu baju merah** kembali masuk ke keranjang Kasir dan siap dibayar.

![Gambar 16 — HASIL: Tab Ditahan menampilkan kartu Ibu baju merah beserta tombol Lanjutkan dan Hapus](gambar/anotasi/b2_08_tab_ditahan_isi.png)
*Gambar 16: HASIL: Tab Ditahan menampilkan kartu Ibu baju merah beserta tombol Lanjutkan dan Hapus*


**Selesai jika:** Transaksi **Ibu baju merah** berhasil dilanjutkan ke keranjang dan dibayar sampai struk terbit.  
**Jika ada masalah:** Jika tab **Ditahan** kosong, berarti seluruh transaksi ditahan sudah dilanjutkan atau dihapus.

### Tugas 2.4 — Menerima Pembayaran QRIS, Debit, dan Transfer

**Tujuan:** Memproses pembayaran non-tunai sesuai pilihan pelanggan secara aman.  
**Sebelum mulai:** Anda sudah berada di panel **Pembayaran** setelah mengetuk tombol **Bayar**. Untuk QRIS, **QRIS harus sudah diunggah Pemilik** (lihat [Tugas P.2](#tugas-p2-mengunggah-mengganti-atau-menghapus-qris-rekening-bank)). Jika belum diunggah, layar Kasir menampilkan informasi bahwa QRIS belum diatur oleh Pemilik.

1. **Untuk QRIS / E-Wallet:** **Ketuk** tombol **QRIS / E-Wallet** pada panel pembayaran.
   - *Hasil:* Gambar kode QRIS resmi apotek tampil besar di layar.

![Gambar 17 — Ketuk pilihan QRIS / E-Wallet jika pelanggan membayar dengan dompet digital atau m-banking](gambar/anotasi/b2_09_pilih_qris.png)
*Gambar 17: Ketuk pilihan QRIS / E-Wallet jika pelanggan membayar dengan dompet digital atau m-banking*


2. **Minta** pelanggan memindai kode QRIS sebesar nominal yang tertera, pastikan bukti transfer berhasil di HP pelanggan atau mutasi apotek, lalu **ketuk** **Pembayaran Sudah Diterima**.
   - *Hasil:* Transaksi non-tunai tersimpan dan Struk Digital tampil.

![Gambar 18 — Tunjukkan kode QRIS kepada pelanggan lalu ketuk Pembayaran Sudah Diterima setelah uang masuk](gambar/anotasi/b2_10_panel_qris_konfirmasi.png)
*Gambar 18: Tunjukkan kode QRIS kepada pelanggan lalu ketuk Pembayaran Sudah Diterima setelah uang masuk*


![Gambar 19 — HASIL: Struk digital berhasil disimpan untuk pembayaran QRIS](gambar/anotasi/b2_13_struk_qris_hasil.png)
*Gambar 19: HASIL: Struk digital berhasil disimpan untuk pembayaran QRIS*


3. **Untuk Kartu Debit:** **Ketuk** tombol **Debit**, isi nama bank serta nomor persetujuan (approval) dari mesin EDC, lalu **ketuk** **Pembayaran Sudah Diterima**.

![Gambar 20 — Panel pembayaran Debit dengan kolom nama bank dan nomor persetujuan EDC](gambar/anotasi/b2_11_panel_debit.png)
*Gambar 20: Panel pembayaran Debit dengan kolom nama bank dan nomor persetujuan EDC*


4. **Untuk Transfer Bank:** **Ketuk** tombol **Transfer**, salin nomor rekening apotek untuk diberikan ke pelanggan, isi nama pengirim atau referensi bila perlu, lalu **ketuk** **Pembayaran Sudah Diterima**.

![Gambar 21 — Panel pembayaran Transfer menampilkan rekening resmi apotek dan tombol konfirmasi](gambar/anotasi/b2_12_panel_transfer.png)
*Gambar 21: Panel pembayaran Transfer menampilkan rekening resmi apotek dan tombol konfirmasi*


> **⚠ Perhatian:** Untuk seluruh metode non-tunai (QRIS, Debit, Transfer), pastikan dana benar-benar sudah diterima sebelum mengetuk **Pembayaran Sudah Diterima**.

**Selesai jika:** Struk digital tampil dengan metode pembayaran yang benar (**QRIS**, **DEBIT**, atau **TRANSFER**).  
**Jika ada masalah:** Jika gambar QRIS belum muncul, minta Pemilik Apotek mengunggah QRIS di menu **Pengaturan** (lihat [Tugas 6.3](#tugas-63-mengunggah-qris-dan-mengisi-rekening-bank)).

### Tugas 2.5 — Menerima Resep Kertas & Menebus Obat Keras (Wajib Verifikasi Apoteker)

**Tujuan:** Melayani obat keras (lingkaran merah huruf **K**, contoh **Amoxicillin 500 mg**) sesuai aturan pelayanan kefarmasian (PMK 73/2016): **Kasir menerima resep kertas dan mengirim fotonya ke Apoteker, Apoteker mengkaji & memverifikasi, lalu Kasir menebus dari resep yang sudah diverifikasi**.  
**Sebelum mulai:** Pelanggan membawa resep dokter asli, atau Apoteker sudah memverifikasi resep tersebut di tab **Cek AI**.

1. **Ketuk** penyaring **Obat Keras**, lalu **ketuk** kartu **Amoxicillin 500 mg** (atau ketuk langsung tombol **Terima Resep dari Pelanggan** di bagian atas layar Kasir).
   - *Hasil:* Kotak peringatan **Obat keras wajib verifikasi Apoteker** muncul dengan dua pilihan: **Terima Resep dari Pelanggan** dan **Pilih Resep Terverifikasi**.

![Gambar 22 — Pilih penyaring Obat Keras lalu ketuk Amoxicillin 500 mg (logo K merah)](gambar/anotasi/b2_14_ketuk_obat_keras.png)
*Gambar 22: Pilih penyaring Obat Keras lalu ketuk Amoxicillin 500 mg (logo K merah)*


![Gambar 23 — Dialog wajib verifikasi Apoteker: Terima Resep dari Pelanggan (1) atau Pilih Resep Terverifikasi (2)](gambar/anotasi/b2_15_dialog_obat_keras.png)
*Gambar 23: Dialog wajib verifikasi Apoteker: Terima Resep dari Pelanggan (1) atau Pilih Resep Terverifikasi (2)*


2. Jika pelanggan baru menyerahkan resep kertas, **ketuk** **Terima Resep dari Pelanggan**, **ketik** **Nama Pasien** (contoh: `Ibu Sari`), **Nomor HP** (opsional), ambil **Foto Resep** lewat tombol **Kamera** (nomor **1**) atau **Galeri**, tambahkan catatan singkat bila perlu, lalu **ketuk** **Kirim ke Apoteker** (nomor **2**).
   - *Hasil:* Muncul pesan hijau **"Resep dikirim ke Apoteker. Tunggu hingga resep siap ditebus."** dan Apoteker langsung menerima notifikasi **Resep Masuk**.

![Gambar 24 — Isi Nama Pasien, ambil Foto Resep lewat Kamera/Galeri (1), lalu ketuk Kirim ke Apoteker (2)](gambar/anotasi/b2_16_terima_resep_pelanggan.png)
*Gambar 24: Isi Nama Pasien, ambil Foto Resep lewat Kamera/Galeri (1), lalu ketuk Kirim ke Apoteker (2)*


3. Setelah Apoteker selesai mengkaji dan memverifikasi resep ([Tugas 3.1](#tugas-31-mengkaji-resep-masuk-cek-interaksi-ai-verifikasi-atau-tolak)), **ketuk** kartu **Resep dari Apoteker Siap Ditebus** di atas layar Kasir, pilih resep pasien, lalu selesaikan pembayaran sampai struk terbit.

> **⚠ Perhatian:** Kasir tidak dapat mengisi data resep sendiri maupun menjual obat keras tanpa resep yang sudah diverifikasi Apoteker. Jika dicoba tanpa verifikasi, aplikasi otomatis menolak dengan pesan: *"Obat keras hanya bisa dijual dari resep yang sudah diverifikasi Apoteker."*

**Selesai jika:** Resep dari Apoteker berhasil ditebus hingga struk digital terbit.  
**Jika ada masalah:** Jika Apoteker menolak resep (misalnya foto buram atau ada interaksi obat berisiko tinggi), Kasir menerima notifikasi alasannya untuk disampaikan kepada pelanggan.

### Tugas 2.6 — Membaca Instruksi 2 Batch FEFO, Wajib Pindai Batch, dan Riwayat Transaksi

**Tujuan:** Memahami instruksi ambil batch jika stok terbagi ke 2 batch, cara pindai batch kemasan, serta mencetak ulang struk dari tab **Riwayat**.

1. **Instruksi FEFO 2 batch & Wajib Pindai:** Jika jumlah yang dibeli melebihi sisa stok batch pertama, kotak instruksi hijau di keranjang ([Gambar 11](#gambar-11)) otomatis menampilkan 2 baris (misal `Ambil: 3 dari Batch A` dan `Ambil: 2 dari Batch B`). Jika Pemilik mengaktifkan **Wajib pindai batch saat penjualan** ([Tugas 6.4](#tugas-64-mengaktifkan-wajib-pindai-batch-saat-penjualan)), pindai barcode batch pada dus kemasan; jika kemasan yang dipindai bukan batch FEFO, aplikasi menampilkan peringatan **"Bukan batch FEFO"** agar Anda memilih **Ambil yang benar** (atau **Gunakan batch ini** dengan menulis alasan jika batch FEFO fisik rusak/tidak ditemukan).
2. **Melihat Riwayat & Cetak Ulang Struk:** **Ketuk** tab **Riwayat** di menu bawah untuk melihat seluruh transaksi hari ini, lalu **ketuk** salah satu nomor faktur (`PJ-...`).
   - *Hasil:* Layar **Detail Transaksi** terbuka menampilkan rincian obat, batch terpakai, dan tombol cetak ulang struk.

![Gambar 25 — Ketuk salah satu baris transaksi hari ini pada tab Riwayat](gambar/anotasi/b2_17_kasir_riwayat.png)
*Gambar 25: Ketuk salah satu baris transaksi hari ini pada tab Riwayat*


![Gambar 26 — HASIL: Detail Transaksi menampilkan rincian item, batch terpakai, dan tombol cetak ulang struk](gambar/anotasi/b2_18_detail_transaksi_hasil.png)
*Gambar 26: HASIL: Detail Transaksi menampilkan rincian item, batch terpakai, dan tombol cetak ulang struk*


**Selesai jika:** Anda dapat memeriksa detail transaksi dan mencetak ulang struk kapan pun diminta pelanggan.  
**Jika ada masalah:** Jika muncul pesan **"Stok batch berubah"** saat membayar (karena kasir lain baru saja mengambil batch yang sama), setujui instruksi batch terbaru yang ditampilkan aplikasi (lihat [Bab 7](#bab-7-jika-ada-masalah-tanya-jawab-singkat)).

[↑ Kembali ke Daftar Isi](#daftar-isi)

---

## Bab 3 — Panduan Apoteker (APA)

### Mengenal Layar Apoteker

Saat masuk sebagai **Apoteker** (`apoteker1`), layar bawah menampilkan 4 tab dengan fungsi yang berbeda dan tegas:

![Gambar 27 — Empat tab Apoteker: Pengesahan pengurangan stok (1), Cek AI verifikasi resep (2), Near-expired (3), dan Lainnya (4)](gambar/anotasi/b3_00_apa_mengenal.png)
*Gambar 27: Empat tab Apoteker: Pengesahan pengurangan stok (1), Cek AI verifikasi resep (2), Near-expired (3), dan Lainnya (4)*


- **Bagian 1 — Tab Pengesahan:** Khusus untuk **mengesahkan pengurangan stok** yang diajukan Staf Gudang (obat rusak, kedaluwarsa, hilang, retur PBF, atau selisih opname) — **bukan** untuk resep.
- **Bagian 2 — Tab Cek AI:** Khusus untuk **memverifikasi resep dokter** dan memeriksa potensi interaksi antar-obat.
- **Bagian 3 — Tab Near-expired:** Memantau batch obat yang mendekati tanggal kedaluwarsa.
- **Bagian 4 — Tab Lainnya:** Membuka **Kartu Stok**, **Kepatuhan FEFO**, **Stok & Barang**, **Notifikasi**, dan **Akun**.

### Tugas 3.1 — Mengkaji Resep Masuk, Cek Interaksi AI, Verifikasi, atau Tolak

**Tujuan:** Menerima foto resep kertas dari Kasir, menyalin isi resep, memeriksa keamanan kombinasi obat dengan bantuan **Cek Interaksi AI**, lalu mengirim resep yang aman ke Kasir atau menolak resep yang berisiko.  
**Sebelum mulai:** Anda sudah masuk sebagai **Apoteker** dan mengetuk tab **Cek AI**.

1. Jika ada resep kertas yang baru dikirim Kasir, **ketuk** kartu **Resep Masuk** di bagian atas tab **Cek AI**. Foto resep tampil dan dapat diketuk untuk diperbesar (cubit layar untuk zoom).
2. **Salin** isi resep ke formulir: **Nama Pasien**, usia, **Nama Dokter Penulis Resep**, **SIP Dokter** (opsional), **Tanggal Resep**, serta **ketuk** **Tambah Obat** untuk memasukkan obat, dosis, dan jumlahnya.
3. **Ketuk** tombol **Cek Interaksi AI**.
   - *Hasil:* Aplikasi menganalisis kombinasi obat dan menampilkan tingkat keamanan (**Aman**, **Rendah**, **Sedang**, atau **Tinggi**) beserta mekanisme dan saran klinis.

![Gambar 28 — Kartu Resep Masuk, formulir kajian resep (dokter, SIP, tanggal, obat), dan tombol Cek Interaksi AI](gambar/anotasi/b3_01_cek_ai_form.png)
*Gambar 28: Kartu Resep Masuk, formulir kajian resep (dokter, SIP, tanggal, obat), dan tombol Cek Interaksi AI*


4. Jika aman, **ketuk** **Verifikasi & Kirim ke Kasir** agar resep muncul di layar Kasir sebagai **Resep dari Apoteker Siap Ditebus** ([Tugas 2.5](#tugas-25-menerima-resep-kertas-menebus-obat-keras-wajib-verifikasi-apoteker)). Jika berisiko tinggi atau foto tidak terbaca, **ketuk** **Tolak** dan wajib isi alasannya agar Kasir mendapat notifikasi untuk disampaikan kepada pelanggan.
5. Untuk meninjau riwayat seluruh resep, buka bagian **Riwayat** di tab **Cek AI** lalu saring berdasarkan **Siap Ditebus** (nomor **1**), **Ditebus**, atau **Ditolak** (nomor **2**).
   - *Hasil:* Seluruh resep terverifikasi maupun ditolak tercatat rapi.

![Gambar 29 — HASIL: Riwayat Resep tersaring berdasarkan status Siap Ditebus (1) dan Ditolak (2)](gambar/anotasi/b3_03_riwayat_resep.png)
*Gambar 29: HASIL: Riwayat Resep tersaring berdasarkan status Siap Ditebus (1) dan Ditolak (2)*


> **⚠ Perhatian:** **Hasil AI adalah saran untuk membantu Apoteker. Keputusan tetap di tangan Apoteker.** AI tidak pernah memverifikasi resep secara otomatis.

**Selesai jika:** Resep aman berstatus **Siap Ditebus** di Kasir, atau resep berisiko tercatat **Ditolak** beserta alasannya.  
**Jika ada masalah:** Apoteker juga tetap dapat melayani sendiri untuk apotek kecil dengan alur yang sama (verifikasi dulu di **Cek AI**, lalu tebus di Kasir).

### Tugas 3.2 — Mengesahkan, Menolak, atau Mengembalikan Pengurangan Stok dari Gudang

**Tujuan:** Memeriksa dan memutuskan pengajuan pengurangan stok (obat rusak, kedaluwarsa, retur PBF, atau selisih opname) yang dikirim Staf Gudang.  
**Sebelum mulai:** Anda berada di tab **Pengesahan** (tab pertama Apoteker).

1. **Ketuk** penyaring **Menunggu** untuk melihat pengajuan pengurangan stok terbaru dari Staf Gudang, lalu **ketuk** salah satu kartu pengajuan.
   - *Hasil:* Layar **Detail Pengajuan** terbuka menampilkan perbandingan stok sistem vs stok fisik, jumlah selisih, alasan, dan foto bukti dari Gudang.

![Gambar 30 — Pilih kartu pengajuan berstatus Menunggu pada tab Pengesahan untuk meninjau bukti dari Gudang](gambar/anotasi/b3_04_pengesahan_daftar.png)
*Gambar 30: Pilih kartu pengajuan berstatus Menunggu pada tab Pengesahan untuk meninjau bukti dari Gudang*


2. **Pilih** salah satu keputusan setelah memeriksa kebenaran bukti:
   - **Sahkan:** Stok resmi dikurangi, tercatat di Kartu Stok, dan jurnal akuntansi terbentuk otomatis.
   - **Kembalikan:** Pengajuan dikembalikan ke Staf Gudang agar memperbaiki foto atau keterangan yang kurang lengkap.
   - **Tolak:** Pengajuan dibatalkan dan stok tidak berubah (wajib mengisi alasan 10–500 karakter).
   - *Hasil:* Status pengajuan berubah sesuai keputusan dan Staf Gudang langsung menerima notifikasi.

**Selesai jika:** Pengajuan berpindah dari **Menunggu** ke **Disahkan**, **Dikembalikan**, atau **Ditolak**.  
**Jika ada masalah:** Jangan mengesahkan pengajuan jika foto bukti kerusakan/kedaluwarsa belum jelas; gunakan tombol **Kembalikan**.

### Tugas 3.3 — Memantau Near-expired, Kartu Stok, dan Kepatuhan FEFO

**Tujuan:** Mencegah obat kedaluwarsa terbuang dan memantau kedisiplinan FEFO tim.

1. **Ketuk** tab **Near-expired** di menu bawah untuk melihat daftar batch obat yang mendekati tanggal kedaluwarsa (urut dari sisa hari paling sedikit).
   - *Hasil:* Daftar batch mendekati kedaluwarsa tampil lengkap dengan sisa hari dan jumlah stok.

![Gambar 31 — Pantau sisa hari kedaluwarsa setiap batch pada tab Near-expired](gambar/anotasi/b3_06_near_expired.png)
*Gambar 31: Pantau sisa hari kedaluwarsa setiap batch pada tab Near-expired*


2. **Ketuk** tab **Lainnya** di pojok kanan bawah untuk membuka **Kartu Stok** (nomor **1**), **Kepatuhan FEFO** (nomor **2**), atau **Stok & Barang** (nomor **3**).
   - *Hasil:* Apoteker dapat langsung memeriksa jejak mutasi per batch maupun laporan penyimpangan FEFO dari Kasir ([Tugas 6.5](#tugas-65-membuka-dan-membaca-kartu-stok-obat-serta-laporan-kepatuhan-fefo)).

![Gambar 32 — Menu Lainnya Apoteker: Kartu Stok (1), Kepatuhan FEFO (2), dan Stok & Barang (3)](gambar/anotasi/b3_07_apa_lainnya.png)
*Gambar 32: Menu Lainnya Apoteker: Kartu Stok (1), Kepatuhan FEFO (2), dan Stok & Barang (3)*


**Selesai jika:** Batch mendekati ED sudah dikoordinasikan dengan Staf Gudang untuk prioritas rak depan atau retur PBF.  
**Jika ada masalah:** Batas hari peringatan near-expired (bawaan 90 hari) dapat diubah oleh Pemilik di menu **Pengaturan**.

[↑ Kembali ke Daftar Isi](#daftar-isi)

---

## Bab 4 — Panduan Staf Gudang

### Mengenal Layar Staf Gudang

Saat masuk sebagai **Staf Gudang** (`gudang1`), layar bawah menampilkan 4 tab utama yang sesuai alur kerja gudang:

![Gambar 33 — Empat tab Staf Gudang: Penerimaan (1), Opname (2), Pengajuan pengurangan stok (3), dan Lainnya (4)](gambar/anotasi/b4_00_gudang_mengenal.png)
*Gambar 33: Empat tab Staf Gudang: Penerimaan (1), Opname (2), Pengajuan pengurangan stok (3), dan Lainnya (4)*


- **Bagian 1 — Tab Penerimaan:** Mencatat barang datang dari pemasok resmi (PBF) beserta nomor faktur, batch, dan ED.
- **Bagian 2 — Tab Opname:** Melakukan penghitungan stok fisik rak dan mengirim selisih ke Apoteker.
- **Bagian 3 — Tab Pengajuan:** Mengajukan **pengurangan stok** (rusak, kedaluwarsa, hilang, retur PBF) agar disahkan Apoteker — **bukan** untuk memesan obat ke PBF.
- **Bagian 4 — Tab Lainnya:** Membuka **Stok & Barang** (tambah obat, tab FEFO, impor CSV), **Kartu Stok**, **Surat Pesanan (SP)**, **Defekta**, **Notifikasi**, dan **Akun**.

### Tugas 4.1 — Menambah Obat Baru (Kode Otomatis) dan Menata Rak Memakai Tab FEFO

**Tujuan:** Mendaftarkan obat baru ke katalog apotek tanpa khawatir bentrok kode barang, serta menata posisi kotak obat di rak berdasarkan urutan kedaluwarsa terdekat.  
**Sebelum mulai:** Ketuk tab **Lainnya** → **Stok & Barang**.

1. Pada layar **Stok & Barang**, **ketuk** tombol tambah barang (nomor **1**) untuk membuka formulir obat baru.

![Gambar 34 — Layar Stok & Barang dengan tombol tambah barang (1) dan tab FEFO (2)](gambar/anotasi/b4_01_master_barang.png)
*Gambar 34: Layar Stok & Barang dengan tombol tambah barang (1) dan tab FEFO (2)*


2. Perhatikan kolom **Kode Barang** yang otomatis bertuliskan **Dibuat otomatis saat disimpan** (hanya-baca — kode `BRG-0001`, `BRG-0002`, dst. dibuat otomatis saat Anda menyimpan agar tidak pernah bentrok). **Ketik** nama obat, pindai **Barcode Kemasan** (opsional), pilih golongan, satuan, harga jual, dan stok awal bila ada, lalu simpan. (Pada impor CSV, kolom `kode` juga opsional dan otomatis diisi bila kosong.)

![Gambar 35 — Formulir Tambah Barang Baru: kolom Kode Barang hanya-baca bertuliskan Dibuat otomatis saat disimpan](gambar/anotasi/b4_01b_form_barang_kode_otomatis.png)
*Gambar 35: Formulir Tambah Barang Baru: kolom Kode Barang hanya-baca bertuliskan Dibuat otomatis saat disimpan*


3. Untuk menata rak sesuai urutan keluar FEFO, **ketuk** tab **FEFO** (nomor **2** pada gambar **Stok & Barang** di atas).
   - *Hasil:* Seluruh batch tampil urut dari tanggal kedaluwarsa (ED) terdekat beserta lokasi raknya. Letakkan batch urutan paling atas di posisi paling depan rak agar mudah diambil Kasir.

> **💡 Tips:** Setiap kali barang baru datang dengan tanggal ED lebih lama, selalu letakkan di **belakang** stok lama di rak.

**Selesai jika:** Obat baru tersimpan dengan kode otomatis `BRG-xxxx` dan susunan fisik rak mengikuti urutan tab **FEFO**.  
**Jika ada masalah:** Jika lokasi rak masih kosong, lengkapi kode rak melalui tombol ubah barang.

### Alur Pembelian ke Pemasok (PBF): Dari Defekta Sampai Lunas

> **ℹ Info:** Agar pemesanan obat tertib dan tidak membingungkan:  
> - **Defekta** = daftar obat yang stoknya menipis atau habis dan perlu dipesan lagi.  
> - **Surat Pesanan (SP)** = surat resmi apotek untuk memesan obat ke PBF, dipisah otomatis per golongan (Umum, OOT, Prekursor, Psikotropika, Narkotika) dan ditandatangani Apoteker Penanggung Jawab.

```
Defekta (centang obat menipis) → Buat Surat Pesanan (SP) → Apoteker Tandatangani
→ Bagikan PDF SP ke PBF → Barang Datang → Penerimaan "Dari Surat Pesanan"
→ Pilih Cara Bayar (Tempo / Tunai / Transfer) → Utang Usaha (jika Tempo) → Bayar → Lunas
```

### Tugas 4.2 — Menerima Barang dari PBF (Dari SP / Tanpa SP, Tambah Obat Baru, & Cara Bayar)

**Tujuan:** Mencatat stok masuk dari faktur PBF—baik **Dari Surat Pesanan** maupun **Tanpa Surat Pesanan**—termasuk menambah obat/pemasok baru langsung dari formulir dan memilih cara bayar **Tempo**, **Tunai**, atau **Transfer**.  
**Sebelum mulai:** Siapkan faktur PBF dan fisik dus obat, lalu buka tab **Penerimaan**.

1. Di bagian atas kartu **1. Info Faktur Pemasok**, **pilih** **Dari Surat Pesanan** (jika barang datang dari SP yang sudah ditandatangani — pemasok & daftar obat terisi otomatis, jumlah datang boleh kurang dan SP otomatis berstatus *Diterima Sebagian*) atau **Tanpa Surat Pesanan**.
2. **Pilih** **Pemasok (PBF)** (atau ketuk **Tambah Pemasok Baru** jika pemasok belum terdaftar), **ketik** **Nomor Faktur PBF**, pilih **Tanggal Faktur**, lalu pilih **Cara Pembayaran Faktur**:
   - **Tempo (dibayar nanti):** atur **Tanggal Jatuh Tempo** (bawaan +30 hari). Otomatis masuk daftar **Utang Usaha (PBF)**.
   - **Tunai:** langsung lunas dari Kas.
   - **Transfer:** langsung lunas dari Bank & QRIS (isi referensi bila perlu).
3. **Ketuk** **Tambah Barang** untuk memasukkan batch, ED, jumlah datang, dan harga beli. Jika obat di faktur belum terdaftar di katalog, ketuk tombol tambah barang baru di dalam pemilih obat (kode dibuat otomatis, lihat [Tugas 4.1](#tugas-41-menambah-obat-baru-kode-otomatis-dan-menata-rak-memakai-tab-fefo)) lalu otomatis kembali dengan obat sudah terpilih.
4. **Unggah** foto faktur, periksa Subtotal/PPN/Total, lalu **ketuk** **Simpan Penerimaan**.
   - *Hasil:* Muncul pesan hijau penerimaan tersimpan beserta cara bayarnya, stok batch bertambah, tercatat di Kartu Stok, dan aplikasi menampilkan **saran penataan rak FEFO**.

![Gambar 36 — Tab Penerimaan dengan pilihan Dari/Tanpa Surat Pesanan, Pemasok, Faktur, dan Cara Pembayaran (Tempo/Tunai/Transfer)](gambar/anotasi/b4_02_penerimaan_form.png)
*Gambar 36: Tab Penerimaan dengan pilihan Dari/Tanpa Surat Pesanan, Pemasok, Faktur, dan Cara Pembayaran (Tempo/Tunai/Transfer)*


**Selesai jika:** Muncul pesan berhasil beserta ringkasan penerimaan dan saran penataan rak FEFO.  
**Jika ada masalah:** Jika kemasan hanya menulis bulan dan tahun ED (misal `05/2028`), masukkan tanggal terakhir bulan tersebut (`31-05-2028`).

### Tugas 4.3 — Melakukan Stok Opname Fisik

**Tujuan:** Mencocokkan jumlah fisik obat di rak dengan catatan aplikasi dan mengirim selisih ke Apoteker.  
**Sebelum mulai:** Buka tab **Opname**.

1. **Hitung** fisik setiap batch di rak. Jika jumlah fisik cocok dengan catatan aplikasi, **ketuk** **Sesuai** pada baris tersebut — atau **ketuk** **Tandai Semua Sesuai** jika seluruh rak sudah cocok.
2. Jika ada batch yang jumlah fisiknya berbeda (termasuk batch bertanda `Dilaporkan tidak ditemukan di rak — wajib cek!`), **ketik** jumlah fisik sebenarnya beserta keterangan selisihnya, lalu kirim hasil opname.
   - *Hasil:* Batch yang cocok tercatat sesuai, sedangkan selisih kurang otomatis terkirim sebagai pengajuan ke tab **Pengesahan** Apoteker ([Tugas 3.2](#tugas-32-mengesahkan-menolak-atau-mengembalikan-pengurangan-stok-dari-gudang)).

![Gambar 37 — Gunakan tombol Tandai Semua Sesuai atau isi angka fisik sebenarnya jika menemukan selisih opname](gambar/anotasi/b4_05_opname_isi.png)
*Gambar 37: Gunakan tombol Tandai Semua Sesuai atau isi angka fisik sebenarnya jika menemukan selisih opname*


**Selesai jika:** Layar **Hasil Stok Opname** tampil dan selisih kurang berstatus **Menunggu** pengesahan Apoteker.  
**Jika ada masalah:** Selalu tulis alasan selisih dengan jelas agar Apoteker tidak perlu mengembalikan pengajuan Anda.

### Tugas 4.4 — Mengajukan Pengurangan Stok (Rusak / Kedaluwarsa / Retur PBF)

**Tujuan:** Mengajukan pengurangan stok di luar penjualan agar stok apotek tetap akurat dan disahkan Apoteker.  
**Sebelum mulai:** Buka tab **Pengajuan**.

> **⚠ Perhatian:** Tab **Pengajuan** khusus untuk **pengurangan stok** (barang rusak, kedaluwarsa, hilang, atau retur ke PBF). Untuk memesan obat yang menipis ke PBF, gunakan **Lainnya** → **Defekta** dan **Surat Pesanan (SP)** ([Tugas 4.5](#tugas-45-memilih-obat-di-defekta-membuat-sp-tanda-tangan-apoteker-bagikan-pdf-ke-pbf)).

1. Pada tab **Pengajuan**, **ketuk** tombol **Ajukan** di pojok kanan bawah.
   - *Hasil:* Formulir **Ajukan Pengurangan Stok** terbuka.

![Gambar 38 — Ketuk tombol Ajukan pada tab Pengajuan untuk melaporkan obat rusak, kedaluwarsa, atau retur PBF](gambar/anotasi/b4_06_pengajuan_daftar.png)
*Gambar 38: Ketuk tombol Ajukan pada tab Pengajuan untuk melaporkan obat rusak, kedaluwarsa, atau retur PBF*


2. **Pilih** alasan pengurangan, **Pilih Obat / Barang**, **Pilih Batch**, isi jumlah, unggah foto bukti, lalu **ketuk** **Kirim Pengajuan ke Apoteker**.
   - *Hasil:* Layar **Pengajuan Terkirim** tampil dan statusnya menjadi **Menunggu** di tab **Pengesahan** Apoteker. Jika Apoteker memilih **Kembalikan**, buka kartu berstatus **Dikembalikan**, perbaiki data/foto, lalu kirim ulang.

![Gambar 39 — Lengkapi formulir Ajukan Pengurangan Stok lalu ketuk Kirim Pengajuan ke Apoteker](gambar/anotasi/b4_06b_pengajuan_form.png)
*Gambar 39: Lengkapi formulir Ajukan Pengurangan Stok lalu ketuk Kirim Pengajuan ke Apoteker*


**Selesai jika:** Pengajuan tercatat di daftar dan setelah disahkan Apoteker statusnya berubah menjadi **Disahkan**.  
**Jika ada masalah:** Pastikan foto bukti kerusakan atau kemasan kedaluwarsa terbaca jelas sebelum mengirim.

### Tugas 4.5 — Memilih Obat di Defekta, Membuat SP, Tanda Tangan Apoteker, & Bagikan PDF ke PBF

**Tujuan:** Membuat Surat Pesanan resmi langsung dari daftar obat menipis (**Defekta**), meminta tanda tangan Apoteker, lalu membagikan **PDF Surat Pesanan** ke PBF.  
**Sebelum mulai:** **Ketuk** tab **Lainnya** pada akun Staf Gudang.

1. Dari tab **Lainnya**, kenali 4 menu penting Gudang: **Stok & Barang** (nomor **1**), **Kartu Stok** (nomor **2**), **Surat Pesanan (SP)** (nomor **3**), dan **Defekta** (nomor **4**).

![Gambar 40 — Menu Lainnya Gudang: Stok & Barang (1), Kartu Stok (2), Surat Pesanan (3), dan Defekta (4)](gambar/anotasi/b4_10_gudang_lainnya.png)
*Gambar 40: Menu Lainnya Gudang: Stok & Barang (1), Kartu Stok (2), Surat Pesanan (3), dan Defekta (4)*


2. **Ketuk** **Defekta**, centang obat yang stoknya menipis/habis (setiap baris menampilkan stok sekarang, stok minimum, dan **saran pesan**), lalu **ketuk** **Buat Surat Pesanan**. Aplikasi otomatis memisahkan SP sesuai golongan obat.

![Gambar 41 — Daftar Defekta dengan penjelasan awam, kotak centang, dan saran jumlah pesan](gambar/anotasi/b4_08a_defekta.png)
*Gambar 41: Daftar Defekta dengan penjelasan awam, kotak centang, dan saran jumlah pesan*


3. Buka **Surat Pesanan (SP)**: Apoteker mengetuk **Tandatangani Apoteker** (muncul konfirmasi dan pesan berhasil), lalu Gudang/Apoteker mengetuk **Bagikan PDF ke PBF** untuk mengirim dokumen **PDF SP** resmi ber-kop apotek dan SIPA ke PBF.
   - *Hasil:* Status SP berubah menjadi **Dikirim ke PBF**, dan saat barang datang langsung dipilih di **Penerimaan** → **Dari Surat Pesanan** ([Tugas 4.2](#tugas-42-menerima-barang-dari-pbf-dari-sp-tanpa-sp-tambah-obat-baru-cara-bayar)).

![Gambar 42 — HASIL: Layar Surat Pesanan (SP) dengan status, daftar item, tombol Tandatangani Apoteker, dan Bagikan PDF ke PBF](gambar/anotasi/b4_08b_surat_pesanan.png)
*Gambar 42: HASIL: Layar Surat Pesanan (SP) dengan status, daftar item, tombol Tandatangani Apoteker, dan Bagikan PDF ke PBF*


**Selesai jika:** Obat yang menipis sudah masuk ke Surat Pesanan (SP) dan siap dikirim ke pemasok.  
**Jika ada masalah:** Jika daftar **Defekta** kosong, berarti seluruh obat saat ini masih berada di atas batas stok minimum.

[↑ Kembali ke Daftar Isi](#daftar-isi)

---

## Bab 5 — Panduan Pemilik Apotek (Owner)

### Tugas 5.1 — Membaca Beranda dan Omzet Hari Ini

**Tujuan:** Memantau kesehatan usaha apotek dalam satu layar setiap pagi dan malam.  
**Sebelum mulai:** Masuk sebagai **Owner** (`pemilik1`).

1. **Periksa** 4 area utama di **Beranda**: kartu ringkasan **Omzet Hari Ini** (nomor **1** — ketuk untuk melihat rincian transaksi hari ini), tab **Laporan** (nomor **2**), tab **Keuangan** (nomor **3**), dan tab **Lainnya** (nomor **4**).
   - *Hasil:* Anda langsung mengetahui omzet hari ini, jumlah transaksi, obat menipis, dan obat mendekati ED tanpa membuka banyak layar.

![Gambar 43 — Beranda Pemilik: kartu Omzet (1), tab Laporan (2), tab Keuangan (3), dan tab Lainnya (4)](gambar/anotasi/b5_01_owner_beranda.png)
*Gambar 43: Beranda Pemilik: kartu Omzet (1), tab Laporan (2), tab Keuangan (3), dan tab Lainnya (4)*


**Selesai jika:** Anda dapat membaca angka omzet hari ini dan peringatan stok dari Beranda.  
**Jika ada masalah:** Jika angka hari ini masih `Rp0`, pastikan kasir sudah mencatat penjualan hari ini.

### Tugas 5.2 — Membaca Laporan Operasional dan Mengunduh CSV

**Tujuan:** Menganalisis omzet, margin keuntungan, obat terlaris (Fast/Slow), dan golongan khusus per periode.

1. **Ketuk** tab **Laporan** di menu bawah.
2. **Pilih** rentang **Periode Laporan** (nomor **2**), tinjau rincian Omzet, Margin, Fast/Slow, dan Golongan Khusus, lalu **ketuk** **Unduh CSV** (nomor **1**) bila ingin mengolah data di Excel.
   - *Hasil:* File CSV laporan operasional tersimpan di HP Anda.

![Gambar 44 — Laporan Operasional dilengkapi tombol Unduh CSV (1) dan pilihan Periode Laporan (2)](gambar/anotasi/b5_03_owner_laporan.png)
*Gambar 44: Laporan Operasional dilengkapi tombol Unduh CSV (1) dan pilihan Periode Laporan (2)*


**Selesai jika:** Angka omzet dan margin periode pilihan tampil lengkap dan file CSV berhasil diunduh.  
**Jika ada masalah:** Pastikan tanggal akhir periode tidak lebih awal dari tanggal mulai.

### Tugas 5.3 — Membaca Laba Rugi dan Neraca Saldo

**Tujuan:** Memantau keuntungan bersih apotek dan memastikan pembukuan selalu seimbang.

1. **Ketuk** tab **Keuangan** di menu bawah untuk melihat **Laba Rugi** (nomor **1**: Pendapatan, HPP, Laba Kotor, Beban, dan Laba Bersih).

![Gambar 45 — Tab Keuangan menampilkan ringkasan Laba Rugi (1) dan akses tab Neraca Saldo (2)](gambar/anotasi/b5_04_keuangan_laba_rugi.png)
*Gambar 45: Tab Keuangan menampilkan ringkasan Laba Rugi (1) dan akses tab Neraca Saldo (2)*


2. **Ketuk** bagian **Neraca Saldo** (nomor **2**) untuk memastikan pembukuan apotek berstatus **Seimbang** (Total Debit = Total Kredit). Ketuk salah satu akun untuk melihat rincian Buku Besarnya.
   - *Hasil:* Status **Seimbang** memastikan seluruh transaksi penjualan, penerimaan, dan beban tercatat konsisten.

![Gambar 46 — HASIL: Neraca Saldo kumulatif dengan status Seimbang (Total Debit sama dengan Total Kredit)](gambar/anotasi/b5_04b_keuangan_neraca.png)
*Gambar 46: HASIL: Neraca Saldo kumulatif dengan status Seimbang (Total Debit sama dengan Total Kredit)*


**Selesai jika:** Laba bersih bulan berjalan sudah ditinjau dan Neraca Saldo berstatus **Seimbang**.  
**Jika ada masalah:** Jika ingin melihat rincian per akun, ketuk **Buku Besar** di bagian **Lanjutan**.

### Tugas 5.3b — Memantau & Membayar Utang Usaha (PBF)

**Tujuan:** Memantau faktur pembelian tempo dari PBF beserta jatuh temponya dan mencatat pelunasan utang.  
**Sebelum mulai:** Buka tab **Keuangan** → bagian **Lanjutan** → **Utang Usaha (PBF)**.

1. **Periksa** kartu **Total Sisa Utang Usaha** (nomor **1**) serta daftar faktur. Faktur yang melewati batas waktu bertanda merah **Lewat jatuh tempo**, dan yang ≤ 7 hari lagi bertanda kuning **Jatuh tempo ≤ 7 hari**.
2. **Ketuk** tombol **Bayar** (nomor **2**) pada faktur yang hendak dibayar, isi jumlah bayar (tidak boleh melebihi sisa utang), pilih sumber **Transfer / Bank** atau **Kas Tunai**, lalu **ketuk** **Bayar**.
   - *Hasil:* Muncul pesan hijau **"Pembayaran Rp… untuk faktur … berhasil dicatat. Sisa utang Rp…"** dan jurnal pelunasan tercatat otomatis.

![Gambar 47 — HASIL: Layar Utang Usaha (PBF) menampilkan sisa utang (1), jatuh tempo, dan tombol Bayar (2)](gambar/anotasi/b5_05_utang_usaha.png)
*Gambar 47: HASIL: Layar Utang Usaha (PBF) menampilkan sisa utang (1), jatuh tempo, dan tombol Bayar (2)*


**Selesai jika:** Status faktur berubah menjadi **Lunas** (atau **Sebagian** jika dicicil) dan sisa utang berkurang.

### Tugas 5.3c — Mencatat Pengeluaran / Pembelian Lain (Non-Obat)

**Tujuan:** Mencatat pembelian selain obat (kantong plastik, ATK, alat kebersihan, listrik, air, sewa) tanpa lewat menu Penerimaan Obat.  
**Sebelum mulai:** Buka tab **Keuangan** → bagian **Lanjutan** → **Catat Pengeluaran / Pembelian Lain**.

1. **Pilih** **Kategori Beban** (misal *Perlengkapan, Kantong Plastik, ATK & Kebersihan*), **ketik** **Jumlah (Rp)**, pilih **Tanggal Pengeluaran**, pilih **Dibayar Dari** (**Kas Tunai** atau **Bank / Rekening**), tulis keterangan, lampirkan foto nota (opsional), lalu **ketuk** **Simpan Pengeluaran**.
   - *Hasil:* Pengeluaran tercatat di riwayat dan jurnal akuntansi terbentuk otomatis.

![Gambar 48 — Menu Catat Pengeluaran / Pembelian Lain (non-obat) dengan kategori beban dan tombol Simpan Pengeluaran](gambar/anotasi/b5_06_pengeluaran_lain.png)
*Gambar 48: Menu Catat Pengeluaran / Pembelian Lain (non-obat) dengan kategori beban dan tombol Simpan Pengeluaran*


> **💡 Tips:** Untuk pembelian peralatan bernilai besar (misalnya kulkas obat atau komputer kasir), gunakan tautan **Aset Tetap** di bagian atas layar ini agar penyusutannya terhitung otomatis tiap bulan.

### Tugas 5.3d — Melakukan Tutup Periode Bulanan

**Tujuan:** Mengunci pembukuan satu bulan secara manual oleh Pemilik setelah seluruh transaksi bulan tersebut selesai diperiksa (biasanya tanggal 1–10 bulan berikutnya).  
**Sebelum mulai:** Buka tab **Keuangan** → bagian **Lanjutan** → **Tutup Periode**.

1. **Periksa** **Daftar Periksa Sebelum Tutup Periode** (nomor **1**): stok opname sudah dilakukan, tidak ada pengajuan stok menunggu, jurnal pajak sudah dicatat, dan penyusutan aset sudah dicatat. Setiap item bertanda ✓ (selesai) atau ⚠ (tautan langsung ke layarnya).
2. Pada periode bulan lalu (bulan yang sedang berjalan tidak bisa ditutup), **ketuk** **Tutup Periode** (nomor **2**), lalu konfirmasi di kotak dialog.
   - *Hasil:* Muncul pesan hijau **"Periode [Bulan Tahun] berhasil ditutup."** dan status periode berubah menjadi **Ditutup**.

![Gambar 49 — Layar Tutup Periode menampilkan penjelasan awam, Daftar Periksa (1), dan tombol Tutup Periode (2)](gambar/anotasi/b5_07_tutup_periode.png)
*Gambar 49: Layar Tutup Periode menampilkan penjelasan awam, Daftar Periksa (1), dan tombol Tutup Periode (2)*


**Selesai jika:** Periode bulan lalu berstatus **Ditutup** sehingga transaksi bulan tersebut aman terkunci.

### Tugas 5.4 — Laporan Pajak Bulanan, Kompensasi PPN, dan PPh Final UMKM

**Tujuan:** Melihat rekap PPN Keluaran (12% × DPP 11/12) dan PPh Final UMKM (0,5%) serta mencatat jurnal pajaknya.

1. Dari tab **Keuangan**, buka bagian **Laporan Pajak**.
2. **Periksa** rincian **PPN** (nomor **1**) dan estimasi **PPh Final UMKM** (nomor **2**), lalu gunakan tombol catat jurnal kompensasi PPN atau jurnal PPh Final di akhir bulan.
   - *Hasil:* Kewajiban pajak bulanan tercatat rapi di pembukuan apotek tanpa perlu menghitung manual.

![Gambar 50 — Laporan Pajak Bulanan menampilkan perhitungan PPN (1) dan PPh Final UMKM (2)](gambar/anotasi/b5_08_laporan_pajak.png)
*Gambar 50: Laporan Pajak Bulanan menampilkan perhitungan PPN (1) dan PPh Final UMKM (2)*


**Selesai jika:** Rekap PPN dan PPh Final bulanan sudah diperiksa dan jurnal akhir bulannya tercatat.  
**Jika ada masalah:** Jika apotek Anda bukan PKP, matikan sakelar **Status PKP (Pengusaha Kena Pajak)** di menu **Pengaturan** ([Tugas 6.2](#tugas-62-mengatur-status-pkp-npwp-apj-sipa-dan-tarif-pajak-dinamis)).

### Tugas 5.5 — Membaca AI Insight dan Bertanya ke Asisten AI

**Tujuan:** Mendapatkan prediksi kebutuhan stok 7 hari ke depan dan menanyakan ringkasan usaha secara cepat.

1. **Ketuk** tab **AI Insight** di menu bawah untuk melihat daftar obat yang diprediksi cepat habis berdasarkan riwayat penjualan.
2. **Ketuk** tombol **Asisten AI** (ditandai kotak oranye) lalu ketik pertanyaan singkat, misalnya `Berapa omzet bulan ini?`.
   - *Hasil:* Asisten AI langsung menjawab dengan angka omzet, jumlah transaksi, dan estimasi laba kotor bulan berjalan.

![Gambar 51 — Tab AI Insight menampilkan prediksi stok 7 hari dan tombol Asisten AI](gambar/anotasi/b5_09_ai_insight.png)
*Gambar 51: Tab AI Insight menampilkan prediksi stok 7 hari dan tombol Asisten AI*


**Selesai jika:** Daftar saran belanja stok sudah dilihat dan pertanyaan Anda dijawab oleh Asisten AI.  
**Jika ada masalah:** Jika data belum muncul, ketuk tombol **Muat Ulang**.

### Tugas 5.6 — Mengelola Pengguna dan Melihat Jejak Audit

**Tujuan:** Menambah akun kasir/pegawai baru, menonaktifkan pegawai yang sudah keluar, dan memeriksa riwayat aktivitas penting.

1. **Ketuk** tab **Lainnya** milik Pemilik untuk melihat 4 menu utama: **Kartu Stok** (nomor **1**), **Kepatuhan FEFO** (nomor **2**), **Pengguna** (nomor **3**), dan **Pengaturan** (nomor **4**), serta **Jejak Audit** di bawahnya.

![Gambar 52 — Menu Lainnya Pemilik: Kartu Stok (1), Kepatuhan FEFO (2), Pengguna (3), dan Pengaturan (4)](gambar/anotasi/b5_10_owner_lainnya.png)
*Gambar 52: Menu Lainnya Pemilik: Kartu Stok (1), Kepatuhan FEFO (2), Pengguna (3), dan Pengaturan (4)*


2. **Ketuk** **Pengguna**, lalu **ketuk** tombol tambah pengguna untuk mendaftarkan pegawai baru beserta perannya (Kasir, Apoteker, atau Staf Gudang), atau nonaktifkan akun pegawai yang sudah tidak bekerja.

![Gambar 53 — Kelola Pengguna untuk menambah akun pegawai baru atau menonaktifkan akun lama](gambar/anotasi/b5_10b_pengguna.png)
*Gambar 53: Kelola Pengguna untuk menambah akun pegawai baru atau menonaktifkan akun lama*


3. **Ketuk** **Jejak Audit** untuk melihat catatan waktu, nama petugas, dan rincian perubahan penting (pengesahan pengurangan stok, perubahan tarif pajak, penutupan periode).
   - *Hasil:* Seluruh aktivitas sensitif di apotek selalu dapat ditelusuri.

![Gambar 54 — HASIL: Jejak Audit mencatat riwayat setiap tindakan penting beserta waktu dan nama petugasnya](gambar/anotasi/b5_11_jejak_audit.png)
*Gambar 54: HASIL: Jejak Audit mencatat riwayat setiap tindakan penting beserta waktu dan nama petugasnya*


**Selesai jika:** Akun pegawai baru sudah aktif dan Jejak Audit dapat dibuka.  
**Jika ada masalah:** Pastikan username pegawai baru belum pernah dipakai akun lain.

[↑ Kembali ke Daftar Isi](#daftar-isi)

---

## Bab 6 — Pengaturan Apotek & Kartu Stok

### Tugas 6.1 — Mengubah Profil Apotek dan Teks Struk

**Tujuan:** Mengatur nama apotek, batas hari near-expired, serta teks kepala dan kaki struk belanja.  
**Sebelum mulai:** Masuk sebagai **Owner**, buka **Lainnya** → **Pengaturan**.

1. Pada kartu **Profil & Operasional Apotek**, ubah nama apotek, batas near-expired (1–365 hari), serta teks kepala/kaki struk (misalnya `Terima kasih, semoga lekas sembuh`).
2. **Geser** ke paling bawah lalu **ketuk** **Simpan Semua Pengaturan**.
   - *Hasil:* Pesan hijau **Pengaturan berhasil disimpan.** tampil dan nama/teks kaki struk terbaru langsung tercetak pada transaksi berikutnya (lihat panduan bergambar pada [Tugas P.1](#tugas-p1-mengisi-profil-apotek-status-pkp-apj-sipa)).

**Selesai jika:** Muncul pesan pengaturan berhasil disimpan.  
**Jika ada masalah:** Pastikan batas near-expired diisi angka antara 1 sampai 365.

### Tugas 6.2 — Mengatur Status PKP, NPWP, APJ, SIPA, dan Tarif Pajak Dinamis

**Tujuan:** Mengatur status PKP apotek, identitas Apoteker Penanggung Jawab (untuk kop Kartu Stok PDF), dan memperbarui tarif pajak jika regulasi berubah.

1. Di layar **Pengaturan**, geser ke bagian **Pajak & Apoteker Penanggung Jawab**, atur sakelar **Status PKP (Pengusaha Kena Pajak)**, isi **NPWP**, **Nama Apoteker Penanggung Jawab (APJ)**, dan **Nomor SIPA**, lalu simpan.
2. Jika pemerintah mengubah tarif PPN atau PPh Final di masa depan, **ketuk** **Atur Tarif & Riwayat Pajak** lalu **ketuk** tombol tambah tarif baru, pilih tanggal mulai berlaku, lihat pratinjau perhitungannya, lalu simpan.
   - *Hasil:* Tarif pajak baru otomatis aktif pada tanggal berlakunya tanpa menunggu pembaruan aplikasi.

![Gambar 55 — Pengaturan Tarif & Riwayat Pajak Dinamis untuk menyesuaikan tarif PPN/PPh saat aturan berubah](gambar/anotasi/b6_03_tarif_pajak.png)
*Gambar 55: Pengaturan Tarif & Riwayat Pajak Dinamis untuk menyesuaikan tarif PPN/PPh saat aturan berubah*


**Selesai jika:** Tarif aktif dan riwayat pajak tampil benar sesuai tanggal berlaku.  
**Jika ada masalah:** Tarif tidak dapat diubah untuk periode bulan yang pembukuannya sudah ditutup.

### Tugas 6.3 — Mengunggah QRIS dan Mengisi Rekening Bank

**Tujuan:** Menampilkan, mengganti, atau menghapus gambar QRIS resmi apotek dan rekening transfer di layar pembayaran Kasir.  
**Sebelum mulai:** Siapkan gambar QRIS apotek di galeri HP (maksimal 5 MB, JPG/PNG).

1. Pada layar **Pengaturan**, geser ke bagian **Pembayaran Non-Tunai (QRIS & Transfer)**.
2. **Ketuk** **Unggah Gambar QRIS** / **Ganti QRIS** (atau **Hapus QRIS** untuk melepas QRIS), pilih gambar dari galeri/kamera HP, isi nama bank, nomor rekening, dan atas nama rekening, lalu **ketuk** **Simpan Semua Pengaturan**.
   - *Hasil:* Pesan hijau **Pengaturan berhasil disimpan.** tampil dan gambar QRIS langsung aktif saat Kasir memilih **QRIS / E-Wallet** (lihat panduan bergambar pada [Tugas P.2](#tugas-p2-mengunggah-mengganti-atau-menghapus-qris-rekening-bank)).

**Selesai jika:** Pratinjau gambar QRIS tampil jelas dan status hijau aktif muncul.  
**Jika ada masalah:** Jika unggah gagal, pastikan format gambar JPG/PNG dan ukurannya tidak terlalu besar.

### Tugas 6.4 — Mengaktifkan Wajib Pindai Batch saat Penjualan

**Tujuan:** Mewajibkan Kasir memindai barcode kemasan atau mengonfirmasi batch FEFO sebelum tombol Bayar aktif.

1. Pada layar **Pengaturan**, geser ke bawah hingga terlihat sakelar **Wajib pindai batch saat penjualan** (ditandai kotak oranye dan panah).
2. **Ketuk** sakelar tersebut hingga aktif, lalu **ketuk** **Simpan Semua Pengaturan** di bagian paling bawah.
   - *Hasil:* Kasir wajib memindai atau mengonfirmasi batch FEFO terlebih dahulu sebelum menyelesaikan penjualan.

![Gambar 56 — Aktifkan sakelar Wajib pindai batch saat penjualan untuk pengawasan FEFO lebih ketat](gambar/anotasi/b6_05_pengaturan_wajib_pindai.png)
*Gambar 56: Aktifkan sakelar Wajib pindai batch saat penjualan untuk pengawasan FEFO lebih ketat*


**Selesai jika:** Sakelar aktif dan pengaturan berhasil disimpan.  
**Jika ada masalah:** Jika lupa mengetuk **Simpan Semua Pengaturan**, perubahan sakelar tidak akan tersimpan saat keluar layar.

### Tugas 6.5 — Membuka dan Membaca Kartu Stok Obat serta Laporan Kepatuhan FEFO

**Tujuan:** Memeriksa riwayat masuk/keluar/sisa per obat maupun per batch, mengunduh dokumen resmi PDF/CSV (standar Permenkes 73/2016), dan memantau kepatuhan FEFO.  
**Sebelum mulai:** Masuk sebagai **Owner**, **Apoteker**, atau **Gudang**, lalu buka **Lainnya** → **Kartu Stok**.

1. **Pilih** obat (atau ketuk **Ganti**), pilih semua batch atau satu batch tertentu, dan atur rentang tanggal.
2. **Periksa** bagian **Saldo awal periode** (nomor **3**) dan tanda hijau **Sesuai FEFO** (nomor **4**) pada setiap transaksi keluar. Baris yang menyimpang akan bertanda **Bukan FEFO** beserta alasannya.
3. **Ketuk** **Unduh PDF** (nomor **1**) untuk berkas siap cetak ber-kop apotek dan SIPA, atau **Unduh CSV** (nomor **2**) untuk Excel.
   - *Hasil:* Berkas Kartu Stok siap digunakan untuk arsip maupun pemeriksaan Dinas Kesehatan / BPOM.

![Gambar 57 — Kartu Stok Obat: Unduh PDF (1), Unduh CSV (2), Saldo awal periode (3), dan bukti Sesuai FEFO (4)](gambar/anotasi/b6_06_kartu_stok.png)
*Gambar 57: Kartu Stok Obat: Unduh PDF (1), Unduh CSV (2), Saldo awal periode (3), dan bukti Sesuai FEFO (4)*


4. Untuk melihat tingkat kedisiplinan FEFO seluruh apotek, buka **Lainnya** → **Kepatuhan FEFO**.
   - *Hasil:* Persentase kepatuhan FEFO dan daftar batch yang perlu dicek opname tampil lengkap.

![Gambar 58 — HASIL: Laporan Kepatuhan FEFO menampilkan persentase kepatuhan dan batch yang perlu cek opname](gambar/anotasi/b6_06b_kepatuhan_fefo.png)
*Gambar 58: HASIL: Laporan Kepatuhan FEFO menampilkan persentase kepatuhan dan batch yang perlu cek opname*


**Selesai jika:** Saldo akhir Kartu Stok cocok dengan stok sistem dan dokumen PDF/CSV berhasil diunduh.  
**Jika ada masalah:** Jika kop PDF belum mencantumkan nama APJ/SIPA, lengkapi dulu di [Tugas 6.2](#tugas-62-mengatur-status-pkp-npwp-apj-sipa-dan-tarif-pajak-dinamis).

### Tugas 6.6 — Mencadangkan Data, Menghapus Data Contoh, dan Menghubungkan ke Server

**Tujuan:** Mengamankan salinan data, membersihkan data latihan sebelum dipakai sungguhan, atau menghubungkan HP ke server apotek.

1. **Cadangkan / Pulihkan / Hapus Data Contoh:** Di bagian paling bawah layar **Pengaturan**, Anda dapat membuat salinan cadangan data untuk dipindahkan ke HP lain, membuat ulang data demo, atau menghapus seluruh data contoh (ketik `HAPUS` saat diminta konfirmasi) sebelum mulai mencatat transaksi apotek sungguhan.
2. **Menghubungkan ke Server Apotek:** Jika apotek memakai beberapa HP bersama-sama, pada layar awal pilih **Hubungkan ke Server**, lalu masukkan alamat server yang diberikan oleh tim IT apotek dan lakukan tes koneksi sebelum masuk akun.

![Gambar 59 — Pilih Hubungkan ke Server pada layar awal jika apotek memakai beberapa HP secara bersama](gambar/anotasi/b6_09_hubungkan_server.png)
*Gambar 59: Pilih Hubungkan ke Server pada layar awal jika apotek memakai beberapa HP secara bersama*


**Selesai jika:** Salinan cadangan tersimpan aman atau tes koneksi ke server apotek berhasil.  
**Jika ada masalah:** Jika tes koneksi server gagal, pastikan HP tersambung ke Wi-Fi apotek yang sama dengan komputer server.

[↑ Kembali ke Daftar Isi](#daftar-isi)

---

## Bab 7 — Jika Ada Masalah (Tanya Jawab Singkat)

Berikut contoh pesan kesalahan nyata yang mungkin muncul di layar beserta cara cepat mengatasinya:

### Masalah 7.1 — Username atau Kata Sandi Salah

Jika muncul kotak merah peringatan kesalahan masuk seperti gambar di bawah, **ketuk** **Tampilkan** di kolom kata sandi untuk memastikan huruf besar/kecil tidak keliru dan tidak ada spasi tambahan di akhir, lalu **ketuk** **Masuk** kembali.

![Gambar 60 — Contoh pesan galat saat username atau kata sandi keliru pada layar Masuk](gambar/anotasi/b7_01_galat_sandi_salah.png)
*Gambar 60: Contoh pesan galat saat username atau kata sandi keliru pada layar Masuk*


### Masalah 7.2 — Gagal Memuat Data atau Koneksi Terputus

Jika layar menampilkan pesan kegagalan memuat data seperti gambar di bawah, periksa sambungan Wi-Fi/internet HP Anda lalu **ketuk** tombol **Coba Lagi**.

![Gambar 61 — Contoh layar gagal memuat data beserta tombol Coba Lagi](gambar/anotasi/b7_02_galat_coba_lagi.png)
*Gambar 61: Contoh layar gagal memuat data beserta tombol Coba Lagi*


### Ringkasan Cepat Masalah Lainnya

| Masalah yang Muncul | Penyebab Paling Sering | Cara Mengatasi |
|---|---|---|
| Dialog **Obat keras wajib verifikasi Apoteker** ([Gambar 23](#gambar-23)) | Ada obat berlogo K merah di keranjang tanpa resep terverifikasi | Ketuk **Terima Resep dari Pelanggan** untuk memfoto resep dan kirim ke Apoteker, atau **Pilih Resep Terverifikasi** jika sudah disetujui Apoteker. |
| Peringatan **Stok tidak cukup** | Jumlah yang diminta melebihi stok layak jual (belum kedaluwarsa) | Kurangi jumlah di keranjang atau cek tab **Near-expired** / **Opname**. |
| Dialog **Stok batch berubah** | Kasir lain baru saja mengambil batch yang sama di waktu bersamaan | Baca instruksi batch terbaru yang muncul lalu ketuk **Konfirmasi & Lanjutkan**. |
| Peringatan **Bukan batch FEFO** saat pindai | Kemasan yang dipindai bukan batch kedaluwarsa terdekat | Pilih **Ambil yang benar** sesuai rak, atau pilih **Gunakan batch ini** dan tulis alasan jelas. |
| Pesan **QRIS apotek belum diatur** | Pemilik belum mengunggah foto QRIS | Minta Pemilik membuka **Pengaturan** → unggah QRIS → **Simpan Semua Pengaturan** ([Tugas 6.3](#tugas-63-mengunggah-qris-dan-mengisi-rekening-bank)). |
| Tombol simpan **Jurnal Manual** nonaktif | Total Debit belum sama dengan total Kredit | Periksa kembali nominal baris Debit dan Kredit sampai selisihnya `Rp0`. |
| Perubahan tarif pajak ditolak | Periode bulan yang dipilih pembukuannya sudah ditutup | Pilih tanggal mulai berlaku pada periode bulan yang masih terbuka. |

[↑ Kembali ke Daftar Isi](#daftar-isi)

---

## Lampiran A — Daftar Istilah Penting

| Istilah | Arti Sederhana untuk Sehari-hari |
|---|---|
| **FEFO** (*First Expired, First Out*) | Aturan mengeluarkan obat yang tanggal kedaluwarsanya paling dekat terlebih dahulu. |
| **Batch** | Kode kelompok produksi obat yang tercetak di kemasan atau strip obat. |
| **ED** (*Expired Date*) | Tanggal kedaluwarsa; batas waktu terakhir obat aman digunakan pasien. |
| **Near-expired** | Obat yang sudah mendekati tanggal kedaluwarsa (bawaan kurang dari 90 hari lagi). |
| **Defekta** | Daftar obat yang stoknya menipis atau habis dan perlu segera dipesan ke PBF. |
| **Surat Pesanan (SP)** | Dokumen resmi pemesanan obat dari apotek kepada pemasok (PBF). |
| **Stok Opname** | Kegiatan menghitung jumlah fisik obat di rak lalu mencocokkannya dengan catatan aplikasi. |
| **Pengajuan Pengurangan** | Laporan Staf Gudang atas obat rusak, kedaluwarsa, hilang, retur PBF, atau selisih opname untuk disahkan Apoteker. |
| **PBF** (*Pedagang Besar Farmasi*) | Perusahaan pemasok resmi tempat apotek membeli stok obat. |
| **Kartu Stok** | Catatan riwayat keluar-masuk satu jenis obat dari waktu ke waktu beserta sisa stoknya. |
| **QRIS** | Kode kotak yang dipindai pelanggan memakai dompet digital atau m-banking untuk membayar. |
| **PKP** | Pengusaha Kena Pajak; apotek yang memungut PPN dan mencantumkan NPWP pada struk. |
| **PPN** | Pajak Pertambahan Nilai (tarif acuan 12% dengan DPP 11/12 sesuai PMK 131/2024). |
| **PPh Final UMKM** | Pajak penghasilan usaha kecil sebesar 0,5% dari omzet bulanan (tidak dibebankan ke struk pembeli). |
| **SIPA** | Surat Izin Praktik Apoteker milik Apoteker Penanggung Jawab (APJ). |

## Lampiran B — Daftar Akun Demo

Akun berikut tersedia otomatis saat Anda mengetuk **Coba Demo** di layar awal:

| Peran | Username | Kata Sandi | Kegunaan Latihan |
|---|---|---|---|
| **Kasir** | `kasir1` | `Demo12345` | Melayani obat bebas & keras, FEFO, Tahan transaksi, Tunai/QRIS/Debit/Transfer, struk |
| **Apoteker (APA)** | `apoteker1` | `Demo12345` | Pengesahan pengurangan stok, Cek AI verifikasi resep, Near-expired, Kartu Stok |
| **Staf Gudang** | `gudang1` | `Demo12345` | Penerimaan PBF, Opname, Pengajuan pengurangan stok, Tab FEFO, Defekta, Surat Pesanan |
| **Pemilik (Owner)** | `pemilik1` | `Demo12345` | Beranda, Laporan, Keuangan, Pajak, AI Insight, Pengguna, Jejak Audit, Pengaturan |

## Lampiran C — Arti Logo Golongan Obat

| Tampilan Logo | Golongan Obat | Aturan Penjualan di Kasir |
|---|---|---|
| Lingkaran **Hijau** bergaris tepi hitam | **Obat Bebas** | Boleh dijual langsung tanpa resep dokter. |
| Lingkaran **Biru** bergaris tepi hitam | **Obat Bebas Terbatas** | Boleh dijual tanpa resep dengan perhatian aturan pakai pada kemasan. |
| Lingkaran **Merah** dengan huruf **K** hitam | **Obat Keras** | **Wajib resep dokter.** Wajib verifikasi Apoteker terlebih dahulu (Kasir memfoto resep untuk dikirim ke Apoteker, lalu menebus resep yang sudah diverifikasi). |

## Lampiran D — Arti Warna Peringatan di Aplikasi

| Warna | Arti di Layar PharmaPOS | Tindakan Petugas |
|---|---|---|
| **Hijau** | Aman / Berhasil / Sesuai FEFO / Seimbang | Lanjutkan pekerjaan seperti biasa. |
| **Kuning / Oranye** | Peringatan (stok menipis, near-expired, atau ditahan) | Jadwalkan pemesanan, prioritaskan rak depan, atau tindak lanjuti. |
| **Merah** | Bahaya / Wajib perhatian (obat keras, interaksi tinggi, kedaluwarsa dekat, galat) | Hentikan sejenak, periksa resep/interaksi, atau lapor Apoteker/Pemilik. |
| **Biru** | Informasi / Catatan tambahan | Baca sebagai panduan pendukung. |

## Lampiran E — Kartu Ringkas 1 Halaman per Peran

Tersedia 4 lembar **Kartu Ringkas** ukuran A4 (1 halaman per peran) siap cetak dan tempel di area kerja:

1. **Kasir:** `docs/manual/kartu-ringkas/kartu-ringkas-kasir.pdf`
2. **Apoteker (APA):** `docs/manual/kartu-ringkas/kartu-ringkas-apoteker.pdf`
3. **Staf Gudang:** `docs/manual/kartu-ringkas/kartu-ringkas-gudang.pdf`
4. **Pemilik Apotek (Owner):** `docs/manual/kartu-ringkas/kartu-ringkas-owner.pdf`

[↑ Kembali ke Daftar Isi](#daftar-isi)

---

## Lampiran F — Potongan Source Code

Lampiran ini menampilkan potongan kode inti logika bisnis PharmaPOS yang diambil otomatis dari repositori pada commit `6a66923e` (tanpa menyertakan kode login, autentikasi, kata sandi, token, maupun berkas rahasia).

### F.1 Alokasi Stok FEFO

Fungsi ini memilih batch obat yang belum kedaluwarsa secara otomatis, mengurutkannya dari tanggal kedaluwarsa (ED) terdekat, lalu membagi jumlah pengambilan ke beberapa batch jika stok batch pertama tidak cukup. Hasilnya tampil sebagai kotak instruksi hijau 'Ambil: ...' di keranjang Kasir (lihat [Tugas 2.6](#tugas-26-membaca-instruksi-2-batch-fefo-wajib-pindai-batch-dan-riwayat-transaksi)).

**Lokasi berkas:** `mobile/lib/data/logika/fefo_logika.dart`, baris 59–117 (commit `6a66923e`).

```dart
  59 | HasilAlokasiFefo alokasiStokFefo({
  60 |   required List<BatchStokFefo> semuaBatchBarang,
  61 |   required int jumlahDiminta,
  62 |   required String hariIniIso,
  63 | }) {
  64 |   final berstok = semuaBatchBarang.where((b) => b.stok > 0).toList();
  65 |   final layak = berstok
  66 |       .where((b) => b.tanggalKedaluwarsa.compareTo(hariIniIso) > 0)
  67 |       .toList()
  68 |     ..sort((a, b) {
  69 |       final cmp = a.tanggalKedaluwarsa.compareTo(b.tanggalKedaluwarsa);
  70 |       return cmp != 0 ? cmp : a.id.compareTo(b.id);
  71 |     });
  72 | 
  73 |   final stokLayak = layak.fold<int>(0, (s, b) => s + b.stok);
  74 |   if (berstok.isNotEmpty && layak.isEmpty) {
  75 |     return const HasilAlokasiFefo(
  76 |       status: 'semua_batch_kedaluwarsa',
  77 |       stokTersedia: 0,
  78 |       pengambilan: [],
  79 |       totalHpp: 0,
  80 |     );
  81 |   }
  82 |   if (stokLayak < jumlahDiminta) {
  83 |     return HasilAlokasiFefo(
  84 |       status: 'stok_tidak_cukup',
  85 |       stokTersedia: stokLayak,
  86 |       pengambilan: const [],
  87 |       totalHpp: 0,
  88 |     );
  89 |   }
  90 | 
  91 |   int sisa = jumlahDiminta;
  92 |   int totalHpp = 0;
  93 |   final pengambilan = <PengambilanBatchFefo>[];
  94 | 
  95 |   for (final b in layak) {
  96 |     if (sisa <= 0) break;
  97 |     final ambil = sisa <= b.stok ? sisa : b.stok;
  98 |     pengambilan.add(
  99 |       PengambilanBatchFefo(
 100 |         batchId: b.id,
 101 |         nomorBatch: b.nomorBatch,
 102 |         tanggalKedaluwarsa: b.tanggalKedaluwarsa,
 103 |         jumlah: ambil,
 104 |         hargaBeli: b.hargaBeli,
 105 |       ),
 106 |     );
 107 |     totalHpp += ambil * b.hargaBeli;
 108 |     sisa -= ambil;
 109 |   }
 110 | 
 111 |   return HasilAlokasiFefo(
 112 |     status: 'ok',
 113 |     stokTersedia: stokLayak,
 114 |     pengambilan: pengambilan,
 115 |     totalHpp: totalHpp,
 116 |   );
 117 | }
```

### F.2 Penyusunan Baris Kartu Stok

Fungsi ini menghitung saldo awal periode, menyusun setiap mutasi masuk dan keluar secara kronologis, menghitung sisa stok berjalan, dan menandai kepatuhan FEFO. Hasilnya tampil di layar Kartu Stok dan dokumen PDF/CSV (lihat [Tugas 6.5](#tugas-65-membuka-dan-membaca-kartu-stok-obat-serta-laporan-kepatuhan-fefo)).

**Lokasi berkas:** `mobile/lib/data/logika/kartu_stok_logika.dart`, baris 277–351 (commit `6a66923e`).

```dart
 277 | HasilKartuStok bangunKartuStok({
 278 |   required List<BarisMutasiKartuInput> semuaMutasi,
 279 |   String? dari,
 280 |   String? sampai,
 281 |   String? jenisFilter,
 282 |   required int stokSistemSaatIni,
 283 |   required bool integritasCocok,
 284 | }) {
 285 |   final urut = List<BarisMutasiKartuInput>.from(semuaMutasi)
 286 |     ..sort((a, b) {
 287 |       final cmp = a.waktu.compareTo(b.waktu);
 288 |       if (cmp != 0) return cmp;
 289 |       return a.id.compareTo(b.id);
 290 |     });
 291 | 
 292 |   int saldoAwal = 0;
 293 |   final dalamPeriode = <BarisMutasiKartuInput>[];
 294 | 
 295 |   for (final m in urut) {
 296 |     final tgl = _ambilTanggalIso(m.waktu);
 297 |     if (dari != null && dari.isNotEmpty && tgl.compareTo(dari) < 0) {
 298 |       saldoAwal += m.jumlah;
 299 |       continue;
 300 |     }
 301 |     if (sampai != null && sampai.isNotEmpty && tgl.compareTo(sampai) > 0) {
 302 |       continue;
 303 |     }
 304 |     dalamPeriode.add(m);
 305 |   }
 306 | 
 307 |   int sisaBerjalan = saldoAwal;
 308 |   final baris = <BarisKartuStok>[];
 309 | 
 310 |   for (final m in dalamPeriode) {
 311 |     sisaBerjalan += m.jumlah;
 312 |     if (jenisFilter != null && jenisFilter.isNotEmpty && m.jenis != jenisFilter) {
 313 |       continue;
 314 |     }
 315 |     final tgl = _ambilTanggalIso(m.waktu);
 316 |     baris.add(BarisKartuStok(
 317 |       id: m.id,
 318 |       tanggal: tgl,
 319 |       waktu: m.waktu,
 320 |       jenis: m.jenis,
 321 |       labelJenis: labelJenisMutasi(m.jenis),
 322 |       nomorDokumen: (m.nomorDokumen != null && m.nomorDokumen!.trim().isNotEmpty)
 323 |           ? m.nomorDokumen!.trim()
 324 |           : '-',
 325 |       keterangan: (m.keterangan != null && m.keterangan!.trim().isNotEmpty)
 326 |           ? m.keterangan!.trim()
 327 |           : labelJenisMutasi(m.jenis),
 328 |       batchId: m.batchId,
 329 |       nomorBatch: m.nomorBatch,
 330 |       tanggalKedaluwarsa: m.tanggalKedaluwarsa,
 331 |       masuk: m.jumlah > 0 ? m.jumlah : 0,
 332 |       keluar: m.jumlah < 0 ? -m.jumlah : 0,
 333 |       sisa: sisaBerjalan,
 334 |       pengguna: (m.pengguna != null && m.pengguna!.trim().isNotEmpty)
 335 |           ? m.pengguna!.trim()
 336 |           : 'Sistem',
 337 |       sumberTipe: m.sumberTipe,
 338 |       sumberId: m.sumberId,
 339 |       sesuaiFefo: !m.bukanFefo,
 340 |       alasanBukanFefo: m.alasanBukanFefo,
 341 |     ));
 342 |   }
 343 | 
 344 |   return HasilKartuStok(
 345 |     saldoAwalPeriode: saldoAwal,
 346 |     baris: baris,
 347 |     saldoAkhirPeriode: sisaBerjalan,
 348 |     stokSistemSaatIni: stokSistemSaatIni,
 349 |     statusIntegritas: integritasCocok ? 'cocok' : 'tidak_cocok',
 350 |   );
 351 | }
```

### F.3 Struktur Buku Besar Mutasi Stok (SQL)

Aturan tabel penyimpanan ini membatasi jenis mutasi hanya pada 8 jenis resmi, menyimpan nomor dokumen, sisa stok setelah transaksi, serta penanda penyimpangan FEFO agar jejak stok selalu dapat diaudit (lihat [Tugas 6.5](#tugas-65-membuka-dan-membaca-kartu-stok-obat-serta-laporan-kepatuhan-fefo)).

**Lokasi berkas:** `backend/migrations/0016_mutasi_stok_kartu_stok.sql`, baris 19–55 (commit `6a66923e`).

```sql
  19 | ALTER TABLE mutasi_stok
  20 |   ADD CONSTRAINT mutasi_stok_jenis_check
  21 |   CHECK (jenis IN (
  22 |     'saldo_awal',
  23 |     'penerimaan',
  24 |     'penjualan',
  25 |     'opname_kurang',
  26 |     'opname_lebih',
  27 |     'pengurangan',
  28 |     'retur_pbf',
  29 |     'migrasi_saldo'
  30 |   ));
  31 | 
  32 | -- 2. Tambah kolom kelengkapan Kartu Stok & bukti FEFO pada mutasi_stok
  33 | ALTER TABLE mutasi_stok
  34 |   ADD COLUMN IF NOT EXISTS nomor_dokumen text,
  35 |   ADD COLUMN IF NOT EXISTS keterangan text,
  36 |   ADD COLUMN IF NOT EXISTS pengguna_id bigint REFERENCES pengguna(id),
  37 |   ADD COLUMN IF NOT EXISTS sisa_batch_setelah integer CHECK (sisa_batch_setelah IS NULL OR sisa_batch_setelah >= 0),
  38 |   ADD COLUMN IF NOT EXISTS bukan_fefo boolean NOT NULL DEFAULT false,
  39 |   ADD COLUMN IF NOT EXISTS alasan_bukan_fefo text;
  40 | 
  41 | CREATE INDEX IF NOT EXISTS idx_mutasi_stok_barang_waktu
  42 |   ON mutasi_stok (apotek_id, barang_id, waktu, id);
  43 | CREATE INDEX IF NOT EXISTS idx_mutasi_stok_batch_waktu
  44 |   ON mutasi_stok (apotek_id, batch_id, waktu, id);
  45 | 
  46 | -- 3. Tambah kolom pendukung FEFO pada pengaturan_apotek, batch_barang, pengambilan_batch
  47 | ALTER TABLE pengaturan_apotek
  48 |   ADD COLUMN IF NOT EXISTS wajib_pindai_batch boolean NOT NULL DEFAULT false;
  49 | 
  50 | ALTER TABLE batch_barang
  51 |   ADD COLUMN IF NOT EXISTS perlu_cek_opname boolean NOT NULL DEFAULT false;
  52 | 
  53 | ALTER TABLE pengambilan_batch
  54 |   ADD COLUMN IF NOT EXISTS bukan_fefo boolean NOT NULL DEFAULT false,
  55 |   ADD COLUMN IF NOT EXISTS alasan_bukan_fefo text;
```

### F.4 Validasi Obat Keras Wajib Resep & Deteksi Stok Batch Berubah

Potongan ini menolak transaksi obat golongan khusus jika belum memakai resep terverifikasi Apoteker (RESEP_BELUM_DIVERIFIKASI), sekaligus memeriksa apakah stok batch berubah di tengah transaksi (ALOKASI_BERUBAH) agar kasir tidak mengambil batch yang salah (lihat [Tugas 2.5](#tugas-25-menerima-resep-kertas-menebus-obat-keras-wajib-verifikasi-apoteker) dan [Bab 7](#bab-7-jika-ada-masalah-tanya-jawab-singkat)).

**Lokasi berkas:** `backend/src/modul/penjualan/layanan.ts`, baris 616–658 (commit `6a66923e`).

```typescript
 616 |           subtotal: item.jumlah * hargaSatuan,
 617 |           pengambilan,
 618 |         });
 619 |       }
 620 | 
 621 |       if (barisDitolak.length > 0) {
 622 |         throw new GalatAplikasi('BARIS_DITOLAK', { baris: barisDitolak });
 623 |       }
 624 | 
 625 |       let resepTerverifikasiData: {
 626 |         id: number;
 627 |         nomor_resep: string;
 628 |         tanggal_resep: string;
 629 |         nama_dokter: string;
 630 |         nama_pasien: string;
 631 |         catatan_klinis: string | null;
 632 |       } | null = null;
 633 | 
 634 |       if (butuhResep || input.resep_terverifikasi_id) {
 635 |         if (!input.resep_terverifikasi_id) {
 636 |           throw new GalatAplikasi('RESEP_BELUM_DIVERIFIKASI');
 637 |         }
 638 |         const rRes = await client.query<{
 639 |           id: string;
 640 |           nomor_resep: string;
 641 |           tanggal_resep: Date | string | null;
 642 |           nama_dokter: string | null;
 643 |           nama_pasien: string;
 644 |           daftar_obat: Array<{ barang_id?: number | null; nama?: string; jumlah?: string | number }>;
 645 |           catatan_klinis: string | null;
 646 |           status: string;
 647 |           penjualan_id: string | null;
 648 |         }>(
 649 |           `SELECT id, nomor_resep, tanggal_resep, nama_dokter, nama_pasien,
 650 |                   daftar_obat, catatan_klinis, status, penjualan_id
 651 |            FROM resep_terverifikasi
 652 |            WHERE id = $1
 653 |            FOR UPDATE`,
 654 |           [input.resep_terverifikasi_id],
 655 |         );
 656 |         const rRow = rRes.rows[0];
 657 |         if (!rRow || rRow.status !== 'siap_ditebus' || rRow.penjualan_id !== null) {
 658 |           throw new GalatAplikasi('RESEP_BELUM_DIVERIFIKASI');
```

### F.5 Perhitungan PPN (12% x DPP 11/12)

Fungsi ini memisahkan harga jual dasar, DPP Nilai Lain (11/12), dan nilai PPN 12% untuk apotek berstatus PKP (baik harga sudah termasuk PPN maupun belum). Hasilnya tampil di rincian keranjang Kasir, struk, dan Laporan Pajak Bulanan (lihat [Tugas 5.4](#tugas-54-laporan-pajak-bulanan-kompensasi-ppn-dan-pph-final-umkm)).

**Lokasi berkas:** `mobile/lib/data/logika/pajak_logika.dart`, baris 73–143 (commit `6a66923e`).

```dart
  73 | RincianPpn hitungPpn({
  74 |   required int nominal,
  75 |   required bool statusPkp,
  76 |   bool hargaTermasukPpn = true,
  77 |   num tarifPpnPersen = tarifPpnAcuanBawaan,
  78 |   int dppPembilang = dppPembilangAcuanBawaan,
  79 |   int dppPenyebut = dppPenyebutAcuanBawaan,
  80 | }) {
  81 |   final tarif = tarifPpnPersen.toDouble();
  82 |   if (nominal <= 0) {
  83 |     return RincianPpn(
  84 |       statusPkp: statusPkp,
  85 |       hargaTermasukPpn: hargaTermasukPpn,
  86 |       subtotalHargaJual: 0,
  87 |       dppNilaiLain: 0,
  88 |       ppn: 0,
  89 |       totalDibayar: 0,
  90 |       tarifPpnPersen: tarif,
  91 |       dppPembilang: dppPembilang,
  92 |       dppPenyebut: dppPenyebut,
  93 |     );
  94 |   }
  95 | 
  96 |   if (!statusPkp) {
  97 |     return RincianPpn(
  98 |       statusPkp: false,
  99 |       hargaTermasukPpn: hargaTermasukPpn,
 100 |       subtotalHargaJual: nominal,
 101 |       dppNilaiLain: 0,
 102 |       ppn: 0,
 103 |       totalDibayar: nominal,
 104 |       tarifPpnPersen: tarif,
 105 |       dppPembilang: dppPembilang,
 106 |       dppPenyebut: dppPenyebut,
 107 |     );
 108 |   }
 109 | 
 110 |   final penyebut = dppPenyebut <= 0 ? 1 : dppPenyebut;
 111 |   final tarifEfektif = (tarif / 100.0) * (dppPembilang / penyebut);
 112 | 
 113 |   if (hargaTermasukPpn) {
 114 |     final hargaJual = (nominal / (1.0 + tarifEfektif)).round();
 115 |     final dppNilaiLain = (hargaJual * dppPembilang / penyebut).round();
 116 |     final ppn = nominal - hargaJual;
 117 |     return RincianPpn(
 118 |       statusPkp: true,
 119 |       hargaTermasukPpn: true,
 120 |       subtotalHargaJual: hargaJual,
 121 |       dppNilaiLain: dppNilaiLain,
 122 |       ppn: ppn,
 123 |       totalDibayar: nominal,
 124 |       tarifPpnPersen: tarif,
 125 |       dppPembilang: dppPembilang,
 126 |       dppPenyebut: penyebut,
 127 |     );
 128 |   } else {
 129 |     final dppNilaiLain = (nominal * dppPembilang / penyebut).round();
 130 |     final ppn = (nominal * tarifEfektif).round();
 131 |     return RincianPpn(
 132 |       statusPkp: true,
 133 |       hargaTermasukPpn: false,
 134 |       subtotalHargaJual: nominal,
 135 |       dppNilaiLain: dppNilaiLain,
 136 |       ppn: ppn,
 137 |       totalDibayar: nominal + ppn,
 138 |       tarifPpnPersen: tarif,
 139 |       dppPembilang: dppPembilang,
 140 |       dppPenyebut: penyebut,
 141 |     );
 142 |   }
 143 | }
```

### F.6 Perhitungan PPh Final UMKM 0,5%

Fungsi ini menghitung estimasi PPh Final UMKM 0,5% bulanan, memantau batas omzet UMKM tahunan, serta memperhitungkan batas bebas pajak bagi usaha Orang Pribadi. Hasilnya tampil di Laporan Pajak Bulanan (lihat [Tugas 5.4](#tugas-54-laporan-pajak-bulanan-kompensasi-ppn-dan-pph-final-umkm)).

**Lokasi berkas:** `mobile/lib/data/logika/pajak_logika.dart`, baris 188–242 (commit `6a66923e`).

```dart
 188 | RincianPphFinal hitungPphFinalBulanan({
 189 |   required bool aktif,
 190 |   required String bentukUsaha,
 191 |   required int omzetBulanIni,
 192 |   int omzetKumulatifSebelumBulanIni = 0,
 193 |   double tarifPersen = tarifPphAcuanBawaan,
 194 |   int batasBebasTahunanOp = batasBebasOpAcuanBawaan,
 195 |   int batasOmzetUmkm = batasOmzetUmkmAcuanBawaan,
 196 | }) {
 197 |   final batasOp = batasBebasTahunanOp < 0 ? 0 : batasBebasTahunanOp;
 198 |   final batasUmkm = batasOmzetUmkm <= 0 ? batasOmzetUmkmAcuanBawaan : batasOmzetUmkm;
 199 |   final kumulatif = omzetKumulatifSebelumBulanIni + omzetBulanIni;
 200 |   final isOp = bentukUsaha == 'orang_pribadi';
 201 |   final persenUmkm = double.parse(((kumulatif / batasUmkm) * 100.0).toStringAsFixed(1));
 202 |   final peringatan = kumulatif >= batasUmkm
 203 |       ? 'melewati_100'
 204 |       : (kumulatif >= (batasUmkm * 0.8) ? 'mendekati_80' : 'aman');
 205 | 
 206 |   if (!aktif || omzetBulanIni <= 0) {
 207 |     return RincianPphFinal(
 208 |       aktif: aktif,
 209 |       bentukUsaha: bentukUsaha,
 210 |       omzetBulanIni: omzetBulanIni,
 211 |       omzetKumulatifTahunBerjalan: kumulatif,
 212 |       batasBebasTahunan: isOp ? batasOp : 0,
 213 |       batasOmzetUmkm: batasUmkm,
 214 |       persenBatasUmkm: persenUmkm,
 215 |       peringatanBatasUmkm: peringatan,
 216 |       dasarPengenaan: 0,
 217 |       tarifPersen: tarifPersen,
 218 |       pphTerutang: 0,
 219 |     );
 220 |   }
 221 | 
 222 |   int dasarPengenaan = omzetBulanIni;
 223 |   if (isOp && batasOp > 0) {
 224 |     final sisaBebas = (batasOp - omzetKumulatifSebelumBulanIni).clamp(0, batasOp);
 225 |     dasarPengenaan = (omzetBulanIni - sisaBebas).clamp(0, omzetBulanIni);
 226 |   }
 227 | 
 228 |   final pphTerutang = (dasarPengenaan * (tarifPersen / 100.0)).round();
 229 |   return RincianPphFinal(
 230 |     aktif: true,
 231 |     bentukUsaha: bentukUsaha,
 232 |     omzetBulanIni: omzetBulanIni,
 233 |     omzetKumulatifTahunBerjalan: kumulatif,
 234 |     batasBebasTahunan: isOp ? batasOp : 0,
 235 |     batasOmzetUmkm: batasUmkm,
 236 |     persenBatasUmkm: persenUmkm,
 237 |     peringatanBatasUmkm: peringatan,
 238 |     dasarPengenaan: dasarPengenaan,
 239 |     tarifPersen: tarifPersen,
 240 |     pphTerutang: pphTerutang,
 241 |   );
 242 | }
```

### F.7 Pencocokan Interaksi Obat (Cek AI)

Fungsi ini mencocokkan daftar obat dalam satu resep terhadap aturan interaksi obat, lalu mengelompokkan tingkat risikonya (Tinggi, Sedang, Rendah, atau Aman). Hasilnya tampil di tab Cek AI milik Apoteker (lihat [Tugas 3.1](#tugas-31-mengkaji-resep-masuk-cek-interaksi-ai-verifikasi-atau-tolak)).

**Lokasi berkas:** `mobile/lib/data/logika/interaksi_logika.dart`, baris 52–87 (commit `6a66923e`).

```dart
  52 | Map<String, dynamic> evaluasiInteraksiObat({
  53 |   required List<String> daftarObat,
  54 |   required List<AturanInteraksiObat> aturan,
  55 | }) {
  56 |   final peringatan = <Map<String, dynamic>>[];
  57 | 
  58 |   for (final a in aturan) {
  59 |     final cocokA = daftarObat.where((o) => _cocokKata(o, a.obatA)).toList();
  60 |     final cocokB = daftarObat.where((o) => _cocokKata(o, a.obatB)).toList();
  61 |     if (cocokA.isNotEmpty && cocokB.isNotEmpty) {
  62 |       peringatan.add({
  63 |         'judul': a.judul,
  64 |         'tingkat': a.tingkat,
  65 |         'obat_terlibat': [...cocokA, ...cocokB],
  66 |         'mekanisme': a.mekanisme,
  67 |         'saran': a.saran,
  68 |       });
  69 |     }
  70 |   }
  71 | 
  72 |   final statusKeamanan = peringatan.any((p) => p['tingkat'] == 'tinggi')
  73 |       ? 'tinggi'
  74 |       : peringatan.any((p) => p['tingkat'] == 'sedang')
  75 |           ? 'sedang'
  76 |           : peringatan.isNotEmpty
  77 |               ? 'rendah'
  78 |               : 'aman';
  79 | 
  80 |   return {
  81 |     'status_keamanan': statusKeamanan,
  82 |     'jumlah_interaksi': peringatan.length,
  83 |     'peringatan': peringatan,
  84 |     'disclaimer':
  85 |         'Hasil analisis ini adalah alat bantu pendukung keputusan klinis. Keputusan akhir tetap menjadi tanggung jawab Apoteker Penanggung Jawab.',
  86 |   };
  87 | }
```

### F.8 Perhitungan Laba Rugi & Neraca Saldo Kumulatif

Kedua fungsi ini menyusun laporan Laba Rugi (Pendapatan, HPP, Laba Kotor, Beban, Laba Bersih) serta Neraca Saldo kumulatif beserta status seimbang (Debit = Kredit). Hasilnya tampil di tab Keuangan milik Pemilik (lihat [Tugas 5.3](#tugas-53-membaca-laba-rugi-dan-neraca-saldo)).

**Lokasi berkas:** `mobile/lib/data/logika/akuntansi_logika.dart`, baris 139–258 (commit `6a66923e`).

```dart
 139 | }
 140 | 
 141 | /// Hitung Laba Rugi dari agregat saldo per kode akun (identik dengan backend).
 142 | RingkasanLabaRugi hitungLabaRugiDariSaldo(
 143 |   Map<String, ({int debit, int kredit})> saldoPerAkun,
 144 | ) {
 145 |   int pendapatan = 0;
 146 |   int hpp = 0;
 147 |   int beban = 0;
 148 | 
 149 |   for (final e in saldoPerAkun.entries) {
 150 |     final kode = e.key;
 151 |     final d = e.value.debit;
 152 |     final k = e.value.kredit;
 153 |     if (kode.startsWith('4')) {
 154 |       pendapatan += (k - d);
 155 |     } else if (kode == '5110') {
 156 |       hpp += (d - k);
 157 |     } else if (kode.startsWith('5')) {
 158 |       beban += (d - k);
 159 |     }
 160 |   }
 161 | 
 162 |   final labaKotor = pendapatan - hpp;
 163 |   final labaBersih = labaKotor - beban;
 164 |   return RingkasanLabaRugi(
 165 |     pendapatan: pendapatan,
 166 |     hpp: hpp,
 167 |     labaKotor: labaKotor,
 168 |     bebanOperasional: beban,
 169 |     labaBersih: labaBersih,
 170 |   );
 171 | }
 172 | 
 173 | 
 174 | /// Menghasilkan tanggal akhir bulan 'YYYY-MM-DD' dari periode 'YYYY-MM'.
 175 | String akhirBulanDariPeriode(String periode) {
 176 |   final parts = periode.split('-');
 177 |   if (parts.length != 2) return '$periode-28';
 178 |   final tahun = int.tryParse(parts[0]) ?? DateTime.now().year;
 179 |   final bulan = int.tryParse(parts[1]) ?? DateTime.now().month;
 180 |   final akhir = DateTime(tahun, bulan + 1, 0);
 181 |   return '${akhir.year.toString().padLeft(4, '0')}-'
 182 |       '${akhir.month.toString().padLeft(2, '0')}-'
 183 |       '${akhir.day.toString().padLeft(2, '0')}';
 184 | }
 185 | 
 186 | class BarisNeracaSaldo {
 187 |   final String akunKode;
 188 |   final String akunNama;
 189 |   final int debit;
 190 |   final int kredit;
 191 |   final bool termasukSaldoAwal;
 192 | 
 193 |   const BarisNeracaSaldo({
 194 |     required this.akunKode,
 195 |     required this.akunNama,
 196 |     required this.debit,
 197 |     required this.kredit,
 198 |     this.termasukSaldoAwal = false,
 199 |   });
 200 | }
 201 | 
 202 | class HasilNeracaSaldo {
 203 |   final List<BarisNeracaSaldo> baris;
 204 |   final int totalDebit;
 205 |   final int totalKredit;
 206 |   final bool seimbang;
 207 | 
 208 |   const HasilNeracaSaldo({
 209 |     required this.baris,
 210 |     required this.totalDebit,
 211 |     required this.totalKredit,
 212 |     required this.seimbang,
 213 |   });
 214 | }
 215 | 
 216 | /// Menghitung Neraca Saldo kumulatif bersaldo bersih (identik dengan backend `neracaSaldoLayanan`):
 217 | /// - Menggunakan semua jurnal hingga akhir periode (`tanggal <= akhirBulan`),
 218 | /// - Mengecualikan jurnal penutup periode berjalan,
 219 | /// - Menghitung saldo bersih (`net = debit - kredit`),
 220 | /// - Tidak menampilkan akun bersaldo 0.
 221 | HasilNeracaSaldo hitungNeracaSaldoKumulatif({
 222 |   required List<({String kode, String nama})> daftarAkun,
 223 |   required Map<String, ({int debit, int kredit, bool adaSaldoAwal})> agregatKumulatif,
 224 | }) {
 225 |   final baris = <BarisNeracaSaldo>[];
 226 |   int totalDebit = 0;
 227 |   int totalKredit = 0;
 228 | 
 229 |   for (final a in daftarAkun) {
 230 |     final s = agregatKumulatif[a.kode];
 231 |     if (s == null) continue;
 232 |     final net = s.debit - s.kredit;
 233 |     if (net == 0) continue;
 234 |     if (net > 0) {
 235 |       baris.add(BarisNeracaSaldo(
 236 |         akunKode: a.kode,
 237 |         akunNama: a.nama,
 238 |         debit: net,
 239 |         kredit: 0,
 240 |         termasukSaldoAwal: s.adaSaldoAwal,
 241 |       ));
 242 |       totalDebit += net;
 243 |     } else {
 244 |       baris.add(BarisNeracaSaldo(
 245 |         akunKode: a.kode,
 246 |         akunNama: a.nama,
 247 |         debit: 0,
 248 |         kredit: -net,
 249 |         termasukSaldoAwal: s.adaSaldoAwal,
 250 |       ));
 251 |       totalKredit += -net;
 252 |     }
 253 |   }
 254 | 
 255 |   return HasilNeracaSaldo(
 256 |     baris: baris,
 257 |     totalDebit: totalDebit,
 258 |     totalKredit: totalKredit,
```

### F.9 Parser Barcode Kemasan Obat (GS1)

Fungsi ini membaca kode barcode GS1 DataMatrix atau GS1-128 pada kemasan obat untuk mengekstrak nomor batch (AI 10) dan tanggal kedaluwarsa (AI 17) secara otomatis saat kasir memindai kemasan (lihat [Tugas 2.6](#tugas-26-membaca-instruksi-2-batch-fefo-wajib-pindai-batch-dan-riwayat-transaksi)).

**Lokasi berkas:** `mobile/lib/data/logika/gs1_parser.dart`, baris 39–100 (commit `6a66923e`).

```dart
  39 | String? parseTanggalGs1(String yymmdd) {
  40 |   if (yymmdd.length != 6 || !RegExp(r'^\d{6}$').hasMatch(yymmdd)) {
  41 |     return null;
  42 |   }
  43 |   final yy = int.parse(yymmdd.substring(0, 2));
  44 |   final mm = int.parse(yymmdd.substring(2, 4));
  45 |   final dd = int.parse(yymmdd.substring(4, 6));
  46 |   if (mm < 1 || mm > 12) return null;
  47 | 
  48 |   final tahun = 2000 + yy;
  49 |   final maksHari = _hariDalamBulan(tahun, mm);
  50 |   final hari = dd == 0 ? maksHari : dd;
  51 |   if (hari < 1 || hari > maksHari) return null;
  52 | 
  53 |   return '${tahun.toString().padLeft(4, '0')}-${mm.toString().padLeft(2, '0')}-${hari.toString().padLeft(2, '0')}';
  54 | }
  55 | 
  56 | /// Mem-parse string barcode GS1 DataMatrix atau GS1-128.
  57 | /// Mendukung:
  58 | /// - Format tanda kurung human-readable: `(01)08991234567890(17)270300(10)AMX2410A`
  59 | /// - Format mentah scanner dengan awalan `]d2` / `]C1` / `]Q3` dan pemisah FNC1/GS (`\x1D`)
  60 | /// Mengembalikan `null` jika input tidak valid atau tidak mengandung AI GS1 yang dikenali.
  61 | HasilGs1? parseGs1Barcode(String mentah) {
  62 |   var s = mentah.trim();
  63 |   if (s.isEmpty) return null;
  64 | 
  65 |   // Hapus symbology identifier GS1 opsional (]d2, ]C1, ]e0, ]Q3)
  66 |   if (s.startsWith(']') && s.length >= 3) {
  67 |     s = s.substring(3);
  68 |   }
  69 |   // Hapus FNC1 di awal jika ada
  70 |   if (s.startsWith('\x1D')) {
  71 |     s = s.substring(1);
  72 |   }
  73 | 
  74 |   String? gtin;
  75 |   String? batch;
  76 |   String? ed;
  77 |   String? serial;
  78 | 
  79 |   // Mode 1: Format tanda kurung (01)...(17)...(10)...
  80 |   if (s.contains('(') && s.contains(')')) {
  81 |     final re = RegExp(r'\((\d{2,4})\)([^\(\x1D]+)');
  82 |     final matches = re.allMatches(s).toList();
  83 |     if (matches.isEmpty) return null;
  84 |     for (final m in matches) {
  85 |       final ai = m.group(1)!;
  86 |       final val = m.group(2)!.trim();
  87 |       if (ai == '01') {
  88 |         if (!RegExp(r'^\d{14}$').hasMatch(val)) return null;
  89 |         gtin = val;
  90 |       } else if (ai == '17') {
  91 |         final tgl = parseTanggalGs1(val);
  92 |         if (tgl == null) return null;
  93 |         ed = tgl;
  94 |       } else if (ai == '10') {
  95 |         if (val.isEmpty || val.length > 20) return null;
  96 |         batch = val.toUpperCase();
  97 |       } else if (ai == '21') {
  98 |         if (val.isEmpty || val.length > 20) return null;
  99 |         serial = val;
 100 |       }
```

### F.10 Pengesahan Pengurangan Stok oleh Apoteker

Potongan ini dijalankan saat Apoteker mengetuk Sahkan pada pengajuan pengurangan stok dari Gudang: mencatat jurnal kerugian/retur otomatis, memperbarui status pengajuan menjadi disahkan, dan mengirim notifikasi balik ke Staf Gudang (lihat [Tugas 3.2](#tugas-32-mengesahkan-menolak-atau-mengembalikan-pengurangan-stok-dari-gudang)).

**Lokasi berkas:** `backend/src/modul/pengajuan/layanan.ts`, baris 615–656 (commit `6a66923e`).

```typescript
 615 |       if (nilaiTotal > 0) {
 616 |         const petaAkun = await ambilPetaAkun(client);
 617 |         const akunDebitKode =
 618 |           pp.alasan === 'kedaluwarsa'
 619 |             ? '5130'
 620 |             : pp.alasan === 'retur_pbf'
 621 |               ? '2110'
 622 |               : '5120';
 623 |         await buatJurnalDiClient(client, {
 624 |           apotekId: pengguna.apotekId,
 625 |           tanggal: hariIni,
 626 |           jenis: 'pengurangan',
 627 |           keterangan: `Pengurangan ${pp.nomor} (${pp.alasan})`,
 628 |           sumberTipe: 'pengajuan',
 629 |           sumberId: id,
 630 |           dibuatOleh: pengguna.id,
 631 |           baris: [
 632 |             { akunId: petaAkun.get(akunDebitKode)!.id, debit: nilaiTotal, kredit: 0 },
 633 |             { akunId: petaAkun.get('1140')!.id, debit: 0, kredit: nilaiTotal },
 634 |           ],
 635 |         });
 636 |       }
 637 | 
 638 |       await client.query(
 639 |         `UPDATE pengajuan_pengurangan
 640 |          SET status = 'disahkan', diputuskan_oleh = $1, diputuskan_pada = $2, alasan_keputusan = $3
 641 |          WHERE id = $4`,
 642 |         [pengguna.id, waktuIso, input.alasan?.trim() ?? null, id],
 643 |       );
 644 | 
 645 |       await client.query(
 646 |         `INSERT INTO notifikasi
 647 |           (apotek_id, penerima_id, jenis, judul, isi, tautan_tipe, tautan_id, dibuat_pada)
 648 |          VALUES ($1, $2, 'pengajuan_diputuskan', 'Pengajuan pengurangan disahkan', $3, 'pengajuan', $4, $5)`,
 649 |         [
 650 |           pengguna.apotekId,
 651 |           pp.diajukan_oleh,
 652 |           `Pengajuan ${pp.nomor} telah disahkan.`,
 653 |           String(id),
 654 |           waktuIso,
 655 |         ],
 656 |       );
```

[↑ Kembali ke Daftar Isi](#daftar-isi)
