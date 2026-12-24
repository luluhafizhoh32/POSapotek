-- Migrasi 0019: keputusan telaah tim.

-- KF-125: resep dapat ditebus bertahap. Isinya jumlah yang sudah ditebus per urutan obat, misalnya {"0": 2}.
ALTER TABLE resep_terverifikasi
  ADD COLUMN IF NOT EXISTS jumlah_ditebus JSONB NOT NULL DEFAULT '{}'::jsonb;

-- KF-136: selisih pembulatan PPN dicatat terpisah dari selisih stok.
INSERT INTO akun (apotek_id, kode, nama, tipe, saldo_normal)
SELECT id, '5140', 'Selisih Pembulatan', 'beban', 'debit'
FROM apotek
ON CONFLICT (apotek_id, kode) DO NOTHING;
