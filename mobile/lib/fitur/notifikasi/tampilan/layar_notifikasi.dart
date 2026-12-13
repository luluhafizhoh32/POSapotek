import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import '../../../app/komponen.dart';
import '../../../app/komponen_v2.dart';
import '../../../app/token.dart';
import '../../../inti/antrean.dart';
import '../../../inti/drift_db.dart';
import '../../../inti/format.dart';
import '../../../inti/draf_form.dart';
import '../../../inti/klien_api.dart';
import '../../../inti/mode_aplikasi.dart';
import '../../../inti/sesi.dart';
import '../../auth/data/auth_repositori.dart';
import '../../auth/tampilan/layar_auth.dart';

class LayarNotifikasi extends ConsumerStatefulWidget {
  const LayarNotifikasi({super.key});

  @override
  ConsumerState<LayarNotifikasi> createState() => _LayarNotifikasiState();
}

class _LayarNotifikasiState extends ConsumerState<LayarNotifikasi> {
  List<Map<String, dynamic>> _daftar = [];
  bool _memuat = true;
  String? _filterStatus;

  @override
  void initState() {
    super.initState();
    Future.microtask(_muat);
  }

  Future<void> _muat() async {
    setState(() => _memuat = true);
    try {
      final k = ref.read(klienApiProvider);
      final res = await k.kirim(() => k.dio.get('/notifikasi'));
      if (mounted) {
        setState(() =>
            _daftar = (res.data['data'] as List).cast<Map<String, dynamic>>());
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  Future<void> _bacaSemua() async {
    final k = ref.read(klienApiProvider);
    await k.kirim(() => k.dio.post('/notifikasi/dibaca-semua'));
    await _muat();
  }

  @override
  Widget build(BuildContext context) {
    final belumCount = _daftar.where((n) => n['dibaca_pada'] == null && n['dibaca'] != 1).length;
    final sudahCount = _daftar.length - belumCount;
    final tersaring = _filterStatus == null
        ? _daftar
        : _daftar.where((n) {
            final belum = n['dibaca_pada'] == null && n['dibaca'] != 1;
            return _filterStatus == 'belum' ? belum : !belum;
          }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifikasi'),
        actions: [
          TextButton(onPressed: _bacaSemua, child: const Text('Tandai Semua')),
        ],
      ),
      body: _memuat
          ? const SkeletonLoader()
          : _daftar.isEmpty
              ? const EmptyState(
                  ikon: LucideIcons.bellOff,
                  judul: 'Tidak ada notifikasi',
                  keterangan:
                      'Peringatan near-expired, stok menipis, dan pengesahan akan muncul di sini.',
                )
              : PageContainer(
                  maxWidth: 760,
                  child: Column(
                    children: [
                      BarisKartuFilter(
                        nilaiAktif: _filterStatus,
                        totalSemua: _daftar.length,
                        onPilih: (v) => setState(() => _filterStatus = v),
                        item: [
                          ItemKartuFilter(
                            nilai: 'belum',
                            label: 'Belum Dibaca',
                            jumlah: belumCount,
                            warna: AppColors.primary,
                            latar: AppColors.primaryTint,
                          ),
                          ItemKartuFilter(
                            nilai: 'sudah',
                            label: 'Sudah Dibaca',
                            jumlah: sudahCount,
                            warna: AppColors.textSecondary,
                            latar: AppColors.surfaceAlt,
                          ),
                        ],
                      ),
                      const SizedBox(height: TokenJarak.j3),
                      Expanded(
                        child: ListView.separated(
                          itemCount: tersaring.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: TokenJarak.j2),
                          itemBuilder: (ctx, i) {
                            final n = tersaring[i];
                            final belumBaca = n['dibaca_pada'] == null && n['dibaca'] != 1;
                      return InkWell(
                        borderRadius: BorderRadius.circular(TokenRadius.besar),
                        onTap: () async {
                          if (belumBaca) {
                            final k = ref.read(klienApiProvider);
                            await k.kirim(() =>
                                k.dio.post('/notifikasi/${n['id']}/dibaca'));
                            await _muat();
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.all(TokenJarak.j4),
                          decoration: BoxDecoration(
                            color: belumBaca
                                ? AppColors.primaryTint
                                : AppColors.surface,
                            borderRadius:
                                BorderRadius.circular(TokenRadius.besar),
                            border: Border.all(
                              color: belumBaca
                                  ? AppColors.primarySoft
                                  : AppColors.border,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  if (belumBaca)
                                    Container(
                                      width: 8,
                                      height: 8,
                                      margin: const EdgeInsets.only(right: 8),
                                      decoration: const BoxDecoration(
                                        color: AppColors.primary,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                  Expanded(
                                    child: Text(
                                      n['judul'] as String,
                                      style: TokenTipografi.dasar.copyWith(
                                        fontWeight: belumBaca
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    formatTanggalJam(n['dibuat_pada']),
                                    style: TokenTipografi.keterangan,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                n['isi'] as String,
                                style: TokenTipografi.tabel
                                    .copyWith(color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }
}

class LayarAkun extends ConsumerWidget {
  const LayarAkun({super.key});

  Future<void> _pilihPrinter(BuildContext context, WidgetRef ref) async {
    if (kIsWeb) {
      await tampilkanDialogPos<void>(
        context: context,
        judul: 'Printer Bluetooth',
        isi: const Text(
            'Printer termal Bluetooth hanya tersedia pada aplikasi Android.'),
        tombol: [
          TombolPos(
            label: 'Tutup',
            jenis: JenisTombol.sekunder,
            penuh: false,
            onPressed: () => Navigator.pop(context),
          ),
        ],
      );
      return;
    }
    final devices = await PrintBluetoothThermal.pairedBluetooths;
    if (!context.mounted) return;
    await tampilkanDialogPos<void>(
      context: context,
      judul: 'Pilih Printer Bluetooth',
      isi: devices.isEmpty
          ? const Text('Tidak ada perangkat Bluetooth yang dipasangkan.')
          : SizedBox(
              width: 300,
              height: 240,
              child: ListView.builder(
                itemCount: devices.length,
                itemBuilder: (ctx, i) {
                  final d = devices[i];
                  return ListTile(
                    title: Text(d.name),
                    subtitle: Text(d.macAdress),
                    onTap: () async {
                      await ref
                          .read(sesiProvider.notifier)
                          .simpanPrinter(d.macAdress, d.name);
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                  );
                },
              ),
            ),
      tombol: [
        TombolPos(
          label: 'Tutup',
          jenis: JenisTombol.sekunder,
          penuh: false,
          onPressed: () => Navigator.pop(context),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sesi = ref.watch(sesiProvider);
    final pengguna = sesi.pengguna;
    final antrean = ref.watch(antreanProvider);
    final modeState = ref.watch(modeAplikasiProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Akun')),
      body: ListView(
        padding: const EdgeInsets.all(TokenJarak.j4),
        children: [
          if (pengguna != null) ...[
            Text(pengguna.namaLengkap, style: TokenTipografi.judul),
            const SizedBox(height: TokenJarak.j1),
            Text(
              '${pengguna.labelPeran} · ${pengguna.apotekNama} (${pengguna.apotekKode})',
              style: TokenTipografi.dasar.copyWith(color: TokenTeks.sekunder),
            ),
            const SizedBox(height: TokenJarak.j3),
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: TokenJarak.j3,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: modeState.adalahLokal
                      ? AppColors.primaryTint
                      : const Color(0xFFE0F2FE),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      modeState.adalahLokal
                          ? LucideIcons.smartphone
                          : LucideIcons.server,
                      size: 14,
                      color: modeState.adalahLokal
                          ? AppColors.primary
                          : const Color(0xFF0369A1),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        modeState.adalahLokal
                            ? 'Mode Lokal · data di perangkat ini'
                            : 'Terhubung ke server',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TokenTipografi.keterangan.copyWith(
                          color: modeState.adalahLokal
                              ? AppColors.primary
                              : const Color(0xFF0369A1),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (modeState.perluPengingatCadangan) ...[
              const SizedBox(height: TokenJarak.j3),
              Container(
                padding: const EdgeInsets.all(TokenJarak.j3),
                decoration: BoxDecoration(
                  color: AppColors.warningBg,
                  borderRadius: BorderRadius.circular(TokenRadius.sedang),
                  border: Border.all(color: const Color(0xFFFDE68A)),
                ),
                child: Row(
                  children: [
                    const Icon(LucideIcons.shieldAlert,
                        size: 18, color: AppColors.warning),
                    const SizedBox(width: TokenJarak.j2),
                    Expanded(
                      child: Text(
                        'Belum ada cadangan dalam 7 hari terakhir. Owner dapat mencadangkan data di menu Pengaturan.',
                        style: TokenTipografi.keterangan.copyWith(
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: TokenJarak.j5),
          ],
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(LucideIcons.keyRound),
            title: const Text('Ganti Kata Sandi'),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const LayarGantiSandi()),
              );
            },
          ),
          const Divider(),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(LucideIcons.printer),
            title: const Text('Pilih Printer'),
            subtitle: Text(sesi.printerNama ?? 'Printer belum dipilih'),
            onTap: () => _pilihPrinter(context, ref),
          ),
          const Divider(),
          const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(LucideIcons.info),
            title: Text('Versi Aplikasi'),
            subtitle: Text('1.0.0'),
          ),
          const SizedBox(height: TokenJarak.j6),
          TombolPos(
            label: 'Keluar',
            jenis: JenisTombol.bahaya,
            onPressed: () async {
              final adaAntrean = antrean.isNotEmpty;
              final keluar = await tampilkanDialogPos<bool>(
                context: context,
                judul: 'Keluar dari akun?',
                isi: Text(
                  adaAntrean
                      ? 'Ada ${antrean.length} transaksi offline belum terkirim. Jika keluar sekarang, antrean tersebut akan dihapus.'
                      : 'Anda perlu masuk kembali menggunakan username dan kata sandi untuk mengakses aplikasi.',
                  style: TokenTipografi.dasar,
                ),
                tombol: [
                  TombolPos(
                    label: 'Batal',
                    jenis: JenisTombol.sekunder,
                    penuh: false,
                    onPressed: () => Navigator.pop(context, false),
                  ),
                  TombolPos(
                    label: adaAntrean ? 'Keluar dan Hapus Antrean' : 'Keluar',
                    jenis: JenisTombol.bahaya,
                    penuh: false,
                    onPressed: () => Navigator.pop(context, true),
                  ),
                ],
              );
              if (keluar != true) return;
              if (adaAntrean && pengguna != null) {
                await ref
                    .read(basisDataLokalProvider)
                    .hapusSemuaAntreanPengguna(pengguna.id);
              }
              ref.read(modeOfflineSesiProvider.notifier).state = false;
              await ref.read(drafFormProvider.notifier).hapusSemuaDraf();
              await ref.read(authRepositoriProvider).keluar();
            },
          ),
        ],
      ),
    );
  }
}
