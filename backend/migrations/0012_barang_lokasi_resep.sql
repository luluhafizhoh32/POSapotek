-- Tahap 7: Tambahan kolom lokasi_rak & wajib_resep pada tabel barang
ALTER TABLE barang
  ADD COLUMN IF NOT EXISTS lokasi_rak text,
  ADD COLUMN IF NOT EXISTS wajib_resep boolean NOT NULL DEFAULT false;
