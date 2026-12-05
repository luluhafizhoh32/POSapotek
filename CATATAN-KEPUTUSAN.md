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
