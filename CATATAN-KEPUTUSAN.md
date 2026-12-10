# Catatan Keputusan Implementasi — POSapotek (PharmaPOS)

## 2026-12-05 — Revisi 2: Pembatasan Laporan Operasional & Angka Keuangan Hanya untuk Owner (`pemilik`)
1. **Frontend (`mobile/lib/app/router.dart`)**:
   - Tab `Laporan` (`LayarLaporanOperasional`) dihapus dari navigasi peran `apa` (kini menjadi 4 tab: `Pengesahan`, `Cek AI`, `Near-expired`, `Lainnya`).
2. **Backend — Endpoint yang diubah pembatasan aksesnya**:
   - `GET /api/v1/laporan/omzet`: diubah dari `['apa', 'pemilik']` menjadi `['pemilik']`.
   - `GET /api/v1/laporan/margin-kategori`: diubah dari `['apa', 'pemilik']` menjadi `['pemilik']`.
   - `GET /api/v1/laporan/fast-slow`: diubah dari `['apa', 'pemilik']` menjadi `['pemilik']`.
   - `GET /api/v1/ai/insight`: diubah dari `['pemilik', 'apa']` menjadi `['pemilik']` (karena berisi omzet, laba, dan tren penjualan).
   - `POST /api/v1/ai/tanya`: peran `apa` kini diperlakukan seperti `staf_gudang` (`omzet_bulan_ini = null`, `laba_kotor_bulan_ini = null`, dan dijawab tidak memiliki akses ke angka keuangan).
   - `GET /api/v1/ringkasan`: field `omzet_hari_ini` tidak lagi dikirim untuk peran `apa` (hanya untuk `pemilik`, dan `kasir` untuk shift-nya sendiri).
3. **Endpoint yang tetap dibuka untuk `apa` (tugas klinis/kefarmasian/stok)**:
   - `GET /api/v1/laporan/defekta` (`['staf_gudang', 'apa', 'pemilik']`).
   - `GET /api/v1/laporan/golongan-khusus` (`['apa', 'pemilik']`) — diperlukan apoteker untuk pelaporan obat narkotika, psikotropika, dan prekursor.
   - Endpoint `near-expired`, `pengajuan-pengurangan`, `surat-pesanan`, `barang`, `resep-terverifikasi`, dan `/ai/cek-interaksi`.

## 2026-12-06 — Fase 1 Perbaikan UI & Alur Kasir (Pembayaran Nyata, QRIS Statis, Transaksi Ditahan)
- **Alur pembayaran non-tunai nyata**: Menambahkan migrasi `0009_pembayaran_pengaturan_rekening.sql` (kolom `qris_lampiran_id`, `bank_nama`, `bank_nomor_rekening`, `bank_atas_nama` pada `pengaturan_apotek`; `referensi_pembayaran`, `bank_edc` pada `penjualan`).
- **Kompatibilitas `GerbangPembayaran`**: Antarmuka `GerbangPembayaran` dan alur `pembayaran_nontunai_id` tetap dipertahankan di backend agar siap diintegrasikan ke payment gateway nyata (Midtrans/Xendit) dan seluruh uji integrasi lama tetap lulus. Pada UI Kasir, metode QRIS/E-Wallet kini menampilkan gambar QRIS statis milik apotek (bukan QR palsu), Debit menggunakan instruksi mesin EDC + nama bank + nomor referensi, dan Transfer menampilkan rekening apotek + referensi pengirim.
- **Transaksi Ditahan (Hold Transaction)**: Menambahkan tabel lokal `keranjang_ditahan` (schema Drift versi 2) agar keranjang yang ditahan tetap aman saat aplikasi ditutup tanpa memotong stok, menggantikan tab `Antrean` di navigasi bawah Kasir (antrean offline kini tampil sebagai banner kondisional saat ada data tertunda).

