---
paths:
  - "mobile/lib/**/*.dart"
---

# Aturan aplikasi Flutter

- Warna, ukuran, dan jarak mengikuti `docs/10-ui/tokens.css`. Jangan menulis kode warna baru di berkas layar.
- Tombol setinggi minimal 48 px. Tindakan akuntansi selalu berlabel teks.
- Layar tetap terbaca pada lebar 320 px.
- Nilai dari API dibaca dengan `bacaBool`, `bacaInt`, `bacaDouble`, dan `bacaString`, bukan `as`.
- Galat data ditampilkan ke pengguna beserta tombol coba lagi, tidak ditelan.
- Respons mode lokal harus sama bentuknya dengan backend sesuai `shared/kontrak_respons.json`.
