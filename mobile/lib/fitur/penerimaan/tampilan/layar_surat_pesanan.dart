import 'dart:io';
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import '../../../app/komponen.dart';
import '../../../app/komponen_v2.dart';
import '../../../app/token.dart';
import '../../../inti/format.dart';
import '../../../inti/galat.dart';
import '../../../inti/klien_api.dart';
import '../../../inti/sesi.dart';

class LayarSuratPesanan extends ConsumerStatefulWidget {
  const LayarSuratPesanan({super.key});

  @override
  ConsumerState<LayarSuratPesanan> createState() => _LayarSuratPesananState();
}

class _LayarSuratPesananState extends ConsumerState<LayarSuratPesanan> {
  List<Map<String, dynamic>> _daftar = [];
  Map<String, dynamic>? _pengaturan;
  bool _memuat = true;
  int? _memprosesId;
  String? _galat;
  String? _filterStatus;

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
      final res = await k.kirim(() => k.dio.get('/surat-pesanan'));
      Map<String, dynamic>? cfg;
      try {
        final rCfg = await k.kirim(() => k.dio.get('/pengaturan'));
        cfg = (rCfg.data['data'] as Map?)?.cast<String, dynamic>();
      } catch (_) {}
      if (mounted) {
        setState(() {
          _daftar = (res.data['data'] as List).cast<Map<String, dynamic>>();
          _pengaturan = cfg;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _galat = 'Gagal memuat daftar Surat Pesanan.');
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  Future<Uint8List> _bangunPdfSp(Map<String, dynamic> sp) async {
    final apotek = (_pengaturan?['apotek'] as Map?)?.cast<String, dynamic>() ?? const {};
    final namaApotek = (apotek['nama'] ?? 'Apotek PharmaPOS').toString();
    final alamatApotek = (apotek['alamat'] ?? '').toString();
    final namaApj = (_pengaturan?['nama_apj'] ?? 'Apoteker Penanggung Jawab').toString();
    final sipa = (_pengaturan?['nomor_sipa'] ?? '-').toString();
    final baris = ((sp['baris'] as List?) ?? const []).whereType<Map>().toList();

    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Center(
              child: pw.Column(
                children: [
                  pw.Text(
                    namaApotek.toUpperCase(),
                    style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold),
                  ),
                  if (alamatApotek.isNotEmpty)
                    pw.Text(alamatApotek, style: const pw.TextStyle(fontSize: 9)),
                  pw.SizedBox(height: 6),
                  pw.Divider(),
                  pw.SizedBox(height: 6),
                  pw.Text(
                    'SURAT PESANAN OBAT (${'${sp['golongan'] ?? 'umum'}'.toUpperCase()})',
                    style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 12),
            pw.Text('Nomor SP  : ${sp['nomor']}'),
            pw.Text('Tanggal   : ${formatTanggal(sp['dibuat_pada'])}'),
            pw.Text('Kepada Yth: ${sp['pemasok_nama'] ?? '-'}'),
            if ((sp['catatan'] ?? '').toString().isNotEmpty)
              pw.Text('Catatan   : ${sp['catatan']}'),
            pw.SizedBox(height: 14),
            pw.TableHelper.fromTextArray(
              headers: const ['No', 'Nama Obat', 'Satuan', 'Jumlah Pesan'],
              data: List.generate(baris.length, (i) {
                final b = baris[i];
                return [
                  '${i + 1}',
                  '${b['nama'] ?? '-'}',
                  '${b['satuan'] ?? 'strip'}',
                  '${b['jumlah'] ?? 0}',
                ];
              }),
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
              cellStyle: const pw.TextStyle(fontSize: 10),
            ),
            pw.SizedBox(height: 28),
            pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Text('Apoteker Penanggung Jawab,',
                      style: const pw.TextStyle(fontSize: 10)),
                  pw.SizedBox(height: 36),
                  pw.Text(namaApj,
                      style: pw.TextStyle(
                          fontSize: 10, fontWeight: pw.FontWeight.bold)),
                  pw.Text('SIPA: $sipa', style: const pw.TextStyle(fontSize: 9)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return doc.save();
  }

  Future<void> _tandatangani(Map<String, dynamic> sp) async {
    final id = (sp['id'] as num).toInt();
    final nomor = '${sp['nomor']}';
    final setuju = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tandatangani Surat Pesanan?'),
        content: Text(
          'Anda akan menandatangani $nomor untuk ${sp['pemasok_nama']}. Setelah ditandatangani, SP siap dibagikan ke PBF.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Tandatangani'),
          ),
        ],
      ),
    );
    if (setuju != true || !mounted) return;
    setState(() => _memprosesId = id);
    try {
      final k = ref.read(klienApiProvider);
      await k.kirim(() => k.dio.post('/surat-pesanan/$id/tandatangani'));
      if (!mounted) return;
      tampilkanBerhasil(
        context,
        'Surat Pesanan $nomor berhasil ditandatangani. Langkah berikutnya: bagikan PDF ke PBF, lalu saat barang datang buka Penerimaan → Dari Surat Pesanan.',
      );
      await _muat();
    } on GalatApi catch (g) {
      if (mounted) tampilkanGagal(context, g.pesan);
    } catch (e) {
      if (mounted) tampilkanGagal(context, 'Gagal menandatangani SP: $e');
    } finally {
      if (mounted) setState(() => _memprosesId = null);
    }
  }

  Future<void> _bagikan(Map<String, dynamic> sp) async {
    final id = (sp['id'] as num).toInt();
    final nomor = '${sp['nomor']}';
    setState(() => _memprosesId = id);
    try {
      final pdfBytes = await _bangunPdfSp(sp);
      bool dibagikanFile = false;
      try {
        final dir = await getTemporaryDirectory();
        final file = File('${dir.path}/$nomor.pdf');
        await file.writeAsBytes(pdfBytes, flush: true);
        await Share.shareXFiles(
          [XFile(file.path, mimeType: 'application/pdf', name: '$nomor.pdf')],
          subject: 'Surat Pesanan $nomor',
          text: 'Terlampir Surat Pesanan $nomor untuk ${sp['pemasok_nama']}.',
        );
        dibagikanFile = true;
      } catch (_) {}
      if (!dibagikanFile) {
        await Share.share(
          'Surat Pesanan $nomor (${sp['golongan']})\nPemasok: ${sp['pemasok_nama']}\nJumlah item: ${sp['jumlah_item']}',
          subject: 'Surat Pesanan $nomor',
        );
      }
      final k = ref.read(klienApiProvider);
      await k.kirim(() => k.dio.post('/surat-pesanan/$id/bagikan'));
      if (!mounted) return;
      tampilkanBerhasil(
        context,
        'PDF Surat Pesanan $nomor berhasil dibagikan ke PBF. Saat barang datang, buka Penerimaan → Dari Surat Pesanan.',
      );
      await _muat();
    } on GalatApi catch (g) {
      if (mounted) tampilkanGagal(context, g.pesan);
    } catch (e) {
      if (mounted) tampilkanGagal(context, 'Gagal membagikan PDF SP: $e');
    } finally {
      if (mounted) setState(() => _memprosesId = null);
    }
  }

  String _labelStatus(String st) => switch (st) {
        'menunggu_ttd' => 'Menunggu TTD',
        'ditandatangani' || 'disetujui' => 'Ditandatangani',
        'dikirim' || 'dibagikan' => 'Dikirim ke PBF',
        'diterima_sebagian' => 'Diterima Sebagian',
        'selesai' => 'Selesai',
        _ => st.replaceAll('_', ' '),
      };

  @override
  Widget build(BuildContext context) {
    final peran = ref.watch(sesiProvider).pengguna?.peran;
    return Scaffold(
      appBar: AppBar(title: const Text('Surat Pesanan (SP)')),
      body: _memuat
          ? const SkeletonLoader()
          : _galat != null
              ? ErrorState(pesan: _galat!, onCobaLagi: _muat)
              : _daftar.isEmpty
                  ? const EmptyState(
                      ikon: LucideIcons.fileText,
                      judul: 'Belum ada Surat Pesanan',
                      keterangan:
                          'Surat Pesanan (SP) dibuat dari menu Defekta lalu ditandatangani Apoteker Penanggung Jawab sebelum dikirim ke PBF.',
                    )
                  : RefreshIndicator(
                      onRefresh: _muat,
                      child: Builder(
                        builder: (ctx) {
                          final menunggu = _daftar
                              .where((s) => '${s['status']}' == 'menunggu_ttd')
                              .length;
                          final disetujui = _daftar
                              .where((s) =>
                                  '${s['status']}' == 'disetujui' ||
                                  '${s['status']}' == 'ditandatangani')
                              .length;
                          final dikirim = _daftar
                              .where((s) =>
                                  '${s['status']}' == 'dikirim' ||
                                  '${s['status']}' == 'dibagikan' ||
                                  '${s['status']}' == 'diterima_sebagian')
                              .length;
                          final tersaring = _filterStatus == null
                              ? _daftar
                              : _daftar.where((s) {
                                  final st = '${s['status']}';
                                  if (_filterStatus == 'menunggu_ttd') {
                                    return st == 'menunggu_ttd';
                                  }
                                  if (_filterStatus == 'disetujui') {
                                    return st == 'disetujui' ||
                                        st == 'ditandatangani';
                                  }
                                  return st == 'dikirim' ||
                                      st == 'dibagikan' ||
                                      st == 'diterima_sebagian';
                                }).toList();
                          return ListView(
                            padding: const EdgeInsets.all(TokenJarak.j4),
                            children: [
                              const PesanPos(
                                jenis: JenisPesan.informasi,
                                teks:
                                    'Surat Pesanan (SP) = surat resmi apotek untuk memesan obat ke PBF, ditandatangani Apoteker Penanggung Jawab.',
                              ),
                              const SizedBox(height: TokenJarak.j3),
                              BarisKartuFilter(
                                nilaiAktif: _filterStatus,
                                totalSemua: _daftar.length,
                                onPilih: (v) =>
                                    setState(() => _filterStatus = v),
                                item: [
                                  ItemKartuFilter(
                                    nilai: 'menunggu_ttd',
                                    label: 'Menunggu TTD',
                                    jumlah: menunggu,
                                    warna: AppColors.warning,
                                    latar: AppColors.warningBg,
                                  ),
                                  ItemKartuFilter(
                                    nilai: 'disetujui',
                                    label: 'Ditandatangani',
                                    jumlah: disetujui,
                                    warna: AppColors.success,
                                    latar: AppColors.successBg,
                                  ),
                                  ItemKartuFilter(
                                    nilai: 'dikirim',
                                    label: 'Dikirim',
                                    jumlah: dikirim,
                                    warna: AppColors.info,
                                    latar: AppColors.infoBg,
                                  ),
                                ],
                              ),
                              const SizedBox(height: TokenJarak.j3),
                              ...tersaring.map((sp) {
                                final id = (sp['id'] as num).toInt();
                                final status = '${sp['status']}';
                                final sedangProses = _memprosesId == id;
                                final baris = ((sp['baris'] as List?) ?? const [])
                                    .whereType<Map>()
                                    .toList();
                                final varian = switch (status) {
                                  'ditandatangani' ||
                                  'disetujui' ||
                                  'selesai' =>
                                    VarianStatus.success,
                                  'dibagikan' ||
                                  'dikirim' ||
                                  'diterima_sebagian' =>
                                    VarianStatus.info,
                                  'menunggu_ttd' => VarianStatus.warning,
                                  _ => VarianStatus.neutral,
                                };
                                return Padding(
                                  padding: const EdgeInsets.only(
                                      bottom: TokenJarak.j3),
                                  child: Container(
                                    padding: const EdgeInsets.all(TokenJarak.j4),
                                    decoration: BoxDecoration(
                                      color: AppColors.surface,
                                      borderRadius: BorderRadius.circular(
                                          TokenRadius.besar),
                                      border:
                                          Border.all(color: AppColors.border),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Expanded(
                                              child: Text('${sp['nomor']}',
                                                  style:
                                                      TokenTipografi.subjudul),
                                            ),
                                            StatusBadge(
                                                label: _labelStatus(status),
                                                varian: varian),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${sp['pemasok_nama']} · Golongan ${'${sp['golongan'] ?? 'umum'}'.toUpperCase()} · ${sp['jumlah_item'] ?? baris.length} item',
                                          style: TokenTipografi.keterangan,
                                        ),
                                        if (baris.isNotEmpty) ...[
                                          const SizedBox(height: 6),
                                          ...baris.take(3).map((b) => Text(
                                                '• ${b['nama'] ?? '-'} (${b['jumlah']} ${b['satuan'] ?? ''})',
                                                style:
                                                    TokenTipografi.keterangan,
                                              )),
                                          if (baris.length > 3)
                                            Text(
                                              '+ ${baris.length - 3} item lainnya',
                                              style: TokenTipografi.keterangan,
                                            ),
                                        ],
                                        if (status == 'ditandatangani' ||
                                            status == 'dikirim' ||
                                            status == 'diterima_sebagian') ...[
                                          const SizedBox(height: 8),
                                          Text(
                                            status == 'ditandatangani'
                                                ? 'Langkah berikutnya: Bagikan PDF ke PBF, lalu catat di Penerimaan → Dari Surat Pesanan.'
                                                : 'Langkah berikutnya: Saat barang datang, buka Penerimaan → Dari Surat Pesanan.',
                                            style: TokenTipografi.keterangan
                                                .copyWith(
                                                    color: AppColors.primary),
                                          ),
                                        ],
                                        const SizedBox(height: TokenJarak.j3),
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 8,
                                          children: [
                                            if (peran == 'apa' &&
                                                status == 'menunggu_ttd')
                                              TombolPos(
                                                label: 'Tandatangani Apoteker',
                                                penuh: false,
                                                memuat: sedangProses,
                                                onPressed: sedangProses
                                                    ? null
                                                    : () => _tandatangani(sp),
                                              ),
                                            if (status == 'ditandatangani' ||
                                                status == 'disetujui' ||
                                                status == 'dibagikan' ||
                                                status == 'dikirim')
                                              TombolPos(
                                                label: 'Bagikan PDF ke PBF',
                                                ikon: LucideIcons.share2,
                                                jenis: JenisTombol.sekunder,
                                                penuh: false,
                                                memuat: sedangProses,
                                                onPressed: sedangProses
                                                    ? null
                                                    : () => _bagikan(sp),
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }),
                            ],
                          );
                        },
                      ),
                    ),
    );
  }
}
