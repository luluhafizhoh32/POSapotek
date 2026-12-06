import 'package:intl/intl.dart';

String formatRibuan(int nilai) {
  final negatif = nilai < 0;
  final absStr = nilai.abs().toString();
  final buf = StringBuffer();
  for (int i = 0; i < absStr.length; i++) {
    if (i > 0 && (absStr.length - i) % 3 == 0) {
      buf.write('.');
    }
    buf.write(absStr[i]);
  }
  return negatif ? '-$buf' : buf.toString();
}

String formatRupiah(int nilai) {
  if (nilai < 0) {
    return '-Rp${formatRibuan(nilai.abs())}';
  }
  return 'Rp${formatRibuan(nilai)}';
}

int parseRupiahInput(String teks) {
  final digits = teks.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return 0;
  return int.tryParse(digits) ?? 0;
}

String formatTanggal(dynamic nilai) {
  if (nilai == null) return '-';
  final dt = nilai is DateTime ? nilai : DateTime.tryParse(nilai.toString());
  if (dt == null) return nilai.toString();
  return DateFormat('d MMM yyyy', 'id_ID').format(dt.toLocal());
}

/// Format tanggal pendek bahasa Indonesia, mis. "6 Des 2026".
String formatTanggalPendek(dynamic nilai) => formatTanggal(nilai);

/// Format bulan dan tahun bahasa Indonesia, mis. "Desember 2026".
/// Menerima DateTime, "YYYY-MM", atau "YYYY-MM-DD" / ISO timestamp.
String formatBulanTahun(dynamic nilai) {
  if (nilai == null) return '-';
  DateTime? dt;
  if (nilai is DateTime) {
    dt = nilai;
  } else {
    final s = nilai.toString().trim();
    if (RegExp(r'^\d{4}-\d{2}$').hasMatch(s)) {
      dt = DateTime.tryParse('$s-01');
    } else {
      dt = DateTime.tryParse(s);
    }
  }
  if (dt == null) return nilai.toString();
  return DateFormat('MMMM yyyy', 'id_ID').format(dt.toLocal());
}

/// Format DateTime ke string ISO tanggal "YYYY-MM-DD" untuk dikirim ke backend.
String formatIsoTanggal(DateTime dt) {
  final y = dt.year.toString().padLeft(4, '0');
  final m = dt.month.toString().padLeft(2, '0');
  final d = dt.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// Format DateTime ke string ISO bulan "YYYY-MM" untuk dikirim ke backend.
String formatIsoBulan(DateTime dt) {
  final y = dt.year.toString().padLeft(4, '0');
  final m = dt.month.toString().padLeft(2, '0');
  return '$y-$m';
}

String formatJam(dynamic nilai) {
  if (nilai == null) return '-';
  final dt = nilai is DateTime ? nilai : DateTime.tryParse(nilai.toString());
  if (dt == null) return nilai.toString();
  return DateFormat('HH:mm', 'id_ID').format(dt.toLocal());
}

String formatTanggalJam(dynamic nilai) {
  if (nilai == null) return '-';
  final dt = nilai is DateTime ? nilai : DateTime.tryParse(nilai.toString());
  if (dt == null) return nilai.toString();
  return DateFormat('d MMM yyyy HH:mm', 'id_ID').format(dt.toLocal());
}

/// Fallback umum untuk mengubah kode snake_case menjadi teks manusiawi.
String formatLabelManusia(String? kode) {
  if (kode == null || kode.trim().isEmpty) return '-';
  return kode
      .trim()
      .split(RegExp(r'[_\s]+'))
      .where((p) => p.isNotEmpty)
      .map((p) => '${p[0].toUpperCase()}${p.substring(1).toLowerCase()}')
      .join(' ');
}

String labelAlasanPengurangan(String? kode) {
  return switch (kode?.toLowerCase()) {
    'selisih_opname' => 'Selisih Opname',
    'rusak' => 'Barang Rusak',
    'kedaluwarsa' => 'Kedaluwarsa',
    'hilang' => 'Barang Hilang',
    'retur_pbf' => 'Retur ke PBF',
    'lainnya' => 'Lainnya',
    _ => formatLabelManusia(kode),
  };
}

String labelStatus(String? kode) {
  return switch (kode?.toLowerCase()) {
    'menunggu' => 'Menunggu',
    'menunggu_ttd' => 'Menunggu Tanda Tangan',
    'menunggu_pengesahan' => 'Menunggu Pengesahan',
    'disahkan' => 'Disahkan',
    'disetujui' => 'Disetujui',
    'ditolak' => 'Ditolak',
    'siap_ditebus' => 'Siap Ditebus',
    'ditebus' || 'sudah_ditebus' => 'Sudah Ditebus',
    'dibatalkan' => 'Dibatalkan',
    'lunas' => 'Lunas',
    'belum_lunas' || 'terbuka' => 'Belum Lunas',
    'sebagian' => 'Dibayar Sebagian',
    'draf' => 'Draf',
    'terkirim' => 'Terkirim',
    'diterima' => 'Diterima',
    'diposting' => 'Diposting',
    'ditutup' => 'Ditutup',
    'tertunda' => 'Menunggu Kirim',
    'gagal' => 'Gagal Kirim',
    'berhasil' || 'selesai' => 'Selesai',
    'aktif' => 'Aktif',
    'nonaktif' => 'Nonaktif',
    _ => formatLabelManusia(kode),
  };
}

String labelGolongan(String? kode) {
  return switch (kode?.toLowerCase()) {
    'bebas' => 'Obat Bebas',
    'bebas_terbatas' => 'Bebas Terbatas',
    'keras' => 'Obat Keras',
    'prekursor' => 'Prekursor',
    'oot' => 'Obat-Obat Tertentu',
    'narkotika' => 'Narkotika',
    'psikotropika' => 'Psikotropika',
    'alkes' => 'Alat Kesehatan',
    'suplemen' => 'Suplemen',
    _ => formatLabelManusia(kode),
  };
}

String labelCaraBayar(String? kode) {
  return switch (kode?.toLowerCase()) {
    'tunai' => 'Tunai',
    'qris' || 'ewallet' => 'QRIS / E-Wallet',
    'debit' => 'Kartu Debit',
    'transfer' => 'Transfer Bank',
    _ => formatLabelManusia(kode),
  };
}

String labelPeran(String? kode) {
  return switch (kode?.toLowerCase()) {
    'kasir' => 'Kasir',
    'staf_gudang' => 'Staf Gudang',
    'apa' => 'Apoteker',
    'pemilik' => 'Pemilik',
    _ => formatLabelManusia(kode),
  };
}
