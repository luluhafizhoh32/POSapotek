import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import '../../../app/komponen_v2.dart';
import '../../../app/token.dart';
import '../../../inti/format.dart';
import '../../../inti/klien_api.dart';
import '../../penjualan/tampilan/layar_riwayat_penjualan.dart';

/// Halaman detail grafik & tabel penjualan harian (dibuka saat kartu Grafik Penjualan ditekan).
class LayarDetailPenjualanHarian extends ConsumerStatefulWidget {
  final List<Map<String, dynamic>> trenAwal;

  const LayarDetailPenjualanHarian({super.key, this.trenAwal = const []});

  @override
  ConsumerState<LayarDetailPenjualanHarian> createState() =>
      _LayarDetailPenjualanHarianState();
}

class _LayarDetailPenjualanHarianState
    extends ConsumerState<LayarDetailPenjualanHarian> {
  String _rentang = '7_hari'; // '7_hari' | '30_hari' | 'bulan_ini'
  List<Map<String, dynamic>> _harian = [];
  bool _memuat = false;

  @override
  void initState() {
    super.initState();
    _harian = List.of(widget.trenAwal);
    Future.microtask(_muat);
  }

  Future<void> _muat() async {
    setState(() => _memuat = true);
    try {
      final now = DateTime.now();
      final dari = switch (_rentang) {
        '30_hari' => now.subtract(const Duration(days: 29)),
        'bulan_ini' => DateTime(now.year, now.month, 1),
        _ => now.subtract(const Duration(days: 6)),
      };
      final k = ref.read(klienApiProvider);
      final res = await k.kirim(
        () => k.dio.get(
          '/penjualan',
          queryParameters: {
            'dari': formatIsoTanggal(dari),
            'sampai': formatIsoTanggal(now),
            'per_halaman': 100,
          },
        ),
      );
      final items = (res.data['data'] as List).cast<Map<String, dynamic>>();
      final peta = <String, ({int omzet, int trx})>{};
      for (final r in items) {
        final w = '${r['waktu'] ?? ''}';
        if (w.length < 10) continue;
        final tgl = w.substring(0, 10);
        final prev = peta[tgl] ?? (omzet: 0, trx: 0);
        peta[tgl] = (
          omzet: prev.omzet + ((r['total'] as num?)?.toInt() ?? 0),
          trx: prev.trx + 1,
        );
      }
      final hasil = peta.entries.map((e) {
        return {
          'tanggal': e.key,
          'label': formatTanggalPendek(e.key),
          'omzet': e.value.omzet,
          'transaksi': e.value.trx,
        };
      }).toList()
        ..sort((a, b) =>
            (b['tanggal'] as String).compareTo(a['tanggal'] as String));

      if (mounted) {
        setState(() {
          _harian = hasil.isNotEmpty ? hasil : widget.trenAwal;
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalOmzet = _harian.fold<int>(
        0, (s, e) => s + ((e['omzet'] as num?)?.toInt() ?? 0));
    final totalTrx = _harian.fold<int>(
        0, (s, e) => s + ((e['transaksi'] as num?)?.toInt() ?? 0));
    final maxOmzet = _harian.fold<int>(
      1,
      (m, e) {
        final v = (e['omzet'] as num?)?.toInt() ?? 0;
        return v > m ? v : m;
      },
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Detail Penjualan Harian')),
      body: PageContainer(
        maxWidth: 860,
        child: RefreshIndicator(
          onRefresh: _muat,
          child: ListView(
            children: [
              // Filter rentang
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final r in const [
                    ('7_hari', '7 Hari'),
                    ('30_hari', '30 Hari'),
                    ('bulan_ini', 'Bulan Ini'),
                  ])
                    ChoiceChip(
                      label: Text(r.$2),
                      selected: _rentang == r.$1,
                      onSelected: (_) {
                        setState(() => _rentang = r.$1);
                        _muat();
                      },
                    ),
                ],
              ),
              const SizedBox(height: TokenJarak.j3),
              Row(
                children: [
                  Expanded(
                    child: KpiCard(
                      label: 'Total Omzet',
                      nilai: formatRupiah(totalOmzet),
                      hero: true,
                    ),
                  ),
                  const SizedBox(width: TokenJarak.j2),
                  Expanded(
                    child: KpiCard(
                      label: 'Jumlah Transaksi',
                      nilai: '$totalTrx',
                      catatan: '${_harian.length} hari tercatat',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: TokenJarak.j4),
              if (_memuat)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_harian.isEmpty || totalOmzet == 0)
                const KeadaanKosong(
                  ikon: LucideIcons.barChart3,
                  judul: 'Belum ada transaksi pada rentang ini',
                  deskripsi:
                      'Grafik dan rincian omzet harian akan muncul otomatis setelah ada transaksi di kasir.',
                )
              else ...[
                Container(
                  padding: const EdgeInsets.all(TokenJarak.j4),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(TokenRadius.besar),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Grafik Omzet Harian',
                          style: TokenTipografi.subjudul),
                      const SizedBox(height: TokenJarak.j3),
                      SizedBox(
                        height: 150,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: _harian.take(10).map((t) {
                            final omz = (t['omzet'] as num?)?.toInt() ?? 0;
                            final rasio = (omz / maxOmzet).clamp(0.08, 1.0);
                            return Expanded(
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 4),
                                child: Tooltip(
                                  message:
                                      '${t['label']}: ${formatRupiah(omz)}',
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      Expanded(
                                        child: Align(
                                          alignment: Alignment.bottomCenter,
                                          child: FractionallySizedBox(
                                            heightFactor: rasio,
                                            child: Container(
                                              decoration: BoxDecoration(
                                                color: AppColors.primary,
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        '${t['label']}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TokenTipografi.keterangan
                                            .copyWith(fontSize: 10),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: TokenJarak.j4),
                const SectionHeader(judul: 'Rincian Per Hari (Ketuk untuk transaksi)'),
                const SizedBox(height: TokenJarak.j2),
                for (final h in _harian)
                  Padding(
                    padding: const EdgeInsets.only(bottom: TokenJarak.j2),
                    child: KartuDaftar(
                      ikon: LucideIcons.calendar,
                      judul: '${h['label']}',
                      meta: [
                        if (h['transaksi'] != null)
                          '${h['transaksi']} transaksi',
                      ],
                      trailing: Text(
                        formatRupiah((h['omzet'] as num?)?.toInt() ?? 0),
                        style:
                            TokenTipografi.angkaTabular(TokenTipografi.subjudul)
                                .copyWith(color: AppColors.primary),
                      ),
                      onTap: () {
                        final tglStr = h['tanggal']?.toString();
                        final tgl = tglStr != null
                            ? DateTime.tryParse(tglStr)
                            : DateTime.now();
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                LayarRiwayatPenjualan(tanggalAwal: tgl),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
