-- Migrasi 0011: Field usia_pasien & satuan_usia terpisah pada resep_terverifikasi

ALTER TABLE resep_terverifikasi
  ADD COLUMN IF NOT EXISTS usia_pasien smallint,
  ADD COLUMN IF NOT EXISTS satuan_usia text NOT NULL DEFAULT 'tahun';

ALTER TABLE resep_terverifikasi
  DROP CONSTRAINT IF EXISTS resep_terverifikasi_usia_check;
ALTER TABLE resep_terverifikasi
  ADD CONSTRAINT resep_terverifikasi_usia_check
  CHECK (
    usia_pasien IS NULL
    OR (satuan_usia = 'tahun' AND usia_pasien BETWEEN 0 AND 120)
    OR (satuan_usia = 'bulan' AND usia_pasien BETWEEN 0 AND 11)
  );

ALTER TABLE resep_terverifikasi
  DROP CONSTRAINT IF EXISTS resep_terverifikasi_satuan_usia_check;
ALTER TABLE resep_terverifikasi
  ADD CONSTRAINT resep_terverifikasi_satuan_usia_check
  CHECK (satuan_usia IN ('tahun', 'bulan'));
