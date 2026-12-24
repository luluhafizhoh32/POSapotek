import 'dart:async';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../fitur/ai/tampilan/layar_ai_insight.dart';
import '../fitur/ai/tampilan/layar_cek_interaksi_ai.dart';
import '../fitur/auth/tampilan/layar_auth.dart';
import '../fitur/auth/tampilan/layar_mulai_mode.dart';
import '../fitur/auth/tampilan/layar_splash.dart';
import '../fitur/dev/layar_katalog_komponen.dart';
import '../fitur/keuangan/tampilan/layar_keuangan.dart';
import '../fitur/laporan/tampilan/layar_kepatuhan_fefo.dart';
import '../fitur/laporan/tampilan/layar_laporan.dart';
import '../fitur/master/tampilan/layar_master.dart';
import '../fitur/near_expired/tampilan/layar_near_expired.dart';
import '../fitur/notifikasi/tampilan/layar_notifikasi.dart';
import '../fitur/opname/tampilan/layar_opname.dart';
import '../fitur/penerimaan/tampilan/layar_penerimaan.dart';
import '../fitur/penerimaan/tampilan/layar_surat_pesanan.dart';
import '../fitur/pengajuan/tampilan/layar_pengajuan.dart';
import '../fitur/pengaturan/tampilan/layar_pengaturan.dart';
import '../fitur/pengguna/tampilan/layar_pengguna.dart';
import '../fitur/penjualan/state/ditahan_provider.dart';
import '../fitur/penjualan/tampilan/layar_ditahan.dart';
import '../fitur/penjualan/tampilan/layar_penjualan.dart';
import '../fitur/stok/tampilan/layar_kartu_stok.dart';
import '../inti/antrean.dart';
import '../inti/klien_api.dart';
import '../inti/mode_aplikasi.dart';
import '../inti/sesi.dart';
import 'komponen_v2.dart';
import 'messenger.dart';
import 'token.dart';

class _SesiRefreshListenable extends ChangeNotifier {
  void segarkan() => notifyListeners();
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _SesiRefreshListenable();
  ref.listen<SesiState>(sesiProvider, (_, __) => refresh.segarkan());
  ref.listen<ModeAplikasiState>(
      modeAplikasiProvider, (_, __) => refresh.segarkan());
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (ctx, state) {
      final sesi = ref.read(sesiProvider);
      final modeState = ref.read(modeAplikasiProvider);
      final diSplash = state.matchedLocation == '/splash';
      final diMulai = state.matchedLocation == '/mulai';
      final diMasuk = state.matchedLocation == '/masuk';
      final diWajibSandi = state.matchedLocation == '/wajib-ganti-sandi';

      if (!sesi.sudahMuat || !modeState.sudahMuat) {
        return diSplash ? null : '/splash';
      }
      // Biarkan layar splash menyelesaikan animasi & verifikasi /auth/saya sendiri
      if (diSplash) return null;

      if (modeState.mode == ModeAplikasi.belumDipilih) {
        return diMulai ? null : '/mulai';
      }
      if (diMulai) return null;

      if (!sesi.terautentikasi) {
        return diMasuk ? null : '/masuk';
      }
      if (sesi.pengguna!.wajibGantiSandi) {
        return diWajibSandi ? null : '/wajib-ganti-sandi';
      }
      if (diMasuk || diWajibSandi) {
        return '/beranda';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (_, __) => const LayarSplash(),
      ),
      GoRoute(
        path: '/mulai',
        builder: (_, __) => const LayarMulaiMode(),
      ),
      GoRoute(
        path: '/kartu-stok',
        builder: (_, state) => LayarKartuStok(
          barangIdAwal: int.tryParse(state.uri.queryParameters['barang_id'] ?? ''),
          batchIdAwal: int.tryParse(state.uri.queryParameters['batch_id'] ?? ''),
          namaBarangAwal: state.uri.queryParameters['nama'],
        ),
      ),
      GoRoute(
        path: '/opname',
        builder: (_, __) => const LayarOpname(),
      ),
      GoRoute(
        path: '/kepatuhan-fefo',
        builder: (_, __) => const LayarKepatuhanFefo(),
      ),
      GoRoute(
        path: '/masuk',
        pageBuilder: (ctx, state) => CustomTransitionPage(
          key: state.pageKey,
          transitionDuration: const Duration(milliseconds: 350),
          child: const LayarMasuk(),
          transitionsBuilder: (_, anim, __, child) =>
              FadeTransition(opacity: anim, child: child),
        ),
      ),
      GoRoute(
        path: '/wajib-ganti-sandi',
        builder: (_, __) => const LayarGantiSandi(wajib: true),
      ),
      GoRoute(
        path: '/beranda',
        pageBuilder: (ctx, state) => CustomTransitionPage(
          key: state.pageKey,
          transitionDuration: const Duration(milliseconds: 350),
          child: const CangkangUtama(),
          transitionsBuilder: (_, anim, __, child) => FadeTransition(
            opacity: anim,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.97, end: 1.0).animate(
                CurvedAnimation(parent: anim, curve: Curves.easeOutCubic),
              ),
              child: child,
            ),
          ),
        ),
      ),
      if (kDebugMode)
        GoRoute(
          path: '/dev/components',
          builder: (_, __) => const LayarKatalogKomponen(),
        ),
    ],
  );
});

