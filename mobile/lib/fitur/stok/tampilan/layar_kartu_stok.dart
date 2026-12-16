import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/komponen.dart';
import '../../../app/komponen_v2.dart';
import '../../../app/token.dart';
import '../../../data/logika/kartu_stok_logika.dart';
import '../../../inti/format.dart';
import '../../../inti/galat.dart';
import '../../../inti/klien_api.dart';
import '../../../inti/konversi.dart';
import '../ekspor_kartu_stok.dart';

/// Halaman Kartu Stok Obat (Permenkes 73/2016) — per obat atau per batch.
/// Tersedia untuk Gudang, Apoteker, dan Owner.
class LayarKartuStok extends ConsumerStatefulWidget {
  final int? barangIdAwal;
  final int? batchIdAwal;
  final String? namaBarangAwal;

  const LayarKartuStok({
    super.key,
    this.barangIdAwal,
    this.batchIdAwal,
    this.namaBarangAwal,
  });

  @override
  ConsumerState<LayarKartuStok> createState() => _LayarKartuStokState();
}

class _LayarKartuStokState extends ConsumerState<LayarKartuStok> {
  final _cariCtrl = TextEditingController();
  bool _memuatBarang = false;
  bool _memuatKartu = false;
  bool _mengekspor = false;
  String? _galat;

  List<Map<String, dynamic>> _daftarBarang = const [];
  int? _barangId;
  int? _batchId;
  String? _jenisFilter;
  late DateTime _dari;
  late DateTime _sampai;

  Map<String, dynamic>? _dataKartu;
  Map<String, dynamic>? _pengaturan;

  @override
  void initState() {
    super.initState();
    final kini = DateTime.now();
    _dari = DateTime(kini.year, kini.month, 1);
    _sampai = DateTime(kini.year, kini.month, kini.day);
    _barangId = widget.barangIdAwal;
    _batchId = widget.batchIdAwal;
    _inisialisasi();
  }

  @override
  void dispose() {
    _cariCtrl.dispose();
    super.dispose();
  }

  String _iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _inisialisasi() async {
    await _muatPengaturan();
    if (_barangId != null) {
      await _muatKartuStok();
    } else {
      await _muatDaftarBarang();
    }
  }

  Future<void> _muatPengaturan() async {
    try {
      final k = ref.read(klienApiProvider);
      final res = await k.kirim(() => k.dio.get('/pengaturan'));
      if (mounted && res.data['data'] is Map) {
        setState(() {
          _pengaturan = Map<String, dynamic>.from(res.data['data'] as Map);
        });
      }
    } catch (e) {
      // Pengaturan kop apotek opsional saat ekspor; jika gagal pakai nilai bawaan.
      debugPrint('[KartuStok] Gagal memuat pengaturan kop: $e');
    }
  }

  Future<void> _muatDaftarBarang({String? q}) async {
    setState(() {
      _memuatBarang = true;
      _galat = null;
    });
    try {
      final k = ref.read(klienApiProvider);
      final res = await k.kirim(
        () => k.dio.get('/barang', queryParameters: {
          if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
        }),
      );
      final list = ((res.data['data'] as List?) ?? const [])
          .cast<Map<String, dynamic>>();
      if (!mounted) return;
      setState(() {
        _daftarBarang = list;
        _memuatBarang = false;
      });
      if (_barangId == null && list.isNotEmpty) {
        _barangId = bacaInt(list.first['id']);
        await _muatKartuStok();
      }
    } on GalatApi catch (e) {
      if (!mounted) return;
      setState(() {
        _galat = e.pesan;
        _memuatBarang = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _galat = 'Gagal memuat daftar obat: $e';
        _memuatBarang = false;
      });
    }
  }

