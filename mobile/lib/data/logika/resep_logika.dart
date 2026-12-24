/// Logika penebusan resep bertahap (KF-125), sama dengan `backend/src/lib/resep.ts`.
library;

class BarangDijualResep {
  final int barangId;
  final String namaBarang;
  final int jumlah;
  final bool wajibResep;

  const BarangDijualResep({
    required this.barangId,
    required this.namaBarang,
    required this.jumlah,
    required this.wajibResep,
  });
}

int jumlahPadaResep(Map<dynamic, dynamic> obat) {
  final angka = RegExp(r'\d+').firstMatch('${obat['jumlah'] ?? '1'}');
  return int.tryParse(angka?.group(0) ?? '1') ?? 1;
}

/// [ditebus] berisi jumlah yang sudah ditebus per urutan obat, misalnya {'0': 2}.
List<int> sisaPadaResep(
  List<Map<dynamic, dynamic>> daftar,
  Map<String, int> ditebus,
) {
  return [
    for (var i = 0; i < daftar.length; i++)
      (jumlahPadaResep(daftar[i]) - (ditebus['$i'] ?? 0)).clamp(0, 1 << 31).toInt(),
  ];
}

bool _cocok(Map<dynamic, dynamic> obat, BarangDijualResep b) {
  final id = (obat['barang_id'] as num?)?.toInt();
  if (id != null && id == b.barangId) return true;
  final namaResep = '${obat['nama'] ?? ''}'.trim().toLowerCase();
  final nama = b.namaBarang.trim().toLowerCase();
  return namaResep.isNotEmpty &&
      (nama.contains(namaResep) || namaResep.contains(nama));
}

/// Mengurangkan barang yang dijual dari sisa resep. Hasilnya null bila barang wajib resep
/// tidak ada pada resep atau jumlahnya melebihi sisa.
({Map<String, int> ditebus, bool selesai})? tebusResep({
  required List<Map<dynamic, dynamic>> daftar,
  required Map<String, int> ditebus,
  required List<BarangDijualResep> dijual,
}) {
  final baru = Map<String, int>.from(ditebus);
  for (final b in dijual) {
    var perlu = b.jumlah;
    for (var i = 0; i < daftar.length && perlu > 0; i++) {
      if (!_cocok(daftar[i], b)) continue;
      final sisa = jumlahPadaResep(daftar[i]) - (baru['$i'] ?? 0);
      final ambil = perlu < sisa ? perlu : sisa;
      if (ambil <= 0) continue;
      baru['$i'] = (baru['$i'] ?? 0) + ambil;
      perlu -= ambil;
    }
    if (b.wajibResep && perlu > 0) return null;
  }
  return (
    ditebus: baru,
    selesai: sisaPadaResep(daftar, baru).every((n) => n == 0),
  );
}
