/// Logika murni Kartu Stok & Pemeriksaan Integritas Mutasi Stok (identik dengan backend/src/lib/kartuStok.ts).
library;

const List<String> daftarJenisMutasiKanonik = <String>[
  'saldo_awal',
  'penerimaan',
  'penjualan',
  'opname_kurang',
  'opname_lebih',
  'pengurangan',
  'retur_pbf',
  'migrasi_saldo',
];

String labelJenisMutasi(String jenis) {
  switch (jenis) {
    case 'saldo_awal':
      return 'Saldo Awal';
    case 'penerimaan':
      return 'Penerimaan';
    case 'penjualan':
      return 'Penjualan';
    case 'opname_kurang':
      return 'Opname Kurang';
    case 'opname_lebih':
      return 'Opname Lebih';
    case 'pengurangan':
      return 'Pengurangan';
    case 'retur_pbf':
      return 'Retur PBF';
    case 'migrasi_saldo':
      return 'Migrasi Saldo';
    default:
      return jenis;
  }
}

class BatchIntegritasInput {
  final int batchId;
  final int barangId;
  final String nomorBatch;
  final String namaBarang;
  final int stok;

  const BatchIntegritasInput({
    required this.batchId,
    required this.barangId,
    required this.nomorBatch,
    required this.namaBarang,
    required this.stok,
  });
}

class MutasiIntegritasInput {
  final int id;
  final int batchId;
  final int jumlah;
  final String waktu;
  final int? sisaBatchSetelah;

  const MutasiIntegritasInput({
    required this.id,
    required this.batchId,
    required this.jumlah,
    required this.waktu,
    this.sisaBatchSetelah,
  });
}

class KetidakcocokanStok {
  final int batchId;
  final int barangId;
  final String nomorBatch;
  final String namaBarang;
  final int stokBatch;
  final int jumlahMutasi;
  final int? sisaMutasiTerakhir;
  final int selisih;
  final String alasan;

  const KetidakcocokanStok({
    required this.batchId,
    required this.barangId,
    required this.nomorBatch,
    required this.namaBarang,
    required this.stokBatch,
    required this.jumlahMutasi,
    required this.sisaMutasiTerakhir,
    required this.selisih,
    required this.alasan,
  });

  Map<String, dynamic> keJson() => {
        'batch_id': batchId,
        'barang_id': barangId,
        'nomor_batch': nomorBatch,
        'nama_barang': namaBarang,
        'stok_batch': stokBatch,
        'jumlah_mutasi': jumlahMutasi,
        'sisa_mutasi_terakhir': sisaMutasiTerakhir,
        'selisih': selisih,
        'alasan': alasan,
      };
}

/// Memeriksa bahwa untuk setiap batch:
/// 1) SUM(mutasi_stok.jumlah) == batch_barang.stok
/// 2) sisa_batch_setelah mutasi terakhir (bila ada) == batch_barang.stok
List<KetidakcocokanStok> periksaIntegritasStok({
  required List<BatchIntegritasInput> batches,
  required List<MutasiIntegritasInput> mutasi,
}) {
  final perBatch = <int, List<MutasiIntegritasInput>>{};
  for (final m in mutasi) {
    perBatch.putIfAbsent(m.batchId, () => []).add(m);
  }

  final hasil = <KetidakcocokanStok>[];
  for (final b in batches) {
    final daftar = List<MutasiIntegritasInput>.from(perBatch[b.batchId] ?? const []);
    daftar.sort((a, c) => a.id.compareTo(c.id));

    int sumMutasi = 0;
    for (final m in daftar) {
      sumMutasi += m.jumlah;
    }
    final terakhir = daftar.isEmpty ? null : daftar.last;
    final sisaTerakhir = terakhir?.sisaBatchSetelah;

    final sumBeda = sumMutasi != b.stok;
    final sisaBeda = sisaTerakhir != null && sisaTerakhir != b.stok;

    if (sumBeda || sisaBeda) {
      final alasanList = <String>[];
      if (sumBeda) {
        alasanList.add('Jumlah mutasi ($sumMutasi) != stok batch (${b.stok})');
      }
      if (sisaBeda) {
        alasanList.add('Sisa mutasi terakhir ($sisaTerakhir) != stok batch (${b.stok})');
      }
      hasil.add(KetidakcocokanStok(
        batchId: b.batchId,
        barangId: b.barangId,
        nomorBatch: b.nomorBatch,
        namaBarang: b.namaBarang,
        stokBatch: b.stok,
        jumlahMutasi: sumMutasi,
        sisaMutasiTerakhir: sisaTerakhir,
        selisih: b.stok - sumMutasi,
        alasan: alasanList.join('; '),
      ));
    }
  }
  return hasil;
}

class BarisMutasiKartuInput {
  final int id;
  final int batchId;
  final String nomorBatch;
  final String tanggalKedaluwarsa;
  final String jenis;
  final int jumlah;
  final String waktu;
  final String? sumberTipe;
  final int? sumberId;
  final String? nomorDokumen;
  final String? keterangan;
  final String? pengguna;
  final bool bukanFefo;
  final String? alasanBukanFefo;

  const BarisMutasiKartuInput({
    required this.id,
    required this.batchId,
    required this.nomorBatch,
    required this.tanggalKedaluwarsa,
    required this.jenis,
    required this.jumlah,
    required this.waktu,
    this.sumberTipe,
    this.sumberId,
    this.nomorDokumen,
    this.keterangan,
    this.pengguna,
    this.bukanFefo = false,
    this.alasanBukanFefo,
  });
}

