#!/usr/bin/env node
/**
 * Menyusun docs/manual/MANUAL-BOOK-PHARMAPOS.md lengkap (Bab 1-7 + Lampiran A-F)
 * dengan Daftar Isi & Daftar Gambar ber-anchor, bebas istilah developer di bab tugas,
 * bebas Deklarasi AI, dan Lampiran F Potongan Source Code otomatis dari lampiran_kode.json.
 */
import fs from 'node:fs';
import path from 'node:path';
import { ekstrakPotonganKode } from './ekstrak_kode.mjs';

const rootDir = path.resolve(import.meta.dirname, '..', '..');
const manualDir = path.join(rootDir, 'docs', 'manual');
const outMdPath = path.join(manualDir, 'MANUAL-BOOK-PHARMAPOS.md');

// Pastikan lampiran_kode.json selalu segar dari kode sumber terbaru
const kodeData = ekstrakPotonganKode();

// Daftar gambar yang benar-benar ada di docs/manual/gambar/anotasi/
const langkahJson = JSON.parse(
  fs.readFileSync(path.join(manualDir, 'gambar', 'langkah.json'), 'utf-8'),
);
const petaGambar = new Map();
for (const item of langkahJson.langkah) {
  petaGambar.set(item.id, item);
}

let nomorGambar = 0;
const daftarGambar = [];

function gambar(id, keterangan) {
  nomorGambar++;
  const no = nomorGambar;
  daftarGambar.push({ no, id, keterangan });
  return `\n![Gambar ${no} — ${keterangan}](gambar/anotasi/${id}.png)\n*Gambar ${no}: ${keterangan}*\n`;
}