class CangkangUtama extends ConsumerStatefulWidget {
  const CangkangUtama({super.key});

  @override
  ConsumerState<CangkangUtama> createState() => _CangkangUtamaState();
}

class _CangkangUtamaState extends ConsumerState<CangkangUtama>
    with WidgetsBindingObserver {
  int _indeks = 0;
  int _jumlahNotif = 0;
  Timer? _notifTimer;
  Timer? _antreanTimer;
  StreamSubscription<List<ConnectivityResult>>? _connSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(() {
      ref.read(antreanProvider.notifier).muat().then((_) {
        ref.read(antreanProvider.notifier).prosesAntrean();
      });
      ref.read(ditahanProvider.notifier).muat();
      _segarkanNotif();
    });

    _notifTimer =
        Timer.periodic(const Duration(seconds: 60), (_) => _segarkanNotif());
    _antreanTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      ref.read(antreanProvider.notifier).prosesAntrean();
    });
    _connSub = Connectivity().onConnectivityChanged.listen((results) {
      if (results.any((r) => r != ConnectivityResult.none)) {
        ref.read(antreanProvider.notifier).prosesAntrean();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(antreanProvider.notifier).prosesAntrean();
      _segarkanNotif();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _notifTimer?.cancel();
    _antreanTimer?.cancel();
    _connSub?.cancel();
    super.dispose();
  }

  Future<void> _segarkanNotif() async {
    try {
      final k = ref.read(klienApiProvider);
      final res = await k.kirim(
        () =>
            k.dio.get('/notifikasi', queryParameters: {'belum_dibaca': 'true'}),
      );
      final meta = res.data['meta'] as Map<String, dynamic>;
      if (mounted) {
        setState(() => _jumlahNotif = (meta['total'] as num).toInt());
      }
    } catch (e) {
      // Lencana notifikasi bersifat polling latar belakang; jangan ganggu navigasi utama
      debugPrint('Gagal memuat jumlah notifikasi lencana: $e');
    }
  }

  void _bukaNotifikasi() {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const LayarNotifikasi()))
        .then(
          (_) => _segarkanNotif(),
        );
  }

  @override
  Widget build(BuildContext context) {
    final pengguna = ref.watch(sesiProvider).pengguna;
    if (pengguna == null) return const SizedBox.shrink();

    final antreanCount = ref
        .watch(antreanProvider)
        .where((e) => e.status == 'tertunda' || e.status == 'gagal')
        .length;
    final ditahanCount = ref.watch(ditahanProvider).length;

    final tabs =
        _bangunTabUntukPeran(pengguna.peran, antreanCount, ditahanCount);
    final idxAman = _indeks.clamp(0, tabs.length - 1);
    final modeOffline = ref.watch(modeOfflineSesiProvider);

    final scaffold = ResponsiveScaffold(
      indeksAktif: idxAman,
      onPilihTab: (i) {
        kunciMessengerGlobal.currentState?.clearSnackBars();
        ScaffoldMessenger.maybeOf(context)?.clearSnackBars();
        setState(() => _indeks = i);
      },
      namaApotek: pengguna.apotekNama,
      labelPeran: pengguna.labelPeran,
      tabs: tabs.map((t) {
        final grup = switch (t.label) {
          'Beranda' => 'Ringkasan',
          'Penjualan' ||
          'Riwayat' ||
          'Ditahan' ||
          'Antrean' ||
          'Penerimaan' ||
          'Opname' ||
          'Pengajuan' ||
          'Pengesahan' ||
          'Near-expired' =>
            'Operasional',
          'Laporan' || 'Keuangan' => 'Keuangan & Laporan',
          'Cek AI' || 'AI Insight' => 'Kecerdasan AI',
          _ => 'Sistem',
        };
        return ItemNavigasiPos(
          label: t.label,
          ikon: t.ikon,
          layar: t.layar,
          badge: t.badge,
          grup: grup,
        );
      }).toList(),
    );

    if (!modeOffline) return scaffold;

    return Column(
      children: [
        Material(
          color: AppColors.warningBg,
          child: SafeArea(
            bottom: false,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: Color(0xFFFDE68A))),
              ),
              child: Row(
                children: [
                  const Icon(LucideIcons.wifiOff,
                      size: 15, color: AppColors.warning),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Mode offline — data sementara memakai sesi tersimpan.',
                      style: TokenTipografi.keterangan.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(child: scaffold),
      ],
    );
  }

  List<({String label, IconData ikon, Widget layar, int badge})>
      _bangunTabUntukPeran(
    String peran,
    int antreanCount,
    int ditahanCount,
  ) {
    switch (peran) {
      case 'kasir':
        return [
          (
            label: 'Penjualan',
            ikon: LucideIcons.shoppingCart,
            layar: LayarPenjualan(
              onBukaNotifikasi: _bukaNotifikasi,
              jumlahNotifikasi: _jumlahNotif,
            ),
            badge: 0,
          ),
          (
            label: 'Riwayat',
            ikon: LucideIcons.history,
            layar: LayarRiwayatPenjualan(
              onMulaiJualan: () => setState(() => _indeks = 0),
            ),
            badge: 0,
          ),
          (
            label: 'Ditahan',
            ikon: LucideIcons.pauseCircle,
            layar: LayarDitahan(
              onLanjutkanKeKasir: () => setState(() => _indeks = 0),
            ),
            badge: ditahanCount,
          ),
          (
            label: 'Akun',
            ikon: LucideIcons.user,
            layar: const LayarAkun(),
            badge: 0,
          ),
        ];
      case 'staf_gudang':
        return [
          (
            label: 'Penerimaan',
            ikon: LucideIcons.packagePlus,
            layar: const LayarPenerimaan(),
            badge: 0,
          ),
          (
            label: 'Opname',
            ikon: LucideIcons.clipboardCheck,
            layar: const LayarOpname(),
            badge: 0,
          ),
          (
            label: 'Pengajuan',
            ikon: LucideIcons.fileMinus,
            layar: const LayarDaftarPengajuan(),
            badge: 0,
          ),
          (
            label: 'Lainnya',
            ikon: LucideIcons.menu,
            layar: _LayarLainnya(
              item: [
                (
                  'Stok & Barang',
                  LucideIcons.package,
                  () => const LayarMasterBarang()
                ),
                (
                  'Kartu Stok',
                  LucideIcons.clipboardList,
                  () => const LayarKartuStok()
                ),
                (
                  'Surat Pesanan (SP)',
                  LucideIcons.fileSignature,
                  () => const LayarSuratPesanan()
                ),
                (
                  'Defekta',
                  LucideIcons.trendingDown,
                  () => const LayarDefekta()
                ),
                ('Notifikasi', LucideIcons.bell, () => const LayarNotifikasi()),
                ('Akun', LucideIcons.user, () => const LayarAkun()),
              ],
            ),
            badge: 0,
          ),
        ];
      case 'apa':
        return [
          (
            label: 'Pengesahan',
            ikon: LucideIcons.checkSquare,
            layar: const LayarDaftarPengajuan(),
            badge: 0,
          ),
          (
            label: 'Cek AI',
            ikon: LucideIcons.sparkles,
            layar: const LayarCekInteraksiAi(),
            badge: 0,
          ),
          (
            label: 'Near-expired',
            ikon: LucideIcons.alertTriangle,
            layar: const LayarNearExpired(),
            badge: 0,
          ),
          (
            label: 'Lainnya',
            ikon: LucideIcons.menu,
            layar: _LayarLainnya(
              item: [
                (
                  'Stok & Barang',
                  LucideIcons.package,
                  () => const LayarMasterBarang()
                ),
                (
                  'Kartu Stok',
                  LucideIcons.clipboardList,
                  () => const LayarKartuStok()
                ),
                (
                  'Kepatuhan FEFO',
                  LucideIcons.shieldCheck,
                  () => const LayarKepatuhanFefo()
                ),
                ('Notifikasi', LucideIcons.bell, () => const LayarNotifikasi()),
                ('Akun', LucideIcons.user, () => const LayarAkun()),
              ],
            ),
            badge: 0,
          ),
        ];
      default: // pemilik
        return [
          (
            label: 'Beranda',
            ikon: LucideIcons.home,
            layar: LayarBerandaPemilik(
              onBukaNotifikasi: _bukaNotifikasi,
              jumlahNotifikasi: _jumlahNotif,
            ),
            badge: 0,
          ),
          (
            label: 'Laporan',
            ikon: LucideIcons.barChart3,
            layar: const LayarLaporanOperasional(),
            badge: 0,
          ),
          (
            label: 'Keuangan',
            ikon: LucideIcons.wallet,
            layar: const LayarKeuangan(),
            badge: 0,
          ),
          (
            label: 'AI Insight',
            ikon: LucideIcons.sparkles,
            layar: const LayarAiInsight(),
            badge: 0,
          ),
          (
            label: 'Lainnya',
            ikon: LucideIcons.menu,
            layar: _LayarLainnya(
              item: [
                (
                  'Stok & Barang',
                  LucideIcons.package,
                  () => const LayarMasterBarang()
                ),
                (
                  'Kartu Stok',
                  LucideIcons.clipboardList,
                  () => const LayarKartuStok()
                ),
                (
                  'Kepatuhan FEFO',
                  LucideIcons.shieldCheck,
                  () => const LayarKepatuhanFefo()
                ),
                (
                  'Kajian Resep (Apoteker)',
                  LucideIcons.sparkles,
                  () => const LayarCekInteraksiAi()
                ),
                ('Pengguna', LucideIcons.users, () => const LayarPengguna()),
                (
                  'Pengaturan',
                  LucideIcons.settings,
                  () => const LayarPengaturan()
                ),
                (
                  'Jejak Audit',
                  LucideIcons.shieldCheck,
                  () => const LayarJejakAudit()
                ),
                ('Notifikasi', LucideIcons.bell, () => const LayarNotifikasi()),
                ('Akun', LucideIcons.user, () => const LayarAkun()),
              ],
            ),
            badge: 0,
          ),
        ];
    }
  }
}

class _LayarLainnya extends StatelessWidget {
  final List<(String, IconData, Widget Function())> item;
  const _LayarLainnya({required this.item});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Menu & Pengaturan')),
      body: PageContainer(
        child: ListView.separated(
          itemCount: item.length,
          separatorBuilder: (_, __) => const SizedBox(height: TokenJarak.j2),
          itemBuilder: (ctx, i) {
            final e = item[i];
            return Material(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(TokenRadius.sedang),
              child: InkWell(
                borderRadius: BorderRadius.circular(TokenRadius.sedang),
                onTap: () => Navigator.of(ctx)
                    .push(MaterialPageRoute(builder: (_) => e.$3())),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: TokenJarak.j4,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(TokenRadius.sedang),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: AppColors.primaryTint,
                          borderRadius:
                              BorderRadius.circular(TokenRadius.kecil),
                        ),
                        child: Icon(e.$2, size: 19, color: AppColors.primary),
                      ),
                      const SizedBox(width: TokenJarak.j3),
                      Expanded(
                        child: Text(
                          e.$1,
                          style: TokenTipografi.dasar
                              .copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                      const Icon(LucideIcons.chevronRight,
                          size: 18, color: AppColors.textMuted),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
