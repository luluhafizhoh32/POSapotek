class BarisJurnalMurni {
  final String akunKode;
  final int debit;
  final int kredit;

  const BarisJurnalMurni({
    required this.akunKode,
    required this.debit,
    required this.kredit,
  });
}

/// Validasi jurnal seimbang: total debit == total kredit > 0, tiap baris hanya debit ATAU kredit.
bool apakahJurnalSeimbang(List<BarisJurnalMurni> baris) {
  if (baris.length < 2) return false;
  int totalDebit = 0;
  int totalKredit = 0;
  for (final b in baris) {
    if (b.debit < 0 || b.kredit < 0) return false;
    if ((b.debit > 0 && b.kredit > 0) || (b.debit == 0 && b.kredit == 0)) {
      return false;
    }
    totalDebit += b.debit;
    totalKredit += b.kredit;
  }
  return totalDebit > 0 && totalDebit == totalKredit;
}

/// Jurnal otomatis Penjualan (identik dengan backend):
/// - Debit 1110 (Kas) untuk tunai atau 1120 (Bank & QRIS) untuk nontunai = total
/// - Kredit 4110 (Penjualan) = total
/// - Debit 5110 (HPP) = totalHpp (jika > 0)
/// - Kredit 1140 (Persediaan) = totalHpp (jika > 0)
List<BarisJurnalMurni> buatBarisJurnalPenjualan({
  required String caraBayar,
  required int total,
  required int totalHpp,
}) {
  final akunKas = caraBayar == 'tunai' ? '1110' : '1120';
  return [
    BarisJurnalMurni(akunKode: akunKas, debit: total, kredit: 0),
    BarisJurnalMurni(akunKode: '4110', debit: 0, kredit: total),
    if (totalHpp > 0) ...[
      BarisJurnalMurni(akunKode: '5110', debit: totalHpp, kredit: 0),
      BarisJurnalMurni(akunKode: '1140', debit: 0, kredit: totalHpp),
    ],
  ];
}

/// Jurnal otomatis Penerimaan PO:
/// - Debit 1140 (Persediaan) = total
/// - Kredit 2110 (Utang Usaha PBF) = total
List<BarisJurnalMurni> buatBarisJurnalPenerimaan({required int total}) => [
      BarisJurnalMurni(akunKode: '1140', debit: total, kredit: 0),
      BarisJurnalMurni(akunKode: '2110', debit: 0, kredit: total),
    ];

/// Jurnal otomatis Pengesahan Pengurangan Stok:
/// - Debit 5120 (Kerugian Pengurangan Stok) = totalNilai
/// - Kredit 1140 (Persediaan) = totalNilai
List<BarisJurnalMurni> buatBarisJurnalPengurangan({required int totalNilai}) => [
      BarisJurnalMurni(akunKode: '5120', debit: totalNilai, kredit: 0),
      BarisJurnalMurni(akunKode: '1140', debit: 0, kredit: totalNilai),
    ];

/// Jurnal otomatis Selisih Lebih Opname:
/// - Debit 1140 (Persediaan) = totalNilai
/// - Kredit 5120 (Pengurang Kerugian/Selisih Stok) = totalNilai
List<BarisJurnalMurni> buatBarisJurnalSelisihLebih({required int totalNilai}) =>
    [
      BarisJurnalMurni(akunKode: '1140', debit: totalNilai, kredit: 0),
      BarisJurnalMurni(akunKode: '5120', debit: 0, kredit: totalNilai),
    ];

class RingkasanLabaRugi {
  final int pendapatan;
  final int hpp;
  final int labaKotor;
  final int bebanOperasional;
  final int labaBersih;

  const RingkasanLabaRugi({
    required this.pendapatan,
    required this.hpp,
    required this.labaKotor,
    required this.bebanOperasional,
    required this.labaBersih,
  });
}

/// Hitung Laba Rugi dari agregat saldo per kode akun (identik dengan backend).
RingkasanLabaRugi hitungLabaRugiDariSaldo(
  Map<String, ({int debit, int kredit})> saldoPerAkun,
) {
  int pendapatan = 0;
  int hpp = 0;
  int beban = 0;

  for (final e in saldoPerAkun.entries) {
    final kode = e.key;
    final d = e.value.debit;
    final k = e.value.kredit;
    if (kode.startsWith('4')) {
      pendapatan += (k - d);
    } else if (kode == '5110') {
      hpp += (d - k);
    } else if (kode.startsWith('5')) {
      beban += (d - k);
    }
  }

  final labaKotor = pendapatan - hpp;
  final labaBersih = labaKotor - beban;
  return RingkasanLabaRugi(
    pendapatan: pendapatan,
    hpp: hpp,
    labaKotor: labaKotor,
    bebanOperasional: beban,
    labaBersih: labaBersih,
  );
}
