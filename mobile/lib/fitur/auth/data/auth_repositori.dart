import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/messenger.dart';
import '../../../inti/klien_api.dart';
import '../../../inti/sesi.dart';

abstract interface class AuthRepositori {
  Future<void> masuk(String username, String kataSandi);
  Future<void> gantiSandi(String kataSandiLama, String kataSandiBaru);
  Future<void> keluar();
}

class AuthRepositoriApi implements AuthRepositori {
  final KlienApi _klien;
  final SesiNotifier _sesi;

  AuthRepositoriApi(this._klien, this._sesi);

  @override
  Future<void> masuk(String username, String kataSandi) async {
    final res = await _klien.kirim(
      () => _klien.dio.post(
        '/auth/masuk',
        data: {
          'username': username.trim().toLowerCase(),
          'kata_sandi': kataSandi,
          'perangkat': 'Android',
        },
      ),
    );
    final d = res.data['data'] as Map<String, dynamic>;
    await _sesi.simpanMasuk(
      tokenAkses: d['token_akses'] as String,
      tokenSegar: d['token_segar'] as String,
      pengguna: PenggunaSesi.dariJson(d['pengguna'] as Map<String, dynamic>),
    );
  }

  @override
  Future<void> gantiSandi(String kataSandiLama, String kataSandiBaru) async {
    await _klien.kirim(
      () => _klien.dio.post(
        '/auth/ganti-sandi',
        data: {
          'kata_sandi_lama': kataSandiLama,
          'kata_sandi_baru': kataSandiBaru,
        },
      ),
    );
    await _sesi.tandaiSandiDiganti();
  }

  @override
  Future<void> keluar() async {
    kunciMessengerGlobal.currentState?.clearSnackBars();
    final tokenSegar = _sesi.saatIni.tokenSegar;
    if (tokenSegar != null) {
      try {
        await _klien.kirim(
          () => _klien.dio.post('/auth/keluar', data: {'token_segar': tokenSegar}),
        );
      } catch (_) {
        // Tetap hapus sesi lokal meski jaringan gagal
      }
    }
    await _sesi.hapusSesi();
  }
}

final authRepositoriProvider = Provider<AuthRepositori>((ref) {
  return AuthRepositoriApi(ref.read(klienApiProvider), ref.read(sesiProvider.notifier));
});
