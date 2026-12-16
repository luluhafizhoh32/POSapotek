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


## Tahap Perbaikan Kecil — Kolom Rupiah, Neraca Saldo, Mode Lokal, & Demo 90 Hari (2026-12-10)
- **Kolom Rupiah Form Barang**: Kolom *Harga Beli Referensi* di `LayarFormBarang` kini memakai `IsianRupiahPos` (pemisah ribuan otomatis + awalan `Rp ` sejajar vertikal), dan `IsianTeksPos` memperbaiki alignment `prefixIcon` dengan `Center` + `prefixIconConstraints`.
- **Neraca Saldo Kumulatif & Laba Rugi Mode Lokal**: Logika murni `hitungNeracaSaldoKumulatif` di `akuntansi_logika.dart` menghitung saldo kumulatif hingga akhir bulan (`tanggal <= akhirBulan`), menampilkan saldo neto di satu sisi saja (Debit atau Kredit), mengecualikan akun bersaldo 0 serta jurnal penutup periode berjalan, menampilkan penanda `[SA]` + banner "Termasuk Saldo Awal", serta mendukung ketuk baris akun langsung ke `LayarBukuBesar`. Laporan Laba Rugi Mode Lokal kini mengembalikan format per-akun (`pendapatan`, `beban`, `beban_operasional`) identik dengan backend, dan kartu *Laba Bulan Ini* di Beranda Pemilik membaca dari sumber jurnal yang sama (tanpa `saldo_awal`).
- **Konsistensi Defekta & Penghapusan Angka Palsu 0**: Logika defekta di kartu beranda dan `/laporan/defekta` (backend & lokal) disamakan (`stok_total <= stok_minimum`, sehingga `stok == 0 && stok_minimum == 0` tetap muncul dengan lencana **Habis**). Nilai hardcoded `0` untuk `near_expired_batch`, `jumlahNearExpired`, `tren_7_hari`, `distribusi_pembayaran`, dan `obatTerlaris` di `AdapterLokalPos` telah diganti dengan query nyata ke SQLite.
- **Audit & Kelengkapan Endpoint Mode Lokal + Tes Kontrak**: Seluruh endpoint yang dipanggil aplikasi (laporan omzet/margin/fast-slow/golongan-khusus, buku besar, saldo awal, surat pesanan, utang pemasok, aset tetap, notifikasi, jejak audit, periode, pengguna) kini terdaftar di `AdapterLokalPos` dan diverifikasi oleh `mobile/test/kontrak_lokal_test.dart`.
- **Generator Data Demo 90 Hari Realistis & Import Barang CSV**: Skenario demo disimpan terpusat di `shared/skenario_demo.json` (30 obat umum Indonesia, harga perkiraan 2025–2026 dengan catatan disclaimer, 4 PBF fiktif, 0 narkotika, 1 prekursor) dan dijalankan oleh `GeneratorDemoLokal` (`Random(2026)`) melewati logika bisnis asli `AdapterLokalPos` dengan jam suntikan (`jam`), lengkap dengan 6 validasi otomatis, tombol **Isi Ulang Data Demo (90 Hari)** di Pengaturan, guard `--paksa` di `seedDemo.ts`, serta fitur **Import Barang (CSV)** dengan pratinjau validasi per baris dan pencatatan jurnal saldo awal otomatis.


