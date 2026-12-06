import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../app/komponen.dart';
import '../../../app/komponen_v2.dart';
import '../../../app/token.dart';
import '../../../inti/format.dart';
import '../../../inti/klien_api.dart';
import 'layar_asisten_ai.dart';

class LayarAiInsight extends ConsumerStatefulWidget {
  const LayarAiInsight({super.key});

  @override
  ConsumerState<LayarAiInsight> createState() => _LayarAiInsightState();
}

class _LayarAiInsightState extends ConsumerState<LayarAiInsight> {
  Map<String, dynamic>? _data;
  bool _memuat = true;
  String? _galat;

  @override
  void initState() {
    super.initState();
    Future.microtask(_muat);
  }

  Future<void> _muat() async {
    setState(() {
      _memuat = true;
      _galat = null;
    });
    try {
      final k = ref.read(klienApiProvider);
      final res = await k.kirim(() => k.dio.get('/ai/insight'));
      if (mounted) {
        setState(() => _data = res.data['data'] as Map<String, dynamic>);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _galat =
            'Gagal memuat AI Insight. Pastikan server backend berjalan.');
      }
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  void _bukaAsistenAi() {
    final lebar = MediaQuery.of(context).size.width;
    if (lebar >= 900) {
      showDialog<void>(
        context: context,
        builder: (_) => Dialog(
          insetPadding: const EdgeInsets.all(24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(TokenRadius.besar),
          ),
          clipBehavior: Clip.antiAlias,
          child: const SizedBox(
            width: 520,
            height: 680,
            child: LayarAsistenAi(),
          ),
        ),
      );
    } else {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const LayarAsistenAi()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final forecast =
        (_data?['forecast'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final ring = _data?['ringkasan'] as Map<String, dynamic>?;

    return Scaffold(
      appBar: const AppBarPharma(
        peranLabel: 'OWNER',
        subjudul: 'AI Insight & Prediksi',
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _bukaAsistenAi,
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(LucideIcons.sparkles, size: 19),
        label: const Text('Asisten AI'),
      ),
      body: RefreshIndicator(
        onRefresh: _muat,
        child: _memuat
            ? const SkeletonLoader()
            : _galat != null || _data == null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(TokenJarak.j4),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PesanPos(
                            jenis: JenisPesan.bahaya,
                            teks: _galat ?? 'Data AI Insight belum tersedia.',
                          ),
                          const SizedBox(height: TokenJarak.j3),
                          TombolPos(
                            label: 'Muat Ulang',
                            penuh: false,
                            onPressed: _muat,
                          ),
                        ],
                      ),
                    ),
                  )
                : PageContainer(
                    maxWidth: 880,
                    child: ListView(
                      padding: const EdgeInsets.only(bottom: 84),
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: KpiCard(
                                label: 'Omzet Hari Ini',
                                nilai: formatRupiah(
                                    ((ring?['omzet_hari_ini'] ?? 0) as num)
                                        .toInt()),
                                hero: true,
                              ),
                            ),
                            const SizedBox(width: TokenJarak.j3),
                            Expanded(
                              child: KpiCard(
                                label: 'Laba Bulan Ini',
                                nilai: formatRupiah(
                                    ((ring?['laba_bulan_ini'] ?? 0) as num)
                                        .toInt()),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: TokenJarak.j4),
                        const SectionHeader(
                            judul: 'Prediksi Kebutuhan Stok (7 Hari ke Depan)'),
                        const SizedBox(height: 6),
                        Text(
                          'Dihitung dari kecepatan penjualan nyata 30 hari terakhir dibandingkan stok gudang saat ini.',
                          style: TokenTipografi.keterangan,
                        ),
                        const SizedBox(height: TokenJarak.j3),
                        if (forecast.isEmpty)
                          const KeadaanKosong(
                            ikon: LucideIcons.trendingUp,
                            judul: 'Belum cukup data penjualan',
                            deskripsi:
                                'Prediksi kebutuhan stok akan muncul otomatis setelah ada transaksi penjualan dalam 30 hari terakhir.',
                          )
                        else
                          ...forecast.map((f) {
                            final stok =
                                (f['stok_saat_ini'] as num?)?.toInt() ?? 0;
                            final pred =
                                (f['prediksi_minggu_depan'] as num?)?.toInt() ??
                                    0;
                            final terjual30 =
                                (f['terjual_30_hari'] as num?)?.toInt() ?? 0;
                            final satuan = (f['satuan'] as String?) ?? 'unit';
                            final butuhRestok = stok < pred * 2;
                            final maksSkala =
                                (stok > pred ? stok : pred).clamp(1, 999999);
                            final rasioStok = (stok / maksSkala).clamp(0.0, 1.0);
                            final rasioPred = (pred / maksSkala).clamp(0.0, 1.0);

                            return Container(
                              margin:
                                  const EdgeInsets.only(bottom: TokenJarak.j3),
                              padding: const EdgeInsets.all(TokenJarak.j4),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius:
                                    BorderRadius.circular(TokenRadius.sedang),
                                border: Border.all(
                                  color: butuhRestok
                                      ? AppColors.warning
                                      : AppColors.border,
                                ),
                                boxShadow: AppShadows.card,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${f['nama']}',
                                          style: TokenTipografi.dasar.copyWith(
                                              fontWeight: FontWeight.w700),
                                        ),
                                      ),
                                      ChipStatus(
                                        label: butuhRestok
                                            ? 'Perlu Restok'
                                            : 'Stok Aman',
                                        varian: butuhRestok
                                            ? VarianStatus.warning
                                            : VarianStatus.success,
                                        padat: true,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Terjual $terjual30 $satuan dalam 30 hari terakhir',
                                    style: TokenTipografi.keterangan,
                                  ),
                                  const SizedBox(height: TokenJarak.j3),
                                  _barPerbandingan(
                                    label: 'Stok Sekarang',
                                    nilai: '$stok $satuan',
                                    rasio: rasioStok,
                                    warna: butuhRestok
                                        ? AppColors.warning
                                        : AppColors.success,
                                  ),
                                  const SizedBox(height: 8),
                                  _barPerbandingan(
                                    label: 'Perkiraan 7 Hari',
                                    nilai: '$pred $satuan',
                                    rasio: rasioPred,
                                    warna: AppColors.primary,
                                  ),
                                  const SizedBox(height: TokenJarak.j3),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: butuhRestok
                                          ? AppColors.warningBg
                                          : AppColors.background,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      '${f['rekomendasi'] ?? ''}',
                                      style: TokenTipografi.keterangan.copyWith(
                                        color: AppColors.textPrimary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                      ],
                    ),
                  ),
      ),
    );
  }

  Widget _barPerbandingan({
    required String label,
    required String nilai,
    required double rasio,
    required Color warna,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: TokenTipografi.keterangan),
            Text(
              nilai,
              style: TokenTipografi.keterangan.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: rasio,
            minHeight: 7,
            backgroundColor: AppColors.surfaceAlt,
            color: warna,
          ),
        ),
      ],
    );
  }
}
