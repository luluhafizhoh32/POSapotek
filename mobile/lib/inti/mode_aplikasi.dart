import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'klien_api.dart';
import 'penyimpan_stub.dart' if (dart.library.js_interop) 'penyimpan_web.dart'
    as penyimpan_impl;
import 'sesi.dart';

enum ModeAplikasi { belumDipilih, lokal, server }

class ModeAplikasiState {
  final bool sudahMuat;
  final ModeAplikasi mode;
  final String? serverUrl;
  final String? terakhirCadanganPada;

  const ModeAplikasiState({
    this.sudahMuat = false,
    this.mode = ModeAplikasi.belumDipilih,
    this.serverUrl,
    this.terakhirCadanganPada,
  });

  bool get adalahLokal => mode == ModeAplikasi.lokal;
  bool get adalahServer => mode == ModeAplikasi.server;

  /// Cek apakah sudah lebih dari 7 hari belum mencadangkan (untuk Mode Lokal).
  bool get perluPengingatCadangan {
    if (!adalahLokal) return false;
    if (terakhirCadanganPada == null || terakhirCadanganPada!.isEmpty) {
      return true;
    }
    final dt = DateTime.tryParse(terakhirCadanganPada!);
    if (dt == null) return true;
    return DateTime.now().difference(dt).inDays >= 7;
  }

  ModeAplikasiState copyWith({
    bool? sudahMuat,
    ModeAplikasi? mode,
    String? serverUrl,
    String? terakhirCadanganPada,
  }) {
    return ModeAplikasiState(
      sudahMuat: sudahMuat ?? this.sudahMuat,
      mode: mode ?? this.mode,
      serverUrl: serverUrl ?? this.serverUrl,
      terakhirCadanganPada: terakhirCadanganPada ?? this.terakhirCadanganPada,
    );
  }
}

class ModeAplikasiNotifier extends StateNotifier<ModeAplikasiState> {
  final PenyimpanAman _penyimpan;

  ModeAplikasiNotifier(this._penyimpan) : super(const ModeAplikasiState());

  static const _kMode = 'mode_aplikasi';
  static const _kServerUrl = 'server_url';
  static const _kCadangan = 'terakhir_cadangan_pada';

  Future<void> muatAwal() async {
    final tersimpan = await _penyimpan.read(key: _kMode);
    final url = await _penyimpan.read(key: _kServerUrl);
    final cadangan = await _penyimpan.read(key: _kCadangan);

    ModeAplikasi mode;
    if (tersimpan == 'lokal') {
      mode = ModeAplikasi.lokal;
    } else if (tersimpan == 'server') {
      mode = ModeAplikasi.server;
    } else if (adaEnvApiBaseUrl) {
      // APK dibangun dengan --dart-define=API_BASE_URL=... -> langsung Mode Server
      mode = ModeAplikasi.server;
    } else {
      mode = ModeAplikasi.belumDipilih;
    }

    state = ModeAplikasiState(
      sudahMuat: true,
      mode: mode,
      serverUrl: url ?? defaultApiBaseUrl,
      terakhirCadanganPada: cadangan,
    );
  }

  Future<void> aturModeLokal() async {
    await _penyimpan.write(key: _kMode, value: 'lokal');
    state = state.copyWith(sudahMuat: true, mode: ModeAplikasi.lokal);
  }

  Future<void> aturModeServer(String url) async {
    var bersih = url.trim().replaceAll(RegExp(r'/+$'), '');
    if (!bersih.endsWith('/api/v1')) {
      bersih = '$bersih/api/v1';
    }
    await _penyimpan.write(key: _kMode, value: 'server');
    await _penyimpan.write(key: _kServerUrl, value: bersih);
    state = state.copyWith(
      sudahMuat: true,
      mode: ModeAplikasi.server,
      serverUrl: bersih,
    );
  }

  Future<void> catatCadanganSekarang() async {
    final iso = DateTime.now().toIso8601String();
    await _penyimpan.write(key: _kCadangan, value: iso);
    state = state.copyWith(terakhirCadanganPada: iso);
  }
}

final modeAplikasiProvider =
    StateNotifierProvider<ModeAplikasiNotifier, ModeAplikasiState>((ref) {
  return ModeAplikasiNotifier(penyimpan_impl.buatPenyimpanAmanBawaan());
});