## Rilis APK Mode Lokal untuk Penguji (2026-12-11)
- **Identitas & Ikon Aplikasi**: `applicationId` dan `namespace` Android diubah dari `com.example.pharmapos_mobile` menjadi `id.pharmapos.app`, `MainActivity.kt` dipindahkan ke paket `id.pharmapos.app`, versi dinaikkan ke `1.0.0+2`, dan ikon Android (adaptive icon latar `#059669`) serta Web (`#047857`) di-generate dari `mobile/assets/ikon/` menggunakan `flutter_launcher_icons`.
- **Mode Lokal 1 Ketukan ("Coba Demo")**: Ditambahkan kartu **Coba Demo (1 Ketukan)** di `LayarMulaiMode` yang langsung membuat `Apotek Sehat Sentosa` + data demo 90 hari + akun `pemilik1`, `apoteker1`, `gudang1`, `kasir1` (sandi `Demo12345`). Di `LayarMasuk`, chip isi otomatis akun demo hanya ditampilkan jika basis data lokal memang berisi data demo.
- **Aturan R8/ProGuard & Skrip Build**: Ditambahkan `mobile/android/app/proguard-rules.pro` untuk menjaga kelas plugin native (Drift/SQLite, `mobile_scanner`/ML Kit, `flutter_secure_storage`, `print_bluetooth_thermal`, `share_plus`). Ditambahkan skrip `mobile/build-apk.sh` dan `mobile/build-apk.bat` untuk membangun APK universal ke `mobile/dist/PharmaPOS-v1.0.0.apk` (`mobile/dist/` dimasukkan ke `.gitignore`).
- **Signing Keystore**: Untuk distribusi uji manual saat ini APK masih memakai debug signing. Untuk rilis Play Store / produksi nanti:
  1. Buat keystore dengan `keytool -genkey -v -keystore pharmapos-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias pharmapos`.
  2. Simpan konfigurasi di `mobile/android/key.properties` (jangan pernah commit `key.properties` maupun `*.jks`).
  3. Tambahkan blok `signingConfigs { create("release") { ... } }` di `mobile/android/app/build.gradle.kts` dan arahkan `buildTypes.release.signingConfig` ke `release`.


## Audit Mode Lokal & Peningkatan Realisme Data Demo EXPO (2026-12-13)
- **Perbaikan Bug Mode Lokal (A1–A6)**:
  - **A1 (AI Demand Forecasting)**: `_handleAiInsight` di `AdapterLokalPos` kini menghitung prediksi 6 barang terlaris 30 hari terakhir secara identik dengan backend (`stok_saat_ini`, `terjual_30_hari`, `rata_harian`, `prediksi_minggu_depan`, `rekomendasi`).
  - **A2 (Distribusi Pembayaran & Tren 7 Hari)**: Menyamakan bentuk respons lokal menjadi `{kode, label, jumlah, total, persen}` untuk 5 metode (Tunai, QRIS, Debit, Transfer, E-Wallet) dan menambahkan `label` (`dd/MM`) pada `tren_7_hari` agar Beranda Owner tidak gagal cast.
  - **A3 (Hapus Fallback GET Kosong & Implementasi Aset/Anggaran)**: Menghapus fallback `if (method == 'GET') return []`, memperbaiki parsing `options.uri.path` + `uri.queryParameters`, serta menambahkan tabel & endpoint lokal penuh untuk `/anggaran` dan `/aset-tetap` (+ `/aset-tetap/susutkan`).
  - **A4 (Jam Adapter Konsisten)**: Seluruh `DateTime.now()` di `AdapterLokalPos` diganti dengan `_sekarang()` sehingga transaksi, resep, pengajuan, dan tutup periode masa lalu tercatat pada tanggal simulasi yang benar.
  - **A5 (Mutasi Pengurangan Nyata)**: `keluar_pengurangan` pada laporan golongan khusus kini dihitung dari `pengajuan_pengurangan` berstatus `disetujui`.
  - **A6 (Kontrak Respons Bersama)**: Ditambahkan `shared/kontrak_respons.json` yang divalidasi oleh `mobile/test/kontrak_lokal_test.dart` dan `backend/test/unit/kontrakRespons.test.ts`.
