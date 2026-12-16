import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../app/komponen.dart';
import '../../../app/komponen_v2.dart';
import '../../../app/token.dart';
import '../../../inti/format.dart';
import '../../../inti/galat.dart';
import '../../../inti/klien_api.dart';

class LayarUtangPemasok extends ConsumerStatefulWidget {
  const LayarUtangPemasok({super.key});

  @override
  ConsumerState<LayarUtangPemasok> createState() => _LayarUtangPemasokState();
}

class _LayarUtangPemasokState extends ConsumerState<LayarUtangPemasok> {
  Map<String, dynamic>? _data;
  bool _memuat = true;
  String? _filterStatus;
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
      final res = await k.kirim(() => k.dio.get('/utang-pemasok'));
      if (mounted) {
        setState(() => _data = res.data['data'] as Map<String, dynamic>);
      }
    } catch (_) {
      if (mounted) setState(() => _galat = 'Gagal memuat data utang usaha.');
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  bool _membayar = false;

  Future<void> _bayarDialog(Map<String, dynamic> u) async {
    final sisaAwal = ((u['sisa'] ?? 0) as num).toInt();
    final jmlCtrl = TextEditingController(text: formatRibuan(sisaAwal));
    final refCtrl = TextEditingController();
    String akunBayar = '1120';
    final ok = await tampilkanDialogPos<bool>(
      context: context,
      judul: 'Bayar Faktur ${u['nomor_faktur']}',
      isi: StatefulBuilder(
        builder: (ctx, setD) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Sisa utang saat ini: ${formatRupiah(sisaAwal)}',
              style: TokenTipografi.keterangan,
            ),
            const SizedBox(height: TokenJarak.j2),
            IsianRupiahPos(controller: jmlCtrl, label: 'Jumlah Bayar'),
            const SizedBox(height: TokenJarak.j2),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Transfer / Bank'),
                  selected: akunBayar == '1120',
                  onSelected: (_) => setD(() => akunBayar = '1120'),
                ),
                ChoiceChip(
                  label: const Text('Kas Tunai'),
                  selected: akunBayar == '1110',
                  onSelected: (_) => setD(() => akunBayar = '1110'),
                ),
              ],
            ),
            const SizedBox(height: TokenJarak.j2),
            IsianTeksPos(
                controller: refCtrl, label: 'Referensi Transfer (Opsional)'),
          ],
        ),
      ),
      tombol: [
        TombolPos(
          label: 'Batal',
          jenis: JenisTombol.sekunder,
          penuh: false,
          onPressed: () => Navigator.pop(context, false),
        ),
        TombolPos(
          label: 'Bayar',
          penuh: false,
          onPressed: () => Navigator.pop(context, true),
        ),
      ],
    );
    final jumlah = parseRupiahInput(jmlCtrl.text);
    final refText = refCtrl.text.trim();
    Future<void>.delayed(const Duration(milliseconds: 300), () {
      jmlCtrl.dispose();
      refCtrl.dispose();
    });
    if (ok != true || !mounted) return;
    if (jumlah <= 0) {
      tampilkanGagal(context, 'Jumlah pembayaran harus lebih dari Rp0.');
      return;
    }
    if (jumlah > sisaAwal) {
      tampilkanGagal(
        context,
        'Jumlah bayar tidak boleh melebihi sisa utang (${formatRupiah(sisaAwal)}).',
      );
      return;
    }
    setState(() => _membayar = true);
    try {
      final k = ref.read(klienApiProvider);
      final res = await k.kirim(
        () => k.dio.post('/utang-pemasok/${u['id']}/bayar', data: {
          'jumlah': jumlah,
          'akun_bayar_kode': akunBayar,
          if (refText.isNotEmpty) 'referensi': refText,
        }),
      );
      final sisaBaru = ((res.data['data']?['sisa']) as num?)?.toInt() ??
          (sisaAwal - jumlah).clamp(0, sisaAwal);
      if (!mounted) return;
      tampilkanBerhasil(
        context,
        'Pembayaran ${formatRupiah(jumlah)} untuk faktur ${u['nomor_faktur']} berhasil dicatat. Sisa utang ${formatRupiah(sisaBaru)}.',
      );
      await _muat();
    } on GalatApi catch (g) {
      if (mounted) tampilkanGagal(context, g.pesan);
    } catch (e) {
      if (mounted) tampilkanGagal(context, 'Gagal mencatat pembayaran: $e');
    } finally {
      if (mounted) setState(() => _membayar = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final daftar =
        (_data?['daftar'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final totalSisa = ((_data?['total_sisa_utang'] ?? 0) as num).toInt();

    return Scaffold(
      appBar: AppBar(title: const Text('Utang Usaha (PBF)')),
      body: _memuat
          ? const SkeletonLoader()
          : _galat != null
              ? ErrorState(pesan: _galat!, onCobaLagi: _muat)
              : ListView(
                  padding: const EdgeInsets.all(TokenJarak.j4),
                  children: [
                    KpiCard(
                      label: 'Total Sisa Utang Usaha (Akun 2110)',
                      nilai: formatRupiah(totalSisa),
                      catatan: '${daftar.length} faktur tercatat',
                    ),
                    const SizedBox(height: TokenJarak.j3),
                    BarisKartuFilter(
                      nilaiAktif: _filterStatus,
                      totalSemua: daftar.length,
                      onPilih: (v) => setState(() => _filterStatus = v),
                      item: [
                        ItemKartuFilter(
                          nilai: 'belum_lunas',
                          label: 'Belum Lunas',
                          jumlah: daftar
                              .where((u) => '${u['status']}' != 'lunas')
                              .length,
                          warna: AppColors.warning,
                          latar: AppColors.warningBg,
                        ),
                        ItemKartuFilter(
                          nilai: 'lunas',
                          label: 'Lunas',
                          jumlah: daftar
                              .where((u) => '${u['status']}' == 'lunas')
                              .length,
                          warna: AppColors.success,
                          latar: AppColors.successBg,
                        ),
                      ],
                    ),
                    const SizedBox(height: TokenJarak.j3),
                    if (daftar.isEmpty)
                      const EmptyState(
                        ikon: LucideIcons.receipt,
                        judul: 'Tidak ada utang usaha',
                        keterangan:
                            'Faktur pembelian tempo dari PBF akan muncul di sini.',
                      )
                    else
                      ...daftar.where((u) {
                        if (_filterStatus == null) return true;
                        final lunas = '${u['status']}' == 'lunas';
                        return _filterStatus == 'lunas' ? lunas : !lunas;
                      }).map((u) {
                        final status = '${u['status'] ?? 'belum_lunas'}';
                        final sisa = ((u['sisa'] ?? 0) as num).toInt();
                        final jtStr = u['jatuh_tempo']?.toString();
                        final jtDt =
                            jtStr != null ? DateTime.tryParse(jtStr) : null;
                        final now = DateTime.now();
                        final hariIni = DateTime(now.year, now.month, now.day);
                        final selisihHari = jtDt != null
                            ? DateTime(jtDt.year, jtDt.month, jtDt.day)
                                .difference(hariIni)
                                .inDays
                            : null;
                        final lewatJt =
                            status != 'lunas' && selisihHari != null && selisihHari < 0;
                        final dekatJt = status != 'lunas' &&
                            selisihHari != null &&
                            selisihHari >= 0 &&
                            selisihHari <= 7;
                        return Container(
                          margin: const EdgeInsets.only(bottom: TokenJarak.j3),
                          padding: const EdgeInsets.all(TokenJarak.j4),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius:
                                BorderRadius.circular(TokenRadius.besar),
                            border: Border.all(
                              color: lewatJt
                                  ? AppColors.danger.withValues(alpha: 0.5)
                                  : AppColors.border,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text('${u['nomor_faktur']}',
                                        style: TokenTipografi.subjudul),
                                  ),
                                  StatusBadge(
                                    label: status == 'lunas'
                                        ? 'Lunas'
                                        : status == 'sebagian'
                                            ? 'Sebagian'
                                            : 'Belum Lunas',
                                    varian: status == 'lunas'
                                        ? VarianStatus.success
                                        : status == 'sebagian'
                                            ? VarianStatus.warning
                                            : VarianStatus.danger,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${u['pemasok_nama'] ?? '-'} · Jatuh tempo ${jtStr != null && jtStr.isNotEmpty ? formatTanggal(jtStr) : '-'}',
                                style: TokenTipografi.keterangan,
                              ),
                              if (lewatJt || dekatJt) ...[
                                const SizedBox(height: 6),
                                StatusBadge(
                                  label: lewatJt
                                      ? 'Lewat jatuh tempo (${selisihHari.abs()} hari)'
                                      : 'Jatuh tempo ≤ 7 hari ($selisihHari hari lagi)',
                                  varian: lewatJt
                                      ? VarianStatus.danger
                                      : VarianStatus.warning,
                                ),
                              ],
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Sisa: ${formatRupiah(sisa)}',
                                    style: TokenTipografi.angkaTabular(
                                            TokenTipografi.subjudul)
                                        .copyWith(color: AppColors.primary),
                                  ),
                                  if (status != 'lunas')
                                    TombolPos(
                                      label: 'Bayar',
                                      penuh: false,
                                      memuat: _membayar,
                                      onPressed: _membayar
                                          ? null
                                          : () => _bayarDialog(u),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        );
                      }),
                  ],
                ),
    );
  }
}

class LayarBukuBesar extends ConsumerStatefulWidget {
  final String? akunKodeAwal;
  final String? periodeAwal;
  const LayarBukuBesar({super.key, this.akunKodeAwal, this.periodeAwal});

  @override
  ConsumerState<LayarBukuBesar> createState() => _LayarBukuBesarState();
}

class _LayarBukuBesarState extends ConsumerState<LayarBukuBesar> {
  late String _akunKode;
  Map<String, dynamic>? _data;
  bool _memuat = true;

  static const _opsiAkun = [
    ('1110', '1110 · Kas'),
    ('1120', '1120 · Bank & QRIS'),
    ('1140', '1140 · Persediaan Obat'),
    ('2110', '2110 · Utang Usaha'),
    ('3110', '3110 · Modal Pemilik'),
    ('4110', '4110 · Penjualan'),
    ('5110', '5110 · Harga Pokok Penjualan'),
    ('5210', '5210 · Beban Gaji'),
    ('5220', '5220 · Beban Sewa'),
    ('5230', '5230 · Beban Listrik & Air'),
    ('5290', '5290 · Beban Operasional Lainnya'),
  ];

  @override
  void initState() {
    super.initState();
    _akunKode = widget.akunKodeAwal ?? '1110';
    Future.microtask(_muat);
  }

  Future<void> _muat() async {
    setState(() => _memuat = true);
    try {
      final k = ref.read(klienApiProvider);
      final res = await k.kirim(
        () => k.dio.get(
          '/laporan-keuangan/buku-besar-akun',
          queryParameters: {
            'akun_kode': _akunKode,
            if (widget.periodeAwal != null && widget.periodeAwal!.isNotEmpty)
              'periode': widget.periodeAwal,
          },
        ),
      );
      if (mounted) {
        setState(() => _data = res.data['data'] as Map<String, dynamic>);
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final baris =
        (_data?['baris'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final opsiTampil = [
      ..._opsiAkun,
      if (!_opsiAkun.any((a) => a.$1 == _akunKode))
        (_akunKode, '$_akunKode · ${_data?['akun_nama'] ?? 'Akun'}'),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.periodeAwal != null
            ? 'Buku Besar (${widget.periodeAwal})'
            : 'Buku Besar'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(TokenJarak.j4),
            child: DropdownButtonFormField<String>(
              initialValue: _akunKode,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Pilih Akun'),
              items: opsiTampil
                  .map((a) => DropdownMenuItem(value: a.$1, child: Text(a.$2)))
                  .toList(),
              onChanged: (v) {
                if (v != null) {
                  setState(() => _akunKode = v);
                  _muat();
                }
              },
            ),
          ),
          Expanded(
            child: _memuat
                ? const SkeletonLoader()
                : _data == null
                    ? ErrorState(
                        pesan: 'Gagal memuat Buku Besar.', onCobaLagi: _muat)
                    : ListView(
                        padding: const EdgeInsets.symmetric(
                            horizontal: TokenJarak.j4),
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: KpiCard(
                                  label: 'Saldo Awal',
                                  nilai: formatRupiah(
                                      ((_data!['saldo_awal'] ?? 0) as num)
                                          .toInt()),
                                ),
                              ),
                              const SizedBox(width: TokenJarak.j3),
                              Expanded(
                                child: KpiCard(
                                  label: 'Saldo Akhir',
                                  nilai: formatRupiah(
                                      ((_data!['saldo_akhir'] ?? 0) as num)
                                          .toInt()),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: TokenJarak.j4),
                          if (baris.isEmpty)
                            const EmptyState(
                              ikon: LucideIcons.bookOpen,
                              judul: 'Belum ada mutasi',
                              keterangan:
                                  'Tidak ada jurnal Posted untuk akun ini pada periode berjalan.',
                            )
                          else
                            ...baris.map((b) => Container(
                                  margin: const EdgeInsets.only(
                                      bottom: TokenJarak.j2),
                                  padding: const EdgeInsets.all(TokenJarak.j3),
                                  decoration: BoxDecoration(
                                    color: AppColors.surface,
                                    borderRadius: BorderRadius.circular(
                                        TokenRadius.sedang),
                                    border:
                                        Border.all(color: AppColors.border),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              '${b['tanggal']} · ${b['nomor']}',
                                              style: TokenTipografi.keterangan,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          const SizedBox(width: TokenJarak.j2),
                                          Text(
                                            formatRupiah(
                                                (b['saldo_berjalan'] as num)
                                                    .toInt()),
                                            style: TokenTipografi.angkaTabular(
                                                    TokenTipografi.tabel)
                                                .copyWith(
                                                    fontWeight: FontWeight.w700,
                                                    color: AppColors.primary),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(b['keterangan'] as String,
                                          style: TokenTipografi.tabel),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Debit (Bertambah): ${formatRupiah((b['debit'] as num).toInt())}  ·  Kredit (Berkurang): ${formatRupiah((b['kredit'] as num).toInt())}',
                                        style: TokenTipografi.keterangan,
                                      ),
                                    ],
                                  ),
                                )),
                        ],
                      ),
          ),
        ],
      ),
    );
  }
}
