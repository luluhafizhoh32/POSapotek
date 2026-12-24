-- Migrasi 0018: jenis notifikasi yang sudah dikirim kode, tetapi ditolak CHECK sejak 0001.
-- KF-124 (resep masuk dan keputusannya) dan KF-104 (penyimpangan FEFO).

ALTER TABLE notifikasi DROP CONSTRAINT IF EXISTS notifikasi_jenis_check;

ALTER TABLE notifikasi
  ADD CONSTRAINT notifikasi_jenis_check
  CHECK (jenis IN (
    'near_expired', 'pengajuan_menunggu', 'pengajuan_diputuskan',
    'laporan_bulanan_terbit', 'periode_belum_ditutup',
    'resep_masuk', 'resep_siap', 'resep_ditolak', 'override_fefo'
  ));