## 2026-12-06 — Fase 3 Perbaikan UI & Alur Gudang (FEFO Semua Batch & Opname Terpandu)
- **Endpoint FEFO (`GET /api/v1/batch/fefo`)**: Menambahkan endpoint baru di modul `nearExpired` yang mengembalikan seluruh batch berstok aktif (`stok > 0`) terurut berdasarkan tanggal kedaluwarsa tercepat lengkap dengan `urutan_fefo` (Keluar ke-1, ke-2, dst.) dan `sisa_hari`. Endpoint `/near-expired` lama tetap dipertahankan untuk kompatibilitas.
- **Stok Opname Terpandu (`?dengan_stok=true`)**: Endpoint `GET /api/v1/opname/daftar-batch` tetap menjalankan *blind count* secara default agar kontrak uji integrasi `fase4.test.ts` tetap lulus, namun mendukung parameter opsional `?dengan_stok=true` untuk UI Opname terpandu (menampilkan stok sistem dan tombol cepat "Sesuai").
- **Pembuatan Barang Baru dari Gudang**: Menggunakan izin `POST /api/v1/barang` yang memang sudah diberikan untuk peran `staf_gudang` dan `pemilik`, sehingga staf gudang dapat langsung menambahkan obat baru dari sheet Penerimaan PO.

## 2026-12-06 — Fase 4 Perbaikan UI & Alur Owner (Menu Ringkas, Pengaturan QRIS/Bank, Hapus ABC)
- **Migrasi `0010_lampiran_qris.sql`**: Mengizinkan `jenis = 'qris'` pada tabel `lampiran` agar Owner dapat mengunggah gambar QRIS statis apotek langsung dari layar Pengaturan.
- **Penghapusan Analisis ABC**: Menghapus perhitungan `analisis_abc` dari `GET /api/v1/ai/insight` dan UI `LayarAiInsight` agar layar AI Insight fokus pada Prediksi Kebutuhan Stok + tombol mengambang Asisten AI.
- **Penyederhanaan Menu Owner**: Memindahkan `Utang Usaha`, `Buku Besar`, `Aset Tetap & Anggaran`, `Saldo Awal`, `Jurnal Manual`, dan `Tutup Periode` ke tab `Lanjutan` di dalam `Keuangan`; memindahkan `Apotek Pantau` ke `Laporan`; menyisakan hanya `Pengguna`, `Pengaturan`, `Jejak Audit`, `Notifikasi`, dan `Akun` di menu `Lainnya` Owner.

## 2026-12-07 — Tahap 3 Bagian A: Validasi & Pembatasan Input Terpusat
- **Frontend (`mobile/lib/inti/aturan_isian.dart`)**: Menambahkan formatter pencegah karakter ilegal sejak diketik (`hanyaAngka`, `hanyaHuruf`, `hurufAngka`, `formatRupiahSaatKetik`, `formatTelepon`, `batasAngkaMaks`, `batasStruk58mm`), validator Bahasa Indonesia, serta preset widget (`IsianNamaOrang`, `IsianUsia` dengan satuan Tahun 0–120 / Bulan 0–11, `IsianTelepon`, `IsianKode`, `IsianKataSandi` dengan indikator kekuatan, `IsianCatatan`).
- **Backend (`backend/src/lib/aturanValidasi.ts`) & Migrasi `0011_usia_pasien_dan_check.sql`**: Menyamakan batas validasi Zod dengan frontend dan memisahkan `usia_pasien` + `satuan_usia` di tabel `resep_terverifikasi` lengkap dengan database `CHECK` constraint.
- **Satuan Obat & Bank Indonesia**: Mengubah kolom Satuan dan Nama Bank (EDC/Rekening) menjadi pilihan daftar baku agar data rapi dan bebas salah ketik.

## 2026-12-07 — Tahap 3 Bagian B: Splash Screen Animasi & Tetap Masuk (Persistent Session)
- **Keamanan Halaman Masuk (Tanpa Pilihan Peran)**: Sengaja menghapus tombol "Masuk cepat sebagai Kasir/Apoteker/Gudang/Owner" dari `LayarMasuk`. Peran pengguna ditentukan sepenuhnya oleh akun pada server backend (`/auth/masuk`) demi keamanan, dan pengaturan URL server dipindahkan ke ikon gerigi (⚙️) kecil di pojok header.
- **Sliding Refresh Token 30 Hari**: Diverifikasi di `backend/src/modul/auth/layanan.ts` (`segarkanLayanan`) bahwa setiap kali `POST /auth/segarkan` dipanggil, server menerbitkan pasangan token baru dengan masa berlaku segar diperpanjang 30 hari dari waktu saat itu (`TOKEN_SEGAR_HARI`), disertai rotasi token dan pencabutan keluarga sesi jika token lama dipakai ulang.
- **Fallback Penyimpanan Web (`localStorage`)**: Di Flutter Web, `flutter_secure_storage` memakai WebCrypto yang diblokir browser pada halaman `http://` selain `localhost` (mis. akses LAN `http://192.168.x.x`). Dibuat `PenyimpanWeb` (`mobile/lib/inti/penyimpan_web.dart`) yang mencoba `FlutterSecureStorage` terlebih dahulu lalu jatuh ke `window.localStorage` agar sesi tidak hilang saat muat ulang halaman. **Catatan risiko**: `localStorage` dapat dibaca oleh JavaScript pada origin yang sama, sehingga untuk produksi disarankan selalu menayangkan Web lewat HTTPS.
- **Native Launch Screen**: Memperbarui `launch_background.xml`, `values/styles.xml`, `values-v31/styles.xml` (Android 12+), dan `web/index.html` dengan latar gradien hijau `#0F766E` agar tidak ada kedipan putih sebelum Flutter siap.