- **Peningkatan Realisme Data Demo 90 Hari (B1–B10)**:
  - `shared/skenario_demo.json` v2 memuat 60 nama pasien fiktif Indonesia (termasuk anak & dewasa), 10 pasien kronis bulanan di tanggal berbeda, 6 dokter fiktif, 8 pos beban operasional rinci (`5210`–`5250`), 3 aset tetap, dan anggaran bulanan.
  - `GeneratorDemoLokal` membungkus simulasi 1 transaksi SQLite per hari (~12,3 detik untuk ~3.000 transaksi & 338 resep), basket OTC realistis, 4 metode bayar (Tunai/QRIS/Debit/Transfer dengan nomor referensi), jam puncak pagi/sore, pembatasan waktu hari ini agar tidak di masa depan, restok PO otomatis, validasi otomatis menyeluruh, serta pencetakan laporan kualitas data demo.


## Kalibrasi Laba Demo 3 Bulan & Penyatuan Kartu Filter Status (2026-12-13)
- **Kalibrasi Ekonomi Data Demo**: Ditambahkan 12 barang bernilai menengah–tinggi (`MVT-30`, `VTC-1000`, `ZNC-SYR`, `TRM-DGT`, `NTR-400`, `VBK-100`, `TLN-100`, `MSK-50`, `HSN-100`, `MCZ-10`, `TTM-15`, `PLS-10` — total 42 obat; item alkes ditempatkan di golongan `bebas` agar kompatibel dengan constraint skema golongan BPOM eksisting), 12 pasien kronis bulanan, 8 paket resep akut, dan periode simulasi dimulai tanggal 1 tiga bulan sebelum bulan berjalan (3 bulan penuh + bulan berjalan). Beban operasional tetap sesuai nominal apotek kecil (~Rp 13,38 juta/bulan termasuk penyusutan) dan dicatat sesuai tanggal bayar (sewa tgl 1, ATK tgl 5, internet tgl 10, listrik/air tgl 20, gaji tgl 25, bank/MDR akhir bulan) tanpa mencatat beban masa depan di bulan berjalan. Hasil: omzet ~Rp 65–66 juta/bulan, laba kotor ~25,7%, dan laba bersih positif **5,2%–5,4%** (~Rp 3,36–3,55 juta/bulan) di setiap bulan penuh.
- **Penghapusan Filter Chip Dobel (`BarisKartuFilter`)**: Dibuat komponen bersama `BarisKartuFilter` & `ItemKartuFilter` di `mobile/lib/app/komponen_v2.dart` (ukuran sentuh ≥ 56 px, ripple, `Semantics`, status aktif dengan bingkai + ikon centang, baris indikator `"Menampilkan: ... · Tampilkan semua"`, ketuk ulang kartu aktif untuk reset). Diterapkan pada Pengesahan/Pengajuan (`layar_pengajuan.dart`), Stok Obat Gudang (`layar_penerimaan.dart` + dropdown Golongan), Riwayat Penjualan Kasir (`layar_riwayat_penjualan.dart` + dropdown Metode Bayar), Riwayat Resep Apoteker (`layar_cek_interaksi_ai.dart`), Defekta (`layar_near_expired.dart`), Utang PBF (`layar_utang_buku_besar.dart`), Surat Pesanan (`layar_surat_pesanan.dart`), Pengguna (`layar_pengguna.dart`), dan Notifikasi (`layar_notifikasi.dart`).


---

## Audit Layar Kosong/Error, Keranjang Kasir Pola POS & Pajak Indonesia Des 2026 (2026-12-13)

1. **Penyelarasan Format Resep & Validasi Request Mode Lokal** (`4e68e1f5`):
   - Memperbaiki layar Detail Riwayat Resep kosong akibat `generator_demo_lokal.dart` mengirim `daftar_obat`/`peringatan_ai` sebagai string polos. Sekarang seluruh resep menggunakan format objek terstruktur (`{barang_id, nama, dosis, jumlah}` & `{judul, tingkat, mekanisme, saran}`), dilengkapi migrasi otomatis `migrasikanFormatResepLama()` pada DB SQLite lama dan UI toleran Map/String di `layar_cek_interaksi_ai.dart`.
   - Menyamakan payload `resep` penjualan ke objek `{nomor_resep, nama_dokter, nama_pasien, tanggal_resep}` dan menegakkan aturan `RESEP_WAJIB` (HTTP 400) di Mode Lokal untuk obat golongan `keras`, `prekursor`, `psikotropika`, dan `narkotika`.
   - Menambahkan validator terpusat `validasi_request_lokal.dart` (setara skema Zod backend) serta `ErrorWidget.builder`, `FlutterError.onError`, dan `PlatformDispatcher.instance.onError` global di `main.dart`.

