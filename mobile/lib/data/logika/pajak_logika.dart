/// Acuan awal tarif pajak Indonesia (hanya dipakai untuk seed awal / tombol Kembalikan Bawaan).
/// Pada runtime, seluruh perhitungan mengambil tarif aktif dari tabel `tarif_pajak`.
const double tarifPpnAcuanBawaan = 12.0;
const int dppPembilangAcuanBawaan = 11;
const int dppPenyebutAcuanBawaan = 12;
const String dasarHukumPpnAcuanBawaan = 'PMK 131/2024';

const double tarifPphAcuanBawaan = 0.5;
const int batasBebasOpAcuanBawaan = 500000000;
const int batasOmzetUmkmAcuanBawaan = 4800000000;
const String dasarHukumPphAcuanBawaan = 'PP 20/2026';

String formatPersenRingkas(num nilai) {
  final d = nilai.toDouble();
  if (d == d.roundToDouble()) return '${d.toInt()}%';
  final s = d.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  return '${s.replaceAll('.', ',')}%';
}

String formatRingkasanTarifPpn({
  required double tarifPersen,
  required int dppPembilang,
  required int dppPenyebut,
  String? dasarHukum,
}) {
  final penyebut = dppPenyebut <= 0 ? 1 : dppPenyebut;
  final efektif = tarifPersen * dppPembilang / penyebut;
  final bagian = dppPembilang == penyebut
      ? 'DPP penuh (${formatPersenRingkas(tarifPersen)})'
      : '${formatPersenRingkas(tarifPersen)} × DPP $dppPembilang/$penyebut = efektif ${formatPersenRingkas(efektif)}';
  if (dasarHukum != null && dasarHukum.trim().isNotEmpty) {
    return '${dasarHukum.trim()} ($bagian)';
  }
  return bagian;
}

class RincianPpn {
  final bool statusPkp;
  final bool hargaTermasukPpn;
  final int subtotalHargaJual;
  final int dppNilaiLain;
  final int ppn;
  final int totalDibayar;
  final double tarifPpnPersen;
  final int dppPembilang;
  final int dppPenyebut;

  const RincianPpn({
    required this.statusPkp,
    required this.hargaTermasukPpn,
    required this.subtotalHargaJual,
    required this.dppNilaiLain,
    required this.ppn,
    required this.totalDibayar,
    this.tarifPpnPersen = tarifPpnAcuanBawaan,
    this.dppPembilang = dppPembilangAcuanBawaan,
    this.dppPenyebut = dppPenyebutAcuanBawaan,
  });

  Map<String, dynamic> toJson() => {
        'status_pkp': statusPkp,
        'harga_termasuk_ppn': hargaTermasukPpn,
        'subtotal_harga_jual': subtotalHargaJual,
        'dpp_nilai_lain': dppNilaiLain,
        'ppn': ppn,
        'total_dibayar': totalDibayar,
        'tarif_ppn_persen': tarifPpnPersen,
        'dpp_pembilang': dppPembilang,
        'dpp_penyebut': dppPenyebut,
      };
}

RincianPpn hitungPpn({
  required int nominal,
  required bool statusPkp,
  bool hargaTermasukPpn = true,
  num tarifPpnPersen = tarifPpnAcuanBawaan,
  int dppPembilang = dppPembilangAcuanBawaan,
  int dppPenyebut = dppPenyebutAcuanBawaan,
}) {
  final tarif = tarifPpnPersen.toDouble();
  if (nominal <= 0) {
    return RincianPpn(
      statusPkp: statusPkp,
      hargaTermasukPpn: hargaTermasukPpn,
      subtotalHargaJual: 0,
      dppNilaiLain: 0,
      ppn: 0,
      totalDibayar: 0,
      tarifPpnPersen: tarif,
      dppPembilang: dppPembilang,
      dppPenyebut: dppPenyebut,
    );
  }

  if (!statusPkp) {
    return RincianPpn(
      statusPkp: false,
      hargaTermasukPpn: hargaTermasukPpn,
      subtotalHargaJual: nominal,
      dppNilaiLain: 0,
      ppn: 0,
      totalDibayar: nominal,
      tarifPpnPersen: tarif,
      dppPembilang: dppPembilang,
      dppPenyebut: dppPenyebut,
    );
  }

  final penyebut = dppPenyebut <= 0 ? 1 : dppPenyebut;
  final tarifEfektif = (tarif / 100.0) * (dppPembilang / penyebut);

  if (hargaTermasukPpn) {
    final hargaJual = (nominal / (1.0 + tarifEfektif)).round();
    final dppNilaiLain = (hargaJual * dppPembilang / penyebut).round();
    final ppn = nominal - hargaJual;
    return RincianPpn(
      statusPkp: true,
      hargaTermasukPpn: true,
      subtotalHargaJual: hargaJual,
      dppNilaiLain: dppNilaiLain,
      ppn: ppn,
      totalDibayar: nominal,
      tarifPpnPersen: tarif,
      dppPembilang: dppPembilang,
      dppPenyebut: penyebut,
    );
  } else {
    final dppNilaiLain = (nominal * dppPembilang / penyebut).round();
    final ppn = (nominal * tarifEfektif).round();
    return RincianPpn(
      statusPkp: true,
      hargaTermasukPpn: false,
      subtotalHargaJual: nominal,
      dppNilaiLain: dppNilaiLain,
      ppn: ppn,
      totalDibayar: nominal + ppn,
      tarifPpnPersen: tarif,
      dppPembilang: dppPembilang,
      dppPenyebut: penyebut,
    );
  }
}