## 2026-12-10 — Tahap 5: Mode Lokal (Offline Tanpa Server) + Mode Server

- **Konsep Dua Mode Tanpa Merusak Backend**: Aplikasi kini mendukung **Mode Lokal** (berjalan mandiri di 1 perangkat memakai SQLite lokal via Drift tanpa perlu server/internet) dan **Mode Server** (Fastify + PostgreSQL 16 tetap 100% utuh untuk apotek multi-perangkat). Pemilihan mode terjadi di layar awal `"Mulai Menggunakan PharmaPOS"` (`/mulai`); jika APK dibangun dengan `--dart-define=API_BASE_URL=...`, aplikasi otomatis memilih Mode Server.
- **Alasan Satu Perangkat di Mode Lokal**: Basis data SQLite tersimpan secara lokal di perangkat, sehingga tidak ada sinkronisasi otomatis antar-HP. Jika data dipulihkan ke HP lain melalui berkas `.pharmapos`, pengguna selalu diingatkan bahwa data di HP lama tidak ikut berubah dan disarankan memakai satu perangkat atau beralih ke Mode Server untuk multi-kasir.
- **Satu Sumber Aturan Bisnis (`shared/`)**: Aturan interaksi obat (`shared/aturan_interaksi.json`) dan konstanta akuntansi/FEFO (`shared/konstanta.json`) dibaca bersama oleh backend Node.js dan aplikasi Flutter (`mobile/assets/shared/`), dengan logika murni FEFO, jurnal ganda, dan PBKDF2-HMAC-SHA256 di `mobile/lib/data/logika/`.
- **Keamanan `GEMINI_API_KEY`**: Kunci API Gemini **tidak pernah ditanam** di dalam APK karena mudah diekstrak. Di Mode Lokal, fitur Asisten AI menjawab pertanyaan dari analitik data lokal secara deterministik (`sumber: 'analitik-lokal'`), sementara Cek Interaksi Obat memakai `shared/aturan_interaksi.json`.
- **Format Cadangan `.pharmapos` & Validasi Skema**: Berkas cadangan berformat JSON dengan `versi_skema` dan `checksum_sha256`. Pemulihan menolak berkas yang rusak (checksum tidak cocok) maupun berkas dengan `versi_skema` lebih baru dari aplikasi saat ini (`"Perbarui aplikasi terlebih dahulu"`). Pengingat cadangan otomatis muncul jika belum ada cadangan dalam 7 hari terakhir.
- **Migrasi Satu Arah ke Server (`POST /api/v1/impor/data-lokal`)**: Pemilik apotek dapat memindahkan seluruh data lokal ke apotek kosong di server dalam satu transaksi PostgreSQL. Jika apotek di server sudah berisi data, server menolak dengan `409 APOTEK_SUDAH_BERISI`. Setelah migrasi berhasil, aplikasi beralih ke Mode Server dan basis data lokal tetap disimpan sebagai arsip cadangan.


## 2026-12-10 — Tahap 6: Responsif HP, Kamera Web/Android, Audit Laporan, State Tab & Riwayat Penjualan