2. **Pajak Apotek Indonesia Acuan Desember 2026** (`58c22996`):
   - **PPN (PMK 131/2024, berlaku sejak 1 Jan 2025)**: Tarif formal 12% dengan DPP Nilai Lain = 11/12 × Harga Jual (tarif efektif 11%). Hanya dipungut dan ditampilkan di struk bila status apotek **PKP**; apotek Non-PKP tidak menampilkan PPN maupun NPWP.
   - **PPh Final UMKM 0,5% (PP 20/2026)**: Wajib Pajak Orang Pribadi bebas pajak sampai omzet kumulatif Rp 500 juta/tahun; PT Perorangan/Badan dikenakan 0,5% dari seluruh omzet bruto (tanpa PPN). Dicatat melalui jurnal bulanan `Beban PPh Final UMKM (5310) / Utang PPh Final (2140)` dan tidak ditampilkan di struk pelanggan.
   - Menambahkan 5 akun pajak COA (`1150` PPN Masukan, `2130` Utang PPN Keluaran, `2131` Utang PPN, `2140` Utang PPh Final, `5310` Beban PPh Final UMKM), migrasi backend `backend/migrations/0013_pajak_pkp_pph.sql`, Pengaturan Pajak & APJ/SIPA, serta layar **Laporan Pajak Bulanan**.
   - **Kalibrasi Demo PKP**: Apotek demo diaktifkan sebagai PKP dengan harga inklusif PPN dan PPh Final PT Perorangan 0,5%, menghasilkan laba bersih bulan penuh positif **4,0%–4,8%** dari pendapatan ex-PPN tanpa mengurangi beban operasional, serta validasi otomatis `SUM(penjualan.ppn_nominal) == SUM(kredit akun 2130)`.

3. **Keranjang Kasir di Bawah (Pola POS)** (`14f23704`):
   - Layar utama Kasir fokus penuh pada pencarian/pindai dan daftar produk dengan tombol `− / +` inline pada kartu barang yang masuk keranjang serta snackbar melayang di atas bilah keranjang (`Batal`).
   - Bilah keranjang lengket di bawah muncul otomatis saat keranjang terisi (`X barang · Y unit`, Total, tombol **Lihat Keranjang**), membuka bottom sheet pratinjau struk 1:1 lengkap dengan rincian Subtotal, DPP Nilai Lain 11/12, PPN 12% (jika PKP), tombol **Bayar Rp...**, dan **Kosongkan Keranjang**.

4. **Uji Jelajah Otomatis 4 Peran** (`b3193213`):
   - Menambahkan `mobile/test/jelajah_semua_layar_test.dart` yang menjelajahi 22 layar & alur pada data demo 3 bulan penuh (PKP) untuk keempat peran dengan verifikasi 0 `FlutterError`, 0 overflow, dan 0 HTTP 4xx/5xx.
   - Uji jelajah ini langsung menemukan dan memperbaiki 2 overflow nyata di `LayarNearExpired` dan `LayarBukuBesar`.


---

## Perbaikan Snackbar, Kesetaraan Pajak Mode Server, Akuntansi PPN Non-PKP & NPWP 16 Digit (2026-12-14)

