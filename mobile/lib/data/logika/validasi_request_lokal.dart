/// Validator request Mode Lokal setara skema Zod backend.
/// Mengembalikan payload yang sudah dibersihkan (field tak dikenal dibuang)
/// atau melempar [GalatValidasiLokal] (HTTP 400 VALIDASI_GAGAL).
class GalatValidasiLokal implements Exception {
  final String kode;
  final String pesan;
  const GalatValidasiLokal(this.pesan, {this.kode = 'VALIDASI_GAGAL'});

  @override
  String toString() => pesan;
}

const _caraBayarValid = {'tunai', 'qris', 'debit', 'transfer', 'ewallet'};
const _golonganValid = {
  'bebas',
  'bebas_terbatas',
  'keras',
  'prekursor',
  'psikotropika',
  'narkotika',
};
const _kategoriValid = {'generik', 'paten'};

Map<String, dynamic> validasiPayloadResep(
  Map<String, dynamic> body, {
  required bool ditolak,
}) {
  final dokter = (body['nama_dokter']?.toString() ?? '').trim();
  final pasien = (body['nama_pasien']?.toString() ?? '').trim();
  if (dokter.length < 2) {
    throw const GalatValidasiLokal('Nama dokter wajib diisi (minimal 2 karakter).');
  }
  if (pasien.length < 2) {
    throw const GalatValidasiLokal('Nama pasien wajib diisi (minimal 2 karakter).');
  }

  final obatRaw = body['daftar_obat'];
  if (obatRaw is! List || obatRaw.isEmpty) {
    throw const GalatValidasiLokal('daftar_obat wajib berupa daftar objek dan minimal 1 obat.');
  }
  final daftarObat = <Map<String, dynamic>>[];
  for (final item in obatRaw) {
    if (item is! Map) {
      throw const GalatValidasiLokal(
        'Setiap elemen daftar_obat wajib berupa objek {nama, dosis, jumlah}, bukan teks polos.',
      );
    }
    final nama = (item['nama']?.toString() ?? '').trim();
    if (nama.isEmpty) {
      throw const GalatValidasiLokal('Nama obat pada daftar_obat wajib diisi.');
    }
    daftarObat.add({
      if (item['barang_id'] != null)
        'barang_id': (item['barang_id'] as num).toInt(),
      'nama': nama,
      'dosis': (item['dosis']?.toString() ?? item['aturan_pakai']?.toString() ?? 'Sesuai anjuran dokter').trim(),
      'jumlah': (item['jumlah']?.toString() ?? '1').trim(),
    });
  }

  final perRaw = body['peringatan_ai'];
  final peringatan = <Map<String, dynamic>>[];
  if (perRaw != null) {
    if (perRaw is! List) {
      throw const GalatValidasiLokal('peringatan_ai wajib berupa daftar objek.');
    }
    for (final p in perRaw) {
      if (p is! Map) {
        throw const GalatValidasiLokal(
          'Setiap elemen peringatan_ai wajib berupa objek {judul, tingkat, mekanisme, saran}.',
        );
      }
      peringatan.add({
        'judul': (p['judul']?.toString() ?? 'Peringatan Interaksi').trim(),
        'tingkat': (p['tingkat']?.toString() ?? 'sedang').trim(),
        if (p['mekanisme'] != null) 'mekanisme': '${p['mekanisme']}'.trim(),
        if (p['saran'] != null) 'saran': '${p['saran']}'.trim(),
      });
    }
  }

  final alasanTolak = (body['alasan_penolakan']?.toString() ?? '').trim();
  if (ditolak && alasanTolak.length < 5) {
    throw const GalatValidasiLokal('Alasan penolakan resep wajib diisi (minimal 5 karakter).');
  }

  final usia = body['usia_pasien'] == null ? null : (body['usia_pasien'] as num).toInt();
  if (usia != null && (usia < 0 || usia > 120)) {
    throw const GalatValidasiLokal('Usia pasien harus antara 0 dan 120.');
  }

  return {
    'nama_dokter': dokter,
    'nama_pasien': pasien,
    'usia_pasien': usia,
    'satuan_usia': (body['satuan_usia']?.toString() ?? 'tahun') == 'bulan' ? 'bulan' : 'tahun',
    'daftar_obat': daftarObat,
    'peringatan_ai': peringatan,
    'catatan_klinis': body['catatan_klinis']?.toString().trim(),
    'alasan_penolakan': ditolak ? alasanTolak : null,
  };
}