- **Audit Responsif Otomatis (`responsif_test.dart`)**: Menguji 17 layar utama lintas 5 ukuran (320×568, 360×640, 393×852, 412×915, 1280×800), skala teks 1.0 & 1.3, dan keyboard terbuka menggunakan adapter palsu instan (selesai dalam ~18 detik). Memperbaiki overflow di `AppBarPharma`, `TombolPos`, `KpiCard`, `SectionHeader`, `KartuDaftar`, `IsianUsia`, `LayarMulaiMode`, `LayarKeuangan`, `LayarRiwayatPenjualan`, `LayarCekInteraksiAi`, `LayarPenerimaan`, `LayarOpname`, dan `LayarAkun`.
- **Kamera Web & Android**: Mengaktifkan `mobile_scanner` di Web dengan penjaga HTTPS/localhost, menambahkan penanganan izin Android (`Izinkan Kamera`, `Buka Pengaturan` via `MethodChannel` di `MainActivity.kt`, auto-resume saat kembali), menambahkan `<uses-feature android:name="android.hardware.camera" android:required="false" />`, dan menyatukan pilihan **Ambil Foto (Kamera)** / **Pilih dari Galeri** dengan kompresi 1600px (kualitas 80) melalui `pemilih_foto.dart`.
- **Audit Laporan & Saldo Awal**: Laba Rugi (backend & lokal) secara eksplisit mengecualikan jurnal `saldo_awal` dan `penutup`; grafik 7 hari dan Laba Rugi menampilkan `KeadaanKosong` saat belum ada transaksi; Neraca Saldo menampilkan keterangan **"Termasuk Saldo Awal"**; Beranda Owner menampilkan pita **"Data Contoh"**; menu **"Hapus Data Contoh & Mulai dari Nol"** (konfirmasi `HAPUS`) tersedia di Pengaturan untuk Mode Lokal dan Mode Server dalam 1 transaksi atomik.
- **Pertahankan Tab & Draf Form**: `ResponsiveScaffold` kini memakai lazy `IndexedStack` agar tab tidak dibuang saat berpindah tab; `drafFormProvider` menyimpan draf Cek AI / Penerimaan / Opname di Riverpod + penyimpanan lokal, dan menghapus seluruh draf secara otomatis saat simpan/reset/logout.
- **Riwayat Penjualan Interaktif**: Mengganti daftar datar dengan `LayarRiwayatPenjualan` lengkap (KPI harian, `PilihTanggal`, filter metode bayar, pencarian nomor/obat, pengelompokan tanggal, `KartuDaftar`, paginasi 20/halaman, dan Detail Transaksi dengan rincian batch FEFO, Cetak Ulang Struk, serta Bagikan Struk — tanpa tombol retur pajangan).


## 2026-12-10 — Tahap 7: Aplikasi Umum (Bebas KADIN Bengkalis), Kartu Interaktif Owner & Form Barang Baru Gudang

- **Identitas Aplikasi Umum**: Seluruh teks `KADIN Bengkalis` dihapus dari kode aplikasi (`main.dart`, `web/index.html`, `pubspec.yaml`, `layar_splash.dart`, `layar_auth.dart`, `komponen.dart`, `komponen_v2.dart`, `mesin_lokal_db.dart`, `layar_mulai_mode.dart`, `layar_pengaturan.dart`, `backend/src/server.ts`, `backend/src/modul/ai/rute.ts`, `backend/src/jobs/laporanBulanan.ts`, `backend/src/cli/seedDemo.ts`). Nama apotek demo diubah menjadi **Apotek Sehat Sentosa**; tagline umum sebelum login adalah **"Kasir & Manajemen Apotek"**.
- **Kartu Interaktif Beranda Owner & Navigasi**: Seluruh kartu di `LayarBerandaPemilik` (`Omzet Hari Ini` → `LayarRiwayatPenjualan` terfilter hari ini, `Laba Bulan Ini` → `LayarKeuangan(tabAwal: 'laba-rugi')`, `Grafik Penjualan 7 Hari` → `LayarDetailPenjualanHarian` dengan tabel harian yang bisa ditekan per hari, `Distribusi Metode Pembayaran` → `LayarRiwayatPenjualan` terfilter metode bayar, plus `Aksi Cepat Pemilik`) kini membuka halaman detail dengan tombol kembali. Diverifikasi oleh `mobile/test/navigasi_kartu_test.dart`.
- **Form Barang Baru Gudang (`LayarFormBarang`)**: Menggantikan `AlertDialog` lama di Penerimaan PO dan menambahkan FAB **+ Tambah Barang** di tab Stok Obat Gudang. Mendukung kode otomatis, tombol pindai barcode, peringatan barang serupa, estimasi margin otomatis dengan peringatan jika harga jual <= harga beli, lokasi rak, wajib resep, opsional **Stok Awal** (batch + mutasi stok + jurnal persediaan `1140`/`3110` dalam 1 transaksi di backend & Mode Lokal), serta **Ubah** dan **Nonaktifkan** (dengan peringatan stok tersisa) langsung dari Detail Barang. Ditambahkan migrasi `backend/migrations/0012_barang_lokasi_resep.sql`.
