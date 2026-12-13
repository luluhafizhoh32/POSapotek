-- 0014_pemasok_status_pkp.sql
-- Status PKP pada pemasok (default TRUE untuk PBF agar PPN pembelian dihitung akurat untuk apotek PKP & non-PKP)

ALTER TABLE pemasok
  ADD COLUMN IF NOT EXISTS status_pkp BOOLEAN NOT NULL DEFAULT TRUE;
