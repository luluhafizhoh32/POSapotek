import 'package:flutter_test/flutter_test.dart';
import 'package:pharmapos_mobile/data/logika/audit_awam.dart';

void main() {
  test('Bagian G: Semua kode aksi audit di backend & lokal punya terjemahan bahasa awam', () {
    const semuaKode = [
      'apotek.buat',
      'laporan_bulanan.kirim',
      'near_expired.kirim',
      'job.gagal',
      'auth.masuk',
      'auth.segarkan',
      'auth.ganti_sandi',
      'pengguna.buat',
      'pengguna.ubah',
      'pengguna.aktifkan',
      'pengguna.nonaktifkan',
      'pengguna.reset_sandi',
      'pengaturan.ubah',
      'pengaturan.hapus_data_contoh',
      'barang.buat',
      'barang.ubah',
      'barang.aktifkan',
      'barang.nonaktifkan',
      'pemasok.buat',
      'pemasok.ubah',
      'pemasok.aktifkan',
      'pemasok.nonaktifkan',
      'penjualan.override_fefo',
      'penjualan.simpan',
      'penerimaan.simpan',
      'opname.simpan',
      'pengajuan.buat',
      'pengajuan.setuju',
      'pengajuan.tolak',
      'pengajuan.kembalikan',
      'resep.terima',
      'resep.verifikasi',
      'resep.tolak',
      'resep.tebus',
      'akuntansi.saldo_awal',
      'akuntansi.jurnal_manual',
      'periode.tutup',
      'periode.buka_kembali',
      'utang.bayar',
      'pengeluaran.catat',
      'surat_pesanan.buat',
      'surat_pesanan.tandatangani',
      'surat_pesanan.bagikan',
      'aset.susutkan',
      'impor.data_lokal',
      'pajak.tambah_tarif',
      'pajak.ubah_tarif',
      'pajak.hapus_tarif',
      'pajak.kembalikan_bawaan',
      'TAMBAH_TARIF_PAJAK',
      'UBAH_TARIF_PAJAK',
      'HAPUS_TARIF_PAJAK',
      'KEMBALIKAN_TARIF_BAWAAN',
    ];

    for (final kode in semuaKode) {
      expect(
        kamusAksiAudit.containsKey(kode),
        isTrue,
        reason: 'Kode aksi audit "$kode" belum memiliki terjemahan di kamusAksiAudit!',
      );
      final teks = teksAuditAwam(kode, const {}, namaPengguna: 'Siti', peranPengguna: 'kasir');
      expect(teks.contains(kode), isFalse, reason: 'Kode mentah "$kode" bocor ke teks awam: $teks');
    }

    // Contoh kalimat lengkap sesuai spesifikasi
    final pj = teksAuditAwam(
      'penjualan.simpan',
      {'nomor': 'PJ-0123', 'total': 45000},
      namaPengguna: 'Siti',
      peranPengguna: 'kasir',
    );
    expect(pj, contains('Siti (Kasir)'));
    expect(pj, contains('PJ-0123'));
    expect(pj, contains('45.000'));

    // Kode tak dikenal tetap terbaca manusia (bukan kode mentah)
    final cadangan = teksAuditAwam('fitur_baru.aksi_khusus', const {}, namaPengguna: 'Rina');
    expect(cadangan.contains('_'), isFalse);
    expect(cadangan.contains('.'), isFalse);
  });
}
