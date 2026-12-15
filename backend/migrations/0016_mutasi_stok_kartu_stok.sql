-- Migrasi 0016: Buku besar mutasi stok (Kartu Stok), FEFO override & penanda opname

-- 1. Perluas CHECK constraint jenis pada mutasi_stok menjadi 8 jenis kanonik
DO $$
DECLARE
  c RECORD;
BEGIN
  FOR c IN
    SELECT conname
    FROM pg_constraint
    WHERE conrelid = 'mutasi_stok'::regclass
      AND contype = 'c'
      AND pg_get_constraintdef(oid) ILIKE '%jenis%'
  LOOP
    EXECUTE format('ALTER TABLE mutasi_stok DROP CONSTRAINT %I', c.conname);
  END LOOP;
END $$;

ALTER TABLE mutasi_stok
  ADD CONSTRAINT mutasi_stok_jenis_check
  CHECK (jenis IN (
    'saldo_awal',
    'penerimaan',
    'penjualan',
    'opname_kurang',
    'opname_lebih',
    'pengurangan',
    'retur_pbf',
    'migrasi_saldo'
  ));

-- 2. Tambah kolom kelengkapan Kartu Stok & bukti FEFO pada mutasi_stok
ALTER TABLE mutasi_stok
  ADD COLUMN IF NOT EXISTS nomor_dokumen text,
  ADD COLUMN IF NOT EXISTS keterangan text,
  ADD COLUMN IF NOT EXISTS pengguna_id bigint REFERENCES pengguna(id),
  ADD COLUMN IF NOT EXISTS sisa_batch_setelah integer CHECK (sisa_batch_setelah IS NULL OR sisa_batch_setelah >= 0),
  ADD COLUMN IF NOT EXISTS bukan_fefo boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS alasan_bukan_fefo text;

CREATE INDEX IF NOT EXISTS idx_mutasi_stok_barang_waktu
  ON mutasi_stok (apotek_id, barang_id, waktu, id);
CREATE INDEX IF NOT EXISTS idx_mutasi_stok_batch_waktu
  ON mutasi_stok (apotek_id, batch_id, waktu, id);

-- 3. Tambah kolom pendukung FEFO pada pengaturan_apotek, batch_barang, pengambilan_batch
ALTER TABLE pengaturan_apotek
  ADD COLUMN IF NOT EXISTS wajib_pindai_batch boolean NOT NULL DEFAULT false;

ALTER TABLE batch_barang
  ADD COLUMN IF NOT EXISTS perlu_cek_opname boolean NOT NULL DEFAULT false;

ALTER TABLE pengambilan_batch
  ADD COLUMN IF NOT EXISTS bukan_fefo boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS alasan_bukan_fefo text;
