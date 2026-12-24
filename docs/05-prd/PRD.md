---
judul: PRD PharmaPOS (Sistem Kasir, Persediaan, dan Akuntansi Apotek)
versi: 0.9.0
status: draf untuk ditinjau
tanggal: 2026-12-23
penyusun: Tim Fourward (D3SIA-48-03)
klien: Apotek binaan KADIN Bengkalis, Riau
dokumen_terkait:
  - MP2 Rich Picture
  - MP4 Siklus Akuntansi pada Alur Proses Bisnis
  - MP5 BPMN
  - MP6 Use Case Diagram
  - MP7 ERD dan Class Diagram
  - MP8 Sequence Diagram
---

# PRD PharmaPOS

## 1. Ringkasan

PharmaPOS adalah aplikasi Android untuk apotek yang mencatat penjualan, resep, pembelian ke PBF, dan stok per batch, lalu menyusun jurnal dan laporan keuangan dari transaksi tersebut. Studi kasusnya adalah apotek binaan KADIN Bengkalis, tetapi aplikasinya dapat dipakai apotek lain. Dokumen ini mencakup **rilis 1**: penjualan lunas, verifikasi resep, pembelian, persediaan FEFO, serta laporan penjualan dan keuangan.

Letak isi minimum yang diminta tugas MP3:

| Ketentuan tugas | Bab |
| --- | --- |
| Overview & Purpose | 1, 2, 3 |
| User Roles | 4 |
| Core Features & User Stories | 6.1, 7 |
| Alur Proses | 6.2 |
| Panduan UI/UX | 10.3 |
| Desain Database | 11 |
| Constraints & Out of Scope | 5.2, 10.1 |

## 2. Latar Belakang dan Pernyataan Masalah

Apotek binaan KADIN Bengkalis masih memakai buku register, Buku Defekta, dan rekap manual. Catatan stok sering berbeda dengan fisik, obat kedaluwarsa lolos di rak, dan laporan bulanan terlambat.

> "Selisih stok itu hampir tiap minggu ketemu, biasanya pas stock opname." (W1-K04)

| ID | Masalah | Bukti | Status |
| --- | --- | --- | --- |
| T-01 | Laporan omzet baru dapat dilihat 1–2 minggu setelah akhir bulan | W1-K07 | Terkonfirmasi |
| T-02 | Selisih stok fisik dan catatan ditemukan hampir tiap minggu | W1-K04 | Terkonfirmasi |
| T-03 | Kerugian obat kedaluwarsa Rp500.000–Rp2.000.000 per bulan per apotek | W1-K05, W1-K06 | Terkonfirmasi |
| T-04 | Nota pembelian dari PBF tercecer sehingga pembelian tidak tercatat lengkap | W1-K08 | Terkonfirmasi |
| T-05 | Piutang pelanggan lupa dicatat sehingga nilainya tidak diketahui | W1-K08 | Terkonfirmasi |
| T-06 | Sebagian selisih stok diduga berasal dari obat keluar tanpa otorisasi | Disimpulkan dari W1-K04 | Dugaan |
| T-07 | Kerugian obat sepi peminat diduga lebih besar dari perkiraan karena telat diretur | Disimpulkan dari W1-K06 | Dugaan |

Temuan tambahan dari analisis MP4 dan MP5:

| ID | Celah | Sumber |
| --- | --- | --- |
| C-01 | Faktur PBF tidak diarsipkan saat barang diterima | MP4 Tugas 6 no. 1 |
| C-02 | Penjualan kredit tidak memiliki dokumen bernomor | MP4 Tugas 6 no. 2 |
| C-03 | Tidak ada daftar obat mendekati kedaluwarsa | MP4 Tugas 6 no. 3 |
| C-04 | Resep ditulis di buku register fisik yang dapat hilang | MP5 Proses 1 no. 3 |
| C-05 | Pemesanan lewat WhatsApp atau telepon tidak meninggalkan riwayat | MP5 Proses 2 no. 3 |
| C-06 | Obat bebas dijual tanpa pemeriksaan interaksi obat | MP5 Proses 1 no. 2 |

## 3. Tujuan dan Ukuran Keberhasilan

Kolom target adalah usulan tim dan belum disetujui klien (lihat IT-01).

| ID | Tujuan | Kondisi sekarang | Target rilis 1 | Cara ukur |
| --- | --- | --- | --- | --- |
| KB-01 | Laporan bulanan tersedia lebih awal | 7–14 hari setelah akhir bulan | Paling lambat 3 hari setelah akhir bulan | Selisih tanggal akhir bulan dan tanggal laporan terbit |
| KB-02 | Selisih stok berkurang | Hampir tiap minggu | Paling banyak 1 kejadian per bulan | Jumlah opname yang menghasilkan selisih |
| KB-03 | Kerugian obat kedaluwarsa turun | Rp500.000–Rp2.000.000 per bulan | Paling banyak Rp500.000 per bulan | Saldo akun 5130 tiap bulan |
| KB-04 | Seluruh pembelian memiliki bukti | Nota sering tercecer | 100% penerimaan memiliki foto faktur | Jumlah penerimaan berfoto dibagi seluruh penerimaan |

## 4. Pengguna dan Peran

| Peran | Tugas di sistem | Kemampuan teknis | Frekuensi |
| --- | --- | --- | --- |
| Kasir | Mencatat penjualan, menerima pembayaran, mengirim foto resep | Dasar | Tiap jam |
| Apoteker | Memverifikasi resep, memeriksa interaksi obat, menandatangani SP, mengesahkan pengurangan stok | Menengah | Harian |
| Staf Gudang | Membuat SP, menerima barang, stok opname, mengajukan pengurangan stok | Dasar | Harian |
| Pemilik | Membaca laporan, menutup periode, mengatur pengguna dan profil apotek | Dasar | Harian |

Hak akses rilis 1 (B = boleh, L = lihat saja, — = tidak boleh):

| Fungsi | Kasir | Apoteker | Staf Gudang | Pemilik |
| --- | :---: | :---: | :---: | :---: |
| Mencatat penjualan | B | — | — | — |
| Riwayat penjualan | L (miliknya) | L | — | L |
| Mengirim foto resep | B | — | — | — |
| Memverifikasi atau menolak resep | — | B | — | B* |
| Membuat Surat Pesanan | — | — | B | B |
| Menandatangani Surat Pesanan | — | B | — | — |
| Mencatat penerimaan barang | — | L | B | L |
| Stok opname | — | L | B | L |
| Mengajukan pengurangan stok | — | L | B | L |
| Mengesahkan pengurangan stok | — | B | — | — |
| Kartu stok | — | L | L | L |
| Laporan penjualan dan keuangan | — | — | — | L |
| Menutup periode akuntansi | — | — | — | B |
| Pengguna dan pengaturan apotek | — | — | — | B |

