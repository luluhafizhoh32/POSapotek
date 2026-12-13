/// Logika pajak apotek Indonesia (acuan per Desember 2026):
/// 1. PPN — PMK 131/2024: tarif formal 12%, DPP Nilai Lain = 11/12 × Harga Jual → tarif efektif 11%.
///    Hanya berlaku jika apotek berstatus PKP (Pengusaha Kena Pajak).
/// 2. PPh Final UMKM — PP 20/2026: tarif 0,5% dari peredaran bruto (omzet tanpa PPN).
///    - Wajib Pajak Orang Pribadi: bebas pajak untuk omzet kumulatif sampai Rp 500.000.000/tahun.
///    - PT Perorangan / Badan UMKM: dikenakan 0,5% atas seluruh omzet bruto.
class RincianPpn {
  final bool statusPkp;
  final bool hargaTermasukPpn;
  final int subtotalHargaJual;
  final int dppNilaiLain;
  final int ppn;
  final int totalDibayar;
  final int tarifPpnPersen;
  final int dppPembilang;
  final int dppPenyebut;

  const RincianPpn({
    required this.statusPkp,
    required this.hargaTermasukPpn,
    required this.subtotalHargaJual,
    required this.dppNilaiLain,
    required this.ppn,
    required this.totalDibayar,
    this.tarifPpnPersen = 12,
    this.dppPembilang = 11,
    this.dppPenyebut = 12,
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

/// Menghitung rincian PPN berdasarkan PMK 131/2024 (tarif formal 12%, DPP nilai lain 11/12 → efektif 11%).
///
/// - Jika [statusPkp] == false: tidak ada PPN; `subtotalHargaJual == nominal`, `ppn == 0`, `dppNilaiLain == 0`.
/// - Jika [statusPkp] == true dan [hargaTermasukPpn] == true (default ritel):
///   `nominal` adalah total yang dibayar pelanggan (sudah termasuk PPN).
///   `hargaJual = round(nominal / (1 + tarifEfektif))`
///   `dppNilaiLain = round(hargaJual * dppPembilang / dppPenyebut)`
///   `ppn = nominal - hargaJual` (menjamin `hargaJual + ppn == totalDibayar` tepat sampai rupiah).
/// - Jika [statusPkp] == true dan [hargaTermasukPpn] == false:
///   `nominal` adalah Harga Jual sebelum PPN.
///   `dppNilaiLain = round(nominal * dppPembilang / dppPenyebut)`
///   `ppn = round(nominal * tarifEfektif)`
///   `totalDibayar = nominal + ppn`.
RincianPpn hitungPpn({
  required int nominal,
  required bool statusPkp,
  bool hargaTermasukPpn = true,
  int tarifPpnPersen = 12,
  int dppPembilang = 11,
  int dppPenyebut = 12,
}) {
  if (nominal <= 0) {
    return RincianPpn(
      statusPkp: statusPkp,
      hargaTermasukPpn: hargaTermasukPpn,
      subtotalHargaJual: 0,
      dppNilaiLain: 0,
      ppn: 0,
      totalDibayar: 0,
      tarifPpnPersen: tarifPpnPersen,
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
      tarifPpnPersen: tarifPpnPersen,
      dppPembilang: dppPembilang,
      dppPenyebut: dppPenyebut,
    );
  }

  final penyebut = dppPenyebut <= 0 ? 12 : dppPenyebut;
  final tarifEfektif = (tarifPpnPersen / 100.0) * (dppPembilang / penyebut);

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
      tarifPpnPersen: tarifPpnPersen,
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
      tarifPpnPersen: tarifPpnPersen,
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
  final int dasarPengenaan;
  final double tarifPersen;
  final int pphTerutang;

  const RincianPphFinal({
    required this.aktif,
    required this.bentukUsaha,
    required this.omzetBulanIni,
    required this.omzetKumulatifTahunBerjalan,
    required this.batasBebasTahunan,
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
        'dasar_pengenaan': dasarPengenaan,
        'tarif_persen': tarifPersen,
        'pph_terutang': pphTerutang,
      };
}

/// Menghitung PPh Final UMKM 0,5% bulanan sesuai PP 20/2026.
/// - [omzetBulanIni] adalah peredaran bruto bulan berjalan (tanpa PPN jika PKP).
/// - [omzetKumulatifSebelumBulanIni] adalah akumulasi omzet Januari s.d. bulan sebelumnya di tahun yang sama.
RincianPphFinal hitungPphFinalBulanan({
  required bool aktif,
  required String bentukUsaha,
  required int omzetBulanIni,
  int omzetKumulatifSebelumBulanIni = 0,
}) {
  const batasOp = 500000000;
  final kumulatif = omzetKumulatifSebelumBulanIni + omzetBulanIni;
  final isOp = bentukUsaha == 'orang_pribadi';

  if (!aktif || omzetBulanIni <= 0) {
    return RincianPphFinal(
      aktif: aktif,
      bentukUsaha: bentukUsaha,
      omzetBulanIni: omzetBulanIni,
      omzetKumulatifTahunBerjalan: kumulatif,
      batasBebasTahunan: isOp ? batasOp : 0,
      dasarPengenaan: 0,
      tarifPersen: 0.5,
      pphTerutang: 0,
    );
  }

  int dasarPengenaan = omzetBulanIni;
  if (isOp) {
    final sisaBebas = (batasOp - omzetKumulatifSebelumBulanIni).clamp(0, batasOp);
    dasarPengenaan = (omzetBulanIni - sisaBebas).clamp(0, omzetBulanIni);
  }

  final pphTerutang = (dasarPengenaan * 0.005).round();
  return RincianPphFinal(
    aktif: true,
    bentukUsaha: bentukUsaha,
    omzetBulanIni: omzetBulanIni,
    omzetKumulatifTahunBerjalan: kumulatif,
    batasBebasTahunan: isOp ? batasOp : 0,
    dasarPengenaan: dasarPengenaan,
    tarifPersen: 0.5,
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
  int tarifPpnPersen = 12,
  int dppPembilang = 11,
  int dppPenyebut = 12,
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
