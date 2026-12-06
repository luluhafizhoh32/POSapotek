-- Migrasi 0009: Pengaturan QRIS statis & rekening transfer apotek + referensi pembayaran nontunai

ALTER TABLE pengaturan_apotek
  ADD COLUMN IF NOT EXISTS qris_lampiran_id uuid REFERENCES lampiran(id),
  ADD COLUMN IF NOT EXISTS bank_nama text,
  ADD COLUMN IF NOT EXISTS bank_nomor_rekening text,
  ADD COLUMN IF NOT EXISTS bank_atas_nama text;

ALTER TABLE penjualan
  ADD COLUMN IF NOT EXISTS referensi_pembayaran text,
  ADD COLUMN IF NOT EXISTS bank_edc text;
