import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/komponen.dart';
import '../../../app/komponen_v2.dart';
import '../../../app/token.dart';
import '../../../data/logika/pajak_logika.dart';
import '../../../inti/format.dart';
import '../../../inti/klien_api.dart';
import '../../../inti/konversi.dart';
import '../../stok/tampilan/layar_kartu_stok.dart';

/// Laporan Kepatuhan FEFO untuk Owner & Apoteker.
class LayarKepatuhanFefo extends ConsumerStatefulWidget {
  const LayarKepatuhanFefo({super.key});

  @override
  ConsumerState<LayarKepatuhanFefo> createState() => _LayarKepatuhanFefoState();
}

class _LayarKepatuhanFefoState extends ConsumerState<LayarKepatuhanFefo> {
  bool _memuat = true;
  String? _galat;
  Map<String, dynamic>? _data;
  late DateTime _dari;
  late DateTime _sampai;

  @override
  void initState() {
    super.initState();
    final kini = DateTime.now();
    _dari = DateTime(kini.year, kini.month, 1);
    _sampai = DateTime(kini.year, kini.month, kini.day);
    Future.microtask(_muat);
  }

  String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _muat() async {
    setState(() {
      _memuat = true;
      _galat = null;
    });
    try {
      final k = ref.read(klienApiProvider);
      final res = await k.kirim(
        () => k.dio.get('/laporan/kepatuhan-fefo', queryParameters: {
          'dari': _iso(_dari),
          'sampai': _iso(_sampai),
        }),
      );
      if (!mounted) return;
      setState(() {
        _data = Map<String, dynamic>.from(res.data['data'] as Map);
        _memuat = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _galat = 'Gagal memuat laporan kepatuhan FEFO: $e';
        _memuat = false;
      });
    }
  }

  Future<void> _pilihPeriode() async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020, 1, 1),
      lastDate: DateTime(2035, 12, 31),
      initialDateRange: DateTimeRange(start: _dari, end: _sampai),
      locale: const Locale('id', 'ID'),
    );
    if (range == null) return;
    setState(() {
      _dari = range.start;
      _sampai = range.end;
    });
    await _muat();
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final penyimpangan =
        ((d?['daftar_penyimpangan'] as List?) ?? const []).cast<Map<String, dynamic>>();
    final dilewati =
        ((d?['batch_sering_dilewati'] as List?) ?? const []).cast<Map<String, dynamic>>();

    return Scaffold(
      appBar: const AppBarPharma(
        peranLabel: 'FEFO',
        subjudul: 'Laporan Kepatuhan FEFO',
      ),
      body: RefreshIndicator(
        onRefresh: _muat,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _pilihPeriode,
                icon: const Icon(LucideIcons.calendar, size: 16),
                label: Text('Periode: ${_iso(_dari)} s.d. ${_iso(_sampai)}'),
              ),
            ),
            const SizedBox(height: 12),
            if (_memuat)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_galat != null) ...[
              Text(_galat!, style: const TextStyle(color: AppColors.danger)),
              const SizedBox(height: 8),
              ElevatedButton(onPressed: _muat, child: const Text('Coba Lagi')),
            ] else if (d != null) ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _KartuKpiFefo(
                    label: 'Kepatuhan FEFO',
                    nilai: formatPersenRingkas(bacaDouble(d['persen_kepatuhan'])),
                    warna: bacaDouble(d['persen_kepatuhan']) >= 95
                        ? AppColors.success
                        : AppColors.warning,
                  ),
                  _KartuKpiFefo(
                    label: 'Sesuai FEFO',
                    nilai: '${bacaInt(d['sesuai_fefo'])} item',
                    warna: AppColors.primary,
                  ),
                  _KartuKpiFefo(
                    label: 'Penyimpangan',
                    nilai: '${bacaInt(d['bukan_fefo'])} item',
                    warna: bacaInt(d['bukan_fefo']) > 0
                        ? AppColors.danger
                        : AppColors.textSecondary,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                'Batch Perlu Cek Opname (Dilaporkan Tidak Ditemukan di Rak)',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              if (dilewati.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(12),
                    child: Text('Tidak ada batch yang ditandai hilang/dilewati.'),
                  ),
                )
              else
                ...dilewati.map((b) => Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: const Icon(LucideIcons.triangleAlert, color: AppColors.warning),
                        title: Text('${b['barang_nama']} (${b['nomor_batch']})',
                            style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(
                            'ED ${b['tanggal_kedaluwarsa']} · Stok sistem: ${b['stok']}'),
                        trailing: TextButton(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => LayarKartuStok(
                                  batchIdAwal: bacaInt(b['batch_id']),
                                ),
                              ),
                            );
                          },
                          child: const Text('Cek'),
                        ),
                      ),
                    )),
              const SizedBox(height: 16),
              Text(
                'Daftar Penyimpangan FEFO (${penyimpangan.length})',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              if (penyimpangan.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(12),
                    child: Text('100% pengeluaran obat pada periode ini sesuai urutan FEFO.'),
                  ),
                )
              else
                ...penyimpangan.map((p) => Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              children: [
                                Text(
                                  '${p['nomor_penjualan']}',
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                                Text(
                                  '· ${formatTanggalPendek(p['waktu'])}',
                                  style: const TextStyle(
                                      fontSize: 12, color: AppColors.textSecondary),
                                ),
                                const ChipStatus(
                                  label: 'Bukan FEFO',
                                  varian: VarianStatus.danger,
                                  padat: true,
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${p['barang_nama']} · Batch ${p['nomor_batch']} (ED ${p['tanggal_kedaluwarsa']}) · ${p['jumlah']} unit',
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Alasan: ${p['alasan_bukan_fefo']} · Kasir: ${p['kasir']}',
                              style: const TextStyle(fontSize: 12, color: AppColors.danger),
                            ),
                          ],
                        ),
                      ),
                    )),
            ],
          ],
        ),
      ),
    );
  }
}

class _KartuKpiFefo extends StatelessWidget {
  final String label;
  final String nilai;
  final Color warna;

  const _KartuKpiFefo({
    required this.label,
    required this.nilai,
    required this.warna,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: warna.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: warna.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
          const SizedBox(height: 2),
          Text(nilai, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: warna)),
        ],
      ),
    );
  }
}
