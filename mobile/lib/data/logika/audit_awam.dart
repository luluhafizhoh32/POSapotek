import '../../inti/format.dart';

/// Kamus tunggal penerjemah kode aksi Jejak Audit menjadi kalimat bahasa Indonesia awam.
/// Dipakai oleh LayarJejakAudit dan diverifikasi oleh tes otomatis agar tidak ada kode mentah yang lolos.
const Map<String, String> kamusAksiAudit = {
  // Akun & Autentikasi
  'auth.masuk': 'masuk ke aplikasi',
  'auth.segarkan': 'memperbarui sesi masuk',
  'auth.ganti_sandi': 'mengganti kata sandi akun',
  'pengguna.buat': 'menambah akun pegawai baru',
  'pengguna.ubah': 'mengubah data akun pegawai',
  'pengguna.aktifkan': 'mengaktifkan akun pegawai',
  'pengguna.nonaktifkan': 'menonaktifkan akun pegawai',
  'pengguna.reset_sandi': 'mengatur ulang kata sandi pegawai',

  // Penjualan
  'penjualan.simpan': 'mencatat transaksi penjualan',
  'penjualan.override_fefo': 'mengambil batch yang bukan urutan FEFO',

  // Resep
  'resep.terima': 'menerima resep kertas dari pelanggan dan mengirim ke Apoteker',
  'resep.verifikasi': 'memverifikasi resep dan mengirim ke Kasir',
  'resep.tolak': 'menolak resep',
  'resep.tebus': 'menebus resep di kasir',

  // Stok, Barang, Pemasok, Penerimaan, Opname, Pengajuan, SP
  'barang.buat': 'menambah data barang baru',
  'barang.ubah': 'mengubah data barang',
  'barang.aktifkan': 'mengaktifkan kembali barang',
  'barang.nonaktifkan': 'menonaktifkan barang',
  'pemasok.buat': 'menambah pemasok (PBF) baru',
  'pemasok.ubah': 'mengubah data pemasok (PBF)',
  'pemasok.aktifkan': 'mengaktifkan pemasok (PBF)',
  'pemasok.nonaktifkan': 'menonaktifkan pemasok (PBF)',
  'penerimaan.simpan': 'mencatat penerimaan barang masuk dari PBF',
  'opname.simpan': 'menyimpan hasil stok opname',
  'pengajuan.buat': 'mengajukan pengurangan stok ke Apoteker',
  'pengajuan.setuju': 'mengesahkan pengajuan pengurangan stok',
  'pengajuan.tolak': 'menolak pengajuan pengurangan stok',
  'pengajuan.kembalikan': 'mengembalikan pengajuan stok ke Gudang untuk revisi',
  'surat_pesanan.buat': 'membuat Surat Pesanan (SP) ke PBF',
  'surat_pesanan.tandatangani': 'menandatangani Surat Pesanan (SP)',
  'surat_pesanan.bagikan': 'membagikan PDF Surat Pesanan (SP) ke PBF',

  // Keuangan & Pajak
  'akuntansi.saldo_awal': 'mencatat saldo awal pembukuan',
  'akuntansi.jurnal_manual': 'mencatat jurnal akuntansi manual',
  'periode.tutup': 'menutup periode pembukuan bulanan',
  'periode.buka_kembali': 'membuka kembali periode pembukuan',
  'utang.bayar': 'mencatat pembayaran utang usaha ke PBF',
  'pengeluaran.catat': 'mencatat pengeluaran non-obat',
  'aset.susutkan': 'mencatat penyusutan aset tetap',
  'pajak.tambah_tarif': 'menambah jadwal tarif pajak',
  'pajak.ubah_tarif': 'mengubah jadwal tarif pajak',
  'pajak.hapus_tarif': 'menghapus jadwal tarif pajak',
  'pajak.kembalikan_bawaan': 'mengembalikan tarif pajak ke acuan bawaan',
  // Alias lama (data historis sebelum penyeragaman)
  'TAMBAH_TARIF_PAJAK': 'menambah jadwal tarif pajak',
  'UBAH_TARIF_PAJAK': 'mengubah jadwal tarif pajak',
  'HAPUS_TARIF_PAJAK': 'menghapus jadwal tarif pajak',
  'KEMBALIKAN_TARIF_BAWAAN': 'mengembalikan tarif pajak ke acuan bawaan',

  // Pengaturan & Sistem
  'apotek.buat': 'membuat data apotek baru',
  'pengaturan.ubah': 'memperbarui pengaturan apotek',
  'pengaturan.hapus_data_contoh': 'menghapus data contoh apotek',
  'impor.data_lokal': 'mengimpor data lokal ke server',
  'laporan_bulanan.kirim': 'menerbitkan laporan bulanan otomatis',
  'near_expired.kirim': 'mengirim pengingat obat mendekati kedaluwarsa',
  'job.gagal': 'tugas otomatis mengalami kendala',
};

