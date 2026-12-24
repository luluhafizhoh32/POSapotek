import 'package:flutter_test/flutter_test.dart';
import 'package:pharmapos_mobile/data/logika/resep_logika.dart';

void main() {
  const daftar = [
    {'barang_id': 7, 'nama': 'Amoxicillin 500 mg', 'jumlah': '5 strip'},
  ];
  BarangDijualResep jual(int jumlah) => BarangDijualResep(
        barangId: 7,
        namaBarang: 'Amoxicillin 500 mg',
        jumlah: jumlah,
        wajibResep: true,
      );

  test('KF-125: resep dapat ditebus bertahap sampai habis', () {
    final satu = tebusResep(daftar: daftar, ditebus: const {}, dijual: [jual(2)])!;
    expect(satu.selesai, isFalse);
    expect(sisaPadaResep(daftar, satu.ditebus), [3]);
    expect(tebusResep(daftar: daftar, ditebus: satu.ditebus, dijual: [jual(4)]), isNull);
    final dua = tebusResep(daftar: daftar, ditebus: satu.ditebus, dijual: [jual(3)])!;
    expect(dua.selesai, isTrue);
    expect(sisaPadaResep(daftar, dua.ditebus), [0]);
  });

  test('KF-125: obat wajib resep yang tidak tertulis pada resep ditolak', () {
    const lain = BarangDijualResep(
      barangId: 9,
      namaBarang: 'Cefadroxil',
      jumlah: 1,
      wajibResep: true,
    );
    expect(tebusResep(daftar: daftar, ditebus: const {}, dijual: const [lain]), isNull);
  });
}
