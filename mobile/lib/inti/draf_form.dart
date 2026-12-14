import 'dart:convert';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'penyimpan_stub.dart' if (dart.library.js_interop) 'penyimpan_web.dart'
    as penyimpan_impl;
import 'sesi.dart';

class DrafCekAi {
  final String namaPasien;
  final String usia;
  final String satuanUsia;
  final String namaDokter;
  final List<Map<String, dynamic>> daftarObat;

  const DrafCekAi({
    this.namaPasien = '',
    this.usia = '',
    this.satuanUsia = 'tahun',
    this.namaDokter = '',
    this.daftarObat = const [],
  });

  bool get adaIsi =>
      namaPasien.trim().isNotEmpty ||
      usia.trim().isNotEmpty ||
      namaDokter.trim().isNotEmpty ||
      daftarObat.isNotEmpty;

  Map<String, dynamic> keJson() => {
        'nama_pasien': namaPasien,
        'usia': usia,
        'satuan_usia': satuanUsia,
        'nama_dokter': namaDokter,
        'daftar_obat': daftarObat,
      };

  factory DrafCekAi.dariJson(Map<String, dynamic> m) => DrafCekAi(
        namaPasien: (m['nama_pasien'] as String?) ?? '',
        usia: (m['usia'] as String?) ?? '',
        satuanUsia: (m['satuan_usia'] as String?) ?? 'tahun',
        namaDokter: (m['nama_dokter'] as String?) ?? '',
        daftarObat: ((m['daftar_obat'] as List?) ?? const [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList(),
      );
}

class DrafPenerimaan {
  final int? pemasokId;
  final String nomorFaktur;
  final String? tanggalFaktur;
  final List<Map<String, dynamic>> baris;

  const DrafPenerimaan({
    this.pemasokId,
    this.nomorFaktur = '',
    this.tanggalFaktur,
    this.baris = const [],
  });

  bool get adaIsi =>
      pemasokId != null || nomorFaktur.trim().isNotEmpty || baris.isNotEmpty;

  Map<String, dynamic> keJson() => {
        'pemasok_id': pemasokId,
        'nomor_faktur': nomorFaktur,
        'tanggal_faktur': tanggalFaktur,
        'baris': baris,
      };

  factory DrafPenerimaan.dariJson(Map<String, dynamic> m) => DrafPenerimaan(
        pemasokId: (m['pemasok_id'] as num?)?.toInt(),
        nomorFaktur: (m['nomor_faktur'] as String?) ?? '',
        tanggalFaktur: m['tanggal_faktur'] as String?,
        baris: ((m['baris'] as List?) ?? const [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList(),
      );
}

class DrafFormState {
  final DrafCekAi cekAi;
  final DrafPenerimaan penerimaan;
  final Map<int, int> opnameFisik; // batchId -> stokFisik
  final String pengajuanCatatan;
  final String jurnalKeterangan;

  const DrafFormState({
    this.cekAi = const DrafCekAi(),
    this.penerimaan = const DrafPenerimaan(),
    this.opnameFisik = const {},
    this.pengajuanCatatan = '',
    this.jurnalKeterangan = '',
  });

  DrafFormState copyWith({
    DrafCekAi? cekAi,
    DrafPenerimaan? penerimaan,
    Map<int, int>? opnameFisik,
    String? pengajuanCatatan,
    String? jurnalKeterangan,
  }) =>
      DrafFormState(
        cekAi: cekAi ?? this.cekAi,
        penerimaan: penerimaan ?? this.penerimaan,
        opnameFisik: opnameFisik ?? this.opnameFisik,
        pengajuanCatatan: pengajuanCatatan ?? this.pengajuanCatatan,
        jurnalKeterangan: jurnalKeterangan ?? this.jurnalKeterangan,
      );
}

/// Menyimpan draf form lintas tab & lintas sesi (otomatis dibersihkan saat simpan/reset/logout).
class DrafFormNotifier extends StateNotifier<DrafFormState> {
  final PenyimpanAman _penyimpan;
  static const _kDrafCekAi = 'draf_cek_ai';
  static const _kDrafPenerimaan = 'draf_penerimaan';
  static const _kDrafOpname = 'draf_opname';

  DrafFormNotifier(this._penyimpan) : super(const DrafFormState());

  Future<void> muatDariPenyimpanan() async {
    try {
      final rawAi = await _penyimpan.read(key: _kDrafCekAi);
      final rawPen = await _penyimpan.read(key: _kDrafPenerimaan);
      final rawOp = await _penyimpan.read(key: _kDrafOpname);
      state = state.copyWith(
        cekAi: rawAi != null
            ? DrafCekAi.dariJson(jsonDecode(rawAi) as Map<String, dynamic>)
            : state.cekAi,
        penerimaan: rawPen != null
            ? DrafPenerimaan.dariJson(
                jsonDecode(rawPen) as Map<String, dynamic>)
            : state.penerimaan,
        opnameFisik: rawOp != null
            ? (jsonDecode(rawOp) as Map<String, dynamic>).map(
                (k, v) => MapEntry(int.parse(k), (v as num).toInt()),
              )
            : state.opnameFisik,
      );
    } catch (e) {
      // Draf form lokal bersifat best-effort; jika korup, mulai dari draf kosong
      debugPrint('Gagal memuat draf form lokal: $e');
    }
  }

  Future<void> simpanCekAi(DrafCekAi draf) async {
    state = state.copyWith(cekAi: draf);
    if (draf.adaIsi) {
      await _penyimpan.write(key: _kDrafCekAi, value: jsonEncode(draf.keJson()));
    } else {
      await _penyimpan.delete(key: _kDrafCekAi);
    }
  }

  Future<void> hapusCekAi() async {
    state = state.copyWith(cekAi: const DrafCekAi());
    await _penyimpan.delete(key: _kDrafCekAi);
  }

  Future<void> simpanPenerimaan(DrafPenerimaan draf) async {
    state = state.copyWith(penerimaan: draf);
    if (draf.adaIsi) {
      await _penyimpan.write(
          key: _kDrafPenerimaan, value: jsonEncode(draf.keJson()));
    } else {
      await _penyimpan.delete(key: _kDrafPenerimaan);
    }
  }

  Future<void> hapusPenerimaan() async {
    state = state.copyWith(penerimaan: const DrafPenerimaan());
    await _penyimpan.delete(key: _kDrafPenerimaan);
  }

  Future<void> simpanOpnameFisik(Map<int, int> peta) async {
    final salinan = Map<int, int>.from(peta);
    state = state.copyWith(opnameFisik: salinan);
    if (salinan.isNotEmpty) {
      await _penyimpan.write(
        key: _kDrafOpname,
        value: jsonEncode(salinan.map((k, v) => MapEntry('$k', v))),
      );
    } else {
      await _penyimpan.delete(key: _kDrafOpname);
    }
  }

  Future<void> hapusOpname() async {
    state = state.copyWith(opnameFisik: const {});
    await _penyimpan.delete(key: _kDrafOpname);
  }

  void simpanPengajuanCatatan(String teks) {
    state = state.copyWith(pengajuanCatatan: teks);
  }

  void simpanJurnalKeterangan(String teks) {
    state = state.copyWith(jurnalKeterangan: teks);
  }

  /// Dipanggil saat logout agar pengguna berikutnya tidak melihat draf akun sebelumnya.
  Future<void> hapusSemuaDraf() async {
    state = const DrafFormState();
    await _penyimpan.delete(key: _kDrafCekAi);
    await _penyimpan.delete(key: _kDrafPenerimaan);
    await _penyimpan.delete(key: _kDrafOpname);
  }
}

final drafFormProvider =
    StateNotifierProvider<DrafFormNotifier, DrafFormState>((ref) {
  return DrafFormNotifier(penyimpan_impl.buatPenyimpanAmanBawaan());
});
