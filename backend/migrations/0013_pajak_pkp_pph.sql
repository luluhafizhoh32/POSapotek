-- 0013_pajak_pkp_pph.sql
-- Dukungan pajak apotek Indonesia (PMK 131/2024 PPN 12% x DPP 11/12 & PP 20/2026 PPh Final UMKM 0,5%)

ALTER TABLE pengaturan_apotek
  ADD COLUMN IF NOT EXISTS status_pkp BOOLEAN NOT NULL DEFAULT FALSE,
  ADD COLUMN IF NOT EXISTS npwp TEXT,
  ADD COLUMN IF NOT EXISTS nama_pkp TEXT,
  ADD COLUMN IF NOT EXISTS harga_termasuk_ppn BOOLEAN NOT NULL DEFAULT TRUE,
  ADD COLUMN IF NOT EXISTS tarif_ppn_persen INTEGER NOT NULL DEFAULT 12,
  ADD COLUMN IF NOT EXISTS dpp_pembilang INTEGER NOT NULL DEFAULT 11,
  ADD COLUMN IF NOT EXISTS dpp_penyebut INTEGER NOT NULL DEFAULT 12,
  ADD COLUMN IF NOT EXISTS tanggal_berlaku_ppn DATE DEFAULT '2025-01-01',
  ADD COLUMN IF NOT EXISTS pph_final_aktif BOOLEAN NOT NULL DEFAULT TRUE,
  ADD COLUMN IF NOT EXISTS bentuk_usaha TEXT NOT NULL DEFAULT 'pt_perorangan',
  ADD COLUMN IF NOT EXISTS nama_apj TEXT,
  ADD COLUMN IF NOT EXISTS nomor_sipa TEXT;

ALTER TABLE penjualan
  ADD COLUMN IF NOT EXISTS dpp_nilai_lain BIGINT NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS ppn_nominal BIGINT NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS status_pkp_saat_transaksi BOOLEAN NOT NULL DEFAULT FALSE;

ALTER TABLE penerimaan_barang
  ADD COLUMN IF NOT EXISTS ppn_masukan BIGINT NOT NULL DEFAULT 0;

-- Izinkan jenis jurnal kompensasi_ppn dan pph_final
ALTER TABLE jurnal DROP CONSTRAINT IF EXISTS jurnal_jenis_check;
ALTER TABLE jurnal ADD CONSTRAINT jurnal_jenis_check
  CHECK (jenis IN ('penjualan','penerimaan','pengurangan','saldo_awal','manual','penyesuaian','penutup','kompensasi_ppn','pph_final'));

-- Tambah akun pajak standar untuk semua apotek yang sudah ada
INSERT INTO akun (apotek_id, kode, nama, tipe, saldo_normal)
SELECT a.id, v.kode, v.nama, v.tipe, v.saldo_normal
FROM apotek a
CROSS JOIN (
  VALUES
    ('1150', 'PPN Masukan', 'aset', 'debit'),
    ('2130', 'Utang PPN Keluaran', 'liabilitas', 'kredit'),
    ('2131', 'Utang PPN', 'liabilitas', 'kredit'),
    ('2140', 'Utang PPh Final', 'liabilitas', 'kredit'),
    ('5310', 'Beban PPh Final UMKM', 'beban', 'debit')
) AS v(kode, nama, tipe, saldo_normal)
ON CONFLICT (apotek_id, kode) DO NOTHING;
