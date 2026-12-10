import 'dart:convert';
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';
import '../../../app/komponen.dart';
import '../../../app/komponen_v2.dart';
import '../../../app/token.dart';
import '../../../data/logika/import_barang_csv.dart';
import '../../../inti/format.dart';
import '../../../inti/klien_api.dart';

class LayarImportBarangCsv extends ConsumerStatefulWidget {
  const LayarImportBarangCsv({super.key});

  @override
  ConsumerState<LayarImportBarangCsv> createState() =>
      _LayarImportBarangCsvState();
}

class _LayarImportBarangCsvState extends ConsumerState<LayarImportBarangCsv> {
  final _csvCtrl = TextEditingController();
  List<BarisImportBarangCsv> _pratinjau = const [];
  bool _sedangImpor = false;

  @override
  void dispose() {
    _csvCtrl.dispose();
    super.dispose();
  }

  void _prosesPratinjau() {
    setState(() {
      _pratinjau = parseDanValidasiCsvBarang(_csvCtrl.text);
    });
  }

  Future<void> _unduhTemplate() async {
    final bytes = Uint8List.fromList(utf8.encode(templateCsvBarang));
    await Share.shareXFiles(
      [
        XFile.fromData(
          bytes,
          name: 'template-import-barang-pharmapos.csv',
          mimeType: 'text/csv',
        ),
      ],
      text: 'Template Import Barang & Stok Awal PharmaPOS',
    );
  }