function slugify(text) {
  return String(text)
    .toLowerCase()
    .replace(/\[([^\]]+)\]\([^)]+\)/g, '$1')
    .replace(/[`*_~]/g, '')
    .replace(/[^a-z0-9\s-]/g, '')
    .trim()
    .replace(/\s+/g, '-');
}

// Susun isi utama terlebih dahulu agar Daftar Gambar terisi otomatis & akurat
const isiBab = [];

isiBab.push(`## Cara Membaca Panduan Ini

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
**Sebelum mulai:** File pemasangan aplikasi PharmaPOS (\`.apk\`) sudah ada di HP Android Anda.

1. **Ketuk** file aplikasi PharmaPOS di pengelola berkas HP Android Anda. Jika Android meminta izin memasang dari sumber tidak dikenal, aktifkan izinnya, lalu **ketuk** **Instal** dan **tunggu** sampai ikon PharmaPOS muncul di layar utama HP.
2. **Ketuk** ikon PharmaPOS untuk membuka pertama kali, lalu **ketuk** tombol **Coba Demo**.
   - *Hasil:* Aplikasi otomatis menyiapkan data contoh **Apotek Sehat Sentosa** selama 3 bulan lengkap dengan stok obat, transaksi harian, dan laporan, lalu berpindah ke layar **Masuk**.
${gambar('b1_01_mulai_coba_demo', 'Ketuk tombol Coba Demo pada layar pertama untuk menyiapkan data contoh Apotek Sehat Sentosa')}

**Selesai jika:** Layar **Masuk** dengan logo PharmaPOS sudah tampil di HP Anda.  
**Jika ada masalah:** Jika layar tidak berpindah dalam 10 detik, tutup aplikasi lalu buka kembali.

### Tugas 1.2 — Masuk ke Akun Sesuai Peran Anda

**Tujuan:** Masuk ke layar kerja sesuai peran Anda (Kasir, Apoteker, Staf Gudang, atau Pemilik).  
**Sebelum mulai:** Anda sudah berada di layar **Masuk**.

1. **Ketik** nama pengguna di kolom **Username / ID Pegawai** (nomor **1**) dan kata sandi di kolom **Kata sandi** (nomor **2**), misalnya \`kasir1\` dan \`Demo12345\`.
2. Untuk latihan cepat, Anda juga dapat mengetuk salah satu tombol peran cepat di nomor **3** (**Kasir**, **Apoteker**, **Gudang**, atau **Owner**), lalu **ketuk** tombol **Masuk** (nomor **4**).
   - *Hasil:* Layar utama sesuai peran Anda terbuka lengkap dengan bilah navigasi bawah.
${gambar('b1_02_masuk_akun', 'Isi Username (1) dan Kata sandi (2), atau gunakan tombol peran cepat (3) lalu ketuk Masuk (4)')}

**Selesai jika:** Nama peran Anda tampil di sudut kanan atas layar (misalnya \`KASIR\`).  
**Jika ada masalah:** Jika muncul pesan kesalahan sandi, ketuk **Tampilkan** untuk memeriksa huruf besar/kecil (lihat [Bab 7](#bab-7-jika-ada-masalah-tanya-jawab-singkat)).

### Tugas 1.3 — Mengganti Kata Sandi

**Tujuan:** Memperbarui kata sandi akun demi keamanan pergantian petugas.  
**Sebelum mulai:** Anda sudah masuk ke akun Anda dan membuka tab **Akun** (atau **Lainnya** → **Akun**).

1. **Ketuk** menu ganti kata sandi, lalu **ketik** kata sandi lama dan kata sandi baru (minimal 8 karakter) pada kolom yang tersedia (nomor **1**).
2. **Ketuk** tombol simpan perubahan kata sandi (nomor **2**).
   - *Hasil:* Kata sandi baru langsung aktif untuk proses masuk berikutnya.
${gambar('b1_03_ganti_sandi', 'Isi kata sandi lama dan baru (1), lalu ketuk tombol simpan (2)')}

**Selesai jika:** Muncul pemberitahuan kata sandi berhasil diperbarui.  
**Jika ada masalah:** Pastikan kata sandi baru dan konfirmasinya diketik sama persis.

### Tugas 1.4 — Keluar dari Akun saat Ganti Shift

**Tujuan:** Menutup sesi kerja dengan aman sebelum menyerahkan HP ke petugas shift berikutnya.  
**Sebelum mulai:** Semua transaksi yang sedang berjalan sudah selesai atau ditahan.

1. **Ketuk** tab **Akun** di pojok kanan bawah layar Kasir (atau **Lainnya** → **Akun** pada peran lain).
2. **Ketuk** tombol **Keluar** yang ditandai kotak oranye, lalu setujui kotak konfirmasi keluar.
   - *Hasil:* Akun Anda keluar dengan aman dan aplikasi kembali ke layar **Masuk** ([Gambar 2](#gambar-2)).
${gambar('b1_04_akun_keluar', 'Ketuk tombol Keluar pada tab Akun setiap kali selesai shift')}

**Selesai jika:** Layar **Masuk** tampil kembali dan nama Anda sudah tidak aktif.  
**Jika ada masalah:** Jika tombol tidak merespons, geser layar **Akun** sedikit ke bawah hingga tombol **Keluar** terlihat penuh.

[↑ Kembali ke Daftar Isi](#daftar-isi)

---

## Persiapan Awal oleh Pemilik (Sebelum Mulai Jualan)

> **ℹ Info:** Lakukan persiapan singkat ini **satu kali di awal** pada akun **Pemilik (Owner)** sebelum Kasir mulai melayani pelanggan (terutama agar **QRIS** dan **Rekening Transfer** sudah tampil di layar pembayaran Kasir).

### Tugas P.1 — Mengisi Profil Apotek, Status PKP, APJ & SIPA

**Tujuan:** Mengatur nama apotek, teks struk belanja, status PKP, serta identitas Apoteker Penanggung Jawab (APJ & SIPA).  
**Sebelum mulai:** Masuk sebagai **Owner** (\`pemilik1\`), ketuk tab **Lainnya** → **Pengaturan**.

1. Pada kartu **Profil & Operasional Apotek**, isi nama apotek, batas peringatan obat mendekati kedaluwarsa, serta kepala/kaki struk.
${gambar('b6_01_pengaturan_profil', 'Atur Profil & Operasional Apotek, batas near-expired, serta teks kepala dan kaki struk')}

2. **Geser** ke bagian **Pajak & Apoteker Penanggung Jawab**, atur sakelar **Status PKP**, isi **NPWP**, **Nama Apoteker Penanggung Jawab (APJ)**, dan **Nomor SIPA**, lalu **ketuk** **Simpan Semua Pengaturan**.
   - *Hasil:* Muncul pesan hijau **Pengaturan berhasil disimpan.** di layar.
${gambar('b6_04b_pengaturan_simpan_hasil', 'HASIL: Pesan hijau Pengaturan berhasil disimpan tampil setelah mengetuk Simpan Semua Pengaturan')}

**Selesai jika:** Pesan hijau **Pengaturan berhasil disimpan.** muncul.  
**Jika ada masalah:** Jika ada kolom yang belum valid, aplikasi otomatis menampilkan pesan merah dan menggulir ke kolom yang perlu diperbaiki.

### Tugas P.2 — Mengunggah, Mengganti, atau Menghapus QRIS & Rekening Bank

**Tujuan:** Menampilkan gambar QRIS resmi apotek dan rekening transfer di layar Kasir sebelum transaksi non-tunai dimulai.  
**Sebelum mulai:** Siapkan foto/gambar QRIS apotek di galeri HP (JPG/PNG, maksimal 5 MB).

1. Di layar **Pengaturan**, geser ke kartu **Pembayaran Non-Tunai (QRIS & Transfer)**. Jika belum pernah diunggah, tampil keterangan bahwa **QRIS belum diatur** beserta tombol **Unggah Gambar QRIS**.
2. **Ketuk** **Unggah Gambar QRIS** (atau **Ganti QRIS** untuk mengganti gambar lama, atau **Hapus QRIS** untuk melepas QRIS), pilih sumber **Galeri** atau **Kamera**, pilih gambar QRIS, lalu pastikan pratinjau QRIS tampil jelas.
3. Lengkapi **Nama Bank**, **Nomor Rekening**, dan **Atas Nama**, lalu **ketuk** **Simpan Semua Pengaturan**.
   - *Hasil:* Pesan hijau **Pengaturan berhasil disimpan.** tampil dan QRIS langsung aktif di layar **QRIS / E-Wallet** Kasir ([Tugas 2.4](#tugas-24-menerima-pembayaran-qris-debit-dan-transfer)).
${gambar('b6_04_pengaturan_qris', 'Kartu QRIS (Unggah / Ganti / Hapus) dan Rekening Bank Apotek di menu Pengaturan')}

**Selesai jika:** Pratinjau QRIS muncul jelas dan pesan berhasil tampil.  
**Jika ada masalah:** Jika QRIS belum diunggah Pemilik, layar pembayaran QRIS di Kasir akan menampilkan pemberitahuan agar Pemilik mengunggah QRIS di menu **Pengaturan**.

[↑ Kembali ke Daftar Isi](#daftar-isi)

---

## Bab 2 — Panduan Kasir

### Mengenal Layar Kasir

Sebelum melayani pembeli, kenali 4 bagian utama layar Kasir berikut ini:
${gambar('b2_00_kasir_mengenal', 'Empat bagian utama layar Kasir: kotak cari (1), penyaring golongan (2), tombol Pindai (3), dan navigasi bawah (4)')}

- **Bagian 1 — Kotak Pencarian:** Ketik nama obat untuk mencari cepat.
- **Bagian 2 — Penyaring Golongan:** Ketuk **Semua**, **Obat Bebas**, atau **Obat Keras** untuk menyaring daftar barang.
- **Bagian 3 — Tombol Pindai:** Memindai barcode kemasan obat dengan kamera HP atau mengetik kode manual.
- **Bagian 4 — Navigasi Bawah:** Berpindah cepat antara **Penjualan**, **Riwayat**, **Ditahan**, dan **Akun**.

### Tugas 2.1 — Menjual Obat Bebas dan Menerima Pembayaran Tunai

**Tujuan:** Melayani pembeli obat bebas (**Paracetamol 500 mg**, 2 strip, Rp9.000) dengan pembayaran tunai **Rp50.000** dan kembalian **Rp41.000**.  
**Sebelum mulai:** Anda sudah masuk sebagai **Kasir** di tab **Penjualan**.

1. **Ketik** \`Paracetamol\` di kotak pencarian, lalu **ketuk** kartu **Paracetamol 500 mg** dua kali agar jumlahnya menjadi \`2\` strip (Rp9.000).
   - *Hasil:* Kartu obat menampilkan angka \`2\` dan bilah keranjang hijau muncul di bawah layar.
${gambar('b2_01_cari_paracetamol', 'Cari Paracetamol 500 mg lalu ketuk kartu obat atau tombol + untuk menambah jumlah')}

2. **Ketuk** tombol **Lihat Keranjang** pada bilah hijau di bawah layar.
   - *Hasil:* Panel **Keranjang** terbuka menampilkan rincian barang, instruksi ambil batch FEFO, dan perhitungan **PPN 12%**.
${gambar('b2_02_bilah_keranjang', 'Ketuk Lihat Keranjang untuk memeriksa belanjaan dan instruksi ambil batch')}

3. **Baca** kotak instruksi hijau **Ambil: ... dari Batch ... · ED ...** (diperbesar pada gambar) untuk mengambil fisik obat dari batch kedaluwarsa terdekat, lalu **ketuk** tombol **Bayar Rp9.000**.
   - *Hasil:* Panel **Pembayaran** terbuka dengan pilihan metode **Tunai**, **QRIS / E-Wallet**, **Debit**, dan **Transfer**.
${gambar('b2_03_keranjang_fefo_bayar', 'Periksa instruksi ambil batch FEFO (diperbesar) dan rincian PPN 12%, lalu ketuk tombol Bayar')}

4. Pada metode **Tunai**, **ketuk** tombol nominal cepat **Rp50.000** (atau **Uang pas** jika uang pelanggan pas), periksa kotak hijau **Kembalian: Rp41.000**, lalu **ketuk** **Simpan Penjualan**.
   - *Hasil:* Penjualan tersimpan, stok FEFO berkurang otomatis, dan Struk Digital tampil.
${gambar('b2_04_bayar_tunai', 'Pada Pembayaran Tunai, ketuk Rp50.000, pastikan Kembalian Rp41.000 sesuai, lalu ketuk Simpan Penjualan')}

5. **Periksa** struk digital (nomor struk, metode **TUNAI**, **Paracetamol 500 mg (2x) Rp9.000**, **Uang Diterima Rp50.000**, **Kembalian Rp41.000**), **ketuk** **Cetak Lembar Ambil Barang (FEFO)** (nomor **1**) bila perlu, lalu **ketuk** **Transaksi Baru** (nomor **2**).
   - *Hasil:* Keranjang kembali kosong dan siap melayani pembeli berikutnya.
${gambar('b2_05_struk_tunai_hasil', 'HASIL: Struk digital tunai berhasil disimpan beserta tombol Cetak Lembar Ambil Barang (1) dan Transaksi Baru (2)')}

> **⚠ Perhatian:** Selalu ambil obat fisik dari nomor batch yang tertulis pada kotak instruksi hijau (metode FEFO) agar obat kedaluwarsa terdekat keluar terlebih dahulu.

**Selesai jika:** Muncul keterangan **Penjualan berhasil disimpan.** dan tanda **Stok FEFO otomatis dikurangi**.  
**Jika ada masalah:** Jika tombol **Simpan Penjualan** belum aktif, pastikan uang diterima yang dimasukkan minimal sama dengan total belanja.

### Tugas 2.2 — Menjual dengan Pindai Barcode, Ubah Jumlah, dan Hapus Barang

**Tujuan:** Memasukkan obat lewat pemindai barcode serta mengubah jumlah atau mengosongkan keranjang.

1. Dari layar Kasir ([Gambar 8](#gambar-8)), **ketuk** tombol **Pindai** (bagian bernomor **3**) lalu arahkan kamera ke barcode kemasan obat, atau pilih ketik kode manual jika kamera tidak membaca kemasan.
2. Untuk mengubah jumlah barang di panel **Keranjang** ([Gambar 11](#gambar-11)), **ketuk** tombol \`-\` atau \`+\` di samping nama obat. Untuk membatalkan seluruh isi keranjang, **ketuk** **Kosongkan Keranjang** di bagian bawah panel lalu setujui konfirmasi.
   - *Hasil:* Daftar keranjang dan total rupiah langsung diperbarui otomatis.

**Selesai jika:** Jumlah obat di keranjang sesuai dengan permintaan akhir pembeli.  
**Jika ada masalah:** Jika kamera tidak menyala, izinkan akses kamera pada pengaturan HP Android Anda atau gunakan kotak pencarian nama obat.

### Tugas 2.3 — Menahan Transaksi Lalu Melanjutkannya

**Tujuan:** Menjeda belanjaan pelanggan (**"Ibu baju merah"**) agar antrean di belakang tetap terlayani, lalu melanjutkannya kembali.  
**Sebelum mulai:** Obat milik pelanggan pertama sudah masuk ke keranjang.

1. Buka **Keranjang**, lalu **ketuk** tombol **Tahan** di bagian atas panel.
   - *Hasil:* Kotak dialog **Tahan Transaksi** muncul.
${gambar('b2_06_keranjang_tahan', 'Ketuk tombol Tahan di bagian atas panel Keranjang untuk menjeda transaksi')}

2. **Ketik** penanda pelanggan agar mudah diingat (contoh: \`Ibu baju merah\`), lalu **ketuk** tombol **Tahan**.
   - *Hasil:* Keranjang disimpan sementara tanpa memotong stok dan layar Kasir kembali kosong untuk melayani pembeli lain.
${gambar('b2_07_dialog_tahan_label', 'Ketik catatan pelanggan Ibu baju merah lalu ketuk Tahan')}

3. Saat pelanggan pertama kembali, **ketuk** tab **Ditahan** di menu bawah (perhatikan angka lencana merah pada ikonnya).
4. **Periksa** kartu **Ibu baju merah**, lalu **ketuk** **Lanjutkan** (atau ketuk **Hapus** jika pelanggan batal membeli).
   - *Hasil:* Seluruh isi belanjaan **Ibu baju merah** kembali masuk ke keranjang Kasir dan siap dibayar.
${gambar('b2_08_tab_ditahan_isi', 'HASIL: Tab Ditahan menampilkan kartu Ibu baju merah beserta tombol Lanjutkan dan Hapus')}

**Selesai jika:** Transaksi **Ibu baju merah** berhasil dilanjutkan ke keranjang dan dibayar sampai struk terbit.  
**Jika ada masalah:** Jika tab **Ditahan** kosong, berarti seluruh transaksi ditahan sudah dilanjutkan atau dihapus.

### Tugas 2.4 — Menerima Pembayaran QRIS, Debit, dan Transfer

**Tujuan:** Memproses pembayaran non-tunai sesuai pilihan pelanggan secara aman.  
**Sebelum mulai:** Anda sudah berada di panel **Pembayaran** setelah mengetuk tombol **Bayar**. Untuk QRIS, **QRIS harus sudah diunggah Pemilik** (lihat [Tugas P.2](#tugas-p2-mengunggah-mengganti-atau-menghapus-qris-rekening-bank)). Jika belum diunggah, layar Kasir menampilkan informasi bahwa QRIS belum diatur oleh Pemilik.

1. **Untuk QRIS / E-Wallet:** **Ketuk** tombol **QRIS / E-Wallet** pada panel pembayaran.
   - *Hasil:* Gambar kode QRIS resmi apotek tampil besar di layar.
${gambar('b2_09_pilih_qris', 'Ketuk pilihan QRIS / E-Wallet jika pelanggan membayar dengan dompet digital atau m-banking')}

2. **Minta** pelanggan memindai kode QRIS sebesar nominal yang tertera, pastikan bukti transfer berhasil di HP pelanggan atau mutasi apotek, lalu **ketuk** **Pembayaran Sudah Diterima**.
   - *Hasil:* Transaksi non-tunai tersimpan dan Struk Digital tampil.
${gambar('b2_10_panel_qris_konfirmasi', 'Tunjukkan kode QRIS kepada pelanggan lalu ketuk Pembayaran Sudah Diterima setelah uang masuk')}
${gambar('b2_13_struk_qris_hasil', 'HASIL: Struk digital berhasil disimpan untuk pembayaran QRIS')}

3. **Untuk Kartu Debit:** **Ketuk** tombol **Debit**, isi nama bank serta nomor persetujuan (approval) dari mesin EDC, lalu **ketuk** **Pembayaran Sudah Diterima**.
${gambar('b2_11_panel_debit', 'Panel pembayaran Debit dengan kolom nama bank dan nomor persetujuan EDC')}

4. **Untuk Transfer Bank:** **Ketuk** tombol **Transfer**, salin nomor rekening apotek untuk diberikan ke pelanggan, isi nama pengirim atau referensi bila perlu, lalu **ketuk** **Pembayaran Sudah Diterima**.
${gambar('b2_12_panel_transfer', 'Panel pembayaran Transfer menampilkan rekening resmi apotek dan tombol konfirmasi')}

> **⚠ Perhatian:** Untuk seluruh metode non-tunai (QRIS, Debit, Transfer), pastikan dana benar-benar sudah diterima sebelum mengetuk **Pembayaran Sudah Diterima**.

**Selesai jika:** Struk digital tampil dengan metode pembayaran yang benar (**QRIS**, **DEBIT**, atau **TRANSFER**).  
**Jika ada masalah:** Jika gambar QRIS belum muncul, minta Pemilik Apotek mengunggah QRIS di menu **Pengaturan** (lihat [Tugas 6.3](#tugas-63-mengunggah-qris-dan-mengisi-rekening-bank)).

### Tugas 2.5 — Menerima Resep Kertas & Menebus Obat Keras (Wajib Verifikasi Apoteker)

**Tujuan:** Melayani obat keras (lingkaran merah huruf **K**, contoh **Amoxicillin 500 mg**) sesuai aturan pelayanan kefarmasian (PMK 73/2016): **Kasir menerima resep kertas dan mengirim fotonya ke Apoteker, Apoteker mengkaji & memverifikasi, lalu Kasir menebus dari resep yang sudah diverifikasi**.  
**Sebelum mulai:** Pelanggan membawa resep dokter asli, atau Apoteker sudah memverifikasi resep tersebut di tab **Cek AI**.

1. **Ketuk** penyaring **Obat Keras**, lalu **ketuk** kartu **Amoxicillin 500 mg** (atau ketuk langsung tombol **Terima Resep dari Pelanggan** di bagian atas layar Kasir).
   - *Hasil:* Kotak peringatan **Obat keras wajib verifikasi Apoteker** muncul dengan dua pilihan: **Terima Resep dari Pelanggan** dan **Pilih Resep Terverifikasi**.
${gambar('b2_14_ketuk_obat_keras', 'Pilih penyaring Obat Keras lalu ketuk Amoxicillin 500 mg (logo K merah)')}
${gambar('b2_15_dialog_obat_keras', 'Dialog wajib verifikasi Apoteker: Terima Resep dari Pelanggan (1) atau Pilih Resep Terverifikasi (2)')}

2. Jika pelanggan baru menyerahkan resep kertas, **ketuk** **Terima Resep dari Pelanggan**, **ketik** **Nama Pasien** (contoh: \`Ibu Sari\`), **Nomor HP** (opsional), ambil **Foto Resep** lewat tombol **Kamera** (nomor **1**) atau **Galeri**, tambahkan catatan singkat bila perlu, lalu **ketuk** **Kirim ke Apoteker** (nomor **2**).
   - *Hasil:* Muncul pesan hijau **"Resep dikirim ke Apoteker. Tunggu hingga resep siap ditebus."** dan Apoteker langsung menerima notifikasi **Resep Masuk**.
${gambar('b2_16_terima_resep_pelanggan', 'Isi Nama Pasien, ambil Foto Resep lewat Kamera/Galeri (1), lalu ketuk Kirim ke Apoteker (2)')}

3. Setelah Apoteker selesai mengkaji dan memverifikasi resep ([Tugas 3.1](#tugas-31-mengkaji-resep-masuk-cek-interaksi-ai-verifikasi-atau-tolak)), **ketuk** kartu **Resep dari Apoteker Siap Ditebus** di atas layar Kasir, pilih resep pasien, lalu selesaikan pembayaran sampai struk terbit.

> **⚠ Perhatian:** Kasir tidak dapat mengisi data resep sendiri maupun menjual obat keras tanpa resep yang sudah diverifikasi Apoteker. Jika dicoba tanpa verifikasi, aplikasi otomatis menolak dengan pesan: *"Obat keras hanya bisa dijual dari resep yang sudah diverifikasi Apoteker."*

**Selesai jika:** Resep dari Apoteker berhasil ditebus hingga struk digital terbit.  
**Jika ada masalah:** Jika Apoteker menolak resep (misalnya foto buram atau ada interaksi obat berisiko tinggi), Kasir menerima notifikasi alasannya untuk disampaikan kepada pelanggan.

### Tugas 2.6 — Membaca Instruksi 2 Batch FEFO, Wajib Pindai Batch, dan Riwayat Transaksi

**Tujuan:** Memahami instruksi ambil batch jika stok terbagi ke 2 batch, cara pindai batch kemasan, serta mencetak ulang struk dari tab **Riwayat**.

1. **Instruksi FEFO 2 batch & Wajib Pindai:** Jika jumlah yang dibeli melebihi sisa stok batch pertama, kotak instruksi hijau di keranjang ([Gambar 11](#gambar-11)) otomatis menampilkan 2 baris (misal \`Ambil: 3 dari Batch A\` dan \`Ambil: 2 dari Batch B\`). Jika Pemilik mengaktifkan **Wajib pindai batch saat penjualan** ([Tugas 6.4](#tugas-64-mengaktifkan-wajib-pindai-batch-saat-penjualan)), pindai barcode batch pada dus kemasan; jika kemasan yang dipindai bukan batch FEFO, aplikasi menampilkan peringatan **"Bukan batch FEFO"** agar Anda memilih **Ambil yang benar** (atau **Gunakan batch ini** dengan menulis alasan jika batch FEFO fisik rusak/tidak ditemukan).
2. **Melihat Riwayat & Cetak Ulang Struk:** **Ketuk** tab **Riwayat** di menu bawah untuk melihat seluruh transaksi hari ini, lalu **ketuk** salah satu nomor faktur (\`PJ-...\`).
   - *Hasil:* Layar **Detail Transaksi** terbuka menampilkan rincian obat, batch terpakai, dan tombol cetak ulang struk.
${gambar('b2_17_kasir_riwayat', 'Ketuk salah satu baris transaksi hari ini pada tab Riwayat')}
${gambar('b2_18_detail_transaksi_hasil', 'HASIL: Detail Transaksi menampilkan rincian item, batch terpakai, dan tombol cetak ulang struk')}

**Selesai jika:** Anda dapat memeriksa detail transaksi dan mencetak ulang struk kapan pun diminta pelanggan.  
**Jika ada masalah:** Jika muncul pesan **"Stok batch berubah"** saat membayar (karena kasir lain baru saja mengambil batch yang sama), setujui instruksi batch terbaru yang ditampilkan aplikasi (lihat [Bab 7](#bab-7-jika-ada-masalah-tanya-jawab-singkat)).

[↑ Kembali ke Daftar Isi](#daftar-isi)

---

## Bab 3 — Panduan Apoteker (APA)

### Mengenal Layar Apoteker

Saat masuk sebagai **Apoteker** (\`apoteker1\`), layar bawah menampilkan 4 tab dengan fungsi yang berbeda dan tegas:
${gambar('b3_00_apa_mengenal', 'Empat tab Apoteker: Pengesahan pengurangan stok (1), Cek AI verifikasi resep (2), Near-expired (3), dan Lainnya (4)')}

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
${gambar('b3_01_cek_ai_form', 'Kartu Resep Masuk, formulir kajian resep (dokter, SIP, tanggal, obat), dan tombol Cek Interaksi AI')}

4. Jika aman, **ketuk** **Verifikasi & Kirim ke Kasir** agar resep muncul di layar Kasir sebagai **Resep dari Apoteker Siap Ditebus** ([Tugas 2.5](#tugas-25-menerima-resep-kertas-menebus-obat-keras-wajib-verifikasi-apoteker)). Jika berisiko tinggi atau foto tidak terbaca, **ketuk** **Tolak** dan wajib isi alasannya agar Kasir mendapat notifikasi untuk disampaikan kepada pelanggan.
5. Untuk meninjau riwayat seluruh resep, buka bagian **Riwayat** di tab **Cek AI** lalu saring berdasarkan **Siap Ditebus** (nomor **1**), **Ditebus**, atau **Ditolak** (nomor **2**).
   - *Hasil:* Seluruh resep terverifikasi maupun ditolak tercatat rapi.
${gambar('b3_03_riwayat_resep', 'HASIL: Riwayat Resep tersaring berdasarkan status Siap Ditebus (1) dan Ditolak (2)')}

> **⚠ Perhatian:** **Hasil AI adalah saran untuk membantu Apoteker. Keputusan tetap di tangan Apoteker.** AI tidak pernah memverifikasi resep secara otomatis.

**Selesai jika:** Resep aman berstatus **Siap Ditebus** di Kasir, atau resep berisiko tercatat **Ditolak** beserta alasannya.  
**Jika ada masalah:** Apoteker juga tetap dapat melayani sendiri untuk apotek kecil dengan alur yang sama (verifikasi dulu di **Cek AI**, lalu tebus di Kasir).

### Tugas 3.2 — Mengesahkan, Menolak, atau Mengembalikan Pengurangan Stok dari Gudang

**Tujuan:** Memeriksa dan memutuskan pengajuan pengurangan stok (obat rusak, kedaluwarsa, retur PBF, atau selisih opname) yang dikirim Staf Gudang.  
**Sebelum mulai:** Anda berada di tab **Pengesahan** (tab pertama Apoteker).

1. **Ketuk** penyaring **Menunggu** untuk melihat pengajuan pengurangan stok terbaru dari Staf Gudang, lalu **ketuk** salah satu kartu pengajuan.
   - *Hasil:* Layar **Detail Pengajuan** terbuka menampilkan perbandingan stok sistem vs stok fisik, jumlah selisih, alasan, dan foto bukti dari Gudang.
${gambar('b3_04_pengesahan_daftar', 'Pilih kartu pengajuan berstatus Menunggu pada tab Pengesahan untuk meninjau bukti dari Gudang')}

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
${gambar('b3_06_near_expired', 'Pantau sisa hari kedaluwarsa setiap batch pada tab Near-expired')}

2. **Ketuk** tab **Lainnya** di pojok kanan bawah untuk membuka **Kartu Stok** (nomor **1**), **Kepatuhan FEFO** (nomor **2**), atau **Stok & Barang** (nomor **3**).
   - *Hasil:* Apoteker dapat langsung memeriksa jejak mutasi per batch maupun laporan penyimpangan FEFO dari Kasir ([Tugas 6.5](#tugas-65-membuka-dan-membaca-kartu-stok-obat-serta-laporan-kepatuhan-fefo)).
${gambar('b3_07_apa_lainnya', 'Menu Lainnya Apoteker: Kartu Stok (1), Kepatuhan FEFO (2), dan Stok & Barang (3)')}

**Selesai jika:** Batch mendekati ED sudah dikoordinasikan dengan Staf Gudang untuk prioritas rak depan atau retur PBF.  
**Jika ada masalah:** Batas hari peringatan near-expired (bawaan 90 hari) dapat diubah oleh Pemilik di menu **Pengaturan**.

[↑ Kembali ke Daftar Isi](#daftar-isi)

---

## Bab 4 — Panduan Staf Gudang

### Mengenal Layar Staf Gudang

Saat masuk sebagai **Staf Gudang** (\`gudang1\`), layar bawah menampilkan 4 tab utama yang sesuai alur kerja gudang:
${gambar('b4_00_gudang_mengenal', 'Empat tab Staf Gudang: Penerimaan (1), Opname (2), Pengajuan pengurangan stok (3), dan Lainnya (4)')}

- **Bagian 1 — Tab Penerimaan:** Mencatat barang datang dari pemasok resmi (PBF) beserta nomor faktur, batch, dan ED.
- **Bagian 2 — Tab Opname:** Melakukan penghitungan stok fisik rak dan mengirim selisih ke Apoteker.
- **Bagian 3 — Tab Pengajuan:** Mengajukan **pengurangan stok** (rusak, kedaluwarsa, hilang, retur PBF) agar disahkan Apoteker — **bukan** untuk memesan obat ke PBF.
- **Bagian 4 — Tab Lainnya:** Membuka **Stok & Barang** (tambah obat, tab FEFO, impor CSV), **Kartu Stok**, **Surat Pesanan (SP)**, **Defekta**, **Notifikasi**, dan **Akun**.

### Tugas 4.1 — Menambah Obat Baru (Kode Otomatis) dan Menata Rak Memakai Tab FEFO

**Tujuan:** Mendaftarkan obat baru ke katalog apotek tanpa khawatir bentrok kode barang, serta menata posisi kotak obat di rak berdasarkan urutan kedaluwarsa terdekat.  
**Sebelum mulai:** Ketuk tab **Lainnya** → **Stok & Barang**.

1. Pada layar **Stok & Barang**, **ketuk** tombol tambah barang (nomor **1**) untuk membuka formulir obat baru.
${gambar('b4_01_master_barang', 'Layar Stok & Barang dengan tombol tambah barang (1) dan tab FEFO (2)')}

2. Perhatikan kolom **Kode Barang** yang otomatis bertuliskan **Dibuat otomatis saat disimpan** (hanya-baca — kode \`BRG-0001\`, \`BRG-0002\`, dst. dibuat otomatis saat Anda menyimpan agar tidak pernah bentrok). **Ketik** nama obat, pindai **Barcode Kemasan** (opsional), pilih golongan, satuan, harga jual, dan stok awal bila ada, lalu simpan. (Pada impor CSV, kolom \`kode\` juga opsional dan otomatis diisi bila kosong.)
${gambar('b4_01b_form_barang_kode_otomatis', 'Formulir Tambah Barang Baru: kolom Kode Barang hanya-baca bertuliskan Dibuat otomatis saat disimpan')}

3. Untuk menata rak sesuai urutan keluar FEFO, **ketuk** tab **FEFO** (nomor **2** pada gambar **Stok & Barang** di atas).
   - *Hasil:* Seluruh batch tampil urut dari tanggal kedaluwarsa (ED) terdekat beserta lokasi raknya. Letakkan batch urutan paling atas di posisi paling depan rak agar mudah diambil Kasir.

> **💡 Tips:** Setiap kali barang baru datang dengan tanggal ED lebih lama, selalu letakkan di **belakang** stok lama di rak.

**Selesai jika:** Obat baru tersimpan dengan kode otomatis \`BRG-xxxx\` dan susunan fisik rak mengikuti urutan tab **FEFO**.  
**Jika ada masalah:** Jika lokasi rak masih kosong, lengkapi kode rak melalui tombol ubah barang.

### Alur Pembelian ke Pemasok (PBF): Dari Defekta Sampai Lunas

> **ℹ Info:** Agar pemesanan obat tertib dan tidak membingungkan:  
> - **Defekta** = daftar obat yang stoknya menipis atau habis dan perlu dipesan lagi.  
> - **Surat Pesanan (SP)** = surat resmi apotek untuk memesan obat ke PBF, dipisah otomatis per golongan (Umum, OOT, Prekursor, Psikotropika, Narkotika) dan ditandatangani Apoteker Penanggung Jawab.

\`\`\`
Defekta (centang obat menipis) → Buat Surat Pesanan (SP) → Apoteker Tandatangani
→ Bagikan PDF SP ke PBF → Barang Datang → Penerimaan "Dari Surat Pesanan"
→ Pilih Cara Bayar (Tempo / Tunai / Transfer) → Utang Usaha (jika Tempo) → Bayar → Lunas
\`\`\`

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
${gambar('b4_02_penerimaan_form', 'Tab Penerimaan dengan pilihan Dari/Tanpa Surat Pesanan, Pemasok, Faktur, dan Cara Pembayaran (Tempo/Tunai/Transfer)')}

**Selesai jika:** Muncul pesan berhasil beserta ringkasan penerimaan dan saran penataan rak FEFO.  
**Jika ada masalah:** Jika kemasan hanya menulis bulan dan tahun ED (misal \`05/2028\`), masukkan tanggal terakhir bulan tersebut (\`31-05-2028\`).

### Tugas 4.3 — Melakukan Stok Opname Fisik

**Tujuan:** Mencocokkan jumlah fisik obat di rak dengan catatan aplikasi dan mengirim selisih ke Apoteker.  
**Sebelum mulai:** Buka tab **Opname**.

1. **Hitung** fisik setiap batch di rak. Jika jumlah fisik cocok dengan catatan aplikasi, **ketuk** **Sesuai** pada baris tersebut — atau **ketuk** **Tandai Semua Sesuai** jika seluruh rak sudah cocok.
2. Jika ada batch yang jumlah fisiknya berbeda (termasuk batch bertanda \`Dilaporkan tidak ditemukan di rak — wajib cek!\`), **ketik** jumlah fisik sebenarnya beserta keterangan selisihnya, lalu kirim hasil opname.
   - *Hasil:* Batch yang cocok tercatat sesuai, sedangkan selisih kurang otomatis terkirim sebagai pengajuan ke tab **Pengesahan** Apoteker ([Tugas 3.2](#tugas-32-mengesahkan-menolak-atau-mengembalikan-pengurangan-stok-dari-gudang)).
${gambar('b4_05_opname_isi', 'Gunakan tombol Tandai Semua Sesuai atau isi angka fisik sebenarnya jika menemukan selisih opname')}

**Selesai jika:** Layar **Hasil Stok Opname** tampil dan selisih kurang berstatus **Menunggu** pengesahan Apoteker.  
**Jika ada masalah:** Selalu tulis alasan selisih dengan jelas agar Apoteker tidak perlu mengembalikan pengajuan Anda.

### Tugas 4.4 — Mengajukan Pengurangan Stok (Rusak / Kedaluwarsa / Retur PBF)

**Tujuan:** Mengajukan pengurangan stok di luar penjualan agar stok apotek tetap akurat dan disahkan Apoteker.  
**Sebelum mulai:** Buka tab **Pengajuan**.

> **⚠ Perhatian:** Tab **Pengajuan** khusus untuk **pengurangan stok** (barang rusak, kedaluwarsa, hilang, atau retur ke PBF). Untuk memesan obat yang menipis ke PBF, gunakan **Lainnya** → **Defekta** dan **Surat Pesanan (SP)** ([Tugas 4.5](#tugas-45-memilih-obat-di-defekta-membuat-sp-tanda-tangan-apoteker-bagikan-pdf-ke-pbf)).

1. Pada tab **Pengajuan**, **ketuk** tombol **Ajukan** di pojok kanan bawah.
   - *Hasil:* Formulir **Ajukan Pengurangan Stok** terbuka.
${gambar('b4_06_pengajuan_daftar', 'Ketuk tombol Ajukan pada tab Pengajuan untuk melaporkan obat rusak, kedaluwarsa, atau retur PBF')}

2. **Pilih** alasan pengurangan, **Pilih Obat / Barang**, **Pilih Batch**, isi jumlah, unggah foto bukti, lalu **ketuk** **Kirim Pengajuan ke Apoteker**.
   - *Hasil:* Layar **Pengajuan Terkirim** tampil dan statusnya menjadi **Menunggu** di tab **Pengesahan** Apoteker. Jika Apoteker memilih **Kembalikan**, buka kartu berstatus **Dikembalikan**, perbaiki data/foto, lalu kirim ulang.
${gambar('b4_06b_pengajuan_form', 'Lengkapi formulir Ajukan Pengurangan Stok lalu ketuk Kirim Pengajuan ke Apoteker')}

**Selesai jika:** Pengajuan tercatat di daftar dan setelah disahkan Apoteker statusnya berubah menjadi **Disahkan**.  
**Jika ada masalah:** Pastikan foto bukti kerusakan atau kemasan kedaluwarsa terbaca jelas sebelum mengirim.

### Tugas 4.5 — Memilih Obat di Defekta, Membuat SP, Tanda Tangan Apoteker, & Bagikan PDF ke PBF

**Tujuan:** Membuat Surat Pesanan resmi langsung dari daftar obat menipis (**Defekta**), meminta tanda tangan Apoteker, lalu membagikan **PDF Surat Pesanan** ke PBF.  
**Sebelum mulai:** **Ketuk** tab **Lainnya** pada akun Staf Gudang.

1. Dari tab **Lainnya**, kenali 4 menu penting Gudang: **Stok & Barang** (nomor **1**), **Kartu Stok** (nomor **2**), **Surat Pesanan (SP)** (nomor **3**), dan **Defekta** (nomor **4**).
${gambar('b4_10_gudang_lainnya', 'Menu Lainnya Gudang: Stok & Barang (1), Kartu Stok (2), Surat Pesanan (3), dan Defekta (4)')}

2. **Ketuk** **Defekta**, centang obat yang stoknya menipis/habis (setiap baris menampilkan stok sekarang, stok minimum, dan **saran pesan**), lalu **ketuk** **Buat Surat Pesanan**. Aplikasi otomatis memisahkan SP sesuai golongan obat.
${gambar('b4_08a_defekta', 'Daftar Defekta dengan penjelasan awam, kotak centang, dan saran jumlah pesan')}

3. Buka **Surat Pesanan (SP)**: Apoteker mengetuk **Tandatangani Apoteker** (muncul konfirmasi dan pesan berhasil), lalu Gudang/Apoteker mengetuk **Bagikan PDF ke PBF** untuk mengirim dokumen **PDF SP** resmi ber-kop apotek dan SIPA ke PBF.
   - *Hasil:* Status SP berubah menjadi **Dikirim ke PBF**, dan saat barang datang langsung dipilih di **Penerimaan** → **Dari Surat Pesanan** ([Tugas 4.2](#tugas-42-menerima-barang-dari-pbf-dari-sp-tanpa-sp-tambah-obat-baru-cara-bayar)).
${gambar('b4_08b_surat_pesanan', 'HASIL: Layar Surat Pesanan (SP) dengan status, daftar item, tombol Tandatangani Apoteker, dan Bagikan PDF ke PBF')}

**Selesai jika:** Obat yang menipis sudah masuk ke Surat Pesanan (SP) dan siap dikirim ke pemasok.  
**Jika ada masalah:** Jika daftar **Defekta** kosong, berarti seluruh obat saat ini masih berada di atas batas stok minimum.

[↑ Kembali ke Daftar Isi](#daftar-isi)

---

## Bab 5 — Panduan Pemilik Apotek (Owner)

### Tugas 5.1 — Membaca Beranda dan Omzet Hari Ini

**Tujuan:** Memantau kesehatan usaha apotek dalam satu layar setiap pagi dan malam.  
**Sebelum mulai:** Masuk sebagai **Owner** (\`pemilik1\`).

1. **Periksa** 4 area utama di **Beranda**: kartu ringkasan **Omzet Hari Ini** (nomor **1** — ketuk untuk melihat rincian transaksi hari ini), tab **Laporan** (nomor **2**), tab **Keuangan** (nomor **3**), dan tab **Lainnya** (nomor **4**).
   - *Hasil:* Anda langsung mengetahui omzet hari ini, jumlah transaksi, obat menipis, dan obat mendekati ED tanpa membuka banyak layar.
${gambar('b5_01_owner_beranda', 'Beranda Pemilik: kartu Omzet (1), tab Laporan (2), tab Keuangan (3), dan tab Lainnya (4)')}

**Selesai jika:** Anda dapat membaca angka omzet hari ini dan peringatan stok dari Beranda.  
**Jika ada masalah:** Jika angka hari ini masih \`Rp0\`, pastikan kasir sudah mencatat penjualan hari ini.

### Tugas 5.2 — Membaca Laporan Operasional dan Mengunduh CSV

**Tujuan:** Menganalisis omzet, margin keuntungan, obat terlaris (Fast/Slow), dan golongan khusus per periode.

1. **Ketuk** tab **Laporan** di menu bawah.
2. **Pilih** rentang **Periode Laporan** (nomor **2**), tinjau rincian Omzet, Margin, Fast/Slow, dan Golongan Khusus, lalu **ketuk** **Unduh CSV** (nomor **1**) bila ingin mengolah data di Excel.
   - *Hasil:* File CSV laporan operasional tersimpan di HP Anda.
${gambar('b5_03_owner_laporan', 'Laporan Operasional dilengkapi tombol Unduh CSV (1) dan pilihan Periode Laporan (2)')}

**Selesai jika:** Angka omzet dan margin periode pilihan tampil lengkap dan file CSV berhasil diunduh.  
**Jika ada masalah:** Pastikan tanggal akhir periode tidak lebih awal dari tanggal mulai.

### Tugas 5.3 — Membaca Laba Rugi dan Neraca Saldo

**Tujuan:** Memantau keuntungan bersih apotek dan memastikan pembukuan selalu seimbang.

1. **Ketuk** tab **Keuangan** di menu bawah untuk melihat **Laba Rugi** (nomor **1**: Pendapatan, HPP, Laba Kotor, Beban, dan Laba Bersih).
${gambar('b5_04_keuangan_laba_rugi', 'Tab Keuangan menampilkan ringkasan Laba Rugi (1) dan akses tab Neraca Saldo (2)')}

2. **Ketuk** bagian **Neraca Saldo** (nomor **2**) untuk memastikan pembukuan apotek berstatus **Seimbang** (Total Debit = Total Kredit). Ketuk salah satu akun untuk melihat rincian Buku Besarnya.
   - *Hasil:* Status **Seimbang** memastikan seluruh transaksi penjualan, penerimaan, dan beban tercatat konsisten.
${gambar('b5_04b_keuangan_neraca', 'HASIL: Neraca Saldo kumulatif dengan status Seimbang (Total Debit sama dengan Total Kredit)')}

**Selesai jika:** Laba bersih bulan berjalan sudah ditinjau dan Neraca Saldo berstatus **Seimbang**.  
**Jika ada masalah:** Jika ingin melihat rincian per akun, ketuk **Buku Besar** di bagian **Lanjutan**.

### Tugas 5.3b — Memantau & Membayar Utang Usaha (PBF)

**Tujuan:** Memantau faktur pembelian tempo dari PBF beserta jatuh temponya dan mencatat pelunasan utang.  
**Sebelum mulai:** Buka tab **Keuangan** → bagian **Lanjutan** → **Utang Usaha (PBF)**.

1. **Periksa** kartu **Total Sisa Utang Usaha** (nomor **1**) serta daftar faktur. Faktur yang melewati batas waktu bertanda merah **Lewat jatuh tempo**, dan yang ≤ 7 hari lagi bertanda kuning **Jatuh tempo ≤ 7 hari**.
2. **Ketuk** tombol **Bayar** (nomor **2**) pada faktur yang hendak dibayar, isi jumlah bayar (tidak boleh melebihi sisa utang), pilih sumber **Transfer / Bank** atau **Kas Tunai**, lalu **ketuk** **Bayar**.
   - *Hasil:* Muncul pesan hijau **"Pembayaran Rp… untuk faktur … berhasil dicatat. Sisa utang Rp…"** dan jurnal pelunasan tercatat otomatis.
${gambar('b5_05_utang_usaha', 'HASIL: Layar Utang Usaha (PBF) menampilkan sisa utang (1), jatuh tempo, dan tombol Bayar (2)')}

**Selesai jika:** Status faktur berubah menjadi **Lunas** (atau **Sebagian** jika dicicil) dan sisa utang berkurang.

### Tugas 5.3c — Mencatat Pengeluaran / Pembelian Lain (Non-Obat)

**Tujuan:** Mencatat pembelian selain obat (kantong plastik, ATK, alat kebersihan, listrik, air, sewa) tanpa lewat menu Penerimaan Obat.  
**Sebelum mulai:** Buka tab **Keuangan** → bagian **Lanjutan** → **Catat Pengeluaran / Pembelian Lain**.

1. **Pilih** **Kategori Beban** (misal *Perlengkapan, Kantong Plastik, ATK & Kebersihan*), **ketik** **Jumlah (Rp)**, pilih **Tanggal Pengeluaran**, pilih **Dibayar Dari** (**Kas Tunai** atau **Bank / Rekening**), tulis keterangan, lampirkan foto nota (opsional), lalu **ketuk** **Simpan Pengeluaran**.
   - *Hasil:* Pengeluaran tercatat di riwayat dan jurnal akuntansi terbentuk otomatis.
${gambar('b5_06_pengeluaran_lain', 'Menu Catat Pengeluaran / Pembelian Lain (non-obat) dengan kategori beban dan tombol Simpan Pengeluaran')}

> **💡 Tips:** Untuk pembelian peralatan bernilai besar (misalnya kulkas obat atau komputer kasir), gunakan tautan **Aset Tetap** di bagian atas layar ini agar penyusutannya terhitung otomatis tiap bulan.

### Tugas 5.3d — Melakukan Tutup Periode Bulanan

**Tujuan:** Mengunci pembukuan satu bulan secara manual oleh Pemilik setelah seluruh transaksi bulan tersebut selesai diperiksa (biasanya tanggal 1–10 bulan berikutnya).  
**Sebelum mulai:** Buka tab **Keuangan** → bagian **Lanjutan** → **Tutup Periode**.

1. **Periksa** **Daftar Periksa Sebelum Tutup Periode** (nomor **1**): stok opname sudah dilakukan, tidak ada pengajuan stok menunggu, jurnal pajak sudah dicatat, dan penyusutan aset sudah dicatat. Setiap item bertanda ✓ (selesai) atau ⚠ (tautan langsung ke layarnya).
2. Pada periode bulan lalu (bulan yang sedang berjalan tidak bisa ditutup), **ketuk** **Tutup Periode** (nomor **2**), lalu konfirmasi di kotak dialog.
   - *Hasil:* Muncul pesan hijau **"Periode [Bulan Tahun] berhasil ditutup."** dan status periode berubah menjadi **Ditutup**.
${gambar('b5_07_tutup_periode', 'Layar Tutup Periode menampilkan penjelasan awam, Daftar Periksa (1), dan tombol Tutup Periode (2)')}

**Selesai jika:** Periode bulan lalu berstatus **Ditutup** sehingga transaksi bulan tersebut aman terkunci.

### Tugas 5.4 — Laporan Pajak Bulanan, Kompensasi PPN, dan PPh Final UMKM

**Tujuan:** Melihat rekap PPN Keluaran (12% × DPP 11/12) dan PPh Final UMKM (0,5%) serta mencatat jurnal pajaknya.

1. Dari tab **Keuangan**, buka bagian **Laporan Pajak**.
2. **Periksa** rincian **PPN** (nomor **1**) dan estimasi **PPh Final UMKM** (nomor **2**), lalu gunakan tombol catat jurnal kompensasi PPN atau jurnal PPh Final di akhir bulan.
   - *Hasil:* Kewajiban pajak bulanan tercatat rapi di pembukuan apotek tanpa perlu menghitung manual.
${gambar('b5_08_laporan_pajak', 'Laporan Pajak Bulanan menampilkan perhitungan PPN (1) dan PPh Final UMKM (2)')}

**Selesai jika:** Rekap PPN dan PPh Final bulanan sudah diperiksa dan jurnal akhir bulannya tercatat.  
**Jika ada masalah:** Jika apotek Anda bukan PKP, matikan sakelar **Status PKP (Pengusaha Kena Pajak)** di menu **Pengaturan** ([Tugas 6.2](#tugas-62-mengatur-status-pkp-npwp-apj-sipa-dan-tarif-pajak-dinamis)).

### Tugas 5.5 — Membaca AI Insight dan Bertanya ke Asisten AI

**Tujuan:** Mendapatkan prediksi kebutuhan stok 7 hari ke depan dan menanyakan ringkasan usaha secara cepat.

1. **Ketuk** tab **AI Insight** di menu bawah untuk melihat daftar obat yang diprediksi cepat habis berdasarkan riwayat penjualan.
2. **Ketuk** tombol **Asisten AI** (ditandai kotak oranye) lalu ketik pertanyaan singkat, misalnya \`Berapa omzet bulan ini?\`.
   - *Hasil:* Asisten AI langsung menjawab dengan angka omzet, jumlah transaksi, dan estimasi laba kotor bulan berjalan.
${gambar('b5_09_ai_insight', 'Tab AI Insight menampilkan prediksi stok 7 hari dan tombol Asisten AI')}

**Selesai jika:** Daftar saran belanja stok sudah dilihat dan pertanyaan Anda dijawab oleh Asisten AI.  
**Jika ada masalah:** Jika data belum muncul, ketuk tombol **Muat Ulang**.

### Tugas 5.6 — Mengelola Pengguna dan Melihat Jejak Audit

**Tujuan:** Menambah akun kasir/pegawai baru, menonaktifkan pegawai yang sudah keluar, dan memeriksa riwayat aktivitas penting.

1. **Ketuk** tab **Lainnya** milik Pemilik untuk melihat 4 menu utama: **Kartu Stok** (nomor **1**), **Kepatuhan FEFO** (nomor **2**), **Pengguna** (nomor **3**), dan **Pengaturan** (nomor **4**), serta **Jejak Audit** di bawahnya.
${gambar('b5_10_owner_lainnya', 'Menu Lainnya Pemilik: Kartu Stok (1), Kepatuhan FEFO (2), Pengguna (3), dan Pengaturan (4)')}

2. **Ketuk** **Pengguna**, lalu **ketuk** tombol tambah pengguna untuk mendaftarkan pegawai baru beserta perannya (Kasir, Apoteker, atau Staf Gudang), atau nonaktifkan akun pegawai yang sudah tidak bekerja.
${gambar('b5_10b_pengguna', 'Kelola Pengguna untuk menambah akun pegawai baru atau menonaktifkan akun lama')}

3. **Ketuk** **Jejak Audit** untuk melihat catatan waktu, nama petugas, dan rincian perubahan penting (pengesahan pengurangan stok, perubahan tarif pajak, penutupan periode).
   - *Hasil:* Seluruh aktivitas sensitif di apotek selalu dapat ditelusuri.
${gambar('b5_11_jejak_audit', 'HASIL: Jejak Audit mencatat riwayat setiap tindakan penting beserta waktu dan nama petugasnya')}

**Selesai jika:** Akun pegawai baru sudah aktif dan Jejak Audit dapat dibuka.  
**Jika ada masalah:** Pastikan username pegawai baru belum pernah dipakai akun lain.

[↑ Kembali ke Daftar Isi](#daftar-isi)

---

## Bab 6 — Pengaturan Apotek & Kartu Stok

### Tugas 6.1 — Mengubah Profil Apotek dan Teks Struk

**Tujuan:** Mengatur nama apotek, batas hari near-expired, serta teks kepala dan kaki struk belanja.  
**Sebelum mulai:** Masuk sebagai **Owner**, buka **Lainnya** → **Pengaturan**.

1. Pada kartu **Profil & Operasional Apotek**, ubah nama apotek, batas near-expired (1–365 hari), serta teks kepala/kaki struk (misalnya \`Terima kasih, semoga lekas sembuh\`).
2. **Geser** ke paling bawah lalu **ketuk** **Simpan Semua Pengaturan**.
   - *Hasil:* Pesan hijau **Pengaturan berhasil disimpan.** tampil dan nama/teks kaki struk terbaru langsung tercetak pada transaksi berikutnya (lihat panduan bergambar pada [Tugas P.1](#tugas-p1-mengisi-profil-apotek-status-pkp-apj-sipa)).

**Selesai jika:** Muncul pesan pengaturan berhasil disimpan.  
**Jika ada masalah:** Pastikan batas near-expired diisi angka antara 1 sampai 365.

### Tugas 6.2 — Mengatur Status PKP, NPWP, APJ, SIPA, dan Tarif Pajak Dinamis

**Tujuan:** Mengatur status PKP apotek, identitas Apoteker Penanggung Jawab (untuk kop Kartu Stok PDF), dan memperbarui tarif pajak jika regulasi berubah.

1. Di layar **Pengaturan**, geser ke bagian **Pajak & Apoteker Penanggung Jawab**, atur sakelar **Status PKP (Pengusaha Kena Pajak)**, isi **NPWP**, **Nama Apoteker Penanggung Jawab (APJ)**, dan **Nomor SIPA**, lalu simpan.
2. Jika pemerintah mengubah tarif PPN atau PPh Final di masa depan, **ketuk** **Atur Tarif & Riwayat Pajak** lalu **ketuk** tombol tambah tarif baru, pilih tanggal mulai berlaku, lihat pratinjau perhitungannya, lalu simpan.
   - *Hasil:* Tarif pajak baru otomatis aktif pada tanggal berlakunya tanpa menunggu pembaruan aplikasi.
${gambar('b6_03_tarif_pajak', 'Pengaturan Tarif & Riwayat Pajak Dinamis untuk menyesuaikan tarif PPN/PPh saat aturan berubah')}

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
${gambar('b6_05_pengaturan_wajib_pindai', 'Aktifkan sakelar Wajib pindai batch saat penjualan untuk pengawasan FEFO lebih ketat')}

**Selesai jika:** Sakelar aktif dan pengaturan berhasil disimpan.  
**Jika ada masalah:** Jika lupa mengetuk **Simpan Semua Pengaturan**, perubahan sakelar tidak akan tersimpan saat keluar layar.

### Tugas 6.5 — Membuka dan Membaca Kartu Stok Obat serta Laporan Kepatuhan FEFO

**Tujuan:** Memeriksa riwayat masuk/keluar/sisa per obat maupun per batch, mengunduh dokumen resmi PDF/CSV (standar Permenkes 73/2016), dan memantau kepatuhan FEFO.  
**Sebelum mulai:** Masuk sebagai **Owner**, **Apoteker**, atau **Gudang**, lalu buka **Lainnya** → **Kartu Stok**.

1. **Pilih** obat (atau ketuk **Ganti**), pilih semua batch atau satu batch tertentu, dan atur rentang tanggal.
2. **Periksa** bagian **Saldo awal periode** (nomor **3**) dan tanda hijau **Sesuai FEFO** (nomor **4**) pada setiap transaksi keluar. Baris yang menyimpang akan bertanda **Bukan FEFO** beserta alasannya.
3. **Ketuk** **Unduh PDF** (nomor **1**) untuk berkas siap cetak ber-kop apotek dan SIPA, atau **Unduh CSV** (nomor **2**) untuk Excel.
   - *Hasil:* Berkas Kartu Stok siap digunakan untuk arsip maupun pemeriksaan Dinas Kesehatan / BPOM.
${gambar('b6_06_kartu_stok', 'Kartu Stok Obat: Unduh PDF (1), Unduh CSV (2), Saldo awal periode (3), dan bukti Sesuai FEFO (4)')}

4. Untuk melihat tingkat kedisiplinan FEFO seluruh apotek, buka **Lainnya** → **Kepatuhan FEFO**.
   - *Hasil:* Persentase kepatuhan FEFO dan daftar batch yang perlu dicek opname tampil lengkap.
${gambar('b6_06b_kepatuhan_fefo', 'HASIL: Laporan Kepatuhan FEFO menampilkan persentase kepatuhan dan batch yang perlu cek opname')}

**Selesai jika:** Saldo akhir Kartu Stok cocok dengan stok sistem dan dokumen PDF/CSV berhasil diunduh.  
**Jika ada masalah:** Jika kop PDF belum mencantumkan nama APJ/SIPA, lengkapi dulu di [Tugas 6.2](#tugas-62-mengatur-status-pkp-npwp-apj-sipa-dan-tarif-pajak-dinamis).

### Tugas 6.6 — Mencadangkan Data, Menghapus Data Contoh, dan Menghubungkan ke Server

**Tujuan:** Mengamankan salinan data, membersihkan data latihan sebelum dipakai sungguhan, atau menghubungkan HP ke server apotek.

1. **Cadangkan / Pulihkan / Hapus Data Contoh:** Di bagian paling bawah layar **Pengaturan**, Anda dapat membuat salinan cadangan data untuk dipindahkan ke HP lain, membuat ulang data demo, atau menghapus seluruh data contoh (ketik \`HAPUS\` saat diminta konfirmasi) sebelum mulai mencatat transaksi apotek sungguhan.
2. **Menghubungkan ke Server Apotek:** Jika apotek memakai beberapa HP bersama-sama, pada layar awal pilih **Hubungkan ke Server**, lalu masukkan alamat server yang diberikan oleh tim IT apotek dan lakukan tes koneksi sebelum masuk akun.
${gambar('b6_09_hubungkan_server', 'Pilih Hubungkan ke Server pada layar awal jika apotek memakai beberapa HP secara bersama')}

**Selesai jika:** Salinan cadangan tersimpan aman atau tes koneksi ke server apotek berhasil.  
**Jika ada masalah:** Jika tes koneksi server gagal, pastikan HP tersambung ke Wi-Fi apotek yang sama dengan komputer server.

[↑ Kembali ke Daftar Isi](#daftar-isi)

---

## Bab 7 — Jika Ada Masalah (Tanya Jawab Singkat)

Berikut contoh pesan kesalahan nyata yang mungkin muncul di layar beserta cara cepat mengatasinya:

### Masalah 7.1 — Username atau Kata Sandi Salah

Jika muncul kotak merah peringatan kesalahan masuk seperti gambar di bawah, **ketuk** **Tampilkan** di kolom kata sandi untuk memastikan huruf besar/kecil tidak keliru dan tidak ada spasi tambahan di akhir, lalu **ketuk** **Masuk** kembali.
${gambar('b7_01_galat_sandi_salah', 'Contoh pesan galat saat username atau kata sandi keliru pada layar Masuk')}

### Masalah 7.2 — Gagal Memuat Data atau Koneksi Terputus

Jika layar menampilkan pesan kegagalan memuat data seperti gambar di bawah, periksa sambungan Wi-Fi/internet HP Anda lalu **ketuk** tombol **Coba Lagi**.
${gambar('b7_02_galat_coba_lagi', 'Contoh layar gagal memuat data beserta tombol Coba Lagi')}

### Ringkasan Cepat Masalah Lainnya

| Masalah yang Muncul | Penyebab Paling Sering | Cara Mengatasi |
|---|---|---|
| Dialog **Obat keras wajib verifikasi Apoteker** ([Gambar 23](#gambar-23)) | Ada obat berlogo K merah di keranjang tanpa resep terverifikasi | Ketuk **Terima Resep dari Pelanggan** untuk memfoto resep dan kirim ke Apoteker, atau **Pilih Resep Terverifikasi** jika sudah disetujui Apoteker. |
| Peringatan **Stok tidak cukup** | Jumlah yang diminta melebihi stok layak jual (belum kedaluwarsa) | Kurangi jumlah di keranjang atau cek tab **Near-expired** / **Opname**. |
| Dialog **Stok batch berubah** | Kasir lain baru saja mengambil batch yang sama di waktu bersamaan | Baca instruksi batch terbaru yang muncul lalu ketuk **Konfirmasi & Lanjutkan**. |
| Peringatan **Bukan batch FEFO** saat pindai | Kemasan yang dipindai bukan batch kedaluwarsa terdekat | Pilih **Ambil yang benar** sesuai rak, atau pilih **Gunakan batch ini** dan tulis alasan jelas. |
| Pesan **QRIS apotek belum diatur** | Pemilik belum mengunggah foto QRIS | Minta Pemilik membuka **Pengaturan** → unggah QRIS → **Simpan Semua Pengaturan** ([Tugas 6.3](#tugas-63-mengunggah-qris-dan-mengisi-rekening-bank)). |
| Tombol simpan **Jurnal Manual** nonaktif | Total Debit belum sama dengan total Kredit | Periksa kembali nominal baris Debit dan Kredit sampai selisihnya \`Rp0\`. |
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
| **Kasir** | \`kasir1\` | \`Demo12345\` | Melayani obat bebas & keras, FEFO, Tahan transaksi, Tunai/QRIS/Debit/Transfer, struk |
| **Apoteker (APA)** | \`apoteker1\` | \`Demo12345\` | Pengesahan pengurangan stok, Cek AI verifikasi resep, Near-expired, Kartu Stok |
| **Staf Gudang** | \`gudang1\` | \`Demo12345\` | Penerimaan PBF, Opname, Pengajuan pengurangan stok, Tab FEFO, Defekta, Surat Pesanan |
| **Pemilik (Owner)** | \`pemilik1\` | \`Demo12345\` | Beranda, Laporan, Keuangan, Pajak, AI Insight, Pengguna, Jejak Audit, Pengaturan |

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

1. **Kasir:** \`docs/manual/kartu-ringkas/kartu-ringkas-kasir.pdf\`
2. **Apoteker (APA):** \`docs/manual/kartu-ringkas/kartu-ringkas-apoteker.pdf\`
3. **Staf Gudang:** \`docs/manual/kartu-ringkas/kartu-ringkas-gudang.pdf\`
4. **Pemilik Apotek (Owner):** \`docs/manual/kartu-ringkas/kartu-ringkas-owner.pdf\`

[↑ Kembali ke Daftar Isi](#daftar-isi)

---

## Lampiran F — Potongan Source Code

Lampiran ini menampilkan potongan kode inti logika bisnis PharmaPOS yang diambil otomatis dari repositori pada commit \`${kodeData.commit}\` (tanpa menyertakan kode login, autentikasi, kata sandi, token, maupun berkas rahasia).
`);

// Tambahkan 10 potongan source code otomatis dari lampiran_kode.json
for (const p of kodeData.potongan) {
  const bernomor = p.kode
    .split(/\r?\n/)
    .map((ln, idx) => `${String(p.baris_mulai + idx).padStart(4, ' ')} | ${ln}`)
    .join('\n');
  // Sesuaikan tautan internal agar cocok persis dengan slugify()
  const penjelasanRapi = p.penjelasan
    .replace('#tugas-210--membaca-instruksi-ambil-batch-fefo-2-batch', '#tugas-26-membaca-instruksi-2-batch-fefo-wajib-pindai-batch-dan-riwayat-transaksi')
    .replace('#tugas-66--membuka-dan-membaca-kartu-stok-obat', '#tugas-65-membuka-dan-membaca-kartu-stok-obat-serta-laporan-kepatuhan-fefo')
    .replace('#tugas-26--menjual-obat-keras-dengan-mengisi-data-resep', '#tugas-25-menerima-resep-kertas-menebus-obat-keras-wajib-verifikasi-apoteker')
    .replace('#tugas-214--menangani-peringatan-stok-batch-berubah', '#bab-7-jika-ada-masalah-tanya-jawab-singkat')
    .replace('#tugas-58--laporan-pajak-bulanan-kompensasi-ppn-dan-pph-final', '#tugas-54-laporan-pajak-bulanan-kompensasi-ppn-dan-pph-final-umkm')
    .replace('#tugas-31--memverifikasi-resep-yang-aman', '#tugas-31-mengkaji-resep-masuk-cek-interaksi-ai-verifikasi-atau-tolak')
    .replace('#tugas-32--membaca-peringatan-interaksi-dan-menolak-resep', '#tugas-31-mengkaji-resep-masuk-cek-interaksi-ai-verifikasi-atau-tolak')
    .replace('#tugas-54--membaca-laba-rugi-dan-neraca-saldo', '#tugas-53-membaca-laba-rugi-dan-neraca-saldo')
    .replace('#tugas-211--memindai-batch-kemasan-dan-menangani-peringatan-bukan-batch-fefo', '#tugas-26-membaca-instruksi-2-batch-fefo-wajib-pindai-batch-dan-riwayat-transaksi')
    .replace('#tugas-34--mengesahkan-pengurangan-stok-dari-gudang', '#tugas-32-mengesahkan-menolak-atau-mengembalikan-pengurangan-stok-dari-gudang');

  isiBab.push(`### ${p.kode_subbab} ${p.judul}

${penjelasanRapi}

**Lokasi berkas:** \`${p.berkas}\`, baris ${p.baris_mulai}–${p.baris_selesai} (commit \`${kodeData.commit}\`).

\`\`\`${p.bahasa}
${bernomor}
\`\`\`
`);
}
isiBab.push(`[↑ Kembali ke Daftar Isi](#daftar-isi)\n`);

const tubuhDokumen = isiBab.join('\n');

// Bangun Daftar Isi otomatis dari semua heading ## dan ### di tubuhDokumen
const tocLines = [];
let noBab = 0;
for (const ln of tubuhDokumen.split(/\r?\n/)) {
  const m2 = ln.match(/^##\s+(.+)$/);
  if (m2) {
    noBab++;
    const judul = m2[1].trim();
    tocLines.push(`${noBab}. [${judul}](#${slugify(judul)})`);
  } else {
    const m3 = ln.match(/^###\s+(.+)$/);
    if (m3) {
      const judul = m3[1].trim();
      tocLines.push(`   - [${judul}](#${slugify(judul)})`);
    }
  }
}

// Bangun Daftar Gambar otomatis dengan tautan klik ke #gambar-N
const figTableLines = [
  '| No | Gambar | Keterangan |',
  '|---|---|---|',
  ...daftarGambar.map((g) => `| [Gambar ${g.no}](#gambar-${g.no}) | \`${g.id}.png\` | ${g.keterangan} |`),
];

const finalMd = `# Buku Panduan Pengguna PharmaPOS

**Aplikasi Kasir, Stok Obat (FEFO), dan Keuangan Apotek**

- **Versi Aplikasi:** 1.0.0
- **Tanggal Pembaruan:** 16 Desember 2026
- **Peran Pengguna:** Kasir · Apoteker (APA) · Staf Gudang · Pemilik Apotek (Owner)
- **Format Dokumen:** Markdown, Microsoft Word (\`.docx\`), dan PDF (\`.pdf\`) siap cetak A4

---

## Daftar Isi

${tocLines.join('\n')}

---

## Daftar Gambar

${figTableLines.join('\n')}

---

${tubuhDokumen}`;

fs.writeFileSync(outMdPath, finalMd, 'utf-8');
console.log(
  `BERHASIL susun MANUAL-BOOK-PHARMAPOS.md (${noBab} bagian utama, ${daftarGambar.length} gambar bertautan, ${kodeData.jumlah} potongan kode Lampiran F)`,
);
