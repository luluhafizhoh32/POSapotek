-- Migrasi 0008: Dukungan status 'ditolak' dan alasan_penolakan pada resep_terverifikasi

ALTER TABLE resep_terverifikasi
  DROP CONSTRAINT IF EXISTS resep_terverifikasi_status_check;

ALTER TABLE resep_terverifikasi
  ADD COLUMN IF NOT EXISTS alasan_penolakan text,
  ADD COLUMN IF NOT EXISTS ditolak_pada timestamptz;

ALTER TABLE resep_terverifikasi
  ADD CONSTRAINT resep_terverifikasi_status_check
    CHECK (status IN ('siap_ditebus', 'ditebus', 'ditolak', 'batal')),
  ADD CONSTRAINT resep_terverifikasi_alasan_ditolak_check
    CHECK (status <> 'ditolak' OR (alasan_penolakan IS NOT NULL AND length(btrim(alasan_penolakan)) >= 10));
