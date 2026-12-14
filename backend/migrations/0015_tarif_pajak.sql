-- 0015_tarif_pajak.sql
-- Tabel riwayat tarif pajak (PPN & PPh Final UMKM) agar tarif dapat diatur manual tanpa kode baru
-- serta kolom snapshot tarif pada penjualan & penerimaan_barang agar struk lama tidak pernah berubah.

CREATE TABLE IF NOT EXISTS tarif_pajak (
  id BIGSERIAL PRIMARY KEY,
  apotek_id BIGINT NOT NULL REFERENCES apotek(id) ON DELETE CASCADE,
  jenis TEXT NOT NULL CHECK (jenis IN ('ppn', 'pph_final')),
  tarif_persen NUMERIC(6,3) NOT NULL,
  dpp_pembilang INTEGER,
  dpp_penyebut INTEGER,
  batas_bebas_tahunan_op BIGINT,
  batas_omzet_umkm BIGINT,
  berlaku_mulai DATE NOT NULL,
  dasar_hukum TEXT NOT NULL,
  catatan TEXT,
  dibuat_oleh BIGINT REFERENCES pengguna(id),
  dibuat_pada TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (apotek_id, jenis, berlaku_mulai)
);

CREATE INDEX IF NOT EXISTS idx_tarif_pajak_lookup
  ON tarif_pajak (apotek_id, jenis, berlaku_mulai DESC);

-- Snapshot tarif pada transaksi penjualan & penerimaan barang
ALTER TABLE penjualan
  ADD COLUMN IF NOT EXISTS tarif_ppn_persen NUMERIC(6,3),
  ADD COLUMN IF NOT EXISTS dpp_pembilang INTEGER,
  ADD COLUMN IF NOT EXISTS dpp_penyebut INTEGER,
  ADD COLUMN IF NOT EXISTS dasar_hukum_ppn TEXT;

ALTER TABLE penerimaan_barang
  ADD COLUMN IF NOT EXISTS tarif_ppn_persen NUMERIC(6,3),
  ADD COLUMN IF NOT EXISTS dpp_pembilang INTEGER,
  ADD COLUMN IF NOT EXISTS dpp_penyebut INTEGER,
  ADD COLUMN IF NOT EXISTS dasar_hukum_ppn TEXT;

-- Hak akses pos_app & RLS isolasi per apotek
GRANT SELECT, INSERT, UPDATE, DELETE ON tarif_pajak TO pos_app;
GRANT USAGE, SELECT ON SEQUENCE tarif_pajak_id_seq TO pos_app;

ALTER TABLE tarif_pajak ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS isolasi_apotek ON tarif_pajak;
CREATE POLICY isolasi_apotek ON tarif_pajak
  USING (apotek_id = current_setting('app.apotek_id', true)::bigint)
  WITH CHECK (apotek_id = current_setting('app.apotek_id', true)::bigint);

-- Isi tarif acuan bawaan untuk semua apotek yang sudah ada
INSERT INTO tarif_pajak (apotek_id, jenis, tarif_persen, dpp_pembilang, dpp_penyebut, berlaku_mulai, dasar_hukum, catatan)
SELECT a.id, 'ppn', 12, 11, 12, DATE '2025-01-01', 'PMK 131/2024', 'Tarif acuan bawaan (12% × DPP 11/12 = efektif 11%)'
FROM apotek a
ON CONFLICT (apotek_id, jenis, berlaku_mulai) DO NOTHING;

INSERT INTO tarif_pajak (apotek_id, jenis, tarif_persen, batas_bebas_tahunan_op, batas_omzet_umkm, berlaku_mulai, dasar_hukum, catatan)
SELECT a.id, 'pph_final', 0.5, 500000000, 4800000000, DATE '2026-01-01', 'PP 20/2026', 'Tarif acuan bawaan PPh Final UMKM 0,5%'
FROM apotek a
ON CONFLICT (apotek_id, jenis, berlaku_mulai) DO NOTHING;
