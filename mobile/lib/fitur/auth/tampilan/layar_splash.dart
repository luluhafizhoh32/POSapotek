import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../../app/komponen.dart';
import '../../../app/token.dart';
import '../../../inti/galat.dart';
import '../../../inti/klien_api.dart';
import '../../../inti/mode_aplikasi.dart';
import '../../../inti/sesi.dart';

/// Layar pembuka (Splash Screen) dengan animasi gradien hijau PharmaPOS
/// sekaligus memeriksa sesi tersimpan secara paralel sebelum menentukan tujuan.
class LayarSplash extends ConsumerStatefulWidget {
  final Duration durasiMinimal;
  final bool navigasiOtomatis;
  const LayarSplash({
    super.key,
    this.durasiMinimal = const Duration(milliseconds: 1200),
    this.navigasiOtomatis = true,
  });

  @override
  ConsumerState<LayarSplash> createState() => _LayarSplashState();
}

class _LayarSplashState extends ConsumerState<LayarSplash>
    with TickerProviderStateMixin {
  late final AnimationController _masukCtrl;
  late final AnimationController _titikCtrl;
  late final Animation<double> _skalaLogo;
  late final Animation<double> _opasitasLogo;
  late final Animation<double> _opasitasJudul;
  late final Animation<Offset> _geserJudul;
  bool _sudahNavigasi = false;

  @override
  void initState() {
    super.initState();
    _masukCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _titikCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );

    _skalaLogo = Tween<double>(begin: 0.6, end: 1.0).animate(
      CurvedAnimation(
        parent: _masukCtrl,
        curve: const Interval(0.0, 0.72, curve: Curves.easeOutBack),
      ),
    );
    _opasitasLogo = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _masukCtrl,
        curve: const Interval(0.0, 0.5, curve: Curves.easeOut),
      ),
    );
    _opasitasJudul = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _masukCtrl,
        curve: const Interval(0.25, 1.0, curve: Curves.easeOut),
      ),
    );
    _geserJudul = Tween<Offset>(
      begin: const Offset(0, 0.25),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _masukCtrl,
        curve: const Interval(0.25, 1.0, curve: Curves.easeOutCubic),
      ),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final kurangiAnimasi = MediaQuery.of(context).disableAnimations;
      if (kurangiAnimasi) {
        _masukCtrl.value = 1.0;
      } else {
        _masukCtrl.forward();
        _titikCtrl.repeat();
      }
      if (widget.navigasiOtomatis) {
        _jalankanPemeriksaanSesi(kurangiAnimasi: kurangiAnimasi);
      }
    });
  }

  @override
  void dispose() {
    _masukCtrl.dispose();
    _titikCtrl.dispose();
    super.dispose();
  }

  Future<void> _jalankanPemeriksaanSesi({required bool kurangiAnimasi}) async {
    final tunda = kurangiAnimasi
        ? Future<void>.value()
        : Future<void>.delayed(widget.durasiMinimal);

    final hasilTujuan = await Future.wait([
      tunda,
      _periksaSesi(),
    ]);
    if (!mounted || _sudahNavigasi) return;
    _sudahNavigasi = true;
    final tujuan = hasilTujuan[1] as String;
    context.go(tujuan);
  }

  Future<String> _periksaSesi() async {
    final sesiNotifier = ref.read(sesiProvider.notifier);
    final modeNotifier = ref.read(modeAplikasiProvider.notifier);
    final offlineNotifier = ref.read(modeOfflineSesiProvider.notifier);

    if (!ref.read(modeAplikasiProvider).sudahMuat) {
      await modeNotifier.muatAwal();
    }
    if (!sesiNotifier.saatIni.sudahMuat) {
      await sesiNotifier.muatAwal();
    }
    if (!mounted) return '/masuk';

    final modeState = ref.read(modeAplikasiProvider);
    if (modeState.mode == ModeAplikasi.belumDipilih) {
      offlineNotifier.state = false;
      return '/mulai';
    }

    final sesi = sesiNotifier.saatIni;
    if (!sesi.terautentikasi || sesi.pengguna == null) {
      offlineNotifier.state = false;
      return '/masuk';
    }

    final klienApi = ref.read(klienApiProvider);

    // Verifikasi profil ke server / mesin lokal (GET /auth/saya)
    try {
      final res = await klienApi.kirim(() => klienApi.dio.get('/auth/saya'));
      if (!mounted) return '/beranda';
      final data = res.data['data'] as Map<String, dynamic>?;
      if (data != null && data['id'] != null && data['apotek'] != null) {
        final penggunaBaru = PenggunaSesi.dariJson(data);
        await sesiNotifier.perbaruiPengguna(penggunaBaru);
        offlineNotifier.state = false;
        return penggunaBaru.wajibGantiSandi ? '/wajib-ganti-sandi' : '/beranda';
      }
      offlineNotifier.state = false;
      return sesi.pengguna!.wajibGantiSandi ? '/wajib-ganti-sandi' : '/beranda';
    } on GalatApi catch (g) {
      if (g.adalahGalatJaringan && !modeState.adalahLokal) {
        // Offline di Mode Server: JANGAN logout — masuk dengan data pengguna tersimpan + banner mode offline
        offlineNotifier.state = true;
        return sesi.pengguna!.wajibGantiSandi
            ? '/wajib-ganti-sandi'
            : '/beranda';
      }
      // Ditolak server/lokal (401/403/akun nonaktif/sesi dicabut): hapus sesi dan arahkan ke Masuk
      await sesiNotifier.hapusSesi();
      offlineNotifier.state = false;
      return '/masuk';
    } catch (_) {
      if (!modeState.adalahLokal) {
        offlineNotifier.state = true;
        return sesi.pengguna!.wajibGantiSandi
            ? '/wajib-ganti-sandi'
            : '/beranda';
      }
      await sesiNotifier.hapusSesi();
      offlineNotifier.state = false;
      return '/masuk';
    }
  }

  @override
  Widget build(BuildContext context) {
    final namaApotek = ref.watch(sesiProvider).pengguna?.apotekNama ??
        'Apotek binaan KADIN Bengkalis';

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF10B981),
              AppColors.primary,
              Color(0xFF064E3B),
            ],
          ),
        ),
        child: Stack(
          children: [
            // Cahaya lembut di sudut kanan atas & kiri bawah
            Positioned(
              top: -80,
              right: -60,
              child: Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.10),
                ),
              ),
            ),
            Positioned(
              bottom: -100,
              left: -80,
              child: Container(
                width: 260,
                height: 260,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF34D399).withValues(alpha: 0.12),
                ),
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  const Spacer(),
                  FadeTransition(
                    opacity: _opasitasLogo,
                    child: ScaleTransition(
                      scale: _skalaLogo,
                      child: const Hero(
                        tag: 'pharmapos_logo',
                        child: LogoPharmaPos(ukuran: 88, terbalik: true),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  FadeTransition(
                    opacity: _opasitasJudul,
                    child: SlideTransition(
                      position: _geserJudul,
                      child: Column(
                        children: [
                          Text(
                            'PharmaPOS',
                            style: TokenTipografi.ringkasan.copyWith(
                              color: Colors.white,
                              fontSize: 32,
                              letterSpacing: -0.6,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: Text(
                              namaApotek,
                              textAlign: TextAlign.center,
                              style: TokenTipografi.dasar.copyWith(
                                color: Colors.white.withValues(alpha: 0.85),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 36),
                  // 3 titik loading berdenyut bergantian
                  AnimatedBuilder(
                    animation: _titikCtrl,
                    builder: (_, __) {
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(3, (i) {
                          final fase = (_titikCtrl.value - i * 0.22) % 1.0;
                          final aktif = fase >= 0 && fase < 0.45;
                          final skala = aktif ? 1.25 : 0.85;
                          final alfa = aktif ? 1.0 : 0.4;
                          return Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 5),
                            child: Transform.scale(
                              scale: skala,
                              child: Container(
                                width: 9,
                                height: 9,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: alfa),
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                          );
                        }),
                      );
                    },
                  ),
                  const Spacer(),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 24),
                    child: Text(
                      'Apotek binaan KADIN Bengkalis · Riau',
                      style: TokenTipografi.keterangan.copyWith(
                        color: Colors.white.withValues(alpha: 0.78),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