class BarisKartuStok {
  final int id;
  final String tanggal;
  final String waktu;
  final String jenis;
  final String labelJenis;
  final String nomorDokumen;
  final String keterangan;
  final int batchId;
  final String nomorBatch;
  final String tanggalKedaluwarsa;
  final int masuk;
  final int keluar;
  final int sisa;
  final String pengguna;
  final String? sumberTipe;
  final int? sumberId;
  final bool sesuaiFefo;
  final String? alasanBukanFefo;

  const BarisKartuStok({
    required this.id,
    required this.tanggal,
    required this.waktu,
    required this.jenis,
    required this.labelJenis,
    required this.nomorDokumen,
    required this.keterangan,
    required this.batchId,
    required this.nomorBatch,
    required this.tanggalKedaluwarsa,
    required this.masuk,
    required this.keluar,
    required this.sisa,
    required this.pengguna,
    this.sumberTipe,
    this.sumberId,
    required this.sesuaiFefo,
    this.alasanBukanFefo,
  });

  Map<String, dynamic> keJson() => {
        'id': id,
        'tanggal': tanggal,
        'waktu': waktu,
        'jenis': jenis,
        'label_jenis': labelJenis,
        'nomor_dokumen': nomorDokumen,
        'keterangan': keterangan,
        'batch': {
          'id': batchId,
          'nomor_batch': nomorBatch,
          'tanggal_kedaluwarsa': tanggalKedaluwarsa,
        },
        'masuk': masuk,
        'keluar': keluar,
        'sisa': sisa,
        'pengguna': pengguna,
        'sumber_tipe': sumberTipe,
        'sumber_id': sumberId,
        'sesuai_fefo': sesuaiFefo,
        'alasan_bukan_fefo': alasanBukanFefo,
      };
}

class HasilKartuStok {
  final int saldoAwalPeriode;
  final List<BarisKartuStok> baris;
  final int saldoAkhirPeriode;
  final int stokSistemSaatIni;
  final String statusIntegritas;

  const HasilKartuStok({
    required this.saldoAwalPeriode,
    required this.baris,
    required this.saldoAkhirPeriode,
    required this.stokSistemSaatIni,
    required this.statusIntegritas,
  });
}

String _ambilTanggalIso(String waktu) =>
    waktu.length >= 10 ? waktu.substring(0, 10) : waktu;

/// Membangun baris Kartu Stok dengan saldo awal periode, sisa berjalan,
/// dan saldo akhir periode (identik antara Mode Lokal dan Mode Server).
HasilKartuStok bangunKartuStok({
  required List<BarisMutasiKartuInput> semuaMutasi,
  String? dari,
  String? sampai,
  String? jenisFilter,
  required int stokSistemSaatIni,
  required bool integritasCocok,
}) {
  final urut = List<BarisMutasiKartuInput>.from(semuaMutasi)
    ..sort((a, b) {
      final cmp = a.waktu.compareTo(b.waktu);
      if (cmp != 0) return cmp;
      return a.id.compareTo(b.id);
    });

  int saldoAwal = 0;
  final dalamPeriode = <BarisMutasiKartuInput>[];

  for (final m in urut) {
    final tgl = _ambilTanggalIso(m.waktu);
    if (dari != null && dari.isNotEmpty && tgl.compareTo(dari) < 0) {
      saldoAwal += m.jumlah;
      continue;
    }
    if (sampai != null && sampai.isNotEmpty && tgl.compareTo(sampai) > 0) {
      continue;
    }
    dalamPeriode.add(m);
  }

  int sisaBerjalan = saldoAwal;
  final baris = <BarisKartuStok>[];

  for (final m in dalamPeriode) {
    sisaBerjalan += m.jumlah;
    if (jenisFilter != null && jenisFilter.isNotEmpty && m.jenis != jenisFilter) {
      continue;
    }
    final tgl = _ambilTanggalIso(m.waktu);
    baris.add(BarisKartuStok(
      id: m.id,
      tanggal: tgl,
      waktu: m.waktu,
      jenis: m.jenis,
      labelJenis: labelJenisMutasi(m.jenis),
      nomorDokumen: (m.nomorDokumen != null && m.nomorDokumen!.trim().isNotEmpty)
          ? m.nomorDokumen!.trim()
          : '-',
      keterangan: (m.keterangan != null && m.keterangan!.trim().isNotEmpty)
          ? m.keterangan!.trim()
          : labelJenisMutasi(m.jenis),
      batchId: m.batchId,
      nomorBatch: m.nomorBatch,
      tanggalKedaluwarsa: m.tanggalKedaluwarsa,
      masuk: m.jumlah > 0 ? m.jumlah : 0,
      keluar: m.jumlah < 0 ? -m.jumlah : 0,
      sisa: sisaBerjalan,
      pengguna: (m.pengguna != null && m.pengguna!.trim().isNotEmpty)
          ? m.pengguna!.trim()
          : 'Sistem',
      sumberTipe: m.sumberTipe,
      sumberId: m.sumberId,
      sesuaiFefo: !m.bukanFefo,
      alasanBukanFefo: m.alasanBukanFefo,
    ));
  }

  return HasilKartuStok(
    saldoAwalPeriode: saldoAwal,
    baris: baris,
    saldoAkhirPeriode: sisaBerjalan,
    stokSistemSaatIni: stokSistemSaatIni,
    statusIntegritas: integritasCocok ? 'cocok' : 'tidak_cocok',
  );
}
