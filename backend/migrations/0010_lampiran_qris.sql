-- Migrasi 0010: Izinkan jenis lampiran 'qris' untuk gambar QRIS statis apotek

ALTER TABLE lampiran DROP CONSTRAINT IF EXISTS lampiran_jenis_check;
ALTER TABLE lampiran
  ADD CONSTRAINT lampiran_jenis_check
  CHECK (jenis IN ('faktur', 'bukti_pengurangan', 'qris'));