class RincianPphFinal {
  final bool aktif;
  final String bentukUsaha;
  final int omzetBulanIni;
  final int omzetKumulatifTahunBerjalan;
  final int batasBebasTahunan;
  final int batasOmzetUmkm;
  final double persenBatasUmkm;
  final String peringatanBatasUmkm; // 'aman' | 'mendekati_80' | 'melewati_100'
  final int dasarPengenaan;
  final double tarifPersen;
  final int pphTerutang;

  const RincianPphFinal({
    required this.aktif,
    required this.bentukUsaha,
    required this.omzetBulanIni,
    required this.omzetKumulatifTahunBerjalan,
    required this.batasBebasTahunan,
    required this.batasOmzetUmkm,
    required this.persenBatasUmkm,
    required this.peringatanBatasUmkm,
    required this.dasarPengenaan,
    required this.tarifPersen,
    required this.pphTerutang,
  });

  Map<String, dynamic> toJson() => {
        'aktif': aktif,
        'bentuk_usaha': bentukUsaha,
        'omzet_bulan_ini': omzetBulanIni,
        'omzet_kumulatif_tahun_berjalan': omzetKumulatifTahunBerjalan,
        'batas_bebas_tahunan': batasBebasTahunan,
        'batas_omzet_umkm': batasOmzetUmkm,
        'persen_batas_umkm': persenBatasUmkm,
        'peringatan_batas_umkm': peringatanBatasUmkm,
        'dasar_pengenaan': dasarPengenaan,
        'tarif_persen': tarifPersen,
        'pph_terutang': pphTerutang,
      };
}

/// Menghitung PPh Final UMKM bulanan berdasarkan parameter tarif dinamis dari tabel `tarif_pajak`.
RincianPphFinal hitungPphFinalBulanan({
  required bool aktif,
  required String bentukUsaha,
  required int omzetBulanIni,
  int omzetKumulatifSebelumBulanIni = 0,
  double tarifPersen = tarifPphAcuanBawaan,
  int batasBebasTahunanOp = batasBebasOpAcuanBawaan,
  int batasOmzetUmkm = batasOmzetUmkmAcuanBawaan,
}) {
  final batasOp = batasBebasTahunanOp < 0 ? 0 : batasBebasTahunanOp;
  final batasUmkm = batasOmzetUmkm <= 0 ? batasOmzetUmkmAcuanBawaan : batasOmzetUmkm;
  final kumulatif = omzetKumulatifSebelumBulanIni + omzetBulanIni;
  final isOp = bentukUsaha == 'orang_pribadi';
  final persenUmkm = double.parse(((kumulatif / batasUmkm) * 100.0).toStringAsFixed(1));
  final peringatan = kumulatif >= batasUmkm
      ? 'melewati_100'
      : (kumulatif >= (batasUmkm * 0.8) ? 'mendekati_80' : 'aman');

  if (!aktif || omzetBulanIni <= 0) {
    return RincianPphFinal(
      aktif: aktif,
      bentukUsaha: bentukUsaha,
      omzetBulanIni: omzetBulanIni,
      omzetKumulatifTahunBerjalan: kumulatif,
      batasBebasTahunan: isOp ? batasOp : 0,
      batasOmzetUmkm: batasUmkm,
      persenBatasUmkm: persenUmkm,
      peringatanBatasUmkm: peringatan,
      dasarPengenaan: 0,
      tarifPersen: tarifPersen,
      pphTerutang: 0,
    );
  }

  int dasarPengenaan = omzetBulanIni;
  if (isOp && batasOp > 0) {
    final sisaBebas = (batasOp - omzetKumulatifSebelumBulanIni).clamp(0, batasOp);
    dasarPengenaan = (omzetBulanIni - sisaBebas).clamp(0, omzetBulanIni);
  }

  final pphTerutang = (dasarPengenaan * (tarifPersen / 100.0)).round();
  return RincianPphFinal(
    aktif: true,
    bentukUsaha: bentukUsaha,
    omzetBulanIni: omzetBulanIni,
    omzetKumulatifTahunBerjalan: kumulatif,
    batasBebasTahunan: isOp ? batasOp : 0,
    batasOmzetUmkm: batasUmkm,
    persenBatasUmkm: persenUmkm,
    peringatanBatasUmkm: peringatan,
    dasarPengenaan: dasarPengenaan,
    tarifPersen: tarifPersen,
    pphTerutang: pphTerutang,
  );
}

