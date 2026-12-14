import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import '../../../app/komponen.dart';
import '../../../app/komponen_v2.dart';
import '../../../app/token.dart';
import '../../../inti/format.dart';
import '../../../inti/klien_api.dart';
import '../../../inti/printer.dart';
import '../../../inti/sesi.dart';
import '../data/penjualan_repositori.dart';

/// Layar Riwayat Penjualan Kasir yang interaktif:
/// ringkasan harian, pemilih tanggal, filter metode bayar, pencarian,
/// pengelompokan tanggal, paginasi 20/halaman, dan detail transaksi + cetak/bagikan struk.
class LayarRiwayatPenjualan extends ConsumerStatefulWidget {
  final VoidCallback? onMulaiJualan;
  final DateTime? tanggalAwal;
  final String filterCaraAwal;

  const LayarRiwayatPenjualan({
    super.key,
    this.onMulaiJualan,
    this.tanggalAwal,
    this.filterCaraAwal = 'semua',
  });

  @override
  ConsumerState<LayarRiwayatPenjualan> createState() =>
      _LayarRiwayatPenjualanState();
}

class _LayarRiwayatPenjualanState extends ConsumerState<LayarRiwayatPenjualan> {
  final List<Map<String, dynamic>> _daftar = [];
  final _cariCtrl = TextEditingController();
  late DateTime _tanggalDipilih;
  late String _filterCara;
  int _halaman = 1;
  bool _masihAda = false;
  bool _memuat = true;
  bool _memuatLagi = false;

  @override
  void initState() {
    super.initState();
    _tanggalDipilih = widget.tanggalAwal ?? DateTime.now();
    _filterCara = widget.filterCaraAwal;
    Future.microtask(() => _muat(reset: true));
  }

  @override
  void dispose() {
    _cariCtrl.dispose();
    super.dispose();
  }

  Future<void> _muat({bool reset = true}) async {
    if (reset) {
      setState(() {
        _memuat = true;
        _halaman = 1;
      });
    } else {
      setState(() => _memuatLagi = true);
    }
    try {
      final k = ref.read(klienApiProvider);
      final iso = formatIsoTanggal(_tanggalDipilih);
      final res = await k.kirim(
        () => k.dio.get(
          '/penjualan',
          queryParameters: {
            'dari': iso,
            'sampai': iso,
            if (_filterCara != 'semua') 'cara_bayar': _filterCara,
            if (_cariCtrl.text.trim().isNotEmpty) 'q': _cariCtrl.text.trim(),
            'halaman': _halaman,
            'per_halaman': 20,
          },
        ),
      );
      final items = (res.data['data'] as List).cast<Map<String, dynamic>>();
      final meta = res.data['meta'] as Map<String, dynamic>?;
      final total = (meta?['total'] as num?)?.toInt() ?? items.length;
      if (mounted) {
        setState(() {
          if (reset) {
            _daftar
              ..clear()
              ..addAll(items);
          } else {
            _daftar.addAll(items);
          }
          _masihAda = _daftar.length < total;
        });
      }
    } catch (_) {
    } finally {
      if (mounted) {
        setState(() {
          _memuat = false;
          _memuatLagi = false;
        });
      }
    }
  }

  String _judulGrupTanggal(String? waktuIso) {
    if (waktuIso == null || waktuIso.length < 10) return 'Lainnya';
    final tgl = waktuIso.substring(0, 10);
    final hariIni = formatIsoTanggal(DateTime.now());
    final kemarin =
        formatIsoTanggal(DateTime.now().subtract(const Duration(days: 1)));
    if (tgl == hariIni) return 'Hari ini';
    if (tgl == kemarin) return 'Kemarin';
    return formatTanggalPendek(tgl);
  }

  IconData _ikonCaraBayar(String cara) => switch (cara) {
        'tunai' => LucideIcons.banknote,
        'qris' => LucideIcons.qrCode,
        'debit' => LucideIcons.creditCard,
        'transfer' => LucideIcons.landmark,
        _ => LucideIcons.wallet,
      };