  Future<void> _muatKartuStok() async {
    final bid = _barangId;
    if (bid == null) return;
    setState(() {
      _memuatKartu = true;
      _galat = null;
    });
    try {
      final k = ref.read(klienApiProvider);
      final res = await k.kirim(
        () => k.dio.get('/kartu-stok', queryParameters: {
          'barang_id': bid,
          if (_batchId != null) 'batch_id': _batchId,
          'dari': _iso(_dari),
          'sampai': _iso(_sampai),
          if (_jenisFilter != null && _jenisFilter!.isNotEmpty) 'jenis': _jenisFilter,
        }),
      );
      if (!mounted) return;
      setState(() {
        _dataKartu = Map<String, dynamic>.from(res.data['data'] as Map);
        _memuatKartu = false;
      });
    } on GalatApi catch (e) {
      if (!mounted) return;
      setState(() {
        _galat = e.pesan;
        _memuatKartu = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _galat = 'Gagal memuat kartu stok: $e';
        _memuatKartu = false;
      });
    }
  }

  Future<void> _pilihRentangTanggal() async {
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
    await _muatKartuStok();
  }

  Future<void> _bukaPemilihObat() async {
    if (_daftarBarang.isEmpty) {
      await _muatDaftarBarang();
    }
    if (!mounted) return;
    final dipilih = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => _SheetPilihObatKartuStok(
        awal: _daftarBarang,
        cariCtrl: _cariCtrl,
      ),
    );
    if (dipilih != null) {
      setState(() {
        _barangId = bacaInt(dipilih['id']);
        _batchId = null;
      });
      await _muatKartuStok();
    }
  }

  Future<void> _eksporCsv() async {
    final data = _dataKartu;
    if (data == null || _mengekspor) return;
    setState(() => _mengekspor = true);
    try {
      final csv = buatCsvKartuStok(data);
      final brg = (data['barang'] as Map?) ?? const {};
      final kode = '${brg['kode'] ?? 'obat'}'.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      final bytes = Uint8List.fromList(utf8.encode(csv));
      await Share.shareXFiles(
        [
          XFile.fromData(
            bytes,
            mimeType: 'text/csv',
            name: 'kartu-stok-$kode-${_iso(_dari)}_${_iso(_sampai)}.csv',
          ),
        ],
        subject: 'Kartu Stok ${brg['nama'] ?? ''}',
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengekspor CSV: $e')),
      );
    } finally {
      if (mounted) setState(() => _mengekspor = false);
    }
  }

  Future<void> _eksporPdf() async {
    final data = _dataKartu;
    if (data == null || _mengekspor) return;
    setState(() => _mengekspor = true);
    try {
      final kepala = _pengaturan?['kepala_struk']?.toString() ?? 'Apotek PharmaPOS';
      final barisKepala = kepala.split('\n');
      final bytes = await buatPdfKartuStokBytes(
        data,
        namaApotek: barisKepala.first.trim().isEmpty ? 'Apotek PharmaPOS' : barisKepala.first.trim(),
        alamatApotek: barisKepala.length > 1 ? barisKepala.sublist(1).join(', ') : null,
        namaApj: _pengaturan?['nama_apj']?.toString(),
        nomorSipa: _pengaturan?['nomor_sipa']?.toString(),
      );
      final brg = (data['barang'] as Map?) ?? const {};
      final kode = '${brg['kode'] ?? 'obat'}'.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      await Share.shareXFiles(
        [
          XFile.fromData(
            bytes,
            mimeType: 'application/pdf',
            name: 'kartu-stok-$kode-${_iso(_dari)}_${_iso(_sampai)}.pdf',
          ),
        ],
        subject: 'Kartu Stok ${brg['nama'] ?? ''}',
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengekspor PDF: $e')),
      );
    } finally {
      if (mounted) setState(() => _mengekspor = false);
    }
  }

  Future<void> _bukaDetailDokumen(Map<String, dynamic> baris) async {
    final sumberTipe = baris['sumber_tipe']?.toString();
    final sumberId = baris['sumber_id'];
    final noDok = '${baris['nomor_dokumen'] ?? '-'}';
    final bt = (baris['batch'] as Map?) ?? const {};

    Map<String, dynamic>? detailDok;
    String? errDetail;

    if (sumberTipe != null && sumberId != null) {
      final endpoint = switch (sumberTipe) {
        'penjualan' => '/penjualan/$sumberId/struk',
        'penerimaan' => '/penerimaan/$sumberId',
        'pengajuan' => '/pengajuan-pengurangan/$sumberId',
        'opname' => '/opname/$sumberId',
        _ => null,
      };
      if (endpoint != null) {
        try {
          final k = ref.read(klienApiProvider);
          final res = await k.kirim(() => k.dio.get(endpoint));
          if (res.data['data'] is Map) {
            detailDok = Map<String, dynamic>.from(res.data['data'] as Map);
          }
        } catch (e) {
          errDetail = 'Ringkasan dokumen tidak dapat dimuat ($e).';
        }
      }
    }

    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Detail Dokumen · $noDok',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                _BarisInfo('Jenis Mutasi', '${baris['label_jenis'] ?? baris['jenis']}'),
                _BarisInfo('Tanggal', '${baris['tanggal'] ?? '-'}'),
                _BarisInfo('Batch / ED', '${bt['nomor_batch'] ?? '-'} · ED ${bt['tanggal_kedaluwarsa'] ?? '-'}'),
                _BarisInfo(
                  'Jumlah',
                  bacaInt(baris['masuk']) > 0
                      ? '+${bacaInt(baris['masuk'])} (Masuk)'
                      : '-${bacaInt(baris['keluar'])} (Keluar)',
                ),
                _BarisInfo('Sisa Setelah Mutasi', '${bacaInt(baris['sisa'])}'),
                _BarisInfo('Petugas', '${baris['pengguna'] ?? '-'}'),
                _BarisInfo('Keterangan', '${baris['keterangan'] ?? '-'}'),
                if (baris['jenis'] == 'penjualan')
                  _BarisInfo(
                    'Status FEFO',
                    bacaBool(baris['sesuai_fefo'], bawaan: true)
                        ? 'Sesuai FEFO (ED terdekat)'
                        : 'Bukan FEFO — ${baris['alasan_bukan_fefo'] ?? 'Tanpa alasan'}',
                  ),
                if (detailDok != null) ...[
                  const Divider(height: 20),
                  Text(
                    'Ringkasan Sumber (${sumberTipe ?? '-'})',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  if (detailDok['total'] != null)
                    _BarisInfo('Total Nilai', formatRupiah(bacaInt(detailDok['total']))),
                  if (detailDok['cara_bayar'] != null)
                    _BarisInfo('Cara Bayar', '${detailDok['cara_bayar']}'.toUpperCase()),
                  if (detailDok['nomor_faktur'] != null)
                    _BarisInfo('No. Faktur PBF', '${detailDok['nomor_faktur']}'),
                  if (detailDok['alasan'] != null)
                    _BarisInfo('Alasan', '${detailDok['alasan']}'),
                  if (detailDok['status'] != null)
                    _BarisInfo('Status', '${detailDok['status']}'),
                ],
                if (errDetail != null) ...[
                  const SizedBox(height: 8),
                  Text(errDetail, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _dataKartu;
    final brg = (data?['barang'] as Map?)?.cast<String, dynamic>();
    final ringkasan = (data?['ringkasan'] as Map?)?.cast<String, dynamic>();
    final batches = ((data?['batches'] as List?) ?? const []).cast<Map<String, dynamic>>();
    final baris = ((data?['baris'] as List?) ?? const []).cast<Map<String, dynamic>>();
    final statusIntegritas = data?['status_integritas']?.toString() ?? 'cocok';
    final judulObat = brg?['nama']?.toString() ?? widget.namaBarangAwal ?? 'Kartu Stok';

    return Scaffold(
      appBar: AppBarPharma(
        peranLabel: 'KARTU STOK',
        subjudul: brg != null ? '${brg['kode']} · $judulObat' : 'Permenkes 73/2016',
        aksiTambahan: data != null
            ? [
                IconButton(
                  tooltip: 'Unduh PDF',
                  onPressed: _mengekspor ? null : _eksporPdf,
                  icon: const Icon(LucideIcons.fileText),
                ),
                IconButton(
                  tooltip: 'Unduh CSV',
                  onPressed: _mengekspor ? null : _eksporCsv,
                  icon: const Icon(LucideIcons.download),
                ),
              ]
            : const [],
      ),
      body: RefreshIndicator(
        onRefresh: _muatKartuStok,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Pemilih obat
            Card(
              child: ListTile(
                leading: const Icon(LucideIcons.pill, color: AppColors.primary),
                title: Text(
                  brg != null ? '${brg['nama']}' : 'Pilih Obat untuk Melihat Kartu Stok',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: brg != null
                    ? Text(
                        '${brg['kode']} · ${brg['golongan']} · ${brg['satuan']} · Rak: ${brg['lokasi_rak'] ?? '-'}',
                      )
                    : const Text('Ketuk untuk mencari obat'),
                trailing: TextButton.icon(
                  onPressed: _bukaPemilihObat,
                  icon: const Icon(LucideIcons.search, size: 16),
                  label: const Text('Ganti'),
                ),
                onTap: _bukaPemilihObat,
              ),
            ),
            const SizedBox(height: 12),

            if (_galat != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.dangerBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.danger),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Gagal Memuat Kartu Stok',
                      style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.danger),
                    ),
                    const SizedBox(height: 4),
                    Text(_galat!),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              ElevatedButton.icon(
                onPressed: _barangId == null ? () => _muatDaftarBarang() : _muatKartuStok,
                icon: const Icon(LucideIcons.refreshCw, size: 16),
                label: const Text('Coba Lagi'),
              ),
            ] else if (_memuatBarang || _memuatKartu) ...[
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              ),
            ] else if (data == null) ...[
              KeadaanKosong(
                ikon: LucideIcons.clipboardList,
                judul: 'Belum Ada Obat Dipilih',
                deskripsi: 'Pilih obat untuk melihat riwayat masuk, keluar, dan sisa stok.',
                labelAksi: 'Pilih Obat',
                onAksi: _bukaPemilihObat,
              ),
            ] else ...[
              // Peringatan Integritas jika tidak cocok
              if (statusIntegritas != 'cocok') ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: AppColors.dangerBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.danger),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(LucideIcons.triangleAlert, color: AppColors.danger, size: 20),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Peringatan: Kartu stok tidak cocok dengan stok sistem!',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.danger,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Lakukan stok opname untuk mencocokkan fisik rak dengan catatan sistem.',
                        style: TextStyle(fontSize: 13),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () => context.push('/opname'),
                        icon: const Icon(LucideIcons.clipboardCheck, size: 16),
                        label: const Text('Buka Stok Opname'),
                      ),
                    ],
                  ),
                ),
              ],

              // Ringkasan 3 KPI
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _ChipRingkasan(
                    label: 'Stok Sistem',
                    nilai: '${bacaInt(ringkasan?['stok_sistem'])} ${brg?['satuan'] ?? ''}',
                    warna: AppColors.primary,
                  ),
                  _ChipRingkasan(
                    label: 'Batch Aktif',
                    nilai: '${bacaInt(ringkasan?['jumlah_batch_aktif'])} batch',
                    warna: AppColors.info,
                  ),
                  _ChipRingkasan(
                    label: 'ED Terdekat',
                    nilai: '${ringkasan?['ed_terdekat'] ?? '-'}',
                    warna: AppColors.warning,
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Filter: Batch, Periode, Jenis Mutasi
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DropdownButtonFormField<int?>(
                        initialValue: _batchId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Pilih Batch (Urut FEFO)',
                          isDense: true,
                        ),
                        items: [
                          const DropdownMenuItem<int?>(
                            value: null,
                            child: Text('Semua batch (gabungan per obat)'),
                          ),
                          ...batches.map((b) => DropdownMenuItem<int?>(
                                value: bacaInt(b['id']),
                                child: Text(
                                  '${b['nomor_batch']} · ED ${b['tanggal_kedaluwarsa']} (Stok: ${b['stok']})',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              )),
                        ],
                        onChanged: (v) {
                          setState(() => _batchId = v);
                          _muatKartuStok();
                        },
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          OutlinedButton.icon(
                            onPressed: _pilihRentangTanggal,
                            icon: const Icon(LucideIcons.calendar, size: 16),
                            label: Text('${_iso(_dari)} s.d. ${_iso(_sampai)}'),
                          ),
                          SizedBox(
                            width: 190,
                            child: DropdownButtonFormField<String?>(
                              initialValue: _jenisFilter,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Jenis Mutasi',
                                isDense: true,
                              ),
                              items: [
                                const DropdownMenuItem<String?>(
                                  value: null,
                                  child: Text('Semua jenis'),
                                ),
                                ...daftarJenisMutasiKanonik.map(
                                  (j) => DropdownMenuItem<String?>(
                                    value: j,
                                    child: Text(labelJenisMutasi(j)),
                                  ),
                                ),
                              ],
                              onChanged: (v) {
                                setState(() => _jenisFilter = v);
                                _muatKartuStok();
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ElevatedButton.icon(
                            onPressed: _mengekspor ? null : _eksporPdf,
                            icon: const Icon(LucideIcons.fileText, size: 16),
                            label: const Text('Unduh PDF'),
                          ),
                          OutlinedButton.icon(
                            onPressed: _mengekspor ? null : _eksporCsv,
                            icon: const Icon(LucideIcons.download, size: 16),
                            label: const Text('Unduh CSV'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Isi Kartu Stok: Tabel (lebar >= 720) atau Kartu Bertumpuk (HP)
              LayoutBuilder(
                builder: (ctx, c) {
                  final saldoAwal = bacaInt(data['saldo_awal_periode']);
                  final saldoAkhir = bacaInt(data['saldo_akhir_periode']);
                  if (c.maxWidth >= 720) {
                    return _TabelKartuStokLebar(
                      saldoAwal: saldoAwal,
                      saldoAkhir: saldoAkhir,
                      baris: baris,
                      onKetukBaris: _bukaDetailDokumen,
                    );
                  }
                  return _DaftarKartuStokMobile(
                    saldoAwal: saldoAwal,
                    saldoAkhir: saldoAkhir,
                    baris: baris,
                    tampilkanBadgeFefo: _batchId == null,
                    onKetukBaris: _bukaDetailDokumen,
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ChipRingkasan extends StatelessWidget {
  final String label;
  final String nilai;
  final Color warna;

  const _ChipRingkasan({
    required this.label,
    required this.nilai,
    required this.warna,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
          Text(nilai, style: TextStyle(fontWeight: FontWeight.w700, color: warna)),
        ],
      ),
    );
  }
}

class _DaftarKartuStokMobile extends StatelessWidget {
  final int saldoAwal;
  final int saldoAkhir;
  final List<Map<String, dynamic>> baris;
  final bool tampilkanBadgeFefo;
  final void Function(Map<String, dynamic>) onKetukBaris;

  const _DaftarKartuStokMobile({
    required this.saldoAwal,
    required this.saldoAkhir,
    required this.baris,
    required this.tampilkanBadgeFefo,
    required this.onKetukBaris,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _KartuSaldoRingkas(judul: 'Saldo awal periode', nilai: saldoAwal),
        const SizedBox(height: 8),
        if (baris.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(
              child: Text(
                'Belum ada mutasi pada periode ini.',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ),
          )
        else
          ...baris.map((r) {
            final bt = (r['batch'] as Map?) ?? const {};
            final masuk = bacaInt(r['masuk']);
            final keluar = bacaInt(r['keluar']);
            final sisa = bacaInt(r['sisa']);
            final sesuaiFefo = bacaBool(r['sesuai_fefo'], bawaan: true);
            final alasanBukanFefo = r['alasan_bukan_fefo']?.toString();
            final adalahPenjualan = r['jenis'] == 'penjualan';

            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => onKetukBaris(r),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            '${r['tanggal'] ?? '-'}',
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          ),
                          Text(
                            '· ${r['nomor_dokumen'] ?? '-'}',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                          ChipStatus(
                            label: '${r['label_jenis'] ?? r['jenis']}',
                            varian: masuk > 0 ? VarianStatus.success : VarianStatus.warning,
                            padat: true,
                          ),
                          if (adalahPenjualan && tampilkanBadgeFefo)
                            ChipStatus(
                              label: sesuaiFefo ? 'Sesuai FEFO' : 'Bukan FEFO',
                              varian: sesuaiFefo ? VarianStatus.success : VarianStatus.danger,
                              padat: true,
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${r['keterangan'] ?? '-'}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      if (adalahPenjualan &&
                          !sesuaiFefo &&
                          alasanBukanFefo != null &&
                          alasanBukanFefo.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Alasan bukan FEFO: $alasanBukanFefo',
                          style: const TextStyle(fontSize: 12, color: AppColors.danger),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: _KolomAngka(
                              label: 'Masuk',
                              nilai: masuk > 0 ? '+$masuk' : '-',
                              warna: masuk > 0 ? AppColors.success : AppColors.textSecondary,
                            ),
                          ),
                          Expanded(
                            child: _KolomAngka(
                              label: 'Keluar',
                              nilai: keluar > 0 ? '-$keluar' : '-',
                              warna: keluar > 0 ? AppColors.danger : AppColors.textSecondary,
                            ),
                          ),
                          Expanded(
                            child: _KolomAngka(
                              label: 'Sisa',
                              nilai: '$sisa',
                              warna: AppColors.primary,
                              tebal: true,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Batch ${bt['nomor_batch'] ?? '-'} · ED ${bt['tanggal_kedaluwarsa'] ?? '-'} · Petugas: ${r['pengguna'] ?? '-'}',
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        const SizedBox(height: 4),
        _KartuSaldoRingkas(judul: 'Saldo akhir', nilai: saldoAkhir, menonjol: true),
      ],
    );
  }
}

class _KolomAngka extends StatelessWidget {
  final String label;
  final String nilai;
  final Color warna;
  final bool tebal;

  const _KolomAngka({
    required this.label,
    required this.nilai,
    required this.warna,
    this.tebal = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
        Text(
          nilai,
          style: TextStyle(
            fontSize: 14,
            fontWeight: tebal ? FontWeight.w800 : FontWeight.w600,
            color: warna,
          ),
        ),
      ],
    );
  }
}

class _KartuSaldoRingkas extends StatelessWidget {
  final String judul;
  final int nilai;
  final bool menonjol;

  const _KartuSaldoRingkas({
    required this.judul,
    required this.nilai,
    this.menonjol = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: menonjol ? AppColors.primary.withValues(alpha: 0.1) : AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: menonjol ? AppColors.primary : AppColors.border,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              judul,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: menonjol ? AppColors.primary : AppColors.textPrimary,
              ),
            ),
          ),
          Text(
            'Sisa: $nilai',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: menonjol ? AppColors.primary : AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _TabelKartuStokLebar extends StatelessWidget {
  final int saldoAwal;
  final int saldoAkhir;
  final List<Map<String, dynamic>> baris;
  final void Function(Map<String, dynamic>) onKetukBaris;

  const _TabelKartuStokLebar({
    required this.saldoAwal,
    required this.saldoAkhir,
    required this.baris,
    required this.onKetukBaris,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: const [
            DataColumn(label: Text('Tanggal')),
            DataColumn(label: Text('No. Dokumen')),
            DataColumn(label: Text('Keterangan')),
            DataColumn(label: Text('Batch / ED')),
            DataColumn(label: Text('Masuk'), numeric: true),
            DataColumn(label: Text('Keluar'), numeric: true),
            DataColumn(label: Text('Sisa'), numeric: true),
            DataColumn(label: Text('Petugas')),
          ],
          rows: [
            DataRow(
              cells: [
                const DataCell(Text('-')),
                const DataCell(Text('-')),
                const DataCell(Text('Saldo awal periode', style: TextStyle(fontWeight: FontWeight.w700))),
                const DataCell(Text('-')),
                const DataCell(Text('-')),
                const DataCell(Text('-')),
                DataCell(Text('$saldoAwal', style: const TextStyle(fontWeight: FontWeight.w700))),
                const DataCell(Text('-')),
              ],
            ),
            ...baris.map((r) {
              final bt = (r['batch'] as Map?) ?? const {};
              final masuk = bacaInt(r['masuk']);
              final keluar = bacaInt(r['keluar']);
              final sesuai = bacaBool(r['sesuai_fefo'], bawaan: true);
              return DataRow(
                onSelectChanged: (_) => onKetukBaris(r),
                cells: [
                  DataCell(Text('${r['tanggal'] ?? '-'}')),
                  DataCell(Text('${r['nomor_dokumen'] ?? '-'}')),
                  DataCell(Text(
                    r['jenis'] == 'penjualan' && !sesuai
                        ? '${r['keterangan'] ?? '-'} [Bukan FEFO: ${r['alasan_bukan_fefo'] ?? '-'}]'
                        : '${r['keterangan'] ?? '-'}',
                  )),
                  DataCell(Text('${bt['nomor_batch'] ?? '-'} · ED ${bt['tanggal_kedaluwarsa'] ?? '-'}')),
                  DataCell(Text(masuk > 0 ? '+$masuk' : '-')),
                  DataCell(Text(keluar > 0 ? '-$keluar' : '-')),
                  DataCell(Text('${bacaInt(r['sisa'])}', style: const TextStyle(fontWeight: FontWeight.w700))),
                  DataCell(Text('${r['pengguna'] ?? '-'}')),
                ],
              );
            }),
            DataRow(
              cells: [
                const DataCell(Text('-')),
                const DataCell(Text('-')),
                const DataCell(Text('Saldo akhir', style: TextStyle(fontWeight: FontWeight.w800))),
                const DataCell(Text('-')),
                const DataCell(Text('-')),
                const DataCell(Text('-')),
                DataCell(Text('$saldoAkhir', style: const TextStyle(fontWeight: FontWeight.w800))),
                const DataCell(Text('-')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _BarisInfo extends StatelessWidget {
  final String label;
  final String nilai;

  const _BarisInfo(this.label, this.nilai);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(label, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
          ),
          Expanded(
            child: Text(nilai, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          ),
        ],
      ),
    );
  }
}

class _SheetPilihObatKartuStok extends StatefulWidget {
  final List<Map<String, dynamic>> awal;
  final TextEditingController cariCtrl;

  const _SheetPilihObatKartuStok({
    required this.awal,
    required this.cariCtrl,
  });

  @override
  State<_SheetPilihObatKartuStok> createState() => _SheetPilihObatKartuStokState();
}

class _SheetPilihObatKartuStokState extends State<_SheetPilihObatKartuStok> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final terfilter = widget.awal.where((b) {
      if (_q.isEmpty) return true;
      final nama = '${b['nama'] ?? ''}'.toLowerCase();
      final kode = '${b['kode'] ?? ''}'.toLowerCase();
      return nama.contains(_q) || kode.contains(_q);
    }).toList();

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.7,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: TextField(
                controller: widget.cariCtrl,
                decoration: const InputDecoration(
                  prefixIcon: Icon(LucideIcons.search),
                  hintText: 'Cari nama atau kode obat...',
                ),
                onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
              ),
            ),
            Expanded(
              child: ListView.separated(
                itemCount: terfilter.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (ctx, i) {
                  final b = terfilter[i];
                  return ListTile(
                    title: Text('${b['nama'] ?? '-'}', style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text('${b['kode'] ?? '-'} · Stok: ${b['stok_total'] ?? 0} ${b['satuan'] ?? ''}'),
                    onTap: () => Navigator.of(ctx).pop(b),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