Map<String, dynamic> validasiPayloadPenjualan(Map<String, dynamic> body) {
  final barisRaw = body['baris'];
  if (barisRaw is! List || barisRaw.isEmpty) {
    throw const GalatValidasiLokal('Minimal 1 barang wajib dimasukkan pada transaksi penjualan.');
  }
  final baris = <Map<String, dynamic>>[];
  for (final b in barisRaw) {
    if (b is! Map) throw const GalatValidasiLokal('Format baris penjualan tidak valid.');
    final brgId = (b['barang_id'] as num?)?.toInt();
    final qty = (b['jumlah'] as num?)?.toInt();
    if (brgId == null || brgId <= 0 || qty == null || qty <= 0) {
      throw const GalatValidasiLokal('barang_id dan jumlah harus berupa angka positif.');
    }
    final batchDipilih = (b['batch_dipilih_id'] as num?)?.toInt();
    final alasanBukan = b['alasan_bukan_fefo']?.toString().trim();
    baris.add({
      'barang_id': brgId,
      'jumlah': qty,
      if (batchDipilih != null && batchDipilih > 0) 'batch_dipilih_id': batchDipilih,
      if (alasanBukan != null && alasanBukan.isNotEmpty) 'alasan_bukan_fefo': alasanBukan,
    });
  }

  final cara = (body['cara_bayar']?.toString() ?? 'tunai').trim().toLowerCase();
  if (!_caraBayarValid.contains(cara)) {
    throw GalatValidasiLokal('Metode pembayaran tidak dikenal: $cara.');
  }

  Map<String, dynamic>? resepObj;
  if (body['resep'] is Map) {
    final r = body['resep'] as Map;
    final no = (r['nomor_resep']?.toString() ?? '').trim();
    final pas = (r['nama_pasien']?.toString() ?? '').trim();
    final dok = (r['nama_dokter']?.toString() ?? '').trim();
    if (no.isNotEmpty) {
      resepObj = {
        'nomor_resep': no,
        'nama_pasien': pas.isEmpty ? 'Pasien Resep' : pas,
        'nama_dokter': dok.isEmpty ? 'Dokter Penulis Resep' : dok,
        if (r['tanggal_resep'] != null) 'tanggal_resep': '${r['tanggal_resep']}',
      };
    }
  } else if (body['resep_nomor'] != null &&
      body['resep_nomor'].toString().trim().isNotEmpty) {
    resepObj = {
      'nomor_resep': body['resep_nomor'].toString().trim(),
      'nama_pasien': (body['resep_pasien']?.toString() ?? 'Pasien Resep').trim(),
      'nama_dokter': (body['resep_dokter']?.toString() ?? 'Dokter Penulis Resep').trim(),
    };
  }

  return {
    'baris': baris,
    'cara_bayar': cara,
    'uang_diterima': body['uang_diterima'] == null
        ? null
        : (body['uang_diterima'] as num).toInt(),
    'referensi_pembayaran': body['referensi_pembayaran']?.toString().trim(),
    'bank_edc': body['bank_edc']?.toString().trim(),
    if (body['versi_alokasi'] != null &&
        body['versi_alokasi'].toString().trim().isNotEmpty)
      'versi_alokasi': body['versi_alokasi'].toString().trim(),
    'resep': resepObj,
  };
}

Map<String, dynamic> validasiPayloadBarang(Map<String, dynamic> body) {
  final kode = (body['kode']?.toString() ?? '').trim().toUpperCase();
  final nama = (body['nama']?.toString() ?? '').trim();
  if (kode.length < 2) throw const GalatValidasiLokal('Kode barang minimal 2 karakter.');
  if (nama.length < 2) throw const GalatValidasiLokal('Nama barang minimal 2 karakter.');
  final kategori = (body['kategori']?.toString() ?? 'generik').toLowerCase();
  if (!_kategoriValid.contains(kategori)) {
    throw GalatValidasiLokal('Kategori harus generik atau paten.');
  }
  final golongan = (body['golongan']?.toString() ?? 'bebas').toLowerCase();
  if (!_golonganValid.contains(golongan)) {
    throw GalatValidasiLokal('Golongan obat tidak dikenal: $golongan.');
  }
  final hargaJual = (body['harga_jual'] as num?)?.toInt() ?? 0;
  if (hargaJual <= 0) {
    throw const GalatValidasiLokal('Harga jual harus lebih besar dari 0.');
  }
  return {
    ...body,
    'kode': kode,
    'nama': nama,
    'kategori': kategori,
    'golongan': golongan,
    'harga_jual': hargaJual,
  };
}