  Color _warnaCaraBayar(String cara) => switch (cara) {
        'tunai' => AppColors.success,
        'qris' => AppColors.primary,
        'debit' => AppColors.info,
        'transfer' => AppColors.warning,
        _ => AppColors.textSecondary,
      };

  Future<void> _bukaDetailTransaksi(Map<String, dynamic> ringkas) async {
    final id = (ringkas['id'] as num).toInt();
    final k = ref.read(klienApiProvider);
    Map<String, dynamic> detail = ringkas;
    try {
      final res = await k.kirim(() => k.dio.get('/penjualan/$id'));
      if (res.data['data'] is Map) {
        detail = Map<String, dynamic>.from(res.data['data'] as Map);
      }
    } catch (e, st) {
      // Tetap buka sheet menggunakan data ringkasan sambil memberi tahu pengguna
      debugPrint('Gagal memuat detail penjualan #$id: $e\n$st');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'Rincian lengkap gagal dimuat, menampilkan ringkasan transaksi.'),
          ),
        );
      }
    }

    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _SheetDetailPenjualan(
        detail: detail,
        onCetakUlang: () => _cetakUlang(id),
        onBagikan: () => _bagikanStruk(detail),
      ),
    );
  }

  Future<void> _cetakUlang(int penjualanId) async {
    final printerMac = ref.read(sesiProvider).printerMac;
    if (printerMac == null || printerMac.isEmpty) {
      if (!mounted) return;
      await tampilkanDialogPos<void>(
        context: context,
        judul: 'Printer Belum Diatur',
        isi: const Text(
          'Pilih printer Bluetooth terlebih dahulu di menu Akun → Pilih Printer untuk mencetak ulang struk.',
        ),
        tombol: [
          TombolPos(
            label: 'Mengerti',
            penuh: false,
            onPressed: () => Navigator.pop(context),
          ),
        ],
      );
      return;
    }
    try {
      final struk =
          await ref.read(penjualanRepositoriProvider).ambilStruk(penjualanId);
      await PencetakBluetooth().cetakStruk(struk, printerMac);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Struk dikirim ke printer.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mencetak struk: $e')),
        );
      }
    }
  }

  Future<void> _bagikanStruk(Map<String, dynamic> detail) async {
    final pengguna = ref.read(sesiProvider).pengguna;
    final baris = (detail['baris'] as List?) ?? const [];
    final buf = StringBuffer()
      ..writeln(pengguna?.apotekNama ?? 'Apotek PharmaPOS')
      ..writeln('No: ${detail['nomor'] ?? '-'}')
      ..writeln('Waktu: ${formatTanggalJam(detail['waktu'])}')
      ..writeln(
          'Metode: ${labelCaraBayar((detail['cara_bayar'] as String?) ?? 'tunai')}')
      ..writeln('------------------------------');
    for (final raw in baris) {
      final b = raw as Map<String, dynamic>;
      buf.writeln('${b['nama']}');
      buf.writeln(
          '  ${b['jumlah']} x ${formatRupiah((b['harga_satuan'] as num?)?.toInt() ?? 0)} = ${formatRupiah((b['subtotal'] as num?)?.toInt() ?? 0)}');
    }
    buf
      ..writeln('------------------------------')
      ..writeln('TOTAL: ${formatRupiah((detail['total'] as num?)?.toInt() ?? 0)}');
    if (detail['uang_diterima'] != null) {
      buf.writeln(
          'Bayar: ${formatRupiah((detail['uang_diterima'] as num).toInt())}');
    }
    if (detail['kembalian'] != null) {
      buf.writeln(
          'Kembali: ${formatRupiah((detail['kembalian'] as num).toInt())}');
    }
    buf.writeln('Terima kasih, semoga lekas sembuh.');
    await Share.share(
      buf.toString(),
      subject: 'Struk ${detail['nomor'] ?? ''}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = _cariCtrl.text.trim().toLowerCase();
    final tersaring = _daftar.where((r) {
      final cara = (r['cara_bayar'] as String?) ?? 'tunai';
      if (_filterCara != 'semua' && cara != _filterCara) return false;
      if (q.isNotEmpty) {
        final no = '${r['nomor'] ?? ''}'.toLowerCase();
        final ob = '${r['ringkasan_obat'] ?? ''}'.toLowerCase();
        if (!no.contains(q) && !ob.contains(q)) return false;
      }
      return true;
    }).toList();

    final totalOmzet = tersaring.fold<int>(
        0, (s, r) => s + ((r['total'] as num?)?.toInt() ?? 0));
    final totalTunai = tersaring
        .where((r) => (r['cara_bayar'] ?? 'tunai') == 'tunai')
        .fold<int>(0, (s, r) => s + ((r['total'] as num?)?.toInt() ?? 0));
    final totalNonTunai = totalOmzet - totalTunai;

    // Kelompokkan per tanggal
    final grup = <String, List<Map<String, dynamic>>>{};
    for (final r in tersaring) {
      final judul = _judulGrupTanggal(r['waktu']?.toString());
      grup.putIfAbsent(judul, () => []).add(r);
    }

    return Scaffold(
      appBar: const AppBarPharma(
        peranLabel: 'KASIR',
        subjudul: 'Riwayat Penjualan',
      ),
      body: PageContainer(
        maxWidth: 860,
        child: RefreshIndicator(
          onRefresh: () => _muat(reset: true),
          child: ListView(
            children: [
              // 1. Ringkasan periode terpilih
              Row(
                children: [
                  Expanded(
                    child: KpiCard(
                      label: 'Total Penjualan',
                      nilai: formatRupiah(totalOmzet),
                      catatan: '${tersaring.length} transaksi',
                      hero: true,
                      onTap: () {
                        setState(() => _filterCara = 'semua');
                        _muat(reset: true);
                      },
                    ),
                  ),
                  const SizedBox(width: TokenJarak.j2),
                  Expanded(
                    child: KpiCard(
                      label: 'Tunai / Non-Tunai',
                      nilai: formatRupiah(totalTunai),
                      catatan: 'Non-tunai ${formatRupiah(totalNonTunai)}',
                      onTap: () {
                        setState(() => _filterCara =
                            _filterCara == 'tunai' ? 'semua' : 'tunai');
                        _muat(reset: true);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: TokenJarak.j3),
              // 2. Pemilih tanggal + pencarian + filter metode bayar
              PilihTanggal(
                label: 'Tanggal Transaksi',
                nilai: _tanggalDipilih,
                tanggalMaks: DateTime.now(),
                onPilih: (tgl) {
                  setState(() => _tanggalDipilih = tgl);
                  _muat(reset: true);
                },
              ),
              const SizedBox(height: TokenJarak.j2),
              TextField(
                controller: _cariCtrl,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _muat(reset: true),
                decoration: InputDecoration(
                  hintText: 'Cari nomor transaksi atau nama obat...',
                  prefixIcon: const Icon(LucideIcons.search, size: 18),
                  suffixIcon: _cariCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(LucideIcons.x, size: 16),
                          onPressed: () {
                            _cariCtrl.clear();
                            _muat(reset: true);
                          },
                        )
                      : null,
                ),
              ),
              const SizedBox(height: TokenJarak.j2),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: _filterCara,
                      decoration: const InputDecoration(
                        labelText: 'Metode Bayar',
                        isDense: true,
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'semua', child: Text('Semua Metode')),
                        DropdownMenuItem(value: 'tunai', child: Text('Tunai')),
                        DropdownMenuItem(value: 'qris', child: Text('QRIS')),
                        DropdownMenuItem(value: 'debit', child: Text('Debit')),
                        DropdownMenuItem(value: 'transfer', child: Text('Transfer')),
                      ],
                      onChanged: (v) {
                        setState(() => _filterCara = v ?? 'semua');
                        _muat(reset: true);
                      },
                    ),
                  ),
                ],
              ),
              if (_filterCara != 'semua') ...[
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  children: [
                    Text(
                      'Menampilkan: ${_filterCara.toUpperCase()} (${tersaring.length})',
                      style: TokenTipografi.keterangan
                          .copyWith(fontWeight: FontWeight.w600),
                    ),
                    InkWell(
                      onTap: () {
                        setState(() => _filterCara = 'semua');
                        _muat(reset: true);
                      },
                      child: Text(
                        '· Tampilkan semua',
                        style: TokenTipografi.keterangan.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: TokenJarak.j3),
              // 3. Daftar transaksi atau KeadaanKosong
              if (_memuat)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (tersaring.isEmpty)
                KeadaanKosong(
                  ikon: LucideIcons.receipt,
                  judul: 'Belum ada transaksi pada tanggal ini',
                  deskripsi:
                      'Transaksi penjualan yang dicatat kasir akan langsung muncul di sini.',
                  labelAksi:
                      widget.onMulaiJualan != null ? 'Mulai Jualan' : null,
                  onAksi: widget.onMulaiJualan,
                )
              else ...[
                for (final entry in grup.entries) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 6, bottom: 8),
                    child: Text(
                      entry.key,
                      style: TokenTipografi.tabel.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  for (final r in entry.value) ...[
                    Builder(
                      builder: (_) {
                        final caraKode =
                            (r['cara_bayar'] as String?) ?? 'tunai';
                        final jmlItem = (r['jumlah_item'] as num?)?.toInt();
                        final ringkasan =
                            (r['ringkasan_obat'] as String?) ?? '';
                        final adaResep = r['ada_resep'] == true;
                        return Padding(
                          padding:
                              const EdgeInsets.only(bottom: TokenJarak.j2),
                          child: KartuDaftar(
                            ikon: _ikonCaraBayar(caraKode),
                            warnaIkon: _warnaCaraBayar(caraKode),
                            judul: (r['nomor'] as String?) ?? '-',
                            subjudul: ringkasan.isNotEmpty
                                ? ringkasan
                                : (jmlItem != null ? '$jmlItem item' : null),
                            status: ChipStatus(
                              label: labelCaraBayar(caraKode),
                              varian: caraKode == 'tunai'
                                  ? VarianStatus.success
                                  : VarianStatus.info,
                              padat: true,
                            ),
                            meta: [
                              formatJam(r['waktu']),
                              if (jmlItem != null) '$jmlItem item',
                              if (adaResep) 'Resep',
                            ],
                            trailing: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 120),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Text(
                                  formatRupiah(
                                      (r['total'] as num?)?.toInt() ?? 0),
                                  maxLines: 1,
                                  style: TokenTipografi.angkaTabular(
                                          TokenTipografi.subjudul)
                                      .copyWith(color: AppColors.primary),
                                ),
                              ),
                            ),
                            onTap: () => _bukaDetailTransaksi(r),
                          ),
                        );
                      },
                    ),
                  ],
                ],
                if (_masihAda) ...[
                  const SizedBox(height: TokenJarak.j2),
                  TombolPos(
                    label: 'Muat Lebih Banyak',
                    jenis: JenisTombol.sekunder,
                    memuat: _memuatLagi,
                    onPressed: () {
                      _halaman++;
                      _muat(reset: false);
                    },
                  ),
                ],
              ],
              const SizedBox(height: TokenJarak.j6),
            ],
          ),
        ),
      ),
    );
  }
}