1. **Perbaikan Snackbar (`5f87ec31`)**:
   - Menambahkan `persist: false` dan durasi `Duration(seconds: 3)` pada `SnackBar` dengan `action` (`Batal`) di `layar_penjualan.dart` (mengatasi perilaku Flutter 3.38+ yang menahan SnackBar ber-action).
   - Memasang `kunciMessengerGlobal` (`scaffoldMessengerKey`) di `MaterialApp.router`, membersihkan seluruh snackbar saat `keluar()` di `authRepositoriProvider` dan saat berpindah tab utama di `router.dart`.
   - Aturan tetap: setiap `SnackBar` yang memakai `action` wajib menyertakan `persist: false`.

2. **Kesetaraan Logika Pajak di Mode Server (`85397135`)**:
   - Mem-port `hitungPpn`, `hitungPphFinalBulanan`, kompensasi PPN, dan jurnal PPh Final ke `backend/src/lib/pajak.ts` dengan fixture uji bersama `shared/fixture_pajak.json` untuk Dart & TypeScript.
   - Menambahkan endpoint backend `GET /laporan-pajak`, `POST /laporan-pajak/kompensasi`, `POST /laporan-pajak/pph-final`, memperbarui `GET/PUT /pengaturan`, `POST /penjualan`, `GET /penjualan/:id/struk`, `POST /penerimaan`, serta `seedDemo.ts` & `shared/kontrak_respons.json`.

3. **Akuntansi PPN Pembelian Apotek Non-PKP (`ec4feebd`)**:
   - PPN faktur pembelian ditentukan oleh `pemasok.status_pkp` (default `true` untuk PBF, ditambahkan via migrasi `0014_pemasok_status_pkp.sql` dan SQLite lokal).
   - Apotek **PKP** + Pemasok PKP: Persediaan `1140` (D) harga sebelum PPN, PPN Masukan `1150` (D) 11% efektif, Utang PBF `2110` (K) total faktur.
   - Apotek **Non-PKP** + Pemasok PKP: PPN dikapitalisasi ke Persediaan `1140` (D) = total faktur, `harga_beli` batch = harga termasuk PPN, Utang PBF `2110` (K) = total faktur.
   - Pemasok Non-PKP: tanpa PPN.

4. **Form Penerimaan PO Format Faktur PBF (`6b17ceaf`)**:
   - Label harga beli diubah menjadi `"Harga Beli Satuan (sebelum PPN)"` dengan opsi `"Harga di faktur sudah termasuk PPN"` yang otomatis mengonversi ke harga sebelum PPN.
   - Ringkasan form, `RingkasanHasil`, dan Detail Penerimaan menampilkan **Subtotal (sebelum PPN)**, **PPN Masukan 11% (efektif)**, **Total Faktur**, dan keterangan perlakuan PPN (dikreditkan vs dikapitalisasi).

5. **NPWP Demo 16 Digit & Validasi**:
   - Mengganti NPWP demo di Mode Lokal dan Mode Server menjadi format fiktif 16 digit (`9999000012340000`).
   - Validasi NPWP menerima 16 digit (dan tetap menerima format lama 15 digit dengan peringatan non-blokir `"format lama"`).


---

## Perbaikan Unggah QRIS, Migrasi DB Lokal Sistemik, Audit `catch (_) {}`, & Tarif Pajak Dinamis (2026-12-14)

1. **Migrasi Database Lokal Sistemik (`versiSkemaSaatIni = 4`)** (`6d3c4185`):
   - Memperbaiki skema lokal `MesinLokalDb` dengan langkah `onUpgrade` bernomor (`v2`, `v3`, `v4`) dan pemeriksaan otomatis `periksaDanLengkapiSkema()` berbasis `PRAGMA table_info` pada setiap `beforeOpen`.
   - Membangun ulang tabel `lampiran` secara transaksional apabila `CHECK (jenis IN ...)` versi lama belum menyertakan `'qris'`, tanpa menghapus data lama.
   - Diverifikasi dengan `mobile/test/migrasi_db_lokal_test.dart` pada berkas SQLite v1 lawas.