class RincianPpnPembelian {
  final bool apotekPkp;
  final bool pemasokPkp;
  final int subtotalSebelumPpn;
  final int ppnFaktur;
  final int nilaiPersediaan;
  final int ppnMasukanDikreditkan;
  final int ppnDikapitalisasi;
  final int totalFaktur;

  const RincianPpnPembelian({
    required this.apotekPkp,
    required this.pemasokPkp,
    required this.subtotalSebelumPpn,
    required this.ppnFaktur,
    required this.nilaiPersediaan,
    required this.ppnMasukanDikreditkan,
    required this.ppnDikapitalisasi,
    required this.totalFaktur,
  });

  /// Apakah PPN faktur PBF dikapitalisasi ke harga perolehan batch (apotek Non-PKP + pemasok PKP).
  bool get dikapitalisasiKePersediaan => !apotekPkp && pemasokPkp && ppnFaktur > 0;
}

/// Menghitung PPN pembelian berdasarkan status PKP pemasok (PBF) dan status PKP apotek:
/// 1. Pemasok Non-PKP → tanpa PPN (Persediaan = subtotal, Utang PBF = subtotal).
/// 2. Pemasok PKP + Apotek PKP → PPN dikreditkan ke 1150 (Persediaan = subtotal, PPN Masukan = PPN, Utang PBF = total faktur).
/// 3. Pemasok PKP + Apotek Non-PKP → PPN dikapitalisasi ke Persediaan 1140 (Persediaan = total faktur, PPN Masukan = 0, Utang PBF = total faktur).
RincianPpnPembelian hitungPpnPembelian({
  required int subtotalSebelumPpn,
  required bool apotekPkp,
  required bool pemasokPkp,
  num tarifPpnPersen = tarifPpnAcuanBawaan,
  int dppPembilang = dppPembilangAcuanBawaan,
  int dppPenyebut = dppPenyebutAcuanBawaan,
}) {
  if (subtotalSebelumPpn <= 0 || !pemasokPkp) {
    final sub = subtotalSebelumPpn < 0 ? 0 : subtotalSebelumPpn;
    return RincianPpnPembelian(
      apotekPkp: apotekPkp,
      pemasokPkp: pemasokPkp,
      subtotalSebelumPpn: sub,
      ppnFaktur: 0,
      nilaiPersediaan: sub,
      ppnMasukanDikreditkan: 0,
      ppnDikapitalisasi: 0,
      totalFaktur: sub,
    );
  }

  final ppn = hitungPpn(
    nominal: subtotalSebelumPpn,
    statusPkp: true,
    hargaTermasukPpn: false,
    tarifPpnPersen: tarifPpnPersen,
    dppPembilang: dppPembilang,
    dppPenyebut: dppPenyebut,
  ).ppn;
  final totalFaktur = subtotalSebelumPpn + ppn;

  if (apotekPkp) {
    return RincianPpnPembelian(
      apotekPkp: true,
      pemasokPkp: true,
      subtotalSebelumPpn: subtotalSebelumPpn,
      ppnFaktur: ppn,
      nilaiPersediaan: subtotalSebelumPpn,
      ppnMasukanDikreditkan: ppn,
      ppnDikapitalisasi: 0,
      totalFaktur: totalFaktur,
    );
  } else {
    return RincianPpnPembelian(
      apotekPkp: false,
      pemasokPkp: true,
      subtotalSebelumPpn: subtotalSebelumPpn,
      ppnFaktur: ppn,
      nilaiPersediaan: totalFaktur,
      ppnMasukanDikreditkan: 0,
      ppnDikapitalisasi: ppn,
      totalFaktur: totalFaktur,
    );
  }
}