String labelPeranAwam(String? peran) => switch (peran?.toLowerCase()) {
      'pemilik' => 'Pemilik',
      'apa' => 'Apoteker',
      'staf_gudang' => 'Gudang',
      'kasir' => 'Kasir',
      _ => '',
    };

/// Mengelompokkan kode aksi ke 6 kategori kartu filter Jejak Audit.
String kategoriAudit(String aksi) {
  final a = aksi.toLowerCase();
  if (a.startsWith('penjualan.')) return 'penjualan';
  if (a.startsWith('resep.')) return 'resep';
  if (a.startsWith('barang.') ||
      a.startsWith('pemasok.') ||
      a.startsWith('penerimaan.') ||
      a.startsWith('opname.') ||
      a.startsWith('pengajuan.') ||
      a.startsWith('surat_pesanan.') ||
      a.startsWith('near_expired.')) {
    return 'stok';
  }
  if (a.startsWith('akuntansi.') ||
      a.startsWith('periode.') ||
      a.startsWith('utang.') ||
      a.startsWith('pengeluaran.') ||
      a.startsWith('aset.') ||
      a.startsWith('pajak.') ||
      a.contains('tarif_pajak') ||
      a.contains('tarif_bawaan') ||
      a.startsWith('laporan_bulanan.')) {
    return 'keuangan';
  }
  if (a.startsWith('pengaturan.') ||
      a.startsWith('apotek.') ||
      a.startsWith('impor.') ||
      a.startsWith('job.')) {
    return 'pengaturan';
  }
  return 'akun';
}

