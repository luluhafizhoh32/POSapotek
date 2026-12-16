import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../app/komponen.dart';
import '../../../app/komponen_v2.dart';
import '../../../app/token.dart';
import '../../../inti/aturan_isian.dart';
import '../../../inti/format.dart';
import '../../../inti/galat.dart';
import '../../../inti/klien_api.dart';
import 'layar_aset_anggaran.dart';
import 'layar_laporan_pajak.dart';
import 'layar_pengeluaran_lain.dart';
import 'layar_utang_buku_besar.dart';

class LayarKeuangan extends ConsumerStatefulWidget {
  final String tabAwal;
  const LayarKeuangan({super.key, this.tabAwal = 'neraca-saldo'});

  @override
  ConsumerState<LayarKeuangan> createState() => _LayarKeuanganState();
}

class _LayarKeuanganState extends ConsumerState<LayarKeuangan> {
  late String _tab;
  final _periodeCtrl = TextEditingController(
    text:
        '${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}',
  );
  Map<String, dynamic>? _data;
  bool _memuat = false;
  String? _galat;

  @override
  void initState() {
    super.initState();
    _tab = widget.tabAwal;
    Future.microtask(_muat);
  }

  @override
  void dispose() {
    _periodeCtrl.dispose();
    super.dispose();
  }