\* Pemilik hanya boleh memutuskan resep bila ia tercatat sebagai apoteker penanggung jawab (AB-03).

Pemisahan tugas: pembuat SP tidak boleh menandatangani SP yang sama, dan pengaju pengurangan stok tidak boleh mengesahkan pengajuannya sendiri.

## 5. Lingkup

### 5.1 Termasuk

- Masuk ke sistem dan hak akses empat peran.
- Penjualan obat bebas dan obat resep yang dibayar lunas.
- Pengiriman foto resep, pemeriksaan interaksi obat, dan verifikasi apoteker.
- Daftar defekta, Surat Pesanan, penerimaan barang, dan utang ke PBF.
- Stok per batch, near-expired, opname, pengurangan stok, dan kartu stok.
- Jurnal otomatis, laporan penjualan, laba rugi, neraca saldo, dan neraca.

### 5.2 Tidak Termasuk (rilis ini)

Kebutuhan bernomor pada tabel ini berprioritas **[Won't]** untuk rilis 1. Nomornya tetap disimpan dan tidak dipakai ulang.

| ID | Kebutuhan yang ditunda | Asal | Pengganti pada rilis 1 |
| --- | --- | --- | --- |
| KF-103 | AI membaca isi resep dari foto | C-04; UC-03 langkah 2 | Apoteker mengetik data resep sambil melihat foto (UC-03 alur 2E) |
| KF-148 | Pemeriksaan interaksi berjalan otomatis di kasir berdasarkan riwayat pembelian | C-06; UC-02 | Apoteker menjalankan pemeriksaan (KF-102) |
| KF-149 | Konfirmasi QRIS otomatis dari payment gateway dan pembatalan setelah 15 menit | UC-01 langkah 10–11, 11E | QRIS statis apotek, kasir memeriksa dana masuk |
| KF-150 | Pengiriman struk otomatis lewat WhatsApp Business API | UC-01 langkah 13 | Kasir membagikan struk dari perangkat (KF-107) |
| KF-151 | Persetujuan apoteker atas setiap penerimaan barang | UC-05 | Apoteker menandatangani SP sebelum barang dipesan (KF-128) |
| KF-152 | Penjualan kredit dan kartu piutang | T-05; C-02 | Penjualan wajib lunas (KF-120) |
| KF-153 | Retur obat dari pelanggan | W1-K10 | Dicatat manual seperti sekarang |
| KF-154 | Laporan Perubahan Ekuitas dan Arus Kas | MP4 Tugas 1 | Laba rugi, neraca saldo, dan neraca |

Hal lain yang tidak dikerjakan: klaim BPJS, pengiriman data langsung ke sistem pemerintah, aplikasi iOS, dan penggajian per karyawan.

### 5.3 Asumsi

- Setiap apotek memiliki satu apoteker penanggung jawab yang memiliki akun sendiri.
- Metode persediaan yang dipakai adalah perpetual, sesuai MP4 Tugas 1.
- Status PKP berbeda antarapotek, sehingga menjadi pengaturan dan bukan nilai tetap.
- Transaksi BPJS di bawah 5% (W1-K09), sehingga tidak menjadi prioritas.

## 6. Kebutuhan Pengguna dan Alur Proses

### 6.1 Kebutuhan Pengguna

- **KP-01** Sebagai kasir, saya ingin total belanja dan kembalian dihitung sistem, agar tidak salah hitung saat antrean panjang. *(asal: T-02)*
- **KP-02** Sebagai kasir, saya ingin tahu batch mana yang harus diambil, agar obat yang lebih dulu kedaluwarsa keluar lebih dulu. *(asal: T-03)*
- **KP-03** Sebagai apoteker, saya ingin memeriksa resep sebelum obat keras dijual, agar pasien menerima obat yang sesuai. *(asal: C-04)*
- **KP-04** Sebagai apoteker, saya ingin melihat peringatan interaksi obat, agar dapat memutuskan obat boleh diserahkan atau tidak. *(asal: C-06)*
- **KP-05** Sebagai staf gudang, saya ingin melihat daftar obat yang stoknya di bawah minimum, agar pesanan ke PBF tidak bergantung pada Buku Defekta. *(asal: C-05)*
- **KP-06** Sebagai staf gudang, saya ingin menyimpan foto faktur bersama data penerimaan, agar nota tidak hilang. *(asal: T-04)*
- **KP-07** Sebagai apoteker, saya ingin mengesahkan setiap pengurangan stok, agar tidak ada obat keluar tanpa penanggung jawab. *(asal: T-06)*
- **KP-08** Sebagai pemilik, saya ingin membaca laba rugi tanpa menunggu rekap manual, agar dapat mengambil keputusan pembelian lebih awal. *(asal: T-01)*
- **KP-09** Sebagai pemilik, saya ingin melihat obat yang mendekati kedaluwarsa, agar masih sempat diretur ke PBF. *(asal: T-03, T-07)*

### 6.2 Alur Proses Utama

**Alur A: penjualan obat bebas (UC-01)**

1. Kasir mencari obat atau memindai barcode, lalu mengisi jumlah.
2. Sistem menampilkan harga, golongan, subtotal, dan batch yang harus diambil menurut FEFO.
3. Kasir membuka keranjang dan memilih cara pembayaran.
4. Kasir mengisi uang diterima (tunai) atau memastikan dana masuk (nontunai).
5. Sistem menyimpan penjualan, mengurangi stok, dan membentuk jurnal dalam satu transaksi.
6. Sistem menampilkan struk yang dapat dicetak atau dibagikan.

Pengecualian: stok kurang, uang kurang, atau alokasi batch berubah menyebabkan penyimpanan ditolak. Stok dan jurnal tidak berubah.

**Alur B: penjualan obat resep (UC-01, UC-03)**

1. Kasir memotret resep, mengisi nama pasien, lalu mengirimkannya ke apoteker.
2. Apoteker membuka foto resep dan mengisi dokter, obat, dosis, serta jumlah.
3. Apoteker menjalankan pemeriksaan interaksi obat.
4. Apoteker menyetujui resep, atau menolaknya dengan alasan.
5. Kasir memilih resep yang disetujui, lalu melanjutkan ke Alur A langkah 3.

**Alur C: pembelian ke PBF (UC-04)**

1. Sistem menampilkan daftar obat yang stoknya sama dengan atau di bawah stok minimum.
2. Staf gudang memilih obat dan membuat Surat Pesanan (SP).
3. Apoteker menandatangani SP secara digital.
4. Staf gudang membagikan SP ke PBF dalam bentuk PDF.
5. Saat barang datang, staf gudang mencatat faktur, nomor batch, tanggal kedaluwarsa, dan jumlah, lalu mengunggah foto faktur.
6. Sistem mencocokkan jumlah dengan SP, menambah stok, membentuk jurnal, dan mencatat utang bila pembayarannya tempo.

**Alur D: pengurangan stok (menutup T-02, T-03, T-06)**

1. Staf gudang menghitung fisik saat opname, atau menemukan obat rusak atau kedaluwarsa.
2. Staf gudang mengajukan pengurangan beserta alasannya.
3. Apoteker mengesahkan atau menolak pengajuan.
4. Setelah disahkan, sistem mengurangi stok dan membentuk jurnal beban.

## 7. Kebutuhan Fungsional

Nomor KF-101 sampai KF-115 berasal dari MP6. Nomor KF-116 dan seterusnya ditambahkan pada PRD ini.

### 7.1 Akun dan Hak Akses

- **KF-116** [Must] Sistem harus menolak permintaan pengguna terhadap fungsi yang tidak diizinkan bagi perannya pada bab 4. *(asal: T-06)*

```gherkin
DIBERIKAN pengguna "kasir1" berperan Kasir sudah masuk
KETIKA ia meminta laporan laba rugi Desember 2026
MAKA sistem menolak permintaan
DAN tidak mengirim angka laba rugi
```

- **KF-117** [Should] Sistem harus mengunci akun selama 15 menit setelah 5 kali salah kata sandi berturut-turut. *(asal: T-06)*
- **KF-118** [Should] Sistem harus mengizinkan Pemilik menambah pengguna dan menetapkan satu peran untuk setiap akun. *(asal: T-06)*
- **KF-119** [Should] Sistem harus menonaktifkan akun yang tidak dipakai tanpa menghapus riwayat transaksinya. *(asal: T-06)*

### 7.2 Penjualan

- **KF-101** [Must] Sistem harus menampilkan obat yang cocok dengan nama atau barcode, lalu menghitung subtotal dan total. *(asal: MP5 Proses 1 no. 1 dan 6)*

```gherkin
DIBERIKAN Paracetamol 500 mg berharga Rp4.500 per strip
KETIKA kasir memasukkan 2 strip ke keranjang
MAKA subtotal dan total yang tampil adalah Rp9.000
```

- **KF-104** [Must] Sistem harus mengambil stok dari batch dengan tanggal kedaluwarsa terdekat dan mengecualikan batch yang sudah kedaluwarsa. *(asal: T-03; aturan: AB-01)*

```gherkin
DIBERIKAN Amoxicillin memiliki batch A 10 strip ED 15-03-2027
DAN batch B 20 strip ED 20-12-2027
KETIKA 15 strip terjual pada 23-12-2026
MAKA sistem mengambil 10 strip dari batch A dan 5 strip dari batch B
DAN sisa batch A 0 strip, batch B 15 strip
```

- **KF-105** [Must] Sistem harus mencatat cara pembayaran tunai, QRIS, debit, atau transfer pada setiap penjualan, dan menghitung kembalian untuk tunai. *(asal: MP5 Proses 1 no. 7)*

```gherkin
DIBERIKAN total belanja Rp9.000
KETIKA kasir memilih Tunai dan mengisi uang diterima Rp50.000
MAKA sistem menampilkan kembalian Rp41.000
```

- **KF-106** [Must] Sistem harus menyimpan penjualan, pengurangan stok, dan jurnal dalam satu transaksi basis data. *(asal: T-02; aturan: AB-06)*

```gherkin
DIBERIKAN stok Paracetamol 127 strip
KETIKA penyimpanan jurnal gagal saat menjual 2 strip
MAKA penjualan tidak tersimpan
DAN stok tetap 127 strip
```

- **KF-120** [Should] Sistem harus menolak penyimpanan penjualan tunai bila uang diterima kurang dari total. *(asal: T-05; aturan: AB-13)*
- **KF-121** [Should] Sistem harus menampilkan nomor batch, tanggal kedaluwarsa, dan lokasi rak yang harus diambil sebelum pembayaran. *(asal: T-03)*
- **KF-122** [Should] Sistem harus menolak penyimpanan bila alokasi batch berubah setelah ditampilkan, lalu menampilkan alokasi terbaru. *(asal: T-02)*
- **KF-107** [Could] Sistem harus menyediakan struk digital yang dapat dibagikan kasir lewat WhatsApp di perangkatnya. *(asal: MP5 Proses 1 no. 9)*
- **KF-123** [Could] Sistem harus menyimpan keranjang yang ditahan tanpa mengurangi stok, dan membukanya kembali saat dipilih kasir. *(asal: W1-K04, kasir ramai)*

### 7.3 Resep dan Interaksi Obat

- **KF-124** [Must] Sistem harus menyimpan keputusan resep disetujui atau ditolak beserta apoteker dan waktunya. *(asal: C-04; aturan: AB-02, AB-03)*

```gherkin
DIBERIKAN resep pasien "Ibu Sari" berstatus menunggu verifikasi
KETIKA "apoteker1" menyetujuinya pada 23-12-2026 10:15
MAKA status resep menjadi siap ditebus
DAN nama apoteker serta waktu 10:15 tersimpan
```

- **KF-125** [Must] Sistem harus menolak penjualan obat wajib resep yang tidak terhubung ke resep berstatus siap ditebus. *(asal: C-04; aturan: AB-02)*

```gherkin
DIBERIKAN keranjang berisi Amoxicillin 500 mg golongan keras
DAN tidak ada resep yang dipilih
KETIKA kasir menyimpan penjualan
MAKA sistem menolak penyimpanan
DAN menampilkan pesan bahwa resep harus diverifikasi apoteker
```

```gherkin
DIBERIKAN resep Amoxicillin 5 strip berstatus siap ditebus
KETIKA kasir menjual 2 strip dari resep itu
MAKA resep tetap siap ditebus dengan sisa 3 strip
DAN sistem menolak penjualan yang melebihi 3 strip
DAN resep berstatus ditebus setelah sisanya habis
```

- **KF-126** [Should] Sistem harus mengirim foto resep dan nama pasien dari kasir ke daftar tunggu apoteker. *(asal: C-04)*
- **KF-127** [Should] Sistem harus mewajibkan alasan minimal 10 karakter saat apoteker menolak resep. *(asal: C-04; aturan: AB-03)*
- **KF-102** [Should] Sistem harus menampilkan pasangan obat, tingkat risiko, dan saran bila daftar obat yang diperiksa apoteker cocok dengan basis aturan interaksi. *(asal: C-06; aturan: AB-03)*

### 7.4 Pembelian dan Penerimaan

- **KF-108** [Must] Sistem harus menampilkan obat aktif yang stoknya sama dengan atau di bawah stok minimum. *(asal: C-05)*

```gherkin
DIBERIKAN Allopurinol berstok 3 dengan stok minimum 12
DAN Amlodipin 10 mg berstok 40 dengan stok minimum 12
KETIKA staf gudang membuka Defekta
MAKA Allopurinol tampil
DAN Amlodipin 10 mg tidak tampil
```

- **KF-109** [Should] Sistem harus membuat draf SP dari obat yang dipilih pada Defekta beserta saran jumlahnya. *(asal: C-05)*
- **KF-128** [Should] Sistem harus menolak pembagian SP yang belum ditandatangani apoteker. *(asal: C-05; aturan: AB-05)*
- **KF-113** [Must] Sistem harus merekam penyetuju, keputusan, dan waktu pada setiap penandatanganan SP dan pengesahan pengurangan stok. *(asal: T-06; aturan: AB-03)*

```gherkin
DIBERIKAN SP dibuat oleh "gudang1"
KETIKA "apoteker1" menandatanganinya pada 23-12-2026 09:00
MAKA jejak audit memuat nomor SP, "apoteker1", dan waktu 09:00
```

- **KF-110** [Should] Sistem harus membandingkan jumlah diterima dengan jumlah pada SP dan memberi status diterima sebagian bila masih kurang. *(asal: MP5 Proses 2 no. 6)*
- **KF-129** [Must] Sistem harus menolak penyimpanan penerimaan barang yang tidak memiliki foto faktur. *(asal: T-04, C-01)*

```gherkin
DIBERIKAN staf gudang mengisi faktur "F-0091" tanpa foto
KETIKA ia menyimpan penerimaan
MAKA sistem menolak penyimpanan
DAN stok tidak berubah
```

- **KF-111** [Must] Sistem harus mewajibkan nomor batch dan tanggal kedaluwarsa pada setiap baris penerimaan. *(asal: T-03)*

```gherkin
DIBERIKAN baris Paracetamol 100 strip tanpa tanggal kedaluwarsa
KETIKA staf gudang menyimpan penerimaan
MAKA sistem menolak penyimpanan
```

- **KF-112** [Must] Sistem harus menambah stok batch pada saat penerimaan tersimpan. *(asal: T-02; aturan: AB-06)*

```gherkin
DIBERIKAN total stok Paracetamol 27 strip
KETIKA penerimaan 100 strip Paracetamol tersimpan
MAKA total stok yang tampil di kasir adalah 127 strip
```

- **KF-130** [Should] Sistem harus menolak nomor faktur yang sudah pernah dicatat untuk pemasok yang sama. *(asal: T-04)*
- **KF-131** [Should] Sistem harus mencatat utang ke PBF, jatuh tempo, dan pembayarannya untuk penerimaan bertermin tempo. *(asal: T-04)*

### 7.5 Persediaan

- **KF-132** [Should] Sistem harus menampilkan batch dengan sisa masa simpan paling lama 90 hari, terurut dari yang terdekat. *(asal: T-03, T-07, C-03)*
- **KF-133** [Should] Sistem harus mencatat hasil hitung fisik per batch dan menghitung selisihnya terhadap stok sistem. *(asal: T-02)*
- **KF-134** [Must] Sistem harus mengurangi stok karena rusak, kedaluwarsa, selisih kurang, atau retur PBF hanya setelah disahkan apoteker yang bukan pengajunya. *(asal: T-06; aturan: AB-03, AB-14)*

```gherkin
DIBERIKAN stok batch C 10 strip dengan harga beli Rp12.000
DAN "gudang1" mengajukan pengurangan 4 strip karena kedaluwarsa
KETIKA pengajuan belum diputuskan
MAKA stok batch C tetap 10 strip
KETIKA "apoteker1" mengesahkannya
MAKA stok batch C menjadi 6 strip
DAN beban obat kedaluwarsa bertambah Rp48.000
```

- **KF-135** [Should] Sistem harus menampilkan kartu stok berisi tanggal, dokumen, batch, jumlah masuk, jumlah keluar, sisa, dan petugas. *(asal: T-02, T-06)*

### 7.6 Akuntansi dan Laporan

- **KF-136** [Must] Sistem harus membentuk jurnal seimbang dari setiap penjualan, penerimaan barang, dan pengurangan stok yang tersimpan. *(asal: T-01; aturan: AB-15)*

```gherkin
DIBERIKAN apotek bukan PKP dan harga beli Paracetamol Rp3.000
KETIKA 2 strip terjual tunai seharga Rp9.000
MAKA jurnal mendebit Kas Rp9.000 dan mengkredit Penjualan Rp9.000
DAN mendebit HPP Rp6.000 dan mengkredit Persediaan Rp6.000
DAN total debit sama dengan total kredit, yaitu Rp15.000
```

- **KF-137** [Must] Sistem harus menampilkan Laporan Laba Rugi untuk bulan yang dipilih Pemilik. *(asal: T-01)*

```gherkin
DIBERIKAN penjualan Rp48.000.000, HPP Rp35.000.000, dan beban Rp9.000.000
KETIKA Pemilik membuka laba rugi bulan tersebut
MAKA laba kotor tampil Rp13.000.000
DAN laba bersih tampil Rp4.000.000
```

- **KF-114** [Must] Sistem harus menampilkan jumlah transaksi dan omzet per hari untuk bulan yang dipilih Pemilik. *(asal: T-01; aturan: AB-07)*

```gherkin
DIBERIKAN 3 penjualan pada 23-12-2026: Rp9.000, Rp12.000, dan Rp28.500
KETIKA Pemilik membuka laporan omzet Desember 2026
MAKA baris 23-12-2026 menampilkan 3 transaksi dan omzet Rp49.500
```

- **KF-138** [Should] Sistem harus menampilkan neraca saldo dan neraca per akhir bulan yang dipilih Pemilik. *(asal: T-01)*
- **KF-139** [Should] Sistem harus menolak perubahan dan penghapusan jurnal tersimpan; koreksi dicatat sebagai jurnal baru. *(asal: T-06; aturan: AB-16)*
- **KF-140** [Should] Sistem harus menolak jurnal bertanggal pada periode yang sudah ditutup Pemilik. *(asal: T-01)*
- **KF-141** [Should] Sistem harus menerbitkan rekap bulan sebelumnya pada tanggal 3 setiap bulan. *(asal: T-01)*
- **KF-142** [Should] Sistem harus menampilkan obat terlaris dan obat sepi peminat untuk bulan yang dipilih. *(asal: T-07; MP4 Tugas 1)*
- **KF-143** [Should] Sistem harus menampilkan margin per kategori generik dan paten. *(asal: MP4 Tugas 1)*
- **KF-115** [Could] Sistem harus mengekspor laporan yang sedang ditampilkan ke berkas CSV atau PDF. *(asal: UC-06 alur 5A; aturan: AB-07)*
- **KF-144** [Could] Sistem harus menghitung PPN pada struk bila status PKP apotek aktif, dan tidak menampilkannya bila nonaktif. *(asal: pertanyaan wawancara Q3; aturan: AB-17)*
- **KF-145** [Could] Sistem harus menampilkan perkiraan kebutuhan stok 7 hari berdasarkan penjualan 30 hari terakhir. *(asal: C-05)*

### 7.7 Data Apotek

- **KF-146** [Should] Sistem harus menyimpan nama, golongan, satuan, harga jual, stok minimum, dan lokasi rak setiap obat. *(asal: T-02)*
- **KF-147** [Should] Sistem harus membuat berkas cadangan dan memulihkannya pada pemakaian tanpa server. *(asal: BT-02)*

## 8. Atribut Kualitas

Angka pada bab ini adalah target pengujian, bukan hasil pengukuran.

- **AK-01** Setiap transaksi yang mengubah stok atau membentuk jurnal tersimpan seluruhnya atau tidak sama sekali. Diuji dengan 10 kali pemutusan saat penyimpanan dan 0 data separuh tersimpan.
- **AK-02** Setiap keputusan otorisasi merekam identitas penyetuju dan waktu, dan catatan tersebut tidak dapat diubah lewat aplikasi.
- **AK-03** Hasil pencarian obat tampil kurang dari 2 detik untuk 1.000 obat.
- **AK-04** Laporan laba rugi satu bulan tampil kurang dari 5 detik untuk 3.000 transaksi.
- **AK-05** Jurnal, mutasi stok, dan jejak audit hanya dapat ditambah. Percobaan mengubah atau menghapus ditolak basis data.
- **AK-06** Kata sandi disimpan sebagai hash bergaram dan tidak pernah tampil sebagai teks.
- **AK-07** Minimal 4 dari 5 kasir baru dapat mencatat satu penjualan tunai dalam waktu kurang dari 3 menit dengan 1 halaman panduan.
- **AK-08** Penjualan, penerimaan, dan laporan tetap dapat dipakai tanpa internet pada pemakaian tanpa server.

## 9. Aturan Bisnis

AB-01 sampai AB-07 mengikuti MP6. Aturan baru dimulai dari AB-13 karena AB-08 sampai AB-12 sudah disebut pada analisis MP6 tetapi belum didefinisikan (lihat IT-05).

- **AB-01** Obat dikeluarkan dengan prinsip FEFO. Batch tidak boleh dijual sejak tanggal kedaluwarsanya.
- **AB-02** Obat resep wajib diverifikasi apoteker sebelum diserahkan.
- **AB-03** Keputusan klinis dan otorisasi adalah wewenang apoteker. Pemilik boleh memutuskan resep hanya bila ia tercatat sebagai apoteker penanggung jawab dan nomor SIPA-nya terisi. AI hanya memberi peringatan.
- **AB-04** Batas konfirmasi QRIS adalah 15 menit. Aturan ini berlaku saat KF-149 dikerjakan.
- **AB-05** Pemesanan dan penerimaan obat dari PBF memerlukan tanda tangan apoteker.
- **AB-06** Setiap pergerakan stok tercatat dan terhubung ke dokumen sumbernya.
- **AB-07** Membuka atau mengekspor laporan tidak mengubah data.
- **AB-13** Rilis 1 hanya melayani penjualan yang lunas saat transaksi.
- **AB-14** Pengaju tidak boleh mengesahkan pengajuannya sendiri.
- **AB-15** Total debit sama dengan total kredit pada setiap jurnal.
- **AB-16** Kesalahan pada jurnal tersimpan diperbaiki dengan jurnal baru, bukan dengan mengubah jurnal lama.
- **AB-17** PPN hanya dipungut oleh apotek berstatus PKP, dengan tarif yang berlaku pada tanggal transaksi.

## 10. Batasan dan Antarmuka

### 10.1 Batasan

- **BT-01** Aplikasi berjalan pada Android 8.0 (API 26) ke atas dengan lebar layar minimal 320 px.
- **BT-02** Aplikasi dapat dipakai pada satu perangkat tanpa server, dan pada beberapa perangkat dengan server.
- **BT-03** Basis data server memakai PostgreSQL 16. Data pada satu perangkat memakai SQLite.
- **BT-04** Rilis 1 diserahkan sebagai berkas APK, belum di-hosting.
- **BT-05** Foto yang diunggah berformat JPEG, PNG, atau WebP dengan ukuran paling besar 5 MB.
- **BT-06** Kunci layanan luar tidak boleh disimpan di dalam APK.

### 10.2 Antarmuka Eksternal

- **AE-01** Kamera perangkat untuk memindai barcode serta memotret resep dan faktur.
- **AE-02** Printer termal Bluetooth 58 mm untuk mencetak struk.
- **AE-03** Menu berbagi Android untuk mengirim struk dan PDF Surat Pesanan.
- **AE-04** Berkas CSV dan PDF untuk ekspor laporan.
- **AE-05** Gambar QRIS statis milik apotek yang diunggah Pemilik.

### 10.3 Panduan UI/UX

**Navigasi bawah setiap peran**

| Peran | Tab 1 | Tab 2 | Tab 3 | Tab 4 | Tab 5 |
| --- | --- | --- | --- | --- | --- |
| Kasir | Penjualan | Riwayat | Ditahan | Akun | — |
| Apoteker | Pengesahan | Cek AI | Near-expired | Lainnya | — |
| Staf Gudang | Penerimaan | Opname | Pengajuan | Lainnya | — |
| Pemilik | Beranda | Laporan | Keuangan | AI Insight | Lainnya |

**Susunan layar utama**

| Layar | Susunan dari atas ke bawah |
| --- | --- |
| Masuk | Logo, username, kata sandi, tombol Masuk |
| Penjualan | Kotak cari dan tombol Pindai, tombol Terima Resep, filter golongan, daftar obat, bilah keranjang |
| Keranjang | Daftar barang beserta batch yang diambil, subtotal, PPN bila PKP, total, tombol Bayar |
| Pembayaran | Pilihan cara bayar, isian uang diterima, pilihan nominal, kembalian, tombol Simpan Penjualan |
| Cek AI | Foto resep, data pasien dan dokter, daftar obat, hasil interaksi, tombol Setujui dan Tolak |
| Penerimaan | Pilihan dari SP atau tanpa SP, data faktur, cara bayar, baris batch, foto faktur, tombol Simpan |
| Beranda Pemilik | Omzet hari ini, laba bulan ini, jumlah peringatan, grafik 7 hari, distribusi pembayaran |

**Tata letak dan warna**

| Unsur | Ketentuan |
| --- | --- |
| Lebar di bawah 768 px | Satu kolom dengan navigasi bawah |
| Lebar 768 px ke atas | Navigasi pindah ke sisi kiri |
| Warna utama | `#0F766E` |
| Latar halaman | `#F8FAFB` |
| Berhasil | `#16A34A` |
| Peringatan | `#D97706` |
| Bahaya atau galat | `#DC2626` |
| Penanda golongan | Hijau untuk bebas, biru untuk bebas terbatas, merah berhuruf K untuk keras |

Aturan interaksi:

- Status tidak boleh dibedakan dengan warna saja. Setiap status memiliki teks.
- Tombol simpan nonaktif selama data dikirim agar transaksi tidak tersimpan dua kali.
- Pesan galat menyebutkan penyebab dan tindakan yang dapat dilakukan pengguna.
- Tindakan yang tidak dapat dibatalkan, seperti tutup periode, meminta konfirmasi.

## 11. Desain Database

### 11.1 Entitas dan Relasi

| Tabel | Padanan di MP7 | Relasi |
| --- | --- | --- |
| `apotek` | — | 1 apotek : N data pada tabel lain |
| `pengguna` | `pengguna` | 1 pengguna : N transaksi |
| `barang` | `produk` | 1 barang : N batch |
| `batch_barang` | `batch` | 1 batch : N mutasi stok |
| `pemasok` | `pbf` | 1 pemasok : N SP, N penerimaan |
| `penjualan` | `transaksi_penjualan` | 1 penjualan : N baris |
| `baris_penjualan` | `detail_penjualan` | 1 baris : N pengambilan batch |
| `pengambilan_batch` | `detail_penjualan.id_batch` | N pengambilan : 1 batch |
| `resep_terverifikasi` | `resep` | 1 resep : 0..n penjualan |
| `surat_pesanan` | `purchase_order` | 1 SP : N baris, N penerimaan |
| `baris_surat_pesanan` | `detail_po` | N baris : 1 barang |
| `penerimaan_barang` | `penerimaan_barang` | 1 penerimaan : N baris |
| `baris_penerimaan` | `detail_penerimaan_barang` | N baris : 1 batch |
| `utang_pemasok` | — | N utang : 1 pemasok |
| `pengajuan_pengurangan` | — | 1 pengajuan : N baris |
| `baris_pengajuan` | — | N baris : 1 batch |
| `mutasi_stok` | `pergerakan_stok` | N mutasi : 1 batch |
| `akun` | `akun` | 1 akun : N baris jurnal |
| `jurnal` | `jurnal_umum` | 1 jurnal : 2 atau lebih baris |
| `baris_jurnal` | `baris_jurnal` | N baris : 1 jurnal |
| `jejak_audit` | — | N catatan : 1 pengguna |

Ketentuan umum:

- Kunci utama setiap tabel adalah `id` bertipe `BIGINT`.
- Setiap tabel selain `apotek` memiliki `apotek_id` sebagai kunci asing ke `apotek`.
- Nilai uang disimpan dalam rupiah bulat bertipe `BIGINT`.
- Data induk dinonaktifkan lewat kolom `aktif`, tidak dihapus.

### 11.2 Skema Tabel Inti

Kolom `id` dan `apotek_id` tidak ditulis ulang pada tabel berikut.

#### `pengguna`

| Kolom | Tipe | Aturan |
| --- | --- | --- |
| `username` | TEXT | unik, wajib |
| `nama_lengkap` | TEXT | wajib |
| `kata_sandi_hash` | TEXT | wajib |
| `peran` | TEXT | `kasir`, `apa`, `staf_gudang`, `pemilik` |
| `aktif` | BOOLEAN | bawaan `true` |

#### `barang`

| Kolom | Tipe | Aturan |
| --- | --- | --- |
| `kode` | TEXT | unik per apotek |
| `barcode` | TEXT | unik per apotek, boleh kosong |
| `nama` | TEXT | wajib |
| `kategori` | TEXT | `generik`, `paten` |
| `golongan` | TEXT | `bebas`, `bebas_terbatas`, `keras`, `prekursor`, `psikotropika`, `narkotika` |
| `satuan` | TEXT | wajib |
| `harga_jual` | BIGINT | > 0 |
| `stok_minimum` | INTEGER | >= 0 |
| `lokasi_rak` | TEXT | boleh kosong |

#### `batch_barang`

| Kolom | Tipe | Aturan |
| --- | --- | --- |
| `barang_id` | BIGINT | FK ke `barang` |
| `nomor_batch` | TEXT | wajib |
| `tanggal_kedaluwarsa` | DATE | wajib, dasar urutan FEFO |
| `harga_beli` | BIGINT | >= 0, dasar HPP |
| `stok` | INTEGER | >= 0 |

#### `penjualan`

| Kolom | Tipe | Aturan |
| --- | --- | --- |
| `nomor` | TEXT | dihasilkan sistem |
| `waktu` | TIMESTAMPTZ | wajib |
| `kasir_id` | BIGINT | FK ke `pengguna` |
| `cara_bayar` | TEXT | `tunai`, `qris`, `debit`, `transfer`, `ewallet` |
| `total` | BIGINT | > 0 |
| `total_hpp` | BIGINT | >= 0 |
| `uang_diterima` | BIGINT | wajib untuk tunai |
| `kembalian` | BIGINT | uang diterima dikurangi total |
| `referensi_pembayaran` | TEXT | wajib untuk debit dan transfer |

#### `baris_penjualan`

| Kolom | Tipe | Aturan |
| --- | --- | --- |
| `penjualan_id` | BIGINT | FK ke `penjualan` |
| `barang_id` | BIGINT | FK ke `barang` |
| `jumlah` | INTEGER | > 0 |
| `harga_satuan` | BIGINT | harga saat transaksi |
| `subtotal` | BIGINT | jumlah dikali harga satuan |

#### `pengambilan_batch`

| Kolom | Tipe | Aturan |
| --- | --- | --- |
| `baris_penjualan_id` | BIGINT | FK ke `baris_penjualan` |
| `batch_id` | BIGINT | FK ke `batch_barang` |
| `jumlah` | INTEGER | > 0 |
| `harga_beli_satuan` | BIGINT | harga beli saat transaksi |

#### `resep_terverifikasi`

| Kolom | Tipe | Aturan |
| --- | --- | --- |
| `nomor_resep` | TEXT | wajib |
| `nama_pasien` | TEXT | wajib |
| `nama_dokter` | TEXT | wajib sebelum disetujui |
| `daftar_obat` | JSONB | nama, dosis, jumlah |
| `lampiran_id` | UUID | FK ke foto resep |
| `status` | TEXT | `menunggu_verifikasi`, `siap_ditebus`, `ditebus`, `ditolak`, `batal` |
| `alasan_penolakan` | TEXT | wajib bila ditolak, minimal 10 karakter |
| `diverifikasi_oleh` | BIGINT | FK ke `pengguna` |
| `diverifikasi_pada` | TIMESTAMPTZ | waktu keputusan |
| `penjualan_id` | BIGINT | FK ke `penjualan`, terisi saat ditebus |

#### `surat_pesanan` dan `baris_surat_pesanan`

| Tabel | Kolom | Tipe | Aturan |
| --- | --- | --- | --- |
| `surat_pesanan` | `nomor` | TEXT | dihasilkan sistem |
| `surat_pesanan` | `pemasok_id` | BIGINT | FK ke `pemasok` |
| `surat_pesanan` | `status` | TEXT | antara lain `draf`, `ditandatangani`, `dikirim`, `diterima_sebagian`, `selesai` |
| `surat_pesanan` | `dibuat_oleh` | BIGINT | FK ke `pengguna` |
| `surat_pesanan` | `ditandatangani_oleh` | BIGINT | FK ke `pengguna`, bukan pembuat |
| `baris_surat_pesanan` | `surat_pesanan_id` | BIGINT | FK ke `surat_pesanan` |
| `baris_surat_pesanan` | `barang_id` | BIGINT | FK ke `barang` |
| `baris_surat_pesanan` | `jumlah` | INTEGER | > 0 |
| `baris_surat_pesanan` | `jumlah_diterima` | INTEGER | bawaan 0 |

#### `penerimaan_barang` dan `baris_penerimaan`

| Tabel | Kolom | Tipe | Aturan |
| --- | --- | --- | --- |
| `penerimaan_barang` | `pemasok_id` | BIGINT | FK ke `pemasok` |
| `penerimaan_barang` | `surat_pesanan_id` | BIGINT | FK ke `surat_pesanan`, boleh kosong |
| `penerimaan_barang` | `nomor_faktur` | TEXT | tidak boleh ganda untuk pemasok yang sama |
| `penerimaan_barang` | `tanggal_faktur` | DATE | wajib |
| `penerimaan_barang` | `cara_bayar` | TEXT | `tempo`, `tunai`, `transfer` |
| `penerimaan_barang` | `lampiran_id` | UUID | foto faktur, wajib |
| `penerimaan_barang` | `total` | BIGINT | > 0 |
| `baris_penerimaan` | `penerimaan_id` | BIGINT | FK ke `penerimaan_barang` |
| `baris_penerimaan` | `batch_id` | BIGINT | FK ke `batch_barang` |
| `baris_penerimaan` | `jumlah` | INTEGER | > 0 |
| `baris_penerimaan` | `harga_beli` | BIGINT | >= 0 |

#### `pengajuan_pengurangan` dan `baris_pengajuan`

| Tabel | Kolom | Tipe | Aturan |
| --- | --- | --- | --- |
| `pengajuan_pengurangan` | `alasan` | TEXT | `kedaluwarsa`, `rusak`, `selisih_opname`, `retur_pbf` |
| `pengajuan_pengurangan` | `status` | TEXT | `menunggu`, `disahkan`, `ditolak`, `dikembalikan` |
| `pengajuan_pengurangan` | `diajukan_oleh` | BIGINT | FK ke `pengguna` |
| `pengajuan_pengurangan` | `diputuskan_oleh` | BIGINT | FK ke `pengguna`, bukan pengaju |
| `baris_pengajuan` | `pengajuan_id` | BIGINT | FK ke `pengajuan_pengurangan` |
| `baris_pengajuan` | `batch_id` | BIGINT | FK ke `batch_barang` |
| `baris_pengajuan` | `jumlah_diajukan` | INTEGER | > 0 |
| `baris_pengajuan` | `jumlah_disetujui` | INTEGER | tidak melebihi jumlah diajukan |

#### `mutasi_stok`

| Kolom | Tipe | Aturan |
| --- | --- | --- |
| `batch_id` | BIGINT | FK ke `batch_barang` |
| `jenis` | TEXT | antara lain `penerimaan`, `penjualan`, `pengurangan`, `retur_pbf` |
| `jumlah` | INTEGER | positif untuk masuk, negatif untuk keluar |
| `waktu` | TIMESTAMPTZ | wajib |
| `sumber_tipe` | TEXT | jenis dokumen sumber |
| `sumber_id` | BIGINT | id dokumen sumber |

#### `akun`, `jurnal`, dan `baris_jurnal`

| Tabel | Kolom | Tipe | Aturan |
| --- | --- | --- | --- |
| `akun` | `kode` | TEXT | unik per apotek, empat digit |
| `akun` | `nama` | TEXT | wajib |
| `akun` | `tipe` | TEXT | `aset`, `kewajiban`, `ekuitas`, `pendapatan`, `beban` |
| `akun` | `saldo_normal` | TEXT | `debit`, `kredit` |
| `jurnal` | `nomor` | TEXT | dihasilkan sistem |
| `jurnal` | `tanggal` | DATE | tanggal kejadian |
| `jurnal` | `jenis` | TEXT | antara lain `penjualan`, `penerimaan`, `pengurangan`, `penyesuaian`, `penutup` |
| `jurnal` | `sumber_tipe` | TEXT | jenis dokumen sumber |
| `jurnal` | `sumber_id` | BIGINT | id dokumen sumber |
| `baris_jurnal` | `jurnal_id` | BIGINT | FK ke `jurnal` |
| `baris_jurnal` | `akun_id` | BIGINT | FK ke `akun` |
| `baris_jurnal` | `debit` | BIGINT | >= 0 |
| `baris_jurnal` | `kredit` | BIGINT | >= 0, tepat satu sisi yang terisi |

### 11.3 Jurnal Otomatis

Contoh berlaku untuk apotek yang bukan PKP.

| Kejadian | Debit | Kredit |
| --- | --- | --- |
| Penjualan tunai | 1110 Kas | 4110 Penjualan |
| Penjualan nontunai | 1120 Bank & QRIS | 4110 Penjualan |
| HPP penjualan | 5110 HPP | 1140 Persediaan |
| Penerimaan barang tempo | 1140 Persediaan | 2110 Utang Usaha |
| Pembayaran utang tunai | 2110 Utang Usaha | 1110 Kas |
| Obat kedaluwarsa | 5130 Kerugian Kedaluwarsa | 1140 Persediaan |
| Selisih kurang saat opname | 5120 Selisih Persediaan | 1140 Persediaan |
| Selisih pembulatan PPN saat penerimaan | 5140 Selisih Pembulatan (dibalik bila lebih) | 1140 Persediaan (dibalik bila lebih) |
| Retur ke PBF | 2110 Utang Usaha | 1140 Persediaan |

SP tidak menghasilkan jurnal karena belum ada barang atau kas yang berpindah.

## 12. Matriks Ketertelusuran

"Belum ada" pada kolom use case berarti use case-nya perlu ditambahkan ke MP6 (lihat IT-04).

| ID | Asal | KB | Use case | Kasus uji | Prioritas |
| --- | --- | --- | --- | --- | --- |
| KF-101 | MP5 P1 no. 1, 6 | KB-02 | UC-01 | UJ-101 | Must |
| KF-102 | C-06 | — | UC-02 | UJ-102 | Should |
| KF-104 | T-03 | KB-03 | UC-01 | UJ-104 | Must |
| KF-105 | MP5 P1 no. 7 | KB-01 | UC-01 | UJ-105 | Must |
| KF-106 | T-02 | KB-02 | UC-01 | UJ-106 | Must |
| KF-107 | MP5 P1 no. 9 | — | UC-01 | UJ-107 | Could |
| KF-108 | C-05 | KB-02 | UC-04 | UJ-108 | Must |
| KF-109 | C-05 | KB-04 | UC-04 | UJ-109 | Should |
| KF-110 | MP5 P2 no. 6 | KB-02 | UC-04 | UJ-110 | Should |
| KF-111 | T-03 | KB-03 | UC-04 | UJ-111 | Must |
| KF-112 | T-02 | KB-02 | UC-04 | UJ-112 | Must |
| KF-113 | T-06 | KB-02 | UC-04 | UJ-113 | Must |
| KF-114 | T-01 | KB-01 | UC-06 | UJ-114 | Must |
| KF-115 | UC-06 5A | KB-01 | UC-06 | UJ-115 | Could |
| KF-116 | T-06 | KB-02 | Belum ada | UJ-116 | Must |
| KF-117 | T-06 | KB-02 | Belum ada | UJ-117 | Should |
| KF-118 | T-06 | KB-02 | Belum ada | UJ-118 | Should |
| KF-119 | T-06 | KB-02 | Belum ada | UJ-119 | Should |
| KF-120 | T-05 | KB-01 | UC-01 | UJ-120 | Should |
| KF-121 | T-03 | KB-03 | UC-01 | UJ-121 | Should |
| KF-122 | T-02 | KB-02 | UC-01 | UJ-122 | Should |
| KF-123 | W1-K04 | KB-02 | UC-01 | UJ-123 | Could |
| KF-124 | C-04 | — | UC-03 | UJ-124 | Must |
| KF-125 | C-04 | — | UC-01, UC-03 | UJ-125 | Must |
| KF-126 | C-04 | — | UC-03 | UJ-126 | Should |
| KF-127 | C-04 | — | UC-03 | UJ-127 | Should |
| KF-128 | C-05 | KB-04 | UC-04 | UJ-128 | Should |
| KF-129 | T-04, C-01 | KB-04 | UC-04 | UJ-129 | Must |
| KF-130 | T-04 | KB-04 | UC-04 | UJ-130 | Should |
| KF-131 | T-04 | KB-04 | Belum ada | UJ-131 | Should |
| KF-132 | T-03, T-07, C-03 | KB-03 | Belum ada | UJ-132 | Should |
| KF-133 | T-02 | KB-02 | Belum ada | UJ-133 | Should |
| KF-134 | T-06 | KB-02, KB-03 | Belum ada | UJ-134 | Must |
| KF-135 | T-02, T-06 | KB-02 | Belum ada | UJ-135 | Should |
| KF-136 | T-01 | KB-01 | UC-01, UC-04 | UJ-136 | Must |
| KF-137 | T-01 | KB-01 | UC-06 | UJ-137 | Must |
| KF-138 | T-01 | KB-01 | UC-06 | UJ-138 | Should |
| KF-139 | T-06 | KB-01 | Belum ada | UJ-139 | Should |
| KF-140 | T-01 | KB-01 | Belum ada | UJ-140 | Should |
| KF-141 | T-01 | KB-01 | UC-06 | UJ-141 | Should |
| KF-142 | T-07 | KB-03 | UC-06 | UJ-142 | Should |
| KF-143 | MP4 Tugas 1 | KB-01 | UC-06 | UJ-143 | Should |
| KF-144 | Q3 | KB-01 | UC-01 | UJ-144 | Could |
| KF-145 | C-05 | KB-02 | Belum ada | UJ-145 | Could |
| KF-146 | T-02 | KB-02 | Belum ada | UJ-146 | Should |
| KF-147 | BT-02 | — | Belum ada | UJ-147 | Should |

Kebutuhan tanpa KB menutup celah C-04 dan C-06, atau batasan BT-02, yang belum memiliki ukuran bisnis dari klien.

## 13. Isu Terbuka

- [ ] **IT-01** Apakah target KB-01 sampai KB-04 disetujui klien? Penanggung jawab: Lu'lu'. Tenggat: ditentukan tim.
- [ ] **IT-02** Apakah penundaan KF-148, KF-149, dan KF-151 disetujui? MP6 menandainya Must lewat UC-01, UC-02, dan UC-05. Penanggung jawab: Lu'lu'. Tenggat: ditentukan tim.
- [ ] **IT-03** Kapan T-06 dan T-07 diverifikasi ke narasumber? Penanggung jawab: Lu'lu'. Tenggat: ditentukan tim.
- [ ] **IT-04** Use case mana yang ditambahkan ke MP6 untuk opname, pengurangan stok, utang, dan pengguna? Penanggung jawab: Lu'lu'. Tenggat: ditentukan tim.
- [ ] **IT-05** Apa isi AB-08 sampai AB-12 yang disebut pada analisis MP6? Penanggung jawab: Bunga. Tenggat: ditentukan tim.
- [ ] **IT-06** ERD MP7 memakai MySQL dan nama tabel berbeda dari bab 11. Versi mana yang masuk DPPL? Penanggung jawab: Syifa. Tenggat: ditentukan tim.

## 14. Glosarium

- **APA**: Apoteker Pengelola Apotek.
- **Batch**: kelompok produksi obat dengan nomor dan tanggal kedaluwarsa yang sama.
- **Defekta**: daftar obat yang stoknya habis atau di bawah minimum.
- **ED**: tanggal kedaluwarsa (*expired date*).
- **FEFO**: *First Expired, First Out*, obat yang lebih dulu kedaluwarsa dikeluarkan lebih dulu.
- **HPP**: Harga Pokok Penjualan.
- **Near-expired**: obat yang kedaluwarsa dalam 90 hari.
- **PBF**: Pedagang Besar Farmasi.
- **PKP**: Pengusaha Kena Pajak.
- **SP**: Surat Pesanan obat ke PBF, padanan *purchase order* pada MP5 sampai MP8.

## 15. Catatan untuk Implementasi Berbantuan AI

- Kerjakan hanya kebutuhan pada bab 7 dan 8. Jangan mengerjakan bab 5.2.
- Cantumkan ID kebutuhan pada kode dan kasus uji, misalnya `// KF-104`.
- Jangan membuat fungsi ubah atau hapus untuk penjualan, jurnal, dan mutasi stok tersimpan.
- Jangan membuat AI menyetujui resep, SP, atau pengurangan stok.
- Tanyakan bila ada isi yang ambigu atau berkaitan dengan bab 13.

## 16. Riwayat Versi dan Persetujuan

| Versi | Tanggal | Perubahan | Penyusun | Persetujuan |
| --- | --- | --- | --- | --- |
| 0.9.0 | 2026-12-23 | Draf untuk peninjauan tim | Tim Fourward | Belum disetujui |
