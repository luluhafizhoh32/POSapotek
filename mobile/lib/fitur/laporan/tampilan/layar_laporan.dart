import 'dart:convert';
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';
import '../../../app/komponen.dart';
import '../../../app/komponen_v2.dart';
import '../../../app/token.dart';
import '../../../inti/format.dart';
import '../../../inti/galat.dart';
import '../../../inti/klien_api.dart';
import '../../keuangan/tampilan/layar_keuangan.dart';
import '../../near_expired/tampilan/layar_near_expired.dart';
import '../../pengajuan/tampilan/layar_pengajuan.dart';
import '../../pengaturan/tampilan/layar_pengaturan.dart';
import '../../pengguna/tampilan/layar_pengguna.dart';
import '../../penjualan/tampilan/layar_riwayat_penjualan.dart';
import 'layar_detail_penjualan.dart';

class LayarBerandaPemilik extends ConsumerStatefulWidget {
  final VoidCallback? onBukaNotifikasi;
  final int jumlahNotifikasi;

  const LayarBerandaPemilik(
      {super.key, this.onBukaNotifikasi, this.jumlahNotifikasi = 0});

  @override
  ConsumerState<LayarBerandaPemilik> createState() =>
      _LayarBerandaPemilikState();
}

class _LayarBerandaPemilikState extends ConsumerState<LayarBerandaPemilik> {
  Map<String, dynamic>? _data;
  Map<String, dynamic>? _insight;
  bool _memuat = true;

  @override
  void initState() {
    super.initState();
    Future.microtask(_muat);
  }