2. **Perbaikan Unggah QRIS (Lokal, Backend, Pengaturan, Kasir)** (`a1d23fcb`):
   - **Akar masalah yang ditemukan**: (1) DB lokal lama belum memiliki kolom `qris_lampiran_id` & `versiSkemaSaatIni` masih `1`; (2) tabel `lampiran` lama menolak `jenis = 'qris'`; (3) `AdapterLokalPos._handleUnggahLampiran` memanggil `mf.finalize()` ulang setelah Dio sudah men-finalize stream multipart (memicu `Bad state: The MultipartFile has already been finalized`), dan galat tersebut ditelan oleh `_unggahQris` karena hanya menangkap `GalatApi`; (4) RBAC backend `POST /lampiran` hanya mengizinkan `staf_gudang` (menolak `pemilik` dengan 403) dan `GET /lampiran/:id` belum mengizinkan `kasir`.
   - Memperbaiki parsing multipart lokal langsung dari `requestStream`, validasi magic bytes gambar (PNG/JPG/WebP) + batas 5 MB, RBAC backend `POST /lampiran` (`['staf_gudang','pemilik']`) & `GET /lampiran/:id` (`['staf_gudang','apa','pemilik','kasir']`), pilihan Galeri & Kamera di Pengaturan, pratinjau besar + tombol **Ganti QRIS** & **Hapus QRIS**, serta pemuatan ulang QRIS di Kasir dengan tombol **Muat Ulang QRIS** bila gagal. Diverifikasi oleh `mobile/test/unggah_qris_test.dart` & `backend/test/unit/lampiran.test.ts`.

3. **Audit 33 `catch (_) {}` & Penghapusan Stub Kosong** (`7568941f`):
   - Seluruh 33 blok `catch (_) {}` senyap di `mobile/lib/` diaudit: layar data/aksi pengguna (`layar_pengaturan`, `layar_keuangan`, `layar_laporan`, `layar_pengguna`, `layar_penerimaan`, `layar_pengajuan`, `layar_riwayat_penjualan`) kini menampilkan pesan galat + tombol coba lagi / SnackBar, sementara catch latar belakang yang aman diabaikan diberi komentar alasan jelas + `debugPrint`.
   - Mengganti stub kosong `GET /pantau/apotek` dan `GET /laporan-bulanan` di `AdapterLokalPos` dengan query nyata ke tabel `apotek`, `periode_akuntansi`, dan `penjualan`.

4. **Tarif Pajak Dinamis & Riwayat Tarif (`tarif_pajak`)** (`c81b8b27`):
   - Menambahkan tabel `tarif_pajak` (`backend/migrations/0015_tarif_pajak.sql` & `mesin_lokal_db.dart`) + kolom snapshot (`tarif_ppn_persen`, `dpp_pembilang`, `dpp_penyebut`, `dasar_hukum_ppn`) pada `penjualan` dan `penerimaan` agar perubahan tarif di masa depan tidak mengubah struk/faktur lama.
   - Menyediakan endpoint `GET/POST /tarif-pajak`, `PUT/DELETE /tarif-pajak/:id`, `POST /tarif-pajak/kembalikan-bawaan` (backend & lokal) dengan validasi periode ditutup, edit/hapus khusus jadwal masa depan, dan jejak audit.
   - Menambahkan layar Owner `LayarTarifPajak` (pratinjau langsung, tambah/ubah/hapus jadwal masa depan, kembalikan acuan bawaan), menghapus angka/teks tarif hardcode dari UI, dan menambahkan banner peringatan batas omzet UMKM 80% & 100% (Rp 4,8 M/thn) di `LayarLaporanPajak`. Diverifikasi oleh `mobile/test/tarif_pajak_test.dart` & `backend/test/unit/pajak.test.ts`.


---

## Perbaikan Golongan Obat di Kasir, Normalisasi Boolean Mode Lokal & UX Obat Keras (2026-12-15)