/// Mengubah kode aksi + detail menjadi kalimat lengkap yang mudah dibaca pegawai awam.
String teksAuditAwam(
  String aksi,
  Map<String, dynamic>? detail, {
  String? namaPengguna,
  String? peranPengguna,
}) {
  final d = detail ?? const <String, dynamic>{};
  final peranLbl = labelPeranAwam(peranPengguna);
  final pelaku = (namaPengguna != null && namaPengguna.trim().isNotEmpty)
      ? (peranLbl.isNotEmpty ? '${namaPengguna.trim()} ($peranLbl)' : namaPengguna.trim())
      : (peranLbl.isNotEmpty ? peranLbl : 'Pengguna');

  switch (aksi) {
    case 'penjualan.simpan':
      final nomor = d['nomor']?.toString();
      final total = (d['total'] as num?)?.toInt();
      final bagNomor = nomor != null ? ' $nomor' : '';
      final bagTotal = total != null ? ' senilai ${formatRupiah(total)}' : '';
      return '$pelaku mencatat penjualan$bagNomor$bagTotal';
    case 'penjualan.override_fefo':
      final barang = d['barang_nama'] ?? d['barang'] ?? 'obat';
      final batch = d['nomor_batch'] ?? d['batch'] ?? '';
      final alasan = d['alasan'] ?? d['alasan_bukan_fefo'] ?? '-';
      return '$pelaku mengambil batch yang bukan urutan FEFO: $barang${batch.toString().isNotEmpty ? ' batch $batch' : ''}, alasan: $alasan';
    case 'penerimaan.simpan':
      final faktur = d['nomor_faktur']?.toString();
      final nomor = d['nomor']?.toString();
      return '$pelaku mencatat barang masuk${nomor != null ? ' ($nomor)' : ''}${faktur != null ? ' faktur $faktur' : ''}';
    case 'utang.bayar':
      final faktur = d['nomor_faktur']?.toString();
      final jumlah = (d['jumlah'] as num?)?.toInt();
      return '$pelaku membayar utang PBF${faktur != null ? ' faktur $faktur' : ''}${jumlah != null ? ' sebesar ${formatRupiah(jumlah)}' : ''}';
    case 'pengeluaran.catat':
      final ket = d['keterangan']?.toString();
      final jumlah = (d['jumlah'] as num?)?.toInt();
      return '$pelaku mencatat pengeluaran${ket != null ? ' "$ket"' : ''}${jumlah != null ? ' sebesar ${formatRupiah(jumlah)}' : ''}';
    case 'pajak.tambah_tarif':
    case 'TAMBAH_TARIF_PAJAK':
      final tarif = d['tarif_persen'] ?? '';
      final mulai = d['berlaku_mulai']?.toString();
      return '$pelaku menambah jadwal tarif pajak${tarif.toString().isNotEmpty ? ' $tarif%' : ''}${mulai != null ? ' berlaku mulai ${formatTanggal(mulai)}' : ''}';
    case 'periode.tutup':
      final per = d['periode']?.toString();
      return '$pelaku menutup periode pembukuan${per != null ? ' $per' : ''}';
    case 'resep.terima':
      final pas = d['nama_pasien']?.toString();
      return '$pelaku menerima resep kertas${pas != null ? ' untuk pasien $pas' : ''} dan mengirim ke Apoteker';
    case 'resep.verifikasi':
      final pas = d['nama_pasien']?.toString();
      return '$pelaku memverifikasi resep${pas != null ? ' pasien $pas' : ''} dan mengirim ke Kasir';
    case 'resep.tolak':
      final pas = d['nama_pasien']?.toString();
      final alasan = d['alasan_penolakan']?.toString();
      return '$pelaku menolak resep${pas != null ? ' pasien $pas' : ''}${alasan != null ? ' ($alasan)' : ''}';
    case 'surat_pesanan.buat':
      final nomor = d['nomor']?.toString();
      return '$pelaku membuat Surat Pesanan${nomor != null ? ' $nomor' : ''}';
    case 'surat_pesanan.tandatangani':
      final nomor = d['nomor']?.toString();
      return '$pelaku menandatangani Surat Pesanan${nomor != null ? ' $nomor' : ''}';
    case 'surat_pesanan.bagikan':
      final nomor = d['nomor']?.toString();
      return '$pelaku membagikan Surat Pesanan${nomor != null ? ' $nomor' : ''} ke PBF';
  }

  final frasa = kamusAksiAudit[aksi];
  if (frasa != null) {
    return '$pelaku $frasa';
  }

  // Cadangan aman: ubah kode tak dikenal menjadi kata terbaca (tidak pernah tampil mentah)
  final bersih = aksi
      .replaceAll('.', ' ')
      .replaceAll('_', ' ')
      .toLowerCase()
      .trim();
  return '$pelaku melakukan aktivitas $bersih';
}

/// Mengubah detail audit menjadi daftar pasangan (label, nilai) dalam bahasa awam tanpa nama tabel/ID/JSON.
List<({String label, String nilai})> ringkasanDetailAudit(
    Map<String, dynamic>? detail) {
  if (detail == null || detail.isEmpty) return const [];
  const labelKunci = {
    'nomor': 'Nomor Dokumen',
    'nomor_faktur': 'Nomor Faktur',
    'nomor_resep': 'Nomor Resep',
    'nama_pasien': 'Pasien',
    'nama_dokter': 'Dokter',
    'barang_nama': 'Nama Obat',
    'nomor_batch': 'Nomor Batch',
    'alasan': 'Alasan',
    'alasan_bukan_fefo': 'Alasan Bukan FEFO',
    'alasan_penolakan': 'Alasan Penolakan',
    'cara_bayar': 'Cara Bayar',
    'golongan': 'Golongan',
    'periode': 'Periode',
    'keterangan': 'Keterangan',
    'status': 'Status',
    'berlaku_mulai': 'Berlaku Mulai',
    'dasar_hukum': 'Dasar Hukum',
    'sebelum': 'Sebelum',
    'sesudah': 'Sesudah',
  };
  final hasil = <({String label, String nilai})>[];
  for (final e in detail.entries) {
    final k = e.key;
    if (k == 'id' || k.endsWith('_id') || e.value == null) continue;
    final val = e.value;
    if (val is Map || val is List) continue;
    if (k == 'total' || k == 'jumlah') {
      final n = (val is num) ? val.toInt() : int.tryParse('$val');
      hasil.add((
        label: k == 'total' ? 'Total Nilai' : 'Jumlah',
        nilai: n != null && k == 'total' ? formatRupiah(n) : '$val',
      ));
      continue;
    }
    final lbl = labelKunci[k];
    if (lbl != null && '$val'.trim().isNotEmpty) {
      hasil.add((label: lbl, nilai: '$val'));
    }
  }
  return hasil;
}