  Future<void> _muat() async {
    setState(() => _memuat = true);
    try {
      final k = ref.read(klienApiProvider);
      final res = await k.kirim(() => k.dio.get('/ringkasan'));
      Map<String, dynamic>? ins;
      try {
        final resIns = await k.kirim(() => k.dio.get('/ai/insight'));
        ins = resIns.data['data'] as Map<String, dynamic>?;
      } catch (e) {
        // AI insight bersifat opsional; laporan utama tetap tampil walau AI gagal
        debugPrint('AI insight opsional gagal dimuat: $e');
      }
      if (mounted) {
        setState(() {
          _data = res.data['data'] as Map<String, dynamic>;
          _insight = ins;
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  Widget _kartuMini(
    String judul,
    String nilai,
    Color latar,
    Color aksen, {
    VoidCallback? onTap,
  }) {
    return Material(
      color: latar,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(TokenJarak.j3),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: aksen.withValues(alpha: 0.25)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      nilai,
                      style: TokenTipografi.angkaTabular(TokenTipografi.judul)
                          .copyWith(color: aksen, fontSize: 22),
                    ),
                  ),
                  if (onTap != null)
                    Icon(LucideIcons.chevronRight, size: 16, color: aksen),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                judul,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TokenTipografi.keterangan
                    .copyWith(color: aksen, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final omzetHariIni = ((_data?['omzet_hari_ini'] ?? 0) as num).toInt();
    final trxHariIni =
        ((_data?['jumlah_transaksi_hari_ini'] ?? 0) as num).toInt();
    final labaBulanIni =
        ((_insight?['ringkasan']?['laba_bulan_ini'] ?? 0) as num).toInt();
    final tren =
        (_insight?['tren_7_hari'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final bayar = (_insight?['distribusi_pembayaran'] as List?)
            ?.cast<Map<String, dynamic>>() ??
        [];
    final maxOmzet = tren.fold<int>(
      1,
      (m, e) {
        final v = (e['omzet'] as num).toInt();
        return v > m ? v : m;
      },
    );

    return Scaffold(
      appBar: AppBarPharma(
        peranLabel: 'OWNER',
        subjudul: 'Dashboard Pemilik',
        onBukaNotifikasi: widget.onBukaNotifikasi,
        jumlahNotifikasi: widget.jumlahNotifikasi,
      ),
      body: RefreshIndicator(
        onRefresh: _muat,
        child: _memuat || _data == null
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(TokenJarak.j4),
                children: [
                  if (_data?['ada_data_contoh'] == true) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      margin: const EdgeInsets.only(bottom: TokenJarak.j3),
                      decoration: BoxDecoration(
                        color: AppColors.warningBg,
                        borderRadius: BorderRadius.circular(TokenRadius.kecil),
                        border: Border.all(color: const Color(0xFFFDE68A)),
                      ),
                      child: Row(
                        children: [
                          const Icon(LucideIcons.flaskConical,
                              size: 16, color: AppColors.warning),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Data Contoh aktif · Anda dapat menghapusnya di Pengaturan untuk mulai dari nol.',
                              style: TokenTipografi.keterangan.copyWith(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  Text('Selamat datang, Pemilik Apotek',
                      style: TokenTipografi.seksi),
                  const SizedBox(height: 2),
                  Text('Ringkasan performa apotek hari ini secara real-time',
                      style: TokenTipografi.keterangan),
                  const SizedBox(height: TokenJarak.j4),
                  // 2 Kartu Hero KPI interaktif (dapat ditekan untuk membuka detail)
                  Row(
                    children: [
                      Expanded(
                        child: Material(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(16),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => Navigator.of(context)
                                .push(MaterialPageRoute(
                                  builder: (_) => LayarRiwayatPenjualan(
                                      tanggalAwal: DateTime.now()),
                                ))
                                .then((_) => _muat()),
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Color(0xFF047857),
                                    Color(0xFF10B981)
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(16),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x26059669),
                                    blurRadius: 14,
                                    offset: Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          'Omzet Hari Ini',
                                          style: TokenTipografi.keterangan
                                              .copyWith(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.9)),
                                        ),
                                      ),
                                      const Icon(LucideIcons.chevronRight,
                                          size: 16, color: Colors.white),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      formatRupiah(omzetHariIni),
                                      maxLines: 1,
                                      style: TokenTipografi.angkaTabular(
                                              TokenTipografi.seksi)
                                          .copyWith(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.white.withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      '$trxHariIni transaksi · Lihat detail',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TokenTipografi.keterangan.copyWith(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: TokenJarak.j3),
                      Expanded(
                        child: Material(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => Navigator.of(context)
                                .push(MaterialPageRoute(
                                  builder: (_) => const LayarKeuangan(
                                      tabAwal: 'laba-rugi'),
                                ))
                                .then((_) => _muat()),
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: TokenGaris.pemisah),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x0D064E3B),
                                    blurRadius: 12,
                                    offset: Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text('Laba Bulan Ini',
                                            style: TokenTipografi.keterangan),
                                      ),
                                      const Icon(LucideIcons.chevronRight,
                                          size: 16, color: TokenAksi.utama),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      formatRupiah(labaBulanIni),
                                      maxLines: 1,
                                      style: TokenTipografi.angkaTabular(
                                              TokenTipografi.seksi)
                                          .copyWith(
                                              color: TokenAksi.utama,
                                              fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: TokenStatus.berhasilLatar,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      'Lihat Laba Rugi',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TokenTipografi.keterangan.copyWith(
                                          color: TokenStatus.berhasilTeks,
                                          fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: TokenJarak.j3),
                  // 3 Status Operasional (Perlu Perhatian — semua dapat diklik)
                  Row(
                    children: [
                      Expanded(
                        child: _kartuMini(
                          'Pengajuan',
                          '${_data!['pengajuan_menunggu'] ?? 0}',
                          TokenStatus.informasiLatar,
                          TokenStatus.informasiTeks,
                          onTap: () => Navigator.of(context)
                              .push(MaterialPageRoute(
                                  builder: (_) => const LayarDaftarPengajuan()))
                              .then((_) => _muat()),
                        ),
                      ),
                      const SizedBox(width: TokenJarak.j2),
                      Expanded(
                        child: _kartuMini(
                          'Near-Expired',
                          '${_data!['near_expired_batch'] ?? 0}',
                          TokenStatus.peringatanLatar,
                          TokenStatus.peringatanTeks,
                          onTap: () => Navigator.of(context)
                              .push(MaterialPageRoute(
                                  builder: (_) => const LayarNearExpired()))
                              .then((_) => _muat()),
                        ),
                      ),
                      const SizedBox(width: TokenJarak.j2),
                      Expanded(
                        child: _kartuMini(
                          'Defekta',
                          '${_data!['defekta_barang'] ?? 0}',
                          TokenStatus.bahayaLatar,
                          TokenStatus.bahayaTeks,
                          onTap: () => Navigator.of(context)
                              .push(MaterialPageRoute(
                                  builder: (_) => const LayarDefekta()))
                              .then((_) => _muat()),
                        ),
                      ),
                    ],
                  ),
                  if (tren.isNotEmpty) ...[
                    const SizedBox(height: TokenJarak.j4),
                    if (tren.every(
                        (t) => ((t['omzet'] as num?)?.toInt() ?? 0) == 0))
                      const KeadaanKosong(
                        ikon: LucideIcons.barChart3,
                        judul: 'Belum ada transaksi pada 7 hari terakhir',
                        deskripsi:
                            'Grafik omzet harian akan tampil otomatis setelah ada penjualan di kasir.',
                      )
                    else
                      Material(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  LayarDetailPenjualanHarian(trenAwal: tren),
                            ),
                          ),
                          child: Container(
                            padding: const EdgeInsets.all(TokenJarak.j4),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: TokenGaris.pemisah),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Grafik Penjualan 7 Hari Terakhir',
                                        style: TokenTipografi.dasar.copyWith(
                                            fontWeight: FontWeight.w700),
                                      ),
                                    ),
                                    Text(
                                      'Lihat detail',
                                      style: TokenTipografi.keterangan
                                          .copyWith(color: AppColors.primary),
                                    ),
                                    const Icon(LucideIcons.chevronRight,
                                        size: 16, color: AppColors.primary),
                                  ],
                                ),
                          const SizedBox(height: TokenJarak.j3),
                          SizedBox(
                            height: 116,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: tren.map((t) {
                                final omz = (t['omzet'] as num).toInt();
                                final rasio = maxOmzet > 0
                                    ? (omz / maxOmzet).clamp(0.1, 1.0)
                                    : 0.1;
                                return Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 4),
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
                                                  gradient:
                                                      const LinearGradient(
                                                    begin:
                                                        Alignment.bottomCenter,
                                                    end: Alignment.topCenter,
                                                    colors: [
                                                      Color(0xFF059669),
                                                      Color(0xFF34D399),
                                                    ],
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(t['label'] as String,
                                            style: TokenTipografi.keterangan),
                                      ],
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                        ],
                      ),
                    ),
                        ),
                      ),
                  ],
                  if (bayar.isNotEmpty) ...[
                    const SizedBox(height: TokenJarak.j4),
                    Container(
                      padding: const EdgeInsets.all(TokenJarak.j4),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: TokenGaris.pemisah),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Distribusi Metode Pembayaran',
                              style: TokenTipografi.dasar
                                  .copyWith(fontWeight: FontWeight.w700)),
                          const SizedBox(height: TokenJarak.j3),
                          ...bayar.map((b) {
                            final persen = (b['persen'] as num).toInt();
                            final kodeCara =
                                (b['cara_bayar'] ?? b['kode'] ?? '${b['label']}')
                                    .toString()
                                    .toLowerCase();
                            return InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => LayarRiwayatPenjualan(
                                    filterCaraAwal: const [
                                      'tunai',
                                      'qris',
                                      'debit',
                                      'transfer'
                                    ].contains(kodeCara)
                                        ? kodeCara
                                        : 'semua',
                                  ),
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 6),
                                child: Column(
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(b['label'] as String,
                                            style: TokenTipografi.tabel),
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text('$persen%',
                                                style: TokenTipografi.tabel
                                                    .copyWith(
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color:
                                                            TokenAksi.utama)),
                                            const SizedBox(width: 4),
                                            const Icon(LucideIcons.chevronRight,
                                                size: 14,
                                                color: AppColors.textMuted),
                                          ],
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    LinearProgressIndicator(
                                      value: persen / 100.0,
                                      minHeight: 7,
                                      backgroundColor: TokenLatar.selang,
                                      color: TokenAksi.utama,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: TokenJarak.j4),
                  const SectionHeader(judul: 'Aksi Cepat Pemilik'),
                  const SizedBox(height: TokenJarak.j2),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ActionChip(
                        avatar: const Icon(LucideIcons.barChart3,
                            size: 16, color: AppColors.primary),
                        label: const Text('Lihat Laporan'),
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                              builder: (_) => const LayarLaporanOperasional()),
                        ),
                      ),
                      ActionChip(
                        avatar: const Icon(LucideIcons.users,
                            size: 16, color: AppColors.primary),
                        label: const Text('Kelola Pengguna'),
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                              builder: (_) => const LayarPengguna()),
                        ),
                      ),
                      ActionChip(
                        avatar: const Icon(LucideIcons.settings,
                            size: 16, color: AppColors.primary),
                        label: const Text('Pengaturan Apotek'),
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                              builder: (_) => const LayarPengaturan()),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }
}

class LayarLaporanOperasional extends ConsumerStatefulWidget {
  const LayarLaporanOperasional({super.key});

  @override
  ConsumerState<LayarLaporanOperasional> createState() =>
      _LayarLaporanOperasionalState();
}

class _LayarLaporanOperasionalState
    extends ConsumerState<LayarLaporanOperasional> {
  String _tab = 'omzet';
  Map<String, dynamic>? _omzet;
  List<Map<String, dynamic>> _margin = [];
  Map<String, dynamic>? _fastSlow;
  Map<String, dynamic>? _golKhusus;
  final _periodeCtrl = TextEditingController(
    text:
        '${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}',
  );
  bool _memuat = false;
  String? _galat;

  @override
  void initState() {
    super.initState();
    Future.microtask(_muat);
  }

  @override
  void dispose() {
    _periodeCtrl.dispose();
    super.dispose();
  }

  Future<void> _muat() async {
    setState(() {
      _memuat = true;
      _galat = null;
    });
    try {
      final k = ref.read(klienApiProvider);
      final periode = _periodeCtrl.text.trim();
      if (_tab == 'omzet') {
        final r = await k.kirim(() => k.dio.get(
              '/laporan/omzet',
              queryParameters: {'periode': periode},
            ));
        _omzet = r.data['data'] as Map<String, dynamic>;
      } else if (_tab == 'margin') {
        final r = await k.kirim(() => k.dio.get(
              '/laporan/margin-kategori',
              queryParameters: {'periode': periode},
            ));
        _margin = (r.data['data'] as List).cast<Map<String, dynamic>>();
      } else if (_tab == 'fast_slow') {
        final r = await k.kirim(() => k.dio.get(
              '/laporan/fast-slow',
              queryParameters: {'periode': periode},
            ));
        _fastSlow = r.data['data'] as Map<String, dynamic>;
      } else {
        final r = await k.kirim(
          () => k.dio.get(
            '/laporan/golongan-khusus',
            queryParameters: {'periode': periode, 'format': 'json'},
          ),
        );
        _golKhusus = r.data['data'] as Map<String, dynamic>;
      }
    } catch (_) {
      if (mounted) {
        setState(() => _galat = 'Gagal memuat laporan operasional.');
      }
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  Future<void> _unduhCsv() async {
    final periode = _periodeCtrl.text.trim();
    final k = ref.read(klienApiProvider);
    final res = await k.kirim(
      () => k.dio.get(
        '/laporan/golongan-khusus',
        queryParameters: {'periode': periode, 'format': 'csv'},
      ),
    );
    final bytes = Uint8List.fromList(utf8.encode(res.data.toString()));
    await Share.shareXFiles(
      [
        XFile.fromData(bytes,
            name: 'golongan-khusus-$periode.csv', mimeType: 'text/csv')
      ],
      text: 'Mutasi Golongan Khusus $periode',
    );
  }

  Widget _penjelasanTab(String teks) {
    return Container(
      padding: const EdgeInsets.all(TokenJarak.j3),
      margin: const EdgeInsets.only(bottom: TokenJarak.j3),
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(TokenRadius.sedang),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(teks, style: TokenTipografi.keterangan),
    );
  }

  @override
  Widget build(BuildContext context) {
    final omzetBaris = (_omzet?['baris'] as List?) ?? const [];
    final fastList = (_fastSlow?['fast'] as List?) ?? const [];
    final slowList = (_fastSlow?['slow'] as List?) ?? const [];
    final golBaris = (_golKhusus?['baris'] as List?) ?? const [];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Laporan Operasional'),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const LayarPantauBulanan()),
            ),
            icon: const Icon(LucideIcons.eye, size: 16),
            label: const Text('Apotek Pantau'),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
                TokenJarak.j4, TokenJarak.j3, TokenJarak.j4, 0),
            child: PilihBulan(
              label: 'Periode Laporan',
              padat: true,
              nilai: DateTime.tryParse('${_periodeCtrl.text}-01') ??
                  DateTime.now(),
              onPilih: (dt) {
                _periodeCtrl.text = formatIsoBulan(dt);
                _muat();
              },
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(TokenJarak.j3),
            child: Row(
              children: [
                ('omzet', 'Omzet'),
                ('margin', 'Margin'),
                ('fast_slow', 'Fast/Slow'),
                ('golongan', 'Gol. Khusus'),
              ].map((e) {
                final aktif = _tab == e.$1;
                return Padding(
                  padding: const EdgeInsets.only(right: TokenJarak.j2),
                  child: TombolPos(
                    label: e.$2,
                    penuh: false,
                    jenis: aktif ? JenisTombol.utama : JenisTombol.sekunder,
                    onPressed: () {
                      setState(() => _tab = e.$1);
                      _muat();
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          Expanded(
            child: _memuat
                ? const Center(child: CircularProgressIndicator())
                : _galat != null
                    ? ErrorState(pesan: _galat!, onCobaLagi: _muat)
                    : RefreshIndicator(
                        onRefresh: _muat,
                        child: ListView(
                          padding: const EdgeInsets.all(TokenJarak.j4),
                          children: [
                            if (_tab == 'omzet') ...[
                              _penjelasanTab(
                                'Rekap omzet, jumlah transaksi, dan laba kotor harian. Ketuk tanggal untuk melihat daftar transaksi hari itu.',
                              ),
                              if (omzetBaris.isEmpty)
                                const KeadaanKosong(
                                  ikon: LucideIcons.barChart3,
                                  judul: 'Belum ada penjualan',
                                  deskripsi:
                                      'Belum ada transaksi penjualan pada periode ini.',
                                )
                              else
                                ...omzetBaris.map((raw) {
                                  final b = raw as Map<String, dynamic>;
                                  final tgl = '${b['periode'] ?? ''}';
                                  final dt = DateTime.tryParse(tgl);
                                  return Padding(
                                    padding: const EdgeInsets.only(
                                        bottom: TokenJarak.j2),
                                    child: KartuDaftar(
                                      judul: tgl,
                                      subjudul:
                                          '${b['jumlah_transaksi']} transaksi · Laba kotor ${formatRupiah((b['laba_kotor'] as num).toInt())}',
                                      onTap: dt == null
                                          ? null
                                          : () => Navigator.of(context).push(
                                                MaterialPageRoute(
                                                  builder: (_) =>
                                                      LayarRiwayatPenjualan(
                                                          tanggalAwal: dt),
                                                ),
                                              ),
                                      trailing: Text(
                                        formatRupiah(
                                            (b['omzet'] as num).toInt()),
                                        style: TokenTipografi.angkaTabular(
                                                TokenTipografi.tabel)
                                            .copyWith(
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    ),
                                  );
                                }),
                            ] else if (_tab == 'margin') ...[
                              _penjelasanTab(
                                'Perbandingan penjualan, HPP, dan persentase margin kotor antara obat generik dan obat paten.',
                              ),
                              if (_margin.every(
                                  (m) => ((m['penjualan'] ?? 0) as num) == 0))
                                const KeadaanKosong(
                                  ikon: LucideIcons.pieChart,
                                  judul: 'Belum ada data margin',
                                  deskripsi:
                                      'Margin kategori akan muncul setelah ada penjualan pada periode ini.',
                                )
                              else
                                TabelBarisPos(
                                  kepala: const [
                                    'Kategori',
                                    'Penjualan',
                                    'HPP',
                                    'Margin'
                                  ],
                                  rataKanan: const [false, true, true, true],
                                  baris: _margin
                                      .map((m) => [
                                            '${m['kategori']}'.toUpperCase(),
                                            formatRupiah(
                                                (m['penjualan'] as num)
                                                    .toInt()),
                                            formatRupiah(
                                                (m['hpp'] as num).toInt()),
                                            '${m['persen_margin']}%',
                                          ])
                                      .toList(),
                                ),
                            ] else if (_tab == 'fast_slow') ...[
                              _penjelasanTab(
                                'Fast moving adalah obat paling laris (20% teratas); slow moving adalah obat dengan perputaran paling lambat.',
                              ),
                              if (fastList.isEmpty && slowList.isEmpty)
                                const KeadaanKosong(
                                  ikon: LucideIcons.activity,
                                  judul: 'Belum ada data pergerakan obat',
                                  deskripsi:
                                      'Tambahkan barang dan transaksi untuk melihat analisis fast/slow moving.',
                                )
                              else ...[
                                const Text('Fast Moving',
                                    style: TokenTipografi.seksi),
                                const SizedBox(height: TokenJarak.j2),
                                if (fastList.isEmpty)
                                  Text('Belum ada obat terjual di periode ini.',
                                      style: TokenTipografi.keterangan)
                                else
                                  TabelBarisPos(
                                    kepala: const [
                                      'Barang',
                                      'Terjual',
                                      'Stok'
                                    ],
                                    rataKanan: const [false, true, true],
                                    baris: fastList.map((raw) {
                                      final b = raw as Map<String, dynamic>;
                                      return [
                                        b['nama'] as String,
                                        '${b['jumlah_terjual']}',
                                        '${b['stok_total']}'
                                      ];
                                    }).toList(),
                                  ),
                                const SizedBox(height: TokenJarak.j4),
                                const Text('Slow Moving',
                                    style: TokenTipografi.seksi),
                                const SizedBox(height: TokenJarak.j2),
                                TabelBarisPos(
                                  kepala: const ['Barang', 'Terjual', 'Stok'],
                                  rataKanan: const [false, true, true],
                                  baris: slowList.map((raw) {
                                    final b = raw as Map<String, dynamic>;
                                    return [
                                      b['nama'] as String,
                                      '${b['jumlah_terjual']}',
                                      '${b['stok_total']}'
                                    ];
                                  }).toList(),
                                ),
                              ],
                            ] else if (_tab == 'golongan') ...[
                              _penjelasanTab(
                                'Rekap mutasi obat golongan khusus (Prekursor, Psikotropika, Narkotika). Catatan: bukan format resmi SIPNAP/BPOM.',
                              ),
                              TombolPos(
                                label: 'Unduh CSV',
                                ikon: LucideIcons.download,
                                jenis: JenisTombol.sekunder,
                                onPressed: _unduhCsv,
                              ),
                              const SizedBox(height: TokenJarak.j3),
                              if (golBaris.isEmpty)
                                const KeadaanKosong(
                                  ikon: LucideIcons.shieldAlert,
                                  judul: 'Tidak ada mutasi golongan khusus',
                                  deskripsi:
                                      'Belum ada obat golongan prekursor/psikotropika/narkotika yang tercatat di periode ini.',
                                )
                              else
                                TabelBarisPos(
                                  kepala: const [
                                    'Barang',
                                    'Awal',
                                    'Masuk',
                                    'Keluar',
                                    'Akhir'
                                  ],
                                  rataKanan: const [
                                    false,
                                    true,
                                    true,
                                    true,
                                    true
                                  ],
                                  baris: golBaris.map((raw) {
                                    final b = raw as Map<String, dynamic>;
                                    final keluar =
                                        (b['keluar_penjualan'] as num).toInt() +
                                            (b['keluar_pengurangan'] as num)
                                                .toInt();
                                    return [
                                      b['nama'] as String,
                                      '${b['stok_awal']}',
                                      '${b['masuk']}',
                                      '$keluar',
                                      '${b['stok_akhir']}',
                                    ];
                                  }).toList(),
                                ),
                            ],
                          ],
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

class LayarPantauBulanan extends ConsumerStatefulWidget {
  const LayarPantauBulanan({super.key});

  @override
  ConsumerState<LayarPantauBulanan> createState() => _LayarPantauBulananState();
}

class _LayarPantauBulananState extends ConsumerState<LayarPantauBulanan> {
  List<Map<String, dynamic>> _apotekList = [];
  int? _apotekId;
  List<Map<String, dynamic>> _laporanList = [];
  bool _memuat = true;
  String? _galat;

  @override
  void initState() {
    super.initState();
    Future.microtask(_muatApotek);
  }

  Future<void> _muatApotek() async {
    if (mounted) {
      setState(() {
        _memuat = true;
        _galat = null;
      });
    }
    try {
      final k = ref.read(klienApiProvider);
      final res = await k.kirim(() => k.dio.get('/pantau/apotek'));
      final list = (res.data['data'] as List).cast<Map<String, dynamic>>();
      if (mounted) {
        setState(() {
          _apotekList = list;
          _apotekId = list.isNotEmpty ? (list.first['id'] as num).toInt() : null;
        });
        if (_apotekId != null) {
          await _muatLaporan();
        }
      }
    } catch (e, st) {
      debugPrint('Gagal memuat daftar apotek pantau: $e\n$st');
      if (mounted) {
        setState(() {
          _galat = e is GalatApi
              ? e.pesan
              : 'Gagal memuat data apotek pantau. Coba lagi.';
        });
      }
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  Future<void> _muatLaporan() async {
    if (_apotekId == null) return;
    try {
      final k = ref.read(klienApiProvider);
      final res = await k.kirim(
        () => k.dio
            .get('/laporan-bulanan', queryParameters: {'apotek_id': _apotekId}),
      );
      if (mounted) {
        setState(() {
          _laporanList =
              (res.data['data'] as List).cast<Map<String, dynamic>>();
          _galat = null;
        });
      }
    } catch (e, st) {
      debugPrint('Gagal memuat laporan bulanan: $e\n$st');
      if (mounted) {
        setState(() {
          _galat = e is GalatApi
              ? e.pesan
              : 'Gagal memuat daftar laporan bulanan. Coba lagi.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Apotek Pantau & Laporan Bulanan')),
      body: _memuat
          ? const Center(child: CircularProgressIndicator())
          : _galat != null && _apotekList.isEmpty
              ? ErrorState(pesan: _galat!, onCobaLagi: _muatApotek)
              : ListView(
                  padding: const EdgeInsets.all(TokenJarak.j4),
                  children: [
                    if (_galat != null) ...[
                      PesanPos(jenis: JenisPesan.bahaya, teks: _galat!),
                      const SizedBox(height: TokenJarak.j3),
                    ],
                    if (_apotekList.isNotEmpty)
                      DropdownButtonFormField<int>(
                        isExpanded: true,
                        initialValue: _apotekId,
                        decoration:
                            const InputDecoration(labelText: 'Pilih Apotek'),
                        items: _apotekList
                            .map((a) => DropdownMenuItem<int>(
                                  value: (a['id'] as num).toInt(),
                                  child: Text(
                                    '${a['nama']} (${a['kode']})',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ))
                            .toList(),
                        onChanged: (v) {
                          setState(() => _apotekId = v);
                          _muatLaporan();
                        },
                      ),
                    const SizedBox(height: TokenJarak.j4),
                    if (_laporanList.isEmpty)
                      const EmptyState(
                        ikon: LucideIcons.fileSpreadsheet,
                        judul: 'Belum ada laporan bulanan',
                        keterangan:
                            'Laporan bulanan otomatis muncul setelah ada transaksi atau periode yang ditutup.',
                      )
                    else
                      ..._laporanList.map((l) => ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text('Periode ${l['periode']}'),
                            trailing: LencanaStatusPos(
                                status: l['status'] as String),
                          )),
                  ],
                ),
    );
  }
}