1. **Perbaikan Langsung Cache & Parsing Toleran** (`19602eee`):
   - Menambahkan helper toleran `bacaBool`, `bacaInt`, `bacaDouble`, `bacaString` di `mobile/lib/inti/konversi.dart`.
   - Memperbaiki `ItemBarangPos.dariCache` agar menyalin `golongan` dan `kategori` dari tabel `barang_cache`, serta `ItemBarangPos.dariJson` agar memakai `bacaBool`.
   - Memperketat `cariBarang` di `penjualan_repositori.dart` agar fallback ke cache **hanya** dijalankan untuk galat jaringan/offline (bukan `TypeError` atau galat validasi), menampilkan penanda `"Data katalog dari cache (offline)"` di Kasir, dan menyegarkan cache barang otomatis saat data demo diisi ulang.

2. **Normalisasi Sistemik Boolean & JSON Mode Lokal** (`81d329c3`):
   - Menambahkan `AdapterLokalPos.normalisasiBaris(tabel, row)` di `adapter_lokal_pos.dart` berbasis daftar kolom boolean & kolom JSON per tabel skema SQLite, lalu menerapkannya pada seluruh handler yang mengembalikan `r.data` (`/barang`, `/pemasok`, `/notifikasi`, `/penjualan`, `/opname`, `/pengajuan-pengurangan`, `/surat-pesanan`, `/utang-pemasok`, `/batch`, `/periode`, `/jejak-audit`).
   - Menghapus satu-satunya cast keras `as bool` di `layar_pengguna.dart` dan menggantinya dengan `bacaBool`.

3. **Perluasan Kontrak Respons & Validasi Ketat** (`d01f75ea`):
   - Memperluas `shared/kontrak_respons.json` (dan salinan `mobile/assets/shared/kontrak_respons.json`) dari 13 menjadi **31 endpoint** (termasuk `GET /barang`, `/pemasok`, `/pengguna`, `/notifikasi`, `/pengaturan`, `/resep-terverifikasi`, `/penjualan`, `/penerimaan`, `/opname`, `/pengajuan-pengurangan`, `/surat-pesanan`, `/utang-pemasok`, `/batch/fefo`, `/near-expired`, `/periode`, `/pantau/apotek`, `/laporan-bulanan`, `/jejak-audit`).
   - Memperketat validator kontrak di `mobile/test/kontrak_lokal_test.dart` dan `backend/test/unit/kontrakRespons.test.ts` sehingga angka `1` untuk field `boolean` wajib gagal, serta menambahkan uji statis yang memastikan 0 cast keras `as bool` di `mobile/lib/fitur/`.

4. **UX Kasir untuk Obat Keras & Verifikasi Penuh**:
   - Menambahkan logo resmi warna golongan obat (lingkaran hijau = bebas, biru = bebas terbatas, merah **"K"** = keras/psikotropika, kuning/oranye **"K"** = prekursor, palang merah **"+"** = narkotika) di daftar barang Kasir.
   - Menambahkan dialog langsung *"Obat keras wajib dengan resep dokter"* (pilihan **Pilih Resep Terverifikasi**, **Isi Data Resep**, **Batal**) saat Kasir mengetuk obat wajib resep tanpa resep, menonaktifkan tombol **Bayar** dengan keterangan bila keranjang berisi obat wajib resep tanpa data resep, dan menambahkan tombol cepat **Isi Data Resep Dokter** pada galat `RESEP_WAJIB`.
   - Diverifikasi oleh `mobile/test/golongan_dan_boolean_lokal_test.dart` dan `mobile/test/jelajah_semua_layar_test.dart`.


---

## FEFO dari Rak sampai Jurnal + Kartu Stok (Permenkes 73/2016) (2026-12-16)