class _SheetDetailPenjualan extends StatelessWidget {
  final Map<String, dynamic> detail;
  final VoidCallback onCetakUlang;
  final VoidCallback onBagikan;

  const _SheetDetailPenjualan({
    required this.detail,
    required this.onCetakUlang,
    required this.onBagikan,
  });

  @override
  Widget build(BuildContext context) {
    final baris = (detail['baris'] as List?) ?? const [];
    final caraKode = (detail['cara_bayar'] as String?) ?? 'tunai';
    final kasir = (detail['kasir'] as Map?)?['nama_lengkap']?.toString() ?? '-';
    final refBayar = detail['referensi_pembayaran']?.toString();
    final bankEdc = detail['bank_edc']?.toString();
    final resepNo = detail['resep_nomor']?.toString();
    final resepPasien = detail['resep_pasien']?.toString();

    return SafeArea(
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        maxChildSize: 0.94,
        minChildSize: 0.45,
        builder: (_, scrollCtrl) => ListView(
          controller: scrollCtrl,
          padding: const EdgeInsets.all(TokenJarak.j4),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${detail['nomor'] ?? '-'}',
                    style: TokenTipografi.seksi,
                  ),
                ),
                ChipStatus(
                  label: labelCaraBayar(caraKode),
                  varian: caraKode == 'tunai'
                      ? VarianStatus.success
                      : VarianStatus.info,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Waktu: ${formatTanggalJam(detail['waktu'])} · Kasir: $kasir',
              style: TokenTipografi.keterangan,
            ),
            if (bankEdc != null && bankEdc.isNotEmpty)
              Text('Bank EDC: $bankEdc', style: TokenTipografi.keterangan),
            if (refBayar != null && refBayar.isNotEmpty)
              Text('Referensi: $refBayar', style: TokenTipografi.keterangan),
            if (resepNo != null && resepNo.isNotEmpty)
              Text(
                'Resep: $resepNo${resepPasien != null && resepPasien.isNotEmpty ? ' · Pasien: $resepPasien' : ''}',
                style: TokenTipografi.keterangan
                    .copyWith(color: AppColors.primary),
              ),
            const SizedBox(height: TokenJarak.j4),
            Text('Rincian Obat (${baris.length})',
                style: TokenTipografi.subjudul),
            const SizedBox(height: TokenJarak.j2),
            for (final raw in baris) ...[
              Builder(builder: (_) {
                final b = raw as Map<String, dynamic>;
                final pengambilan = (b['pengambilan'] as List?) ?? const [];
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(TokenRadius.kecil),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${b['nama'] ?? '-'}',
                              style: TokenTipografi.dasar
                                  .copyWith(fontWeight: FontWeight.w600),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            formatRupiah(
                                (b['subtotal'] as num?)?.toInt() ?? 0),
                            style: TokenTipografi.angkaTabular(
                                    TokenTipografi.dasar)
                                .copyWith(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${b['jumlah']} ${b['satuan'] ?? ''} × ${formatRupiah((b['harga_satuan'] as num?)?.toInt() ?? 0)}',
                        style: TokenTipografi.keterangan,
                      ),
                      if (pengambilan.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: pengambilan.map((pgRaw) {
                            final pg = pgRaw as Map<String, dynamic>;
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Text(
                                'Batch ${pg['nomor_batch']} (${pg['jumlah']})',
                                style: TokenTipografi.keterangan
                                    .copyWith(fontSize: 11),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ],
                  ),
                );
              }),
            ],
            const Divider(),
            _barisRingkas(
              'Total',
              formatRupiah((detail['total'] as num?)?.toInt() ?? 0),
              tebal: true,
            ),
            if (detail['uang_diterima'] != null)
              _barisRingkas(
                'Uang Diterima',
                formatRupiah((detail['uang_diterima'] as num).toInt()),
              ),
            if (detail['kembalian'] != null)
              _barisRingkas(
                'Kembalian',
                formatRupiah((detail['kembalian'] as num).toInt()),
              ),
            const SizedBox(height: TokenJarak.j4),
            Row(
              children: [
                Expanded(
                  child: TombolPos(
                    label: 'Cetak Ulang',
                    ikon: LucideIcons.printer,
                    onPressed: onCetakUlang,
                  ),
                ),
                const SizedBox(width: TokenJarak.j2),
                Expanded(
                  child: TombolPos(
                    label: 'Bagikan Struk',
                    ikon: LucideIcons.share2,
                    jenis: JenisTombol.sekunder,
                    onPressed: onBagikan,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _barisRingkas(String label, String nilai, {bool tebal = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: tebal
                ? TokenTipografi.subjudul
                : TokenTipografi.dasar.copyWith(color: AppColors.textSecondary),
          ),
          Text(
            nilai,
            style: TokenTipografi.angkaTabular(
              tebal ? TokenTipografi.subjudul : TokenTipografi.dasar,
            ).copyWith(
              color: tebal ? AppColors.primary : AppColors.textPrimary,
              fontWeight: tebal ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