  Future<void> _imporBarisValid() async {
    final validList = _pratinjau.where((b) => b.valid).toList();
    final gagalList = _pratinjau.where((b) => !b.valid).toList();
    if (validList.isEmpty) return;

    setState(() => _sedangImpor = true);
    int berhasil = 0;
    final gagalServer = <BarisImportBarangCsv>[...gagalList];
    try {
      final k = ref.read(klienApiProvider);
      for (final b in validList) {
        try {
          await k.kirim(() => k.dio.post('/barang', data: b.kePayloadBarang()));
          berhasil++;
        } catch (e) {
          gagalServer.add(BarisImportBarangCsv(
            nomorBaris: b.nomorBaris,
            nama: b.nama,
            kode: b.kode,
            barcode: b.barcode,
            kategori: b.kategori,
            golongan: b.golongan,
            satuan: b.satuan,
            hargaJual: b.hargaJual,
            hargaBeli: b.hargaBeli,
            stokMinimum: b.stokMinimum,
            nomorBatch: b.nomorBatch,
            tanggalKedaluwarsa: b.tanggalKedaluwarsa,
            jumlahStok: b.jumlahStok,
            galat: ['Gagal disimpan (kemungkinan kode/barcode sudah ada)'],
          ));
        }
      }
      if (!mounted) return;
      await tampilkanDialogPos<void>(
        context: context,
        judul: 'Ringkasan Import Barang',
        isi: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Berhasil ditambahkan: $berhasil barang',
                style: TokenTipografi.tabel.copyWith(
                  color: AppColors.success,
                  fontWeight: FontWeight.w700,
                )),
            const SizedBox(height: 4),
            Text('Dilewati / gagal: ${gagalServer.length} baris',
                style: TokenTipografi.tabel.copyWith(
                  color: gagalServer.isEmpty
                      ? AppColors.textSecondary
                      : AppColors.danger,
                )),
          ],
        ),
        tombol: [
          if (gagalServer.isNotEmpty)
            TombolPos(
              label: 'Unduh Baris Gagal',
              jenis: JenisTombol.sekunder,
              penuh: false,
              onPressed: () async {
                final csv = buatCsvBarisGagal(gagalServer);
                final bytes = Uint8List.fromList(utf8.encode(csv));
                await Share.shareXFiles([
                  XFile.fromData(
                    bytes,
                    name: 'baris-gagal-import.csv',
                    mimeType: 'text/csv',
                  ),
                ]);
              },
            ),
          TombolPos(
            label: 'Selesai',
            penuh: false,
            onPressed: () {
              Navigator.of(context).pop();
              if (berhasil > 0) Navigator.of(context).pop(true);
            },
          ),
        ],
      );
    } finally {
      if (mounted) setState(() => _sedangImpor = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final validCount = _pratinjau.where((b) => b.valid).length;
    final gagalCount = _pratinjau.length - validCount;

    return Scaffold(
      appBar: AppBar(title: const Text('Import Barang (CSV)')),
      body: ListView(
        padding: const EdgeInsets.all(TokenJarak.j4),
        children: [
          Container(
            padding: const EdgeInsets.all(TokenJarak.j3),
            decoration: BoxDecoration(
              color: AppColors.infoBg,
              borderRadius: BorderRadius.circular(TokenRadius.sedang),
              border: Border.all(color: AppColors.info.withValues(alpha: 0.3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Impor Katalog & Stok Awal Sekaligus',
                  style: TokenTipografi.tabel
                      .copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  'Setiap baris valid dengan stok awal akan otomatis mencatat batch dan jurnal saldo awal persediaan (Debit Persediaan, Kredit Modal).',
                  style: TokenTipografi.keterangan,
                ),
              ],
            ),
          ),
          const SizedBox(height: TokenJarak.j3),
          Wrap(
            spacing: TokenJarak.j2,
            runSpacing: TokenJarak.j2,
            children: [
              TombolPos(
                label: 'Unduh Template CSV',
                ikon: LucideIcons.download,
                jenis: JenisTombol.sekunder,
                penuh: false,
                onPressed: _unduhTemplate,
              ),
              TombolPos(
                label: 'Isi Contoh CSV',
                ikon: LucideIcons.fileSpreadsheet,
                jenis: JenisTombol.sekunder,
                penuh: false,
                onPressed: () {
                  _csvCtrl.text = templateCsvBarang;
                  _prosesPratinjau();
                },
              ),
            ],
          ),
          const SizedBox(height: TokenJarak.j3),
          TextField(
            controller: _csvCtrl,
            maxLines: 7,
            style: TokenTipografi.keterangan.copyWith(fontFamily: 'monospace'),
            decoration: const InputDecoration(
              labelText: 'Tempel Isi CSV di Sini',
              hintText:
                  'nama,kode,barcode,kategori,golongan,satuan,harga_jual,harga_beli,stok_minimum,nomor_batch,tanggal_kedaluwarsa,jumlah_stok',
              alignLabelWithHint: true,
            ),
            onChanged: (_) => _prosesPratinjau(),
          ),
          const SizedBox(height: TokenJarak.j3),
          TombolPos(
            label: 'Periksa & Pratinjau',
            ikon: LucideIcons.searchCheck,
            jenis: JenisTombol.sekunder,
            onPressed: _prosesPratinjau,
          ),
          if (_pratinjau.isNotEmpty) ...[
            const SizedBox(height: TokenJarak.j4),
            Wrap(
              spacing: TokenJarak.j2,
              runSpacing: TokenJarak.j2,
              children: [
                StatusBadge(
                  label: '$validCount Valid',
                  varian: VarianStatus.success,
                ),
                if (gagalCount > 0)
                  StatusBadge(
                    label: '$gagalCount Perlu Diperbaiki',
                    varian: VarianStatus.danger,
                  ),
              ],
            ),
            const SizedBox(height: TokenJarak.j3),
            ..._pratinjau.map((b) => Container(
                  margin: const EdgeInsets.only(bottom: TokenJarak.j2),
                  padding: const EdgeInsets.all(TokenJarak.j3),
                  decoration: BoxDecoration(
                    color: b.valid ? AppColors.surface : AppColors.dangerBg,
                    borderRadius: BorderRadius.circular(TokenRadius.sedang),
                    border: Border.all(
                      color: b.valid
                          ? AppColors.border
                          : AppColors.danger.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Baris ${b.nomorBaris} · ${b.kode.isEmpty ? '-' : b.kode} · ${b.nama.isEmpty ? '(tanpa nama)' : b.nama}',
                              style: TokenTipografi.tabel
                                  .copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                          StatusBadge(
                            label: b.valid ? 'Valid' : 'Salah',
                            varian: b.valid
                                ? VarianStatus.success
                                : VarianStatus.danger,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Jual ${formatRupiah(b.hargaJual)} · Beli ${formatRupiah(b.hargaBeli)} · Stok awal ${b.jumlahStok} ${b.satuan}',
                        style: TokenTipografi.keterangan,
                      ),
                      if (!b.valid) ...[
                        const SizedBox(height: 4),
                        Text(
                          b.galat.join(' • '),
                          style: TokenTipografi.keterangan.copyWith(
                            color: AppColors.danger,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                )),
            const SizedBox(height: TokenJarak.j3),
            TombolPos(
              label: _sedangImpor
                  ? 'Mengimpor...'
                  : 'Impor $validCount Baris Valid',
              ikon: LucideIcons.upload,
              memuat: _sedangImpor,
              onPressed: validCount == 0 || _sedangImpor ? null : _imporBarisValid,
            ),
          ],
        ],
      ),
    );
  }
}