1. **Fase 1 — Buku Besar Mutasi Stok Append-Only & Integritas (`d71b7484`)**:
   - Menyamakan 8 jenis mutasi kanonik (`saldo_awal`, `penerimaan`, `penjualan`, `opname_kurang`, `opname_lebih`, `pengurangan`, `retur_pbf`, `migrasi_saldo`) melalui migrasi backend `backend/migrations/0016_mutasi_stok_kartu_stok.sql` dan migrasi lokal `MesinLokalDb` versi **v5**.
   - Memasang trigger SQLite *append-only* (`BEFORE UPDATE` & `BEFORE DELETE` dengan flag internal `_izin_hapus_mutasi` khusus untuk `bersihkanDataOperasional` & `pulihkanPaketCadangan`), memusatkan seluruh perubahan stok lokal di `MesinLokalDb.ubahStokBatch` & `buatBatchDenganMutasi` (diverifikasi tes statis 0 `UPDATE batch_barang SET stok` di luar `ubahStokBatch`), serta menambahkan backfill `migrasi_saldo` otomatis untuk database lama.
   - Menambahkan logika integritas bersama Dart/TS (`kartu_stok_logika.dart`, `kartuStok.ts`, `shared/fixture_kartu_stok.json`), endpoint `GET /stok/integritas`, serta validasi integritas otomatis di akhir `GeneratorDemoLokal`.

2. **Fase 2 — Halaman Kartu Stok & Ekspor PDF/CSV (`2e82154c`)**:
   - Menambahkan endpoint `GET /kartu-stok` (identik backend & lokal, RBAC: Gudang, Apoteker, Owner; Kasir ditolak 403), layar `LayarKartuStok` (responsive tabel/kartu bertumpuk, filter batch FEFO/periode/jenis, tanda `FEFO ✓`/`Bukan FEFO`, detail dokumen sumber saat baris diketuk, peringatan integritas ke Opname), ekspor **PDF resmi** (kop apotek + tanda tangan petugas & APJ via `pdf`) dan **CSV** via `share_plus`, serta 4 titik masuk (Detail Barang, Tab FEFO, Near-Expired, dan Lainnya).

3. **Fase 3 — Instruksi Ambil Batch di Kasir, Pindai GS1 & Kepatuhan FEFO (`8c5e7919`)**:
   - Menambahkan `POST /penjualan/pratinjau-fefo` (read-only dengan token `versi_alokasi`), proteksi `409 ALOKASI_BERUBAH` saat stok berubah sebelum konfirmasi, parser GS1 DataMatrix/GS1-128 (`gs1_parser.dart`, mendukung FNC1/GS `\x1D` & `YYMM00`), format `dataMatrix` & `code128` pada `mobile_scanner`, pengaturan Owner `wajib_pindai_batch`, override FEFO terkendali (alasan wajib, `jejak_audit`, notifikasi Apoteker, penanda `perlu_cek_opname = true`), **Lembar Ambil Barang (FEFO)**, serta layar **Laporan Kepatuhan FEFO** (`GET /laporan/kepatuhan-fefo`).

4. **Fase 4 — FEFO di Gudang & Data Demo Realistis (`a4dfed1a`)**:
   - Menambahkan `saran_penataan` pada `POST /penerimaan` (backend & lokal, membandingkan ED batch baru terhadap batch aktif non-kedaluwarsa untuk instruksi *"Letakkan DI DEPAN"* vs *"di belakang"*) + salin **Lembar Penataan Rak** pada `RingkasanHasil`, lokasi rak & catatan urutan pada Tab FEFO, penanda `perlu_cek_opname` pada Opname, serta ±1,5% penyimpangan FEFO realistis pada `GeneratorDemoLokal` (sambil menormalisasi `pesan` pada `GET /notifikasi`).

5. **Fase 5 — Dokumentasi & Manual Book Detail**:
   - Memperbarui `docs/business_rules_fefo_qris.md`, `docs/database_dictionary.md`, `docs/academic_defense_guide.md` agar 100% sesuai skema & kode sebenarnya.
   - Memperbarui `docs/MANUAL-BOOK-PHARMAPOS.md` dan `docs/MANUAL-BOOK-PHARMAPOS.docx` beserta 27 tangkapan layar penuh (termasuk bilah navigasi bawah) yang diambil pada hari kerja penuh ramai transaksi (`2026-12-14 21:30`).