  void _geserBulan(int delta) {
    final parts = _periodeCtrl.text.trim().split('-');
    final now = DateTime.now();
    final tahun =
        parts.length == 2 ? (int.tryParse(parts[0]) ?? now.year) : now.year;
    final bulan =
        parts.length == 2 ? (int.tryParse(parts[1]) ?? now.month) : now.month;
    final target = DateTime(tahun, bulan + delta, 1);
    _periodeCtrl.text =
        '${target.year}-${target.month.toString().padLeft(2, '0')}';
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
        () => k.dio.get(
          '/laporan-keuangan/$_tab',
          queryParameters: {'periode': _periodeCtrl.text.trim()},
        ),
      );
      if (mounted) {
        setState(() => _data = res.data['data'] as Map<String, dynamic>);
      }
    } on GalatApi catch (g) {
      if (mounted) setState(() => _galat = g.pesan);
    } catch (_) {
      if (mounted) setState(() => _galat = 'Gagal memuat laporan keuangan.');
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  Widget _buildSegmentedTabs() {
    const tabs = [
      ('neraca-saldo', 'Neraca Saldo', LucideIcons.scale),
      ('laba-rugi', 'Laba Rugi', LucideIcons.trendingUp),
      ('lanjutan', 'Lanjutan', LucideIcons.folderKanban),
    ];
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(TokenRadius.sedang),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: tabs.map((t) {
          final aktif = _tab == t.$1;
          return Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(TokenRadius.kecil),
              onTap: () {
                if (_tab == t.$1) return;
                setState(() {
                  _tab = t.$1;
                  if (t.$1 != 'lanjutan') _data = null;
                });
                if (t.$1 != 'lanjutan') _muat();
              },
              child: AnimatedContainer(
                duration: AppMotion.fast,
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: aktif ? AppColors.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(TokenRadius.kecil),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        t.$3,
                        size: 16,
                        color: aktif
                            ? AppColors.textOnPrimary
                            : AppColors.textSecondary,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        t.$2,
                        maxLines: 1,
                        style: TokenTipografi.tabel.copyWith(
                          fontWeight: FontWeight.w600,
                          color: aktif
                              ? AppColors.textOnPrimary
                              : AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildNeracaSaldo(Map<String, dynamic> data) {
    final baris = (data['baris'] as List? ?? const []);
    final totalDebit = (data['total_debit'] as num?)?.toInt() ?? 0;
    final totalKredit = (data['total_kredit'] as num?)?.toInt() ?? 0;
    final statusPeriode = (data['status_periode'] as String?) ?? 'terbuka';
    final seimbang = totalDebit == totalKredit;

    if (baris.isEmpty) {
      return const KeadaanKosong(
        ikon: LucideIcons.scale,
        judul: 'Belum ada jurnal',
        deskripsi:
            'Neraca saldo akan terisi setelah ada saldo awal atau transaksi.',
      );
    }

    final adaSaldoAwal = data['ada_saldo_awal'] == true;
    final hanyaSaldoAwal = data['hanya_saldo_awal'] == true;
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        TokenJarak.j4,
        TokenJarak.j2,
        TokenJarak.j4,
        TokenJarak.j6,
      ),
      children: [
        if (adaSaldoAwal || hanyaSaldoAwal) ...[
          Container(
            padding: const EdgeInsets.all(TokenJarak.j3),
            margin: const EdgeInsets.only(bottom: TokenJarak.j3),
            decoration: BoxDecoration(
              color: AppColors.infoBg,
              borderRadius: BorderRadius.circular(TokenRadius.sedang),
              border: Border.all(color: AppColors.info.withValues(alpha: 0.3)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(LucideIcons.info, size: 17, color: AppColors.info),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hanyaSaldoAwal
                            ? 'Neraca Saldo Awal (Belum Ada Transaksi)'
                            : 'Termasuk Saldo Awal',
                        style: TokenTipografi.tabel.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        hanyaSaldoAwal
                            ? 'Neraca saldo ini berisi saldo awal (nilai stok dan modal saat apotek mulai memakai PharmaPOS). Belum ada transaksi pada periode ini.'
                            : 'Nilai stok awal saat apotek mulai memakai PharmaPOS ikut terbawa kumulatif, bukan seluruhnya hasil penjualan.',
                        style: TokenTipografi.keterangan,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        Wrap(
          spacing: TokenJarak.j2,
          runSpacing: TokenJarak.j2,
          children: [
            StatusBadge(
              label: seimbang ? 'Seimbang' : 'Tidak Seimbang',
              varian: seimbang ? VarianStatus.success : VarianStatus.danger,
            ),
            StatusBadge(
              label: statusPeriode == 'ditutup'
                  ? 'Periode Ditutup'
                  : 'Periode Terbuka',
              varian: statusPeriode == 'ditutup'
                  ? VarianStatus.neutral
                  : VarianStatus.info,
            ),
          ],
        ),
        const SizedBox(height: TokenJarak.j3),
        Row(
          children: [
            Expanded(
              child: KpiCard(
                label: 'Total Debit',
                nilai: formatRupiah(totalDebit),
                hero: true,
              ),
            ),
            const SizedBox(width: TokenJarak.j3),
            Expanded(
              child: KpiCard(
                label: 'Total Kredit',
                nilai: formatRupiah(totalKredit),
              ),
            ),
          ],
        ),
        const SizedBox(height: TokenJarak.j4),
        const SectionHeader(judul: 'Rincian Saldo Akun'),
        const SizedBox(height: 2),
        Text(
          'Ketuk baris akun untuk membuka rincian Buku Besar',
          style: TokenTipografi.keterangan,
        ),
        const SizedBox(height: TokenJarak.j2),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(TokenRadius.besar),
            border: Border.all(color: AppColors.border),
            boxShadow: AppShadows.card,
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              Container(
                color: AppColors.surfaceAlt,
                padding: const EdgeInsets.symmetric(
                  horizontal: TokenJarak.j3,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 5,
                      child: Text(
                        'Akun',
                        style: TokenTipografi.keterangan
                            .copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Text(
                        'Debit',
                        textAlign: TextAlign.right,
                        style: TokenTipografi.keterangan
                            .copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Text(
                        'Kredit',
                        textAlign: TextAlign.right,
                        style: TokenTipografi.keterangan
                            .copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
              ...baris.map((raw) {
                final b = raw as Map<String, dynamic>;
                final kode = '${b['akun_kode'] ?? b['kode'] ?? ''}';
                final nama = '${b['akun_nama'] ?? b['nama'] ?? ''}';
                final adaSa = b['termasuk_saldo_awal'] == true;
                final d = (b['debit'] as num?)?.toInt() ?? 0;
                final k = (b['kredit'] as num?)?.toInt() ?? 0;
                return Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: kode.isEmpty
                        ? null
                        : () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => LayarBukuBesar(
                                  akunKodeAwal: kode,
                                  periodeAwal: _periodeCtrl.text.trim(),
                                ),
                              ),
                            ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: TokenJarak.j3,
                        vertical: 10,
                      ),
                      decoration: const BoxDecoration(
                        border: Border(
                          top: BorderSide(color: AppColors.border),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 5,
                            child: Text(
                              '$kode · $nama${adaSa ? ' [SA]' : ''}',
                              style: TokenTipografi.tabel,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Expanded(
                            flex: 3,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Text(
                                d > 0 ? formatRupiah(d) : '-',
                                style: TokenTipografi.angkaTabular(
                                    TokenTipografi.tabel),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            flex: 3,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Text(
                                k > 0 ? formatRupiah(k) : '-',
                                style: TokenTipografi.angkaTabular(
                                    TokenTipografi.tabel),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
              Container(
                color: AppColors.surfaceAlt,
                padding: const EdgeInsets.symmetric(
                  horizontal: TokenJarak.j3,
                  vertical: 11,
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 5,
                      child: Text(
                        'TOTAL',
                        style: TokenTipografi.tabel
                            .copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          formatRupiah(totalDebit),
                          style:
                              TokenTipografi.angkaTabular(TokenTipografi.tabel)
                                  .copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      flex: 3,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          formatRupiah(totalKredit),
                          style:
                              TokenTipografi.angkaTabular(TokenTipografi.tabel)
                                  .copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLabaRugi(Map<String, dynamic> data) {
    final pendapatanRaw = data['pendapatan'];
    final pendapatan = pendapatanRaw is List
        ? pendapatanRaw.cast<Map<String, dynamic>>()
        : const <Map<String, dynamic>>[];
    final bebanRaw = data['beban'];
    final bebanSemua = bebanRaw is List
        ? bebanRaw.cast<Map<String, dynamic>>()
        : const <Map<String, dynamic>>[];
    final bebanOpsRaw = data['beban_operasional'];
    final bebanOperasional = bebanOpsRaw is List
        ? bebanOpsRaw.cast<Map<String, dynamic>>()
        : bebanSemua.where((b) => b['akun_kode'] != '5110').toList();

    final totalPendapatan = (data['total_pendapatan'] as num?)?.toInt() ??
        (pendapatanRaw is num ? pendapatanRaw.toInt() : 0);
    final totalHpp = (data['total_hpp'] as num?)?.toInt() ??
        (data['hpp'] as num?)?.toInt() ??
        bebanSemua
            .where((b) => b['akun_kode'] == '5110')
            .fold<int>(0, (s, b) => s + ((b['jumlah'] as num?)?.toInt() ?? 0));
    final totalBebanOps = (data['total_beban_operasional'] as num?)?.toInt() ??
        (bebanOpsRaw is num ? bebanOpsRaw.toInt() : 0);

    if (totalPendapatan == 0 && totalHpp == 0 && totalBebanOps == 0) {
      return KeadaanKosong(
        ikon: LucideIcons.trendingUp,
        judul: 'Belum ada transaksi pada periode ${_periodeCtrl.text.trim()}',
        deskripsi:
            'Laporan laba rugi hanya menghitung transaksi penjualan dan beban operasional periode berjalan (tidak termasuk saldo awal).',
      );
    }
    final labaKotor =
        (data['laba_kotor'] as num?)?.toInt() ?? (totalPendapatan - totalHpp);
    final labaBersih = (data['laba_bersih'] as num?)?.toInt() ?? 0;
    final marginPersen = totalPendapatan > 0
        ? (labaBersih * 100 / totalPendapatan).toStringAsFixed(1)
        : null;

    Widget barisItem(
      String label,
      String nominal, {
      bool indent = false,
      bool bold = false,
      Color? warnaNominal,
      String? suffix,
    }) {
      final gayaLabel = TokenTipografi.keterangan.copyWith(
        color: AppColors.textPrimary,
        fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
      );
      final gayaNominal =
          TokenTipografi.angkaTabular(TokenTipografi.keterangan).copyWith(
        color: warnaNominal ?? AppColors.textPrimary,
        fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
      );
      return Padding(
        padding: EdgeInsets.only(
          left: indent ? TokenJarak.j3 : 0,
          top: 5,
          bottom: 5,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: Text(label, style: gayaLabel)),
            const SizedBox(width: TokenJarak.j2),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(nominal, style: gayaNominal),
                if (suffix != null)
                  Text(
                    suffix,
                    style: TokenTipografi.keterangan.copyWith(
                      fontSize: 10,
                      color: AppColors.textSecondary,
                    ),
                  ),
              ],
            ),
          ],
        ),
      );
    }

    Widget seksiJudul(String judul) => Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 2),
          child: Text(
            judul,
            style: TokenTipografi.keterangan.copyWith(
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
              color: AppColors.textSecondary,
            ),
          ),
        );

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        TokenJarak.j4,
        TokenJarak.j3,
        TokenJarak.j4,
        TokenJarak.j6,
      ),
      children: [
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
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Laporan Laba Rugi · ${_periodeCtrl.text.trim()}',
                      style: TokenTipografi.tabel.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  if (marginPersen != null)
                    StatusBadge(
                      label: 'Margin $marginPersen%',
                      varian: labaBersih >= 0
                          ? VarianStatus.success
                          : VarianStatus.danger,
                    ),
                ],
              ),
              const Divider(height: 18, color: AppColors.border),
              seksiJudul('PENDAPATAN'),
              if (pendapatan.isEmpty)
                barisItem('Tidak ada pendapatan', formatRupiah(0), indent: true)
              else
                ...pendapatan.map(
                  (r) => barisItem(
                    (r['akun_nama'] as String?) ?? '-',
                    formatRupiah((r['jumlah'] as num?)?.toInt() ?? 0),
                    indent: true,
                  ),
                ),
              const Divider(height: 10, color: AppColors.border),
              barisItem(
                'Total Pendapatan',
                formatRupiah(totalPendapatan),
                bold: true,
              ),
              const SizedBox(height: 6),
              barisItem(
                'HARGA POKOK PENJUALAN (HPP)',
                '(${formatRupiah(totalHpp)})',
                bold: true,
                warnaNominal: AppColors.danger,
              ),
              const Divider(height: 12, color: AppColors.border),
              barisItem(
                'LABA KOTOR',
                formatRupiah(labaKotor),
                bold: true,
                warnaNominal: AppColors.primary,
              ),
              const SizedBox(height: 6),
              seksiJudul('BEBAN OPERASIONAL'),
              if (bebanOperasional.isEmpty)
                barisItem('Tidak ada beban operasional', '(Rp0)', indent: true)
              else
                ...bebanOperasional.map(
                  (r) => barisItem(
                    (r['akun_nama'] as String?) ?? '-',
                    '(${formatRupiah((r['jumlah'] as num?)?.toInt() ?? 0)})',
                    indent: true,
                    warnaNominal: AppColors.danger,
                  ),
                ),
              const Divider(height: 10, color: AppColors.border),
              barisItem(
                'Total Beban',
                '(${formatRupiah(totalBebanOps)})',
                bold: true,
                warnaNominal: AppColors.danger,
              ),
              const Divider(
                  height: 16, thickness: 1.5, color: AppColors.borderStrong),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: TokenJarak.j3,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: labaBersih >= 0
                      ? AppColors.primaryTint
                      : AppColors.dangerBg,
                  borderRadius: BorderRadius.circular(TokenRadius.sedang),
                ),
                child: barisItem(
                  'LABA BERSIH',
                  formatRupiah(labaBersih),
                  bold: true,
                  warnaNominal:
                      labaBersih >= 0 ? AppColors.primary : AppColors.danger,
                  suffix: marginPersen != null ? 'Margin $marginPersen%' : null,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Keuangan'),
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.border),
        ),
      ),
      body: Column(
        children: [
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.fromLTRB(
              TokenJarak.j4,
              TokenJarak.j3,
              TokenJarak.j4,
              TokenJarak.j3,
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Bulan sebelumnya',
                      onPressed: () => _geserBulan(-1),
                      icon: const Icon(LucideIcons.chevronLeft, size: 18),
                    ),
                    Expanded(
                      child: PilihBulan(
                        label: '',
                        padat: true,
                        nilai: DateTime.tryParse('${_periodeCtrl.text}-01') ??
                            DateTime.now(),
                        onPilih: (dt) {
                          _periodeCtrl.text = formatIsoBulan(dt);
                          _muat();
                        },
                      ),
                    ),
                    IconButton(
                      tooltip: 'Bulan berikutnya',
                      onPressed: () => _geserBulan(1),
                      icon: const Icon(LucideIcons.chevronRight, size: 18),
                    ),
                  ],
                ),
                const SizedBox(height: TokenJarak.j3),
                _buildSegmentedTabs(),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.border),
          Expanded(
            child: _tab == 'lanjutan'
                ? _buildAkuntansiLanjutan(context)
                : _memuat
                    ? const SkeletonLoader(jumlahBaris: 5, tinggiKartu: 72)
                    : _galat != null
                        ? ErrorState(pesan: _galat!, onCobaLagi: _muat)
                        : _data == null
                            ? const SkeletonLoader(
                                jumlahBaris: 4, tinggiKartu: 72)
                            : _tab == 'neraca-saldo'
                                ? _buildNeracaSaldo(_data!)
                                : _buildLabaRugi(_data!),
          ),
        ],
      ),
    );
  }

  Widget _buildAkuntansiLanjutan(BuildContext context) {
    final menu = [
      (
        'Laporan Pajak Bulanan',
        'Rekap PPN Keluaran/Masukan (PMK 131/2024) & PPh Final UMKM 0,5%',
        LucideIcons.percent,
        () => const LayarLaporanPajak(),
      ),
      (
        'Catat Pengeluaran / Pembelian Lain',
        'Catat pembelian non-obat (plastik, ATK, listrik, sewa) dengan jurnal otomatis',
        LucideIcons.wallet,
        () => const LayarPengeluaranLain(),
      ),
      (
        'Utang Usaha (PBF)',
        'Pantau tagihan faktur pembelian dan catat pelunasan ke PBF',
        LucideIcons.receipt,
        () => const LayarUtangPemasok(),
      ),
      (
        'Buku Besar',
        'Rincian mutasi debit & kredit per kode akun akuntansi',
        LucideIcons.bookMarked,
        () => const LayarBukuBesar(),
      ),
      (
        'Aset Tetap & Anggaran',
        'Kelola aset apotek, penyusutan, dan pagu anggaran bulanan',
        LucideIcons.building2,
        () => const LayarAsetAnggaran(),
      ),
      (
        'Saldo Awal',
        'Tetapkan saldo pembukaan kas, bank, peralatan, dan utang',
        LucideIcons.landmark,
        () => const LayarSaldoAwal(),
      ),
      (
        'Jurnal Manual',
        'Catat beban operasional, prive, atau jurnal penyesuaian',
        LucideIcons.bookOpen,
        () => const LayarJurnalManual(),
      ),
      (
        'Tutup Periode',
        'Kunci buku bulanan setelah seluruh transaksi selesai diperiksa',
        LucideIcons.lock,
        () => const LayarTutupPeriode(),
      ),
    ];

    return PageContainer(
      maxWidth: 820,
      child: ListView.separated(
        itemCount: menu.length,
        separatorBuilder: (_, __) => const SizedBox(height: TokenJarak.j2),
        itemBuilder: (ctx, i) {
          final m = menu[i];
          return KartuDaftar(
            ikon: m.$3,
            judul: m.$1,
            subjudul: m.$2,
            onTap: () => Navigator.of(ctx)
                .push(MaterialPageRoute(builder: (_) => m.$4())),
          );
        },
      ),
    );
  }
}

class LayarSaldoAwal extends ConsumerStatefulWidget {
  const LayarSaldoAwal({super.key});

  @override
  ConsumerState<LayarSaldoAwal> createState() => _LayarSaldoAwalState();
}

class _LayarSaldoAwalState extends ConsumerState<LayarSaldoAwal> {
  final _tglCtrl = TextEditingController(
      text: DateTime.now().toIso8601String().substring(0, 10));
  final _kasCtrl = TextEditingController(text: '0');
  final _bankCtrl = TextEditingController(text: '0');
  final _peralatanCtrl = TextEditingController(text: '0');
  final _utangCtrl = TextEditingController(text: '0');
  String? _pesan;
  bool _memuat = false;

  int get _modalTerhitung =>
      parseRupiahInput(_kasCtrl.text) +
      parseRupiahInput(_bankCtrl.text) +
      parseRupiahInput(_peralatanCtrl.text) -
      parseRupiahInput(_utangCtrl.text);

  Future<void> _simpan() async {
    setState(() {
      _memuat = true;
      _pesan = null;
    });
    try {
      final k = ref.read(klienApiProvider);
      await k.kirim(() => k.dio.post('/saldo-awal', data: {
            'tanggal': _tglCtrl.text.trim(),
            'akun': [
              {'kode': '1110', 'saldo': parseRupiahInput(_kasCtrl.text)},
              {'kode': '1120', 'saldo': parseRupiahInput(_bankCtrl.text)},
              {'kode': '1210', 'saldo': parseRupiahInput(_peralatanCtrl.text)},
              {'kode': '2110', 'saldo': parseRupiahInput(_utangCtrl.text)},
            ],
            'stok': [],
          }));
      if (mounted) setState(() => _pesan = 'Saldo awal berhasil disimpan.');
    } on GalatApi catch (g) {
      if (mounted) setState(() => _pesan = g.pesan);
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Saldo Awal')),
      body: ListView(
        padding: const EdgeInsets.all(TokenJarak.j4),
        children: [
          if (_pesan != null) ...[
            PesanPos(jenis: JenisPesan.informasi, teks: _pesan!),
            const SizedBox(height: TokenJarak.j3),
          ],
          PilihTanggal(
            label: 'Tanggal',
            nilai: DateTime.tryParse(_tglCtrl.text) ?? DateTime.now(),
            onPilih: (dt) =>
                setState(() => _tglCtrl.text = formatIsoTanggal(dt)),
          ),
          const SizedBox(height: TokenJarak.j3),
          IsianRupiahPos(
              controller: _kasCtrl,
              label: '1110 Kas',
              onChangedNominal: (_) => setState(() {})),
          const SizedBox(height: TokenJarak.j3),
          IsianRupiahPos(
              controller: _bankCtrl,
              label: '1120 Bank & QRIS',
              onChangedNominal: (_) => setState(() {})),
          const SizedBox(height: TokenJarak.j3),
          IsianRupiahPos(
              controller: _peralatanCtrl,
              label: '1210 Peralatan',
              onChangedNominal: (_) => setState(() {})),
          const SizedBox(height: TokenJarak.j3),
          IsianRupiahPos(
              controller: _utangCtrl,
              label: '2110 Utang Usaha',
              onChangedNominal: (_) => setState(() {})),
          const SizedBox(height: TokenJarak.j4),
          Text(
            'Modal Terhitung: ${formatRupiah(_modalTerhitung)}',
            style: TokenTipografi.angkaTabular(TokenTipografi.seksi),
          ),
          const SizedBox(height: TokenJarak.j6),
          TombolPos(
              label: 'Simpan Saldo Awal', memuat: _memuat, onPressed: _simpan),
        ],
      ),
    );
  }
}

class LayarJurnalManual extends ConsumerStatefulWidget {
  const LayarJurnalManual({super.key});

  @override
  ConsumerState<LayarJurnalManual> createState() => _LayarJurnalManualState();
}

class _LayarJurnalManualState extends ConsumerState<LayarJurnalManual> {
  String _jenis = 'beban';
  final _tglCtrl = TextEditingController(
      text: DateTime.now().toIso8601String().substring(0, 10));
  final _ketCtrl = TextEditingController();
  final _nominalCtrl = TextEditingController();
  String _debitKode = '5210';
  String _kreditKode = '1110';
  String? _pesan;

  static const _opsiAkun = {
    'bayar_utang': (d: ['2110', '2120'], k: ['1110', '1120']),
    'beban': (d: ['5210', '5220'], k: ['1110', '1120', '2120']),
    'prive': (d: ['3120'], k: ['1110', '1120']),
    'peralatan': (d: ['1210'], k: ['1110', '1120', '2110']),
    'penyesuaian': (
      d: ['5130', '5210', '5220', '5240'],
      k: ['1141', '1211', '2120']
    ),
  };

  Future<void> _simpan() async {
    final nominal = parseRupiahInput(_nominalCtrl.text);
    try {
      final k = ref.read(klienApiProvider);
      await k.kirim(() => k.dio.post('/jurnal-manual', data: {
            'tanggal': _tglCtrl.text.trim(),
            'jenis': _jenis,
            'keterangan': _ketCtrl.text.trim(),
            'baris': [
              {'akun_kode': _debitKode, 'debit': nominal, 'kredit': 0},
              {'akun_kode': _kreditKode, 'debit': 0, 'kredit': nominal},
            ],
          }));
      if (mounted) setState(() => _pesan = 'Jurnal berhasil disimpan.');
    } on GalatApi catch (g) {
      if (mounted) setState(() => _pesan = g.pesan);
    }
  }

  @override
  Widget build(BuildContext context) {
    final aturan = _opsiAkun[_jenis]!;

    return Scaffold(
      appBar: AppBar(title: const Text('Jurnal Manual')),
      body: ListView(
        padding: const EdgeInsets.all(TokenJarak.j4),
        children: [
          if (_pesan != null) ...[
            PesanPos(jenis: JenisPesan.informasi, teks: _pesan!),
            const SizedBox(height: TokenJarak.j3),
          ],
          DropdownButtonFormField<String>(
            initialValue: _jenis,
            decoration: const InputDecoration(labelText: 'Jenis Jurnal'),
            items: const [
              DropdownMenuItem(
                  value: 'bayar_utang', child: Text('Bayar Utang')),
              DropdownMenuItem(value: 'beban', child: Text('Beban')),
              DropdownMenuItem(value: 'prive', child: Text('Prive')),
              DropdownMenuItem(value: 'peralatan', child: Text('Peralatan')),
              DropdownMenuItem(
                  value: 'penyesuaian', child: Text('Penyesuaian')),
            ],
            onChanged: (v) {
              if (v != null) {
                setState(() {
                  _jenis = v;
                  _debitKode = _opsiAkun[v]!.d.first;
                  _kreditKode = _opsiAkun[v]!.k.first;
                });
              }
            },
          ),
          const SizedBox(height: TokenJarak.j3),
          PilihTanggal(
            label: 'Tanggal',
            nilai: DateTime.tryParse(_tglCtrl.text) ?? DateTime.now(),
            onPilih: (dt) =>
                setState(() => _tglCtrl.text = formatIsoTanggal(dt)),
          ),
          const SizedBox(height: TokenJarak.j3),
          DropdownButtonFormField<String>(
            initialValue: _debitKode,
            decoration: const InputDecoration(labelText: 'Akun Debit'),
            items: aturan.d
                .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                .toList(),
            onChanged: (v) => setState(() => _debitKode = v!),
          ),
          const SizedBox(height: TokenJarak.j3),
          DropdownButtonFormField<String>(
            initialValue: _kreditKode,
            decoration: const InputDecoration(labelText: 'Akun Kredit'),
            items: aturan.k
                .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                .toList(),
            onChanged: (v) => setState(() => _kreditKode = v!),
          ),
          const SizedBox(height: TokenJarak.j3),
          IsianRupiahPos(
            controller: _nominalCtrl,
            label: 'Nominal (Rp1–Rp999.999.999)',
            onChangedNominal: (_) => setState(() {}),
          ),
          const SizedBox(height: TokenJarak.j3),
          IsianCatatan(
            controller: _ketCtrl,
            label: 'Keterangan Jurnal',
            placeholder: 'Tuliskan keterangan transaksi jurnal...',
            wajibIsi: true,
            minLength: 3,
            maxLength: 250,
            maksBaris: 2,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: TokenJarak.j6),
          TombolPos(
            label: 'Simpan Jurnal',
            onPressed: (parseRupiahInput(_nominalCtrl.text) > 0 &&
                    rapikanTeks(_ketCtrl.text).length >= 3)
                ? _simpan
                : null,
          ),
        ],
      ),
    );
  }
}

class LayarTutupPeriode extends ConsumerStatefulWidget {
  const LayarTutupPeriode({super.key});

  @override
  ConsumerState<LayarTutupPeriode> createState() => _LayarTutupPeriodeState();
}

class _LayarTutupPeriodeState extends ConsumerState<LayarTutupPeriode> {
  List<Map<String, dynamic>> _daftar = [];
  String? _pesanGalat;
  String? _memprosesPeriode;

  @override
  void initState() {
    super.initState();
    Future.microtask(_muat);
  }

  Future<void> _muat() async {
    if (mounted) setState(() => _pesanGalat = null);
    try {
      final k = ref.read(klienApiProvider);
      final res = await k.kirim(() => k.dio.get('/periode'));
      if (mounted) {
        setState(() =>
            _daftar = (res.data['data'] as List).cast<Map<String, dynamic>>());
      }
    } catch (e, st) {
      debugPrint('Gagal memuat daftar tutup periode: $e\n$st');
      if (mounted) {
        setState(() {
          _pesanGalat = e is GalatApi
              ? e.pesan
              : 'Gagal memuat daftar periode. Coba lagi.';
        });
      }
    }
  }

  static String _labelPeriode(String ym) {
    const namaBulan = [
      '',
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember',
    ];
    final parts = ym.split('-');
    if (parts.length == 2) {
      final bln = int.tryParse(parts[1]) ?? 0;
      if (bln >= 1 && bln <= 12) return '${namaBulan[bln]} ${parts[0]}';
    }
    return ym;
  }

  Widget _barisChecklist({
    required bool selesai,
    required String label,
    String? labelTautan,
    VoidCallback? onTautan,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Icon(
            selesai ? LucideIcons.checkCircle2 : LucideIcons.alertTriangle,
            size: 16,
            color: selesai ? AppColors.success : AppColors.warning,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: TokenTipografi.keterangan.copyWith(
                color: selesai ? AppColors.textPrimary : AppColors.warning,
              ),
            ),
          ),
          if (!selesai && labelTautan != null && onTautan != null)
            TextButton(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: onTautan,
              child: Text(labelTautan, style: const TextStyle(fontSize: 12)),
            ),
        ],
      ),
    );
  }

  Future<void> _tutupPeriode(Map<String, dynamic> p) async {
    final periode = p['periode'] as String;
    final labelBln = _labelPeriode(periode);
    final ck = (p['checklist'] as Map?)?.cast<String, dynamic>() ?? const {};
    final opnameOk = ck['opname_selesai'] == true;
    final pgjMenunggu = ((ck['pengajuan_menunggu'] ?? 0) as num).toInt();
    final pajakOk = ck['jurnal_pajak_ada'] == true;
    final susutOk = ck['penyusutan_ada'] == true;
    final adaPeringatan =
        !opnameOk || pgjMenunggu > 0 || !pajakOk || !susutOk;

    final yakin = await tampilkanDialogPos<bool>(
      context: context,
      judul: 'Tutup Periode $labelBln?',
      isi: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Setelah ditutup, transaksi dan jurnal pada periode ini tidak bisa diubah.',
          ),
          if (adaPeringatan) ...[
            const SizedBox(height: 10),
            const PesanPos(
              jenis: JenisPesan.peringatan,
              teks:
                  'Masih ada item daftar periksa bertanda ⚠. Anda tetap boleh melanjutkan jika sudah yakin.',
            ),
          ],
        ],
      ),
      tombol: [
        TombolPos(
          label: 'Batal',
          jenis: JenisTombol.sekunder,
          penuh: false,
          onPressed: () => Navigator.pop(context, false),
        ),
        TombolPos(
          label: 'Tutup Periode',
          penuh: false,
          onPressed: () => Navigator.pop(context, true),
        ),
      ],
    );
    if (yakin != true || !mounted) return;
    setState(() => _memprosesPeriode = periode);
    try {
      final k = ref.read(klienApiProvider);
      await k.kirim(() => k.dio.post('/periode/$periode/tutup'));
      if (!mounted) return;
      tampilkanBerhasil(context, 'Periode $labelBln berhasil ditutup.');
      await _muat();
    } on GalatApi catch (g) {
      if (mounted) {
        setState(() => _pesanGalat = g.pesan);
        tampilkanGagal(context, g.pesan);
      }
    } catch (e) {
      if (mounted) tampilkanGagal(context, 'Gagal menutup periode: $e');
    } finally {
      if (mounted) setState(() => _memprosesPeriode = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final bulanBerjalan =
        '${now.year}-${now.month.toString().padLeft(2, '0')}';

    return Scaffold(
      appBar: AppBar(title: const Text('Tutup Periode')),
      body: RefreshIndicator(
        onRefresh: _muat,
        child: ListView(
          padding: const EdgeInsets.all(TokenJarak.j4),
          children: [
            const PesanPos(
              jenis: JenisPesan.informasi,
              teks:
                  'Tutup periode = mengunci pembukuan satu bulan setelah semua transaksi bulan itu selesai dicatat. Setelah ditutup, transaksi bulan itu tidak bisa diubah. Dilakukan sebulan sekali oleh Pemilik, biasanya tanggal 1–10 bulan berikutnya.',
            ),
            const SizedBox(height: TokenJarak.j3),
            if (_pesanGalat != null) ...[
              PesanPos(jenis: JenisPesan.bahaya, teks: _pesanGalat!),
              const SizedBox(height: TokenJarak.j3),
            ],
            ..._daftar.map((p) {
              final periode = p['periode'] as String;
              final status = p['status'] as String;
              final labelBln = _labelPeriode(periode);
              final adalahBulanIni = p['adalah_bulan_berjalan'] == true ||
                  periode.compareTo(bulanBerjalan) >= 0;
              final ck =
                  (p['checklist'] as Map?)?.cast<String, dynamic>() ?? const {};
              final opnameOk = ck['opname_selesai'] == true;
              final pgjMenunggu =
                  ((ck['pengajuan_menunggu'] ?? 0) as num).toInt();
              final pajakOk = ck['jurnal_pajak_ada'] == true;
              final susutOk = ck['penyusutan_ada'] == true;
              final sedangProses = _memprosesPeriode == periode;

              return Container(
                margin: const EdgeInsets.only(bottom: TokenJarak.j3),
                padding: const EdgeInsets.all(TokenJarak.j4),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(TokenRadius.sedang),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(labelBln, style: TokenTipografi.seksi),
                              Text('Periode $periode',
                                  style: TokenTipografi.keterangan),
                            ],
                          ),
                        ),
                        LencanaStatusPos(status: status),
                      ],
                    ),
                    if (status == 'terbuka' && adalahBulanIni) ...[
                      const SizedBox(height: TokenJarak.j2),
                      const Text(
                        'Bulan yang sedang berjalan belum bisa ditutup. Tunggu sampai bulan ini berakhir.',
                        style: TokenTipografi.keterangan,
                      ),
                    ],
                    if (status == 'terbuka' && !adalahBulanIni) ...[
                      const SizedBox(height: TokenJarak.j3),
                      Text('Daftar Periksa Sebelum Tutup Periode:',
                          style: TokenTipografi.tabel
                              .copyWith(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      _barisChecklist(
                        selesai: opnameOk,
                        label: opnameOk
                            ? 'Stok opname bulan ini sudah dilakukan'
                            : 'Stok opname bulan ini belum dilakukan',
                      ),
                      _barisChecklist(
                        selesai: pgjMenunggu == 0,
                        label: pgjMenunggu == 0
                            ? 'Tidak ada pengajuan stok menunggu'
                            : 'Masih ada $pgjMenunggu pengajuan stok menunggu',
                      ),
                      _barisChecklist(
                        selesai: pajakOk,
                        label: pajakOk
                            ? 'Jurnal pajak bulan ini sudah dicatat'
                            : 'Jurnal pajak (PPN/PPh Final) belum dicatat',
                        labelTautan: 'Buka Pajak',
                        onTautan: () => Navigator.of(context).push(
                          MaterialPageRoute(
                              builder: (_) => const LayarLaporanPajak()),
                        ),
                      ),
                      _barisChecklist(
                        selesai: susutOk,
                        label: susutOk
                            ? 'Penyusutan aset sudah dicatat'
                            : 'Penyusutan aset belum dicatat',
                        labelTautan: 'Buka Aset',
                        onTautan: () => Navigator.of(context).push(
                          MaterialPageRoute(
                              builder: (_) => const LayarAsetAnggaran()),
                        ),
                      ),
                      const SizedBox(height: TokenJarak.j2),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TombolPos(
                          label: 'Tutup Periode',
                          ikon: LucideIcons.lock,
                          penuh: false,
                          memuat: sedangProses,
                          onPressed:
                              sedangProses ? null : () => _tutupPeriode(p),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
