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
/// - Kredit 4110 (Penjualan) = total - ppnKeluaran
/// - Kredit 2130 (Utang PPN Keluaran) = ppnKeluaran (jika PKP / > 0)
/// - Debit 5110 (HPP) = totalHpp (jika > 0, tanpa PPN)
/// - Kredit 1140 (Persediaan) = totalHpp (jika > 0)
List<BarisJurnalMurni> buatBarisJurnalPenjualan({
  required String caraBayar,
  required int total,
  required int totalHpp,
  int ppnKeluaran = 0,
}) {
  final akunKas = caraBayar == 'tunai' ? '1110' : '1120';
  final pendapatanNeto = total - ppnKeluaran;
  return [
    BarisJurnalMurni(akunKode: akunKas, debit: total, kredit: 0),
    if (pendapatanNeto > 0)
      BarisJurnalMurni(akunKode: '4110', debit: 0, kredit: pendapatanNeto),
    if (ppnKeluaran > 0)
      BarisJurnalMurni(akunKode: '2130', debit: 0, kredit: ppnKeluaran),
    if (totalHpp > 0) ...[
      BarisJurnalMurni(akunKode: '5110', debit: totalHpp, kredit: 0),
      BarisJurnalMurni(akunKode: '1140', debit: 0, kredit: totalHpp),
    ],
  ];
}

/// Jurnal otomatis Penerimaan PO:
/// - Debit 1140 (Persediaan) = total - ppnMasukan
/// - Debit 1150 (PPN Masukan) = ppnMasukan (jika PKP / > 0)
/// - Kredit 2110 (Utang PBF) jika tempo, 1110 (Kas) jika tunai, 1120 (Bank) jika transfer
List<BarisJurnalMurni> buatBarisJurnalPenerimaan({
  required int total,
  int ppnMasukan = 0,
  String caraBayar = 'tempo',
  int? nilaiBatch,
}) {
  final persediaanNeto = total - ppnMasukan;
  final persediaan = nilaiBatch ?? persediaanNeto;
  final selisih = persediaan - persediaanNeto;
  final akunKredit =
      caraBayar == 'tunai' ? '1110' : (caraBayar == 'transfer' ? '1120' : '2110');
  return [
    if (persediaan > 0)
      BarisJurnalMurni(akunKode: '1140', debit: persediaan, kredit: 0),
    if (ppnMasukan > 0)
      BarisJurnalMurni(akunKode: '1150', debit: ppnMasukan, kredit: 0),
    if (selisih < 0)
      BarisJurnalMurni(akunKode: '5140', debit: -selisih, kredit: 0),
    if (selisih > 0)
      BarisJurnalMurni(akunKode: '5140', debit: 0, kredit: selisih),
    BarisJurnalMurni(akunKode: akunKredit, debit: 0, kredit: total),
  ];
}

/// Jurnal kompensasi PPN akhir bulan (PKP):
/// - Debit 2130 (Utang PPN Keluaran) = ppnKeluaran
/// - Kredit 1150 (PPN Masukan) = min(ppnKeluaran, ppnMasukan)
/// - Kredit 2131 (Utang PPN) = ppnKeluaran - dikompensasi (jika kurang bayar > 0)
List<BarisJurnalMurni> buatBarisJurnalKompensasiPpn({
  required int ppnKeluaran,
  required int ppnMasukan,
}) {
  if (ppnKeluaran <= 0) return const [];
  final dikompensasi = ppnMasukan > ppnKeluaran ? ppnKeluaran : ppnMasukan;
  final kurangBayar = ppnKeluaran - dikompensasi;
  return [
    BarisJurnalMurni(akunKode: '2130', debit: ppnKeluaran, kredit: 0),
    if (dikompensasi > 0)
      BarisJurnalMurni(akunKode: '1150', debit: 0, kredit: dikompensasi),
    if (kurangBayar > 0)
      BarisJurnalMurni(akunKode: '2131', debit: 0, kredit: kurangBayar),
  ];
}

/// Jurnal PPh Final UMKM 0,5% akhir bulan (PP 20/2026):
/// - Debit 5310 (Beban PPh Final UMKM) = nominal
/// - Kredit 2140 (Utang PPh Final) = nominal
List<BarisJurnalMurni> buatBarisJurnalPphFinal({required int nominal}) {
  if (nominal <= 0) return const [];
  return [
    BarisJurnalMurni(akunKode: '5310', debit: nominal, kredit: 0),
    BarisJurnalMurni(akunKode: '2140', debit: 0, kredit: nominal),
  ];
}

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


/// Menghasilkan tanggal akhir bulan 'YYYY-MM-DD' dari periode 'YYYY-MM'.
String akhirBulanDariPeriode(String periode) {
  final parts = periode.split('-');
  if (parts.length != 2) return '$periode-28';
  final tahun = int.tryParse(parts[0]) ?? DateTime.now().year;
  final bulan = int.tryParse(parts[1]) ?? DateTime.now().month;
  final akhir = DateTime(tahun, bulan + 1, 0);
  return '${akhir.year.toString().padLeft(4, '0')}-'
      '${akhir.month.toString().padLeft(2, '0')}-'
      '${akhir.day.toString().padLeft(2, '0')}';
}

class BarisNeracaSaldo {
  final String akunKode;
  final String akunNama;
  final int debit;
  final int kredit;
  final bool termasukSaldoAwal;

  const BarisNeracaSaldo({
    required this.akunKode,
    required this.akunNama,
    required this.debit,
    required this.kredit,
    this.termasukSaldoAwal = false,
  });
}

class HasilNeracaSaldo {
  final List<BarisNeracaSaldo> baris;
  final int totalDebit;
  final int totalKredit;
  final bool seimbang;

  const HasilNeracaSaldo({
    required this.baris,
    required this.totalDebit,
    required this.totalKredit,
    required this.seimbang,
  });
}

/// Menghitung Neraca Saldo kumulatif bersaldo bersih (identik dengan backend `neracaSaldoLayanan`):
/// - Menggunakan semua jurnal hingga akhir periode (`tanggal <= akhirBulan`),
/// - Mengecualikan jurnal penutup periode berjalan,
/// - Menghitung saldo bersih (`net = debit - kredit`),
/// - Tidak menampilkan akun bersaldo 0.
HasilNeracaSaldo hitungNeracaSaldoKumulatif({
  required List<({String kode, String nama})> daftarAkun,
  required Map<String, ({int debit, int kredit, bool adaSaldoAwal})> agregatKumulatif,
}) {
  final baris = <BarisNeracaSaldo>[];
  int totalDebit = 0;
  int totalKredit = 0;

  for (final a in daftarAkun) {
    final s = agregatKumulatif[a.kode];
    if (s == null) continue;
    final net = s.debit - s.kredit;
    if (net == 0) continue;
    if (net > 0) {
      baris.add(BarisNeracaSaldo(
        akunKode: a.kode,
        akunNama: a.nama,
        debit: net,
        kredit: 0,
        termasukSaldoAwal: s.adaSaldoAwal,
      ));
      totalDebit += net;
    } else {
      baris.add(BarisNeracaSaldo(
        akunKode: a.kode,
        akunNama: a.nama,
        debit: 0,
        kredit: -net,
        termasukSaldoAwal: s.adaSaldoAwal,
      ));
      totalKredit += -net;
    }
  }

  return HasilNeracaSaldo(
    baris: baris,
    totalDebit: totalDebit,
    totalKredit: totalKredit,
    seimbang: totalDebit == totalKredit,
  );
}
