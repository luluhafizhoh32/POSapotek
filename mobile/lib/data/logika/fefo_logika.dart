/// Model batch sederhana untuk fungsi murni alokasi FEFO.
class BatchStokFefo {
  final int id;
  final int barangId;
  final String nomorBatch;
  final String tanggalKedaluwarsa; // YYYY-MM-DD
  final int hargaBeli;
  final int stok;

  const BatchStokFefo({
    required this.id,
    required this.barangId,
    required this.nomorBatch,
    required this.tanggalKedaluwarsa,
    required this.hargaBeli,
    required this.stok,
  });
}

class PengambilanBatchFefo {
  final int batchId;
  final String nomorBatch;
  final String tanggalKedaluwarsa;
  final int jumlah;
  final int hargaBeli;

  const PengambilanBatchFefo({
    required this.batchId,
    required this.nomorBatch,
    required this.tanggalKedaluwarsa,
    required this.jumlah,
    required this.hargaBeli,
  });

  int get totalHpp => jumlah * hargaBeli;
}

class HasilAlokasiFefo {
  final String status; // 'ok' | 'stok_tidak_cukup' | 'semua_batch_kedaluwarsa'
  final int stokTersedia;
  final List<PengambilanBatchFefo> pengambilan;
  final int totalHpp;

  const HasilAlokasiFefo({
    required this.status,
    required this.stokTersedia,
    required this.pengambilan,
    required this.totalHpp,
  });

  bool get ok => status == 'ok';
}

/// Fungsi murni alokasi FEFO — perilakunya identik dengan backend `penjualan/layanan.ts`:
/// - Hanya mengambil batch dengan stok > 0 dan tanggal_kedaluwarsa > hariIniIso (belum kedaluwarsa).
/// - Diurutkan berdasarkan tanggal_kedaluwarsa ASC, id ASC.
/// - Jika stok berstok > 0 tetapi semua kedaluwarsa -> 'semua_batch_kedaluwarsa'.
/// - Jika stok layak jual < jumlahDiminta -> 'stok_tidak_cukup'.
HasilAlokasiFefo alokasiStokFefo({
  required List<BatchStokFefo> semuaBatchBarang,
  required int jumlahDiminta,
  required String hariIniIso,
}) {
  final berstok = semuaBatchBarang.where((b) => b.stok > 0).toList();
  final layak = berstok
      .where((b) => b.tanggalKedaluwarsa.compareTo(hariIniIso) > 0)
      .toList()
    ..sort((a, b) {
      final cmp = a.tanggalKedaluwarsa.compareTo(b.tanggalKedaluwarsa);
      return cmp != 0 ? cmp : a.id.compareTo(b.id);
    });

  final stokLayak = layak.fold<int>(0, (s, b) => s + b.stok);
  if (berstok.isNotEmpty && layak.isEmpty) {
    return const HasilAlokasiFefo(
      status: 'semua_batch_kedaluwarsa',
      stokTersedia: 0,
      pengambilan: [],
      totalHpp: 0,
    );
  }
  if (stokLayak < jumlahDiminta) {
    return HasilAlokasiFefo(
      status: 'stok_tidak_cukup',
      stokTersedia: stokLayak,
      pengambilan: const [],
      totalHpp: 0,
    );
  }

  int sisa = jumlahDiminta;
  int totalHpp = 0;
  final pengambilan = <PengambilanBatchFefo>[];

  for (final b in layak) {
    if (sisa <= 0) break;
    final ambil = sisa <= b.stok ? sisa : b.stok;
    pengambilan.add(
      PengambilanBatchFefo(
        batchId: b.id,
        nomorBatch: b.nomorBatch,
        tanggalKedaluwarsa: b.tanggalKedaluwarsa,
        jumlah: ambil,
        hargaBeli: b.hargaBeli,
      ),
    );
    totalHpp += ambil * b.hargaBeli;
    sisa -= ambil;
  }

  return HasilAlokasiFefo(
    status: 'ok',
    stokTersedia: stokLayak,
    pengambilan: pengambilan,
    totalHpp: totalHpp,
  );
}
