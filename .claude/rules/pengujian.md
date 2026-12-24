---
paths:
  - "backend/test/**/*.ts"
---

# Aturan pengujian

- Satu berkas untuk satu kebutuhan: `test/kebutuhan/kf-<nomor>-<nama>.test.ts`.
- Angka dan nama mengikuti kriteria penerimaan pada PRD. Hasil yang diharapkan ditulis langsung, bukan dihitung ulang dengan kode yang diuji.
- Uji keadaan yang harus ditolak, lalu pastikan stok dan jurnal tidak berubah.
- Uji hak akses mengirim permintaan langsung ke peladen dengan token peran tersebut.
- Pakai `siapkanApotekUji` untuk data contoh dan `Jam.atur` untuk tanggal.
- Basis data uji harus bernama `pos_apotek_test`. Pengujian mengosongkan tabelnya.
