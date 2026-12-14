import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import '../../../app/komponen.dart';
import '../../../app/komponen_v2.dart';
import '../../../app/token.dart';
import '../../../data/logika/pajak_logika.dart';
import '../../../inti/format.dart';
import '../../../inti/galat.dart';
import '../../../inti/klien_api.dart';

class LayarLaporanPajak extends ConsumerStatefulWidget {
  const LayarLaporanPajak({super.key});

  @override
  ConsumerState<LayarLaporanPajak> createState() => _LayarLaporanPajakState();
}

class _LayarLaporanPajakState extends ConsumerState<LayarLaporanPajak> {
  late String _periode;
  Map<String, dynamic>? _data;
  bool _memuat = true;
  bool _memproses = false;
  String? _galat;
  String? _pesanSukses;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _periode = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    Future.microtask(_muat);
  }

  void _geserBulan(int delta) {
    final parts = _periode.split('-');
    final now = DateTime.now();
    final t = parts.length == 2 ? (int.tryParse(parts[0]) ?? now.year) : now.year;
    final b = parts.length == 2 ? (int.tryParse(parts[1]) ?? now.month) : now.month;
    final next = DateTime(t, b + delta, 1);
    setState(() {
      _periode = '${next.year}-${next.month.toString().padLeft(2, '0')}';
      _pesanSukses = null;
    });
    _muat();
  }

  Future<void> _muat() async {
    setState(() {
      _memuat = true;
      _galat = null;
    });
    try {
      final k = ref.read(klienApiProvider);
      final res = await k.kirim(
        () => k.dio.get('/laporan-pajak', queryParameters: {'periode': _periode}),
      );
      if (mounted) {
        setState(() => _data = res.data['data'] as Map<String, dynamic>);
      }
    } on GalatApi catch (g) {
      if (mounted) setState(() => _galat = g.pesan);
    } catch (_) {
      if (mounted) setState(() => _galat = 'Gagal memuat laporan pajak.');
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  Future<void> _postingJurnal(String endpoint, String label) async {
    setState(() {
      _memproses = true;
      _pesanSukses = null;
      _galat = null;
    });
    try {
      final k = ref.read(klienApiProvider);
      await k.kirim(() => k.dio.post(endpoint, data: {'periode': _periode}));
      if (mounted) {
        setState(() => _pesanSukses = '$label periode $_periode berhasil dicatat ke jurnal.');
      }
      await _muat();
    } on GalatApi catch (g) {
      if (mounted) setState(() => _galat = g.pesan);
    } finally {
      if (mounted) setState(() => _memproses = false);
    }
  }

  Widget _baris(String label, String nilai, {bool bold = false, Color? warna}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: TokenTipografi.keterangan.copyWith(
                color: AppColors.textPrimary,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            nilai,
            style: TokenTipografi.angkaTabular(TokenTipografi.keterangan).copyWith(
              color: warna ?? AppColors.textPrimary,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final statusPkp = d?['status_pkp'] == true;
    final ppn = (d?['ppn'] as Map?)?.cast<String, dynamic>() ?? const {};
    final pph = (d?['pph_final'] as Map?)?.cast<String, dynamic>() ?? const {};

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Laporan Pajak Bulanan')),
      body: Column(
        children: [
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.symmetric(
              horizontal: TokenJarak.j4,
              vertical: TokenJarak.j3,
            ),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Bulan sebelumnya',
                  onPressed: () => _geserBulan(-1),
                  icon: const Icon(LucideIcons.chevronLeft, size: 18),
                ),
                Expanded(
                  child: Center(
                    child: Text(
                      'Masa Pajak $_periode',
                      style: TokenTipografi.tabel.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Bulan berikutnya',
                  onPressed: () => _geserBulan(1),
                  icon: const Icon(LucideIcons.chevronRight, size: 18),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.border),
          Expanded(
            child: _memuat
                ? const SkeletonLoader(jumlahBaris: 4)
                : _galat != null && d == null
                    ? ErrorState(pesan: _galat!, onCobaLagi: _muat)
                    : ListView(
                        padding: const EdgeInsets.all(TokenJarak.j4),
                        children: [
                          if (_pesanSukses != null) ...[
                            PesanPos(jenis: JenisPesan.berhasil, teks: _pesanSukses!),
                            const SizedBox(height: TokenJarak.j3),
                          ],
                          if (_galat != null) ...[
                            PesanPos(jenis: JenisPesan.bahaya, teks: _galat!),
                            const SizedBox(height: TokenJarak.j3),
                          ],
                          // Kartu PPN (PMK 131/2024)
                          Container(
                            padding: const EdgeInsets.all(TokenJarak.j4),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(TokenRadius.besar),
                              border: Border.all(color: AppColors.border),
                              boxShadow: AppShadows.card,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    const Expanded(
                                      child: SectionHeader(judul: 'PPN'),
                                    ),
                                    StatusBadge(
                                      label: statusPkp ? 'PKP' : 'Non-PKP',
                                      varian: statusPkp
                                          ? VarianStatus.success
                                          : VarianStatus.neutral,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  statusPkp
                                      ? 'NPWP: ${(d?['npwp'] ?? '-')} · ${d?['dasar_hukum_ppn'] ?? '-'}'
                                      : 'Apotek berstatus Non-PKP. PPN tidak dipungut pada transaksi pelanggan.',
                                  style: TokenTipografi.keterangan,
                                ),
                                const Divider(height: 18, color: AppColors.border),
                                _baris(
                                  'Omzet Kena PPN (tanpa PPN)',
                                  formatRupiah((ppn['omzet_kena_ppn'] as num?)?.toInt() ?? 0),
                                ),
                                _baris(
                                  'Total DPP Nilai Lain (${d?['dpp_pembilang'] ?? 1}/${d?['dpp_penyebut'] ?? 1})',
                                  formatRupiah((ppn['dpp_nilai_lain'] as num?)?.toInt() ?? 0),
                                ),
                                _baris(
                                  'PPN Keluaran (${ppn['jumlah_transaksi'] ?? 0} trx)',
                                  formatRupiah((ppn['ppn_keluaran'] as num?)?.toInt() ?? 0),
                                ),
                                _baris(
                                  'PPN Masukan (${ppn['jumlah_faktur_masukan'] ?? 0} faktur PBF)',
                                  '(${formatRupiah((ppn['ppn_masukan'] as num?)?.toInt() ?? 0)})',
                                  warna: AppColors.primary,
                                ),
                                const Divider(height: 14, color: AppColors.border),
                                if (((ppn['ppn_lebih_bayar'] as num?)?.toInt() ?? 0) > 0)
                                  _baris(
                                    'PPN Lebih Bayar (Kompensasi)',
                                    formatRupiah((ppn['ppn_lebih_bayar'] as num).toInt()),
                                    bold: true,
                                    warna: AppColors.primary,
                                  )
                                else
                                  _baris(
                                    'PPN Kurang Bayar (Disetor)',
                                    formatRupiah((ppn['ppn_kurang_bayar'] as num?)?.toInt() ?? 0),
                                    bold: true,
                                    warna: AppColors.danger,
                                  ),
                                if (statusPkp && ((ppn['ppn_keluaran'] as num?)?.toInt() ?? 0) > 0) ...[
                                  const SizedBox(height: TokenJarak.j3),
                                  if (ppn['sudah_dikompensasi'] == true)
                                    const PesanPos(
                                      jenis: JenisPesan.berhasil,
                                      teks: 'Jurnal kompensasi PPN periode ini sudah tercatat.',
                                    )
                                  else
                                    TombolPos(
                                      label: 'Catat Jurnal Kompensasi PPN',
                                      memuat: _memproses,
                                      onPressed: () => _postingJurnal(
                                        '/laporan-pajak/kompensasi',
                                        'Jurnal kompensasi PPN',
                                      ),
                                    ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: TokenJarak.j4),
                          // Kartu PPh Final UMKM 0,5% (PP 20/2026)
                          Container(
                            padding: const EdgeInsets.all(TokenJarak.j4),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(TokenRadius.besar),
                              border: Border.all(color: AppColors.border),
                              boxShadow: AppShadows.card,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: SectionHeader(
                                        judul:
                                            'PPh Final UMKM ${formatPersenRingkas((pph['tarif_persen'] as num?) ?? tarifPphAcuanBawaan)}',
                                      ),
                                    ),
                                    StatusBadge(
                                      label: pph['aktif'] == true ? 'Aktif' : 'Nonaktif',
                                      varian: pph['aktif'] == true
                                          ? VarianStatus.info
                                          : VarianStatus.neutral,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Dasar hukum: ${d?['dasar_hukum_pph'] ?? '-'} · Bentuk usaha: ${pph['bentuk_usaha'] == 'orang_pribadi' ? 'Orang Pribadi (bebas s.d. ${formatRupiah((pph['batas_bebas_tahunan'] as num?)?.toInt() ?? 0)}/thn)' : 'PT Perorangan / Badan'}',
                                  style: TokenTipografi.keterangan,
                                ),
                                if (pph['peringatan_batas_umkm'] == 'melewati_100') ...[
                                  const SizedBox(height: TokenJarak.j2),
                                  PesanPos(
                                    jenis: JenisPesan.bahaya,
                                    teks:
                                        'Omzet kumulatif tahun ini (${pph['persen_batas_umkm']}%) telah melewati batas UMKM ${formatRupiah((pph['batas_omzet_umkm'] as num?)?.toInt() ?? batasOmzetUmkmAcuanBawaan)}/tahun. Konsultasikan peralihan ke PKP & PPh umum dengan konsultan pajak.',
                                  ),
                                ] else if (pph['peringatan_batas_umkm'] == 'mendekati_80') ...[
                                  const SizedBox(height: TokenJarak.j2),
                                  PesanPos(
                                    jenis: JenisPesan.peringatan,
                                    teks:
                                        'Omzet kumulatif tahun ini sudah mencapai ${pph['persen_batas_umkm']}% dari batas UMKM ${formatRupiah((pph['batas_omzet_umkm'] as num?)?.toInt() ?? batasOmzetUmkmAcuanBawaan)}/tahun. Siapkan administrasi PKP.',
                                  ),
                                ],
                                const Divider(height: 18, color: AppColors.border),
                                _baris(
                                  'Omzet Bruto Bulan Ini',
                                  formatRupiah((pph['omzet_bulan_ini'] as num?)?.toInt() ?? 0),
                                ),
                                _baris(
                                  'Omzet Kumulatif Tahun Berjalan',
                                  formatRupiah(
                                      (pph['omzet_kumulatif_tahun_berjalan'] as num?)?.toInt() ?? 0),
                                ),
                                if (((pph['batas_bebas_tahunan'] as num?)?.toInt() ?? 0) > 0)
                                  _baris(
                                    'Batas Omzet Bebas Pajak OP',
                                    formatRupiah((pph['batas_bebas_tahunan'] as num).toInt()),
                                  ),
                                _baris(
                                  'Dasar Pengenaan PPh Final',
                                  formatRupiah((pph['dasar_pengenaan'] as num?)?.toInt() ?? 0),
                                ),
                                const Divider(height: 14, color: AppColors.border),
                                _baris(
                                  'PPh Final Terutang (${formatPersenRingkas((pph['tarif_persen'] as num?) ?? tarifPphAcuanBawaan)})',
                                  formatRupiah((pph['pph_terutang'] as num?)?.toInt() ?? 0),
                                  bold: true,
                                  warna: AppColors.danger,
                                ),
                                const SizedBox(height: TokenJarak.j3),
                                if (pph['sudah_dijurnal'] == true)
                                  const PesanPos(
                                    jenis: JenisPesan.berhasil,
                                    teks: 'Jurnal Beban & Utang PPh Final periode ini sudah tercatat.',
                                  )
                                else if (((pph['pph_terutang'] as num?)?.toInt() ?? 0) > 0)
                                  TombolPos(
                                    label: 'Catat Jurnal PPh Final',
                                    memuat: _memproses,
                                    onPressed: () => _postingJurnal(
                                      '/laporan-pajak/pph-final',
                                      'Jurnal PPh Final UMKM',
                                    ),
                                  )
                                else
                                  const PesanPos(
                                    jenis: JenisPesan.informasi,
                                    teks: 'Tidak ada PPh Final terutang pada masa pajak ini.',
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
          ),
        ],
      ),
    );
  }
}
