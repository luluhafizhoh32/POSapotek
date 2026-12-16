-- Migrasi 0017: Revisi 3 Alur Bisnis Apotek
-- A: Resep Masuk (Kasir -> Apoteker -> Kasir) + lampiran 'resep' & 'nota_beban'
-- B: Penomoran kode barang otomatis melalui urutan_nomor
-- C & D: Surat Pesanan terhubung ke Penerimaan, cara bayar faktur (tempo/tunai/transfer), Pengeluaran Lain

-- 1. Perluas CHECK constraint jenis pada lampiran ('resep', 'nota_beban')
DO $$
DECLARE
  c RECORD;
BEGIN
  FOR c IN
    SELECT conname
    FROM pg_constraint
    WHERE conrelid = 'lampiran'::regclass
      AND contype = 'c'
      AND pg_get_constraintdef(oid) ILIKE '%jenis%'
  LOOP
    EXECUTE format('ALTER TABLE lampiran DROP CONSTRAINT %I', c.conname);
  END LOOP;
END $$;

ALTER TABLE lampiran
  ADD CONSTRAINT lampiran_jenis_check
  CHECK (jenis IN ('faktur', 'bukti_pengurangan', 'qris', 'resep', 'nota_beban'));

-- 2. Perluas resep_terverifikasi untuk mendukung alur Resep Masuk dari Kasir
DO $$
DECLARE
  c RECORD;
BEGIN
  FOR c IN
    SELECT conname
    FROM pg_constraint
    WHERE conrelid = 'resep_terverifikasi'::regclass
      AND contype = 'c'
      AND pg_get_constraintdef(oid) ILIKE '%status%'
  LOOP
    EXECUTE format('ALTER TABLE resep_terverifikasi DROP CONSTRAINT %I', c.conname);
  END LOOP;
END $$;

ALTER TABLE resep_terverifikasi
  ADD CONSTRAINT resep_terverifikasi_status_check
  CHECK (status IN ('menunggu_verifikasi', 'siap_ditebus', 'ditebus', 'ditolak', 'batal'));

ALTER TABLE resep_terverifikasi
  ALTER COLUMN diverifikasi_oleh DROP NOT NULL,
  ALTER COLUMN diverifikasi_pada DROP NOT NULL,
  ALTER COLUMN nama_dokter DROP NOT NULL;

ALTER TABLE resep_terverifikasi
  ADD COLUMN IF NOT EXISTS telepon_pasien text,
  ADD COLUMN IF NOT EXISTS sip_dokter text,
  ADD COLUMN IF NOT EXISTS tanggal_resep date,
  ADD COLUMN IF NOT EXISTS lampiran_id uuid REFERENCES lampiran(id),
  ADD COLUMN IF NOT EXISTS catatan_kasir text,
  ADD COLUMN IF NOT EXISTS dikirim_oleh bigint REFERENCES pengguna(id),
  ADD COLUMN IF NOT EXISTS dikirim_pada timestamptz;

CREATE INDEX IF NOT EXISTS idx_resep_terverifikasi_status
  ON resep_terverifikasi (apotek_id, status, id DESC);

-- 3. Hubungkan Surat Pesanan ke Penerimaan & dukung cara bayar faktur (tempo/tunai/transfer)
DO $$
DECLARE
  c RECORD;
BEGIN
  FOR c IN
    SELECT conname
    FROM pg_constraint
    WHERE conrelid = 'surat_pesanan'::regclass
      AND contype = 'c'
      AND pg_get_constraintdef(oid) ILIKE '%status%'
  LOOP
    EXECUTE format('ALTER TABLE surat_pesanan DROP CONSTRAINT %I', c.conname);
  END LOOP;
END $$;

ALTER TABLE surat_pesanan
  ADD CONSTRAINT surat_pesanan_status_check
  CHECK (status IN (
    'draf',
    'menunggu_ttd',
    'ditandatangani',
    'disetujui',
    'dibagikan',
    'dikirim',
    'diterima_sebagian',
    'selesai'
  ));

ALTER TABLE baris_surat_pesanan
  ADD COLUMN IF NOT EXISTS jumlah_diterima integer NOT NULL DEFAULT 0 CHECK (jumlah_diterima >= 0);

ALTER TABLE penerimaan_barang
  ADD COLUMN IF NOT EXISTS surat_pesanan_id bigint REFERENCES surat_pesanan(id),
  ADD COLUMN IF NOT EXISTS cara_bayar text NOT NULL DEFAULT 'tempo' CHECK (cara_bayar IN ('tempo', 'tunai', 'transfer')),
  ADD COLUMN IF NOT EXISTS jatuh_tempo date,
  ADD COLUMN IF NOT EXISTS referensi_pembayaran text;

-- 4. Tabel Pengeluaran / Pembelian Lain (non-obat) untuk Owner
CREATE TABLE IF NOT EXISTS pengeluaran_lain (
  id bigserial PRIMARY KEY,
  apotek_id bigint NOT NULL REFERENCES apotek(id),
  tanggal date NOT NULL,
  kategori_akun_kode text NOT NULL,
  jumlah bigint NOT NULL CHECK (jumlah > 0),
  akun_bayar_kode text NOT NULL CHECK (akun_bayar_kode IN ('1110', '1120')),
  keterangan text NOT NULL,
  lampiran_id uuid REFERENCES lampiran(id),
  jurnal_id bigint REFERENCES jurnal(id),
  dibuat_oleh bigint NOT NULL REFERENCES pengguna(id),
  dibuat_pada timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_pengeluaran_lain_apotek_tanggal
  ON pengeluaran_lain (apotek_id, tanggal DESC, id DESC);
