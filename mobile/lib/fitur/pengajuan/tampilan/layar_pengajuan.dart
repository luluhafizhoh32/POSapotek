import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:uuid/uuid.dart';
import '../../../app/komponen.dart';
import '../../../app/komponen_v2.dart';
import '../../../app/token.dart';
import '../../../inti/antrean.dart';
import '../../../inti/aturan_isian.dart';
import '../../../inti/format.dart';
import '../../../inti/galat.dart';
import '../../../inti/klien_api.dart';
import '../../../inti/pemilih_foto.dart';
import '../../../inti/sesi.dart';

class LayarDaftarPengajuan extends ConsumerStatefulWidget {
  const LayarDaftarPengajuan({super.key});

  @override
  ConsumerState<LayarDaftarPengajuan> createState() =>
      _LayarDaftarPengajuanState();
}

class _LayarDaftarPengajuanState extends ConsumerState<LayarDaftarPengajuan> {
  List<Map<String, dynamic>> _daftar = [];
  bool _memuat = true;
  String _filterStatus = 'semua';

  @override
  void initState() {
    super.initState();
    Future.microtask(_muat);
  }

  Future<void> _muat() async {
    setState(() => _memuat = true);
    try {
      final k = ref.read(klienApiProvider);
      final res = await k.kirim(() => k.dio.get('/pengajuan-pengurangan'));
      if (mounted) {
        setState(() =>
            _daftar = (res.data['data'] as List).cast<Map<String, dynamic>>());
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  bool _adalahDisahkan(String s) => s == 'disetujui' || s == 'disahkan';
  bool _adalahDitolak(String s) => s == 'ditolak' || s == 'dikembalikan';

  @override
  Widget build(BuildContext context) {
    final peran = ref.watch(sesiProvider).pengguna?.peran;
    final jumlahMenunggu =
        _daftar.where((e) => e['status'] == 'menunggu').length;
    final jumlahDisahkan =
        _daftar.where((e) => _adalahDisahkan('${e['status']}')).length;
    final jumlahDitolak =
        _daftar.where((e) => _adalahDitolak('${e['status']}')).length;

    final tersaring = _daftar.where((e) {
      final s = '${e['status']}';
      if (_filterStatus == 'menunggu') return s == 'menunggu';
      if (_filterStatus == 'disahkan') return _adalahDisahkan(s);
      if (_filterStatus == 'ditolak') return _adalahDitolak(s);
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(peran == 'apa'
            ? 'Pengesahan Pengurangan'
            : 'Pengajuan Pengurangan'),
        actions: [
          if (peran == 'staf_gudang')
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextButton.icon(
                onPressed: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const LayarBuatPengajuan()),
                  );
                  _muat();
                },
                icon: const Icon(LucideIcons.plus, size: 17),
                label: const Text('Ajukan'),
              ),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _muat,
        child: _memuat
            ? const SkeletonLoader()
            : PageContainer(
                maxWidth: 880,
                child: ListView(
                  children: [
                    // Ringkasan 3 kartu status
                    Row(
                      children: [
                        Expanded(
                          child: _KartuRingkasanStatus(
                            label: 'Menunggu',
                            jumlah: jumlahMenunggu,
                            warna: AppColors.warning,
                            latar: AppColors.warningBg,
                            aktif: _filterStatus == 'menunggu',
                            onTap: () => setState(() => _filterStatus =
                                _filterStatus == 'menunggu'
                                    ? 'semua'
                                    : 'menunggu'),
                          ),
                        ),
                        const SizedBox(width: TokenJarak.j2),
                        Expanded(
                          child: _KartuRingkasanStatus(
                            label: 'Disahkan',
                            jumlah: jumlahDisahkan,
                            warna: AppColors.success,
                            latar: AppColors.successBg,
                            aktif: _filterStatus == 'disahkan',
                            onTap: () => setState(() => _filterStatus =
                                _filterStatus == 'disahkan'
                                    ? 'semua'
                                    : 'disahkan'),
                          ),
                        ),
                        const SizedBox(width: TokenJarak.j2),
                        Expanded(
                          child: _KartuRingkasanStatus(
                            label: 'Ditolak',
                            jumlah: jumlahDitolak,
                            warna: AppColors.danger,
                            latar: AppColors.dangerBg,
                            aktif: _filterStatus == 'ditolak',
                            onTap: () => setState(() => _filterStatus =
                                _filterStatus == 'ditolak'
                                    ? 'semua'
                                    : 'ditolak'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: TokenJarak.j3),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          ('semua', 'Semua (${_daftar.length})'),
                          ('menunggu', 'Menunggu ($jumlahMenunggu)'),
                          ('disahkan', 'Disahkan ($jumlahDisahkan)'),
                          ('ditolak', 'Ditolak ($jumlahDitolak)'),
                        ].map((f) {
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(f.$2),
                              selected: _filterStatus == f.$1,
                              selectedColor: AppColors.primaryTint,
                              onSelected: (_) =>
                                  setState(() => _filterStatus = f.$1),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: TokenJarak.j3),
                    if (tersaring.isEmpty)
                      KeadaanKosong(
                        ikon: LucideIcons.clipboardCheck,
                        judul: _daftar.isEmpty
                            ? 'Belum ada pengajuan pengurangan'
                            : 'Tidak ada pengajuan di kategori ini',
                        deskripsi: peran == 'staf_gudang'
                            ? 'Ajukan pengurangan stok untuk barang rusak, kedaluwarsa, hilang, atau retur ke PBF.'
                            : 'Pengajuan pengurangan stok dari gudang atau hasil opname akan muncul di sini untuk disahkan.',
                        labelAksi: peran == 'staf_gudang'
                            ? 'Ajukan Pengurangan'
                            : null,
                        onAksi: peran == 'staf_gudang'
                            ? () async {
                                await Navigator.of(context).push(
                                  MaterialPageRoute(
                                      builder: (_) =>
                                          const LayarBuatPengajuan()),
                                );
                                _muat();
                              }
                            : null,
                      )
                    else
                      ...tersaring.map((p) {
                        final status = '${p['status']}';
                        final (warnaIkon, latarIkon, ikon) = switch (status) {
                          'menunggu' => (
                              AppColors.warning,
                              AppColors.warningBg,
                              LucideIcons.clock
                            ),
                          'disetujui' || 'disahkan' => (
                              AppColors.success,
                              AppColors.successBg,
                              LucideIcons.checkCircle2
                            ),
                          _ => (
                              AppColors.danger,
                              AppColors.dangerBg,
                              LucideIcons.xCircle
                            ),
                        };
                        final pengaju = (p['dibuat_oleh_nama'] as String?) ??
                            (p['pengaju_nama'] as String?) ??
                            'Staf Gudang';
                        final tgl = p['dibuat_pada'] ?? p['tanggal'];

                        return Padding(
                          padding:
                              const EdgeInsets.only(bottom: TokenJarak.j2),
                          child: KartuDaftar(
                            ikon: ikon,
                            warnaIkon: warnaIkon,
                            latarIkon: latarIkon,
                            judul: labelAlasanPengurangan('${p['alasan']}'),
                            subjudul:
                                '${p['jumlah_baris']} batch · ${formatRupiah((p['nilai_total'] as num).toInt())}',
                            meta: [
                              '${p['nomor']}',
                              pengaju,
                              if (tgl != null) formatTanggalPendek(tgl),
                            ],
                            status: ChipStatus.dariKode(
                              status,
                              labelKustom: _adalahDisahkan(status)
                                  ? 'Disahkan'
                                  : null,
                              padat: true,
                            ),
                            onTap: () async {
                              await Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => LayarDetailPengajuan(
                                    pengajuanId: (p['id'] as num).toInt(),
                                  ),
                                ),
                              );
                              _muat();
                            },
                          ),
                        );
                      }),
                  ],
                ),
              ),
      ),
    );
  }
}

class _KartuRingkasanStatus extends StatelessWidget {
  final String label;
  final int jumlah;
  final Color warna;
  final Color latar;
  final bool aktif;
  final VoidCallback onTap;

  const _KartuRingkasanStatus({
    required this.label,
    required this.jumlah,
    required this.warna,
    required this.latar,
    required this.aktif,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: aktif ? latar : AppColors.surface,
      borderRadius: BorderRadius.circular(TokenRadius.sedang),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(TokenRadius.sedang),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(TokenRadius.sedang),
            border: Border.all(
              color: aktif ? warna : AppColors.border,
              width: aktif ? 1.5 : 1,
            ),
            boxShadow: AppShadows.card,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$jumlah',
                style: TokenTipografi.angkaTabular(TokenTipografi.judul)
                    .copyWith(color: warna),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TokenTipografi.keterangan.copyWith(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class LayarBuatPengajuan extends ConsumerStatefulWidget {
  final String? alasanAwal;
  final int? batchIdAwal;
  final int? jumlahAwal;

  const LayarBuatPengajuan({
    super.key,
    this.alasanAwal,
    this.batchIdAwal,
    this.jumlahAwal,
  });

  @override
  ConsumerState<LayarBuatPengajuan> createState() => _LayarBuatPengajuanState();
}

class _LayarBuatPengajuanState extends ConsumerState<LayarBuatPengajuan> {
  late String _alasan;
  final _ketCtrl = TextEditingController();
  List<Map<String, dynamic>> _daftarBarang = [];
  List<Map<String, dynamic>> _daftarBatch = [];
  List<Map<String, dynamic>> _pemasok = [];

  Map<String, dynamic>? _barangTerpilih;
  Map<String, dynamic>? _batchTerpilih;
  int? _batchIdManual;
  int _jumlah = 1;
  Map<String, dynamic>? _pemasokTerpilih;

  String? _fotoPath;
  final String _kunciIdempoten = const Uuid().v4();
  bool _memuat = false;
  bool _selesai = false;
  String? _pesanGalat;

  static const _opsiAlasan = [
    'kedaluwarsa',
    'rusak',
    'hilang',
    'retur_pbf',
    'lainnya',
  ];

  @override
  void initState() {
    super.initState();
    _alasan = widget.alasanAwal ?? 'kedaluwarsa';
    _batchIdManual = widget.batchIdAwal;
    if (widget.jumlahAwal != null && widget.jumlahAwal! > 0) {
      _jumlah = widget.jumlahAwal!;
    }
    Future.microtask(_muatMaster);
  }

  Future<void> _muatMaster() async {
    try {
      final k = ref.read(klienApiProvider);
      final resP = await k.kirim(
          () => k.dio.get('/pemasok', queryParameters: {'per_halaman': 100}));
      final resB = await k.kirim(
          () => k.dio.get('/barang', queryParameters: {'per_halaman': 100}));
      if (mounted) {
        setState(() {
          _pemasok =
              (resP.data['data'] as List).cast<Map<String, dynamic>>();
          _daftarBarang =
              (resB.data['data'] as List).cast<Map<String, dynamic>>();
        });
      }
    } catch (_) {}
  }

  Future<void> _muatBatchBarang(int barangId) async {
    try {
      final k = ref.read(klienApiProvider);
      final res = await k.kirim(() => k.dio.get('/barang/$barangId/batch'));
      if (mounted) {
        final list = (res.data['data'] as List)
            .cast<Map<String, dynamic>>()
            .where((b) => ((b['stok'] as num?)?.toInt() ?? 0) > 0)
            .toList();
        setState(() {
          _daftarBatch = list;
          _batchTerpilih = list.isNotEmpty ? list.first : null;
          _batchIdManual = null;
          if (_batchTerpilih != null) {
            final maks = (_batchTerpilih!['stok'] as num).toInt();
            if (_jumlah > maks) _jumlah = maks;
          }
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _ketCtrl.dispose();
    super.dispose();
  }

  Future<void> _ajukan() async {
    final batchId =
        (_batchTerpilih?['id'] as num?)?.toInt() ?? _batchIdManual;
    if (batchId == null) {
      setState(() => _pesanGalat = 'Pilih barang dan batch terlebih dahulu.');
      return;
    }
    if (_jumlah <= 0) {
      setState(() => _pesanGalat = 'Jumlah pengurangan harus lebih dari 0.');
      return;
    }
    if (_alasan == 'retur_pbf' && _pemasokTerpilih == null) {
      setState(() => _pesanGalat = 'Pilih pemasok tujuan retur PBF.');
      return;
    }

    setState(() {
      _memuat = true;
      _pesanGalat = null;
    });

    final payload = {
      'alasan': _alasan,
      if (_alasan == 'retur_pbf' && _pemasokTerpilih != null)
        'pemasok_id': (_pemasokTerpilih!['id'] as num).toInt(),
      'baris': [
        {
          'batch_id': batchId,
          'jumlah': _jumlah,
          if (_ketCtrl.text.trim().isNotEmpty)
            'keterangan': _ketCtrl.text.trim(),
        },
      ],
    };

    try {
      final k = ref.read(klienApiProvider);
      if (_fotoPath != null) {
        final xfile = XFile(_fotoPath!);
        final bytes = await xfile.readAsBytes();
        final form = FormData.fromMap({
          'jenis': 'bukti_pengurangan',
          'berkas': MultipartFile.fromBytes(
            bytes,
            filename: xfile.name.isNotEmpty ? xfile.name : 'bukti.jpg',
          ),
        });
        final up = await k.kirim(() => k.dio.post('/lampiran', data: form));
        payload['lampiran_id'] =
            (up.data['data'] as Map<String, dynamic>)['id'] as String;
      }

      await k.kirim(
        () => k.dio.post(
          '/pengajuan-pengurangan',
          data: payload,
          options: Options(headers: {'X-Idempotency-Key': _kunciIdempoten}),
        ),
      );
      if (mounted) {
        setState(() => _selesai = true);
      }
    } on GalatApi catch (g) {
      if (g.adalahGalatJaringan) {
        await ref.read(antreanProvider.notifier).masukkan(
              jenis: 'pengajuan_pengurangan',
              kunciIdempoten: _kunciIdempoten,
              payload: payload,
              lampiranPath: _fotoPath,
              lampiranJenis: _fotoPath != null ? 'bukti_pengurangan' : null,
            );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Offline: pengajuan masuk antrean kirim.'),
            ),
          );
          Navigator.of(context).pop();
        }
      } else {
        if (mounted) setState(() => _pesanGalat = g.pesan);
      }
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_selesai) {
      final namaObat = _barangTerpilih?['nama'] ?? 'Batch #$_batchIdManual';
      return Scaffold(
        appBar: AppBar(title: const Text('Pengajuan Terkirim')),
        body: RingkasanHasil(
          judul: 'Pengajuan Pengurangan Terkirim',
          subjudul: 'Menunggu pemeriksaan dan pengesahan oleh Apoteker.',
          daftarDampak: [
            DampakHasil(
              ikon: LucideIcons.clock,
              warna: AppColors.warning,
              teks:
                  '$namaObat · Pengurangan $_jumlah ${_barangTerpilih?['satuan'] ?? 'unit'} (${labelAlasanPengurangan(_alasan)})',
            ),
            const DampakHasil(
              ikon: LucideIcons.info,
              warna: AppColors.info,
              teks:
                  'Stok gudang belum berkurang sebelum pengajuan disahkan oleh Apoteker.',
            ),
          ],
          labelUtama: 'Kembali ke Daftar Pengajuan',
          onUtama: () => Navigator.of(context).pop(),
        ),
      );
    }

    final stokBatch = (_batchTerpilih?['stok'] as num?)?.toInt();

    return Scaffold(
      appBar: AppBar(title: const Text('Ajukan Pengurangan Stok')),
      body: PageContainer(
        maxWidth: 680,
        child: ListView(
          children: [
            if (_pesanGalat != null) ...[
              PesanPos(jenis: JenisPesan.bahaya, teks: _pesanGalat!),
              const SizedBox(height: TokenJarak.j3),
            ],
            Container(
              padding: const EdgeInsets.all(TokenJarak.j4),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(TokenRadius.sedang),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Alasan Pengurangan', style: TokenTipografi.subjudul),
                  const SizedBox(height: TokenJarak.j2),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _opsiAlasan.map((kode) {
                      return ChoiceChip(
                        label: Text(labelAlasanPengurangan(kode)),
                        selected: _alasan == kode,
                        selectedColor: AppColors.primaryTint,
                        onSelected: (_) => setState(() => _alasan = kode),
                      );
                    }).toList(),
                  ),
                  if (_alasan == 'retur_pbf') ...[
                    const SizedBox(height: TokenJarak.j3),
                    PilihDariDaftar<Map<String, dynamic>>(
                      label: 'Pemasok (PBF) Tujuan Retur',
                      hint: 'Pilih pemasok...',
                      ikon: LucideIcons.truck,
                      daftar: _pemasok,
                      nilaiTerpilih: _pemasokTerpilih,
                      labelItem: (p) => '${p['nama']}',
                      subjudulItem: (p) => (p['telepon'] as String?) ?? '',
                      onPilih: (p) => setState(() => _pemasokTerpilih = p),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: TokenJarak.j3),
            Container(
              padding: const EdgeInsets.all(TokenJarak.j4),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(TokenRadius.sedang),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Barang & Batch', style: TokenTipografi.subjudul),
                  const SizedBox(height: TokenJarak.j3),
                  if (_batchIdManual != null && _barangTerpilih == null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.primaryTint,
                        borderRadius: BorderRadius.circular(TokenRadius.kecil),
                      ),
                      child: Row(
                        children: [
                          const Icon(LucideIcons.package,
                              size: 18, color: AppColors.primary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Batch terpilih dari FEFO (ID #$_batchIdManual)',
                              style: TokenTipografi.tabel
                                  .copyWith(fontWeight: FontWeight.w600),
                            ),
                          ),
                          TextButton(
                            onPressed: () =>
                                setState(() => _batchIdManual = null),
                            child: const Text('Ganti'),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    PilihDariDaftar<Map<String, dynamic>>(
                      label: 'Pilih Obat / Barang',
                      hint: 'Cari nama obat...',
                      ikon: LucideIcons.pill,
                      daftar: _daftarBarang,
                      nilaiTerpilih: _barangTerpilih,
                      labelItem: (b) => '${b['nama']}',
                      subjudulItem: (b) =>
                          'Stok ${b['stok_total'] ?? 0} ${b['satuan'] ?? ''}',
                      onPilih: (b) {
                        setState(() {
                          _barangTerpilih = b;
                          _daftarBatch = [];
                          _batchTerpilih = null;
                        });
                        _muatBatchBarang((b['id'] as num).toInt());
                      },
                    ),
                    if (_barangTerpilih != null) ...[
                      const SizedBox(height: TokenJarak.j3),
                      PilihDariDaftar<Map<String, dynamic>>(
                        label: 'Pilih Batch',
                        hint: _daftarBatch.isEmpty
                            ? 'Tidak ada batch berstok'
                            : 'Pilih nomor batch...',
                        ikon: LucideIcons.layers,
                        daftar: _daftarBatch,
                        nilaiTerpilih: _batchTerpilih,
                        labelItem: (bt) => '${bt['nomor_batch']}',
                        subjudulItem: (bt) =>
                            'ED ${formatTanggalPendek(bt['tanggal_kedaluwarsa'])} · Stok ${bt['stok']}',
                        onPilih: (bt) => setState(() {
                          _batchTerpilih = bt;
                          final maks = (bt['stok'] as num).toInt();
                          if (_jumlah > maks) _jumlah = maks;
                        }),
                      ),
                    ],
                  ],
                  const SizedBox(height: TokenJarak.j3),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Jumlah Dikurangi',
                              style: TokenTipografi.tabel
                                  .copyWith(fontWeight: FontWeight.w600)),
                          if (stokBatch != null)
                            Text(
                              'Maksimal $stokBatch ${_barangTerpilih?['satuan'] ?? ''}',
                              style: TokenTipografi.keterangan,
                            ),
                        ],
                      ),
                      IsianJumlah(
                        nilai: _jumlah,
                        min: 1,
                        maks: stokBatch,
                        satuan: _barangTerpilih?['satuan'] as String?,
                        onUbah: (v) => setState(() => _jumlah = v),
                      ),
                    ],
                  ),
                  const SizedBox(height: TokenJarak.j3),
                  IsianCatatan(
                    controller: _ketCtrl,
                    label: 'Keterangan (Opsional)',
                    placeholder: 'Contoh: Kemasan basah / pecah saat bongkar',
                    maxLength: 250,
                    maksBaris: 2,
                  ),
                  const SizedBox(height: TokenJarak.j3),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () async {
                          final hasil = await pilihFotoTerpadu(
                            context,
                            judul: 'Foto Bukti Pengurangan',
                            namaBawaan: 'bukti.jpg',
                          );
                          if (hasil != null && mounted) {
                            setState(() => _fotoPath = hasil.path);
                          }
                        },
                        icon: Icon(
                          _fotoPath != null
                              ? LucideIcons.checkCircle2
                              : LucideIcons.camera,
                          size: 18,
                        ),
                        label: Text(_fotoPath != null
                            ? 'Ganti Foto Bukti'
                            : 'Lampirkan Foto Bukti (Opsional)'),
                      ),
                      if (_fotoPath != null)
                        TextButton.icon(
                          onPressed: () => setState(() => _fotoPath = null),
                          icon: const Icon(LucideIcons.trash2,
                              size: 16, color: AppColors.danger),
                          label: const Text(
                            'Hapus',
                            style: TextStyle(color: AppColors.danger),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: TokenJarak.j5),
            TombolPos(
              label: 'Kirim Pengajuan ke Apoteker',
              memuat: _memuat,
              onPressed: ((_batchTerpilih != null || _batchIdManual != null) &&
                      _jumlah > 0 &&
                      (_alasan != 'retur_pbf' || _pemasokTerpilih != null))
                  ? _ajukan
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

class LayarDetailPengajuan extends ConsumerStatefulWidget {
  final int pengajuanId;
  const LayarDetailPengajuan({super.key, required this.pengajuanId});

  @override
  ConsumerState<LayarDetailPengajuan> createState() =>
      _LayarDetailPengajuanState();
}

class _LayarDetailPengajuanState extends ConsumerState<LayarDetailPengajuan> {
  Map<String, dynamic>? _data;
  Uint8List? _fotoBukti;
  bool _memuat = true;
  bool _memproses = false;
  String? _pesanGalat;
  String? _keputusanSelesai; // 'setuju' | 'tolak' | 'kembalikan'

  @override
  void initState() {
    super.initState();
    Future.microtask(_muat);
  }

  Future<void> _muat() async {
    setState(() => _memuat = true);
    try {
      final k = ref.read(klienApiProvider);
      final res = await k.kirim(
          () => k.dio.get('/pengajuan-pengurangan/${widget.pengajuanId}'));
      final d = res.data['data'] as Map<String, dynamic>;
      if (mounted) setState(() => _data = d);

      final lampiranId = d['lampiran_id'] as String?;
      if (lampiranId != null && lampiranId.isNotEmpty) {
        try {
          final img = await k.dio.get<List<int>>(
            '/lampiran/$lampiranId',
            options: Options(responseType: ResponseType.bytes),
          );
          if (mounted && img.data != null) {
            setState(() => _fotoBukti = Uint8List.fromList(img.data!));
          }
        } catch (_) {}
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  Future<void> _putuskan(String keputusan, {String? alasan}) async {
    setState(() {
      _memproses = true;
      _pesanGalat = null;
    });
    try {
      final k = ref.read(klienApiProvider);
      await k.kirim(
        () => k.dio.post(
          '/pengajuan-pengurangan/${widget.pengajuanId}/putuskan',
          data: {
            'keputusan': keputusan,
            if (alasan != null) 'alasan': alasan,
          },
        ),
      );
      if (mounted) {
        setState(() => _keputusanSelesai = keputusan);
      }
    } on GalatApi catch (g) {
      if (mounted) {
        setState(() => _pesanGalat = g.kode == 'STOK_BERUBAH'
            ? '${g.pesan} Gunakan tombol Kembalikan.'
            : g.pesan);
      }
    } finally {
      if (mounted) setState(() => _memproses = false);
    }
  }

  Future<void> _dialogAlasan(String keputusan, String judul) async {
    final ctrl = TextEditingController();
    String? galatLokal;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => AlertDialog(
          title: Text(judul),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              IsianCatatan(
                controller: ctrl,
                label: 'Alasan (wajib, 10–500 karakter)',
                placeholder: 'Tuliskan alasan keputusan secara jelas...',
                minLength: 10,
                maxLength: 500,
                wajibIsi: true,
                maksBaris: 3,
                onChanged: (_) => setStateDialog(() => galatLokal = null),
              ),
              if (galatLokal != null) ...[
                const SizedBox(height: 8),
                Text(
                  galatLokal!,
                  style: TokenTipografi.keterangan
                      .copyWith(color: AppColors.danger),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: keputusan == 'tolak'
                    ? AppColors.danger
                    : AppColors.primary,
              ),
              onPressed: () {
                if (rapikanTeks(ctrl.text).length < 10) {
                  setStateDialog(
                      () => galatLokal = 'Alasan minimal 10 karakter.');
                  return;
                }
                Navigator.pop(ctx, true);
              },
              child: const Text('Konfirmasi'),
            ),
          ],
        ),
      ),
    );
    final teks = ctrl.text.trim();
    ctrl.dispose();
    if (ok == true) {
      await _putuskan(keputusan, alasan: teks);
    }
  }

  @override
  Widget build(BuildContext context) {
    final peran = ref.watch(sesiProvider).pengguna?.peran;

    if (_keputusanSelesai != null && _data != null) {
      final disahkan = _keputusanSelesai == 'setuju';
      final baris = (_data!['baris'] as List?) ?? const [];
      return Scaffold(
        appBar: AppBar(title: const Text('Hasil Keputusan')),
        body: RingkasanHasil(
          judul: disahkan
              ? 'Pengajuan Berhasil Disahkan'
              : _keputusanSelesai == 'kembalikan'
                  ? 'Pengajuan Dikembalikan ke Gudang'
                  : 'Pengajuan Ditolak',
          subjudul:
              '${_data!['nomor']} · ${labelAlasanPengurangan('${_data!['alasan']}')}',
          ikon: disahkan ? LucideIcons.checkCircle2 : LucideIcons.xCircle,
          warnaIkon: disahkan ? AppColors.success : AppColors.danger,
          latarIkon: disahkan ? AppColors.successBg : AppColors.dangerBg,
          daftarDampak: [
            if (disahkan) ...[
              for (final raw in baris.take(5))
                DampakHasil(
                  teks:
                      'Stok ${(raw['barang'] as Map)['nama']} (${raw['nomor_batch']}) dikurangi ${raw['jumlah_diajukan']}',
                ),
              const DampakHasil(
                teks: 'Jurnal penyesuaian persediaan dicatat otomatis.',
              ),
            ] else
              const DampakHasil(
                ikon: LucideIcons.info,
                warna: AppColors.info,
                teks: 'Stok gudang tidak berubah.',
              ),
          ],
          labelUtama: 'Kembali ke Daftar Pengajuan',
          onUtama: () => Navigator.of(context).pop(),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Detail Pengajuan')),
      body: _memuat || _data == null
          ? const SkeletonLoader()
          : PageContainer(
              maxWidth: 760,
              child: ListView(
                children: [
                  if (_pesanGalat != null) ...[
                    PesanPos(jenis: JenisPesan.bahaya, teks: _pesanGalat!),
                    const SizedBox(height: TokenJarak.j3),
                  ],
                  Container(
                    padding: const EdgeInsets.all(TokenJarak.j4),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(TokenRadius.sedang),
                      border: Border.all(color: AppColors.border),
                      boxShadow: AppShadows.card,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                labelAlasanPengurangan('${_data!['alasan']}'),
                                style: TokenTipografi.seksi,
                              ),
                            ),
                            ChipStatus.dariKode(
                              '${_data!['status']}',
                              labelKustom: _data!['status'] == 'disetujui'
                                  ? 'Disahkan'
                                  : null,
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${_data!['nomor']} · ${formatTanggalJam(_data!['dibuat_pada'])}',
                          style: TokenTipografi.keterangan,
                        ),
                        if (_data!['catatan_keputusan'] != null &&
                            '${_data!['catatan_keputusan']}'.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          PesanPos(
                            jenis: JenisPesan.informasi,
                            teks:
                                'Catatan Apoteker: ${_data!['catatan_keputusan']}',
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (_fotoBukti != null) ...[
                    const SizedBox(height: TokenJarak.j3),
                    Container(
                      padding: const EdgeInsets.all(TokenJarak.j3),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(TokenRadius.sedang),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Foto Bukti', style: TokenTipografi.subjudul),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.memory(
                              _fotoBukti!,
                              height: 200,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: TokenJarak.j4),
                  Text('Daftar Batch (${(_data!['baris'] as List).length})',
                      style: TokenTipografi.subjudul),
                  const SizedBox(height: TokenJarak.j2),
                  ...(_data!['baris'] as List).map((raw) {
                    final b = raw as Map<String, dynamic>;
                    final brg = b['barang'] as Map<String, dynamic>;
                    final diajukan = (b['jumlah_diajukan'] as num).toInt();
                    final stokKini = (b['stok_saat_ini'] as num).toInt();
                    final nilaiRp =
                        diajukan * (b['harga_beli_satuan'] as num).toInt();
                    final estimasiAkhir = (stokKini - diajukan).clamp(0, 999999);

                    return Container(
                      margin: const EdgeInsets.only(bottom: TokenJarak.j2),
                      padding: const EdgeInsets.all(TokenJarak.j3),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(TokenRadius.sedang),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${brg['nama']}',
                                  style: TokenTipografi.dasar
                                      .copyWith(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Batch ${b['nomor_batch']} · Stok sistem $stokKini → $estimasiAkhir',
                                  style: TokenTipografi.keterangan,
                                ),
                                if (b['keterangan'] != null &&
                                    '${b['keterangan']}'.isNotEmpty)
                                  Text(
                                    'Catatan: ${b['keterangan']}',
                                    style: TokenTipografi.keterangan,
                                  ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              ChipStatus(
                                label: '-$diajukan',
                                varian: VarianStatus.danger,
                                padat: true,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                formatRupiah(nilaiRp),
                                style: TokenTipografi.angkaTabular(
                                        TokenTipografi.tabel)
                                    .copyWith(fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),
                  if (peran == 'apa' && _data!['status'] == 'menunggu') ...[
                    const SizedBox(height: TokenJarak.j5),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _memproses
                                ? null
                                : () =>
                                    _dialogAlasan('tolak', 'Tolak Pengajuan'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.danger,
                              side: const BorderSide(color: AppColors.danger),
                              minimumSize: const Size(0, 48),
                            ),
                            icon: const Icon(LucideIcons.xCircle, size: 18),
                            label: const Text('Tolak'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: FilledButton.icon(
                            onPressed: _memproses
                                ? null
                                : () => _putuskan('setuju'),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.success,
                              minimumSize: const Size(0, 48),
                            ),
                            icon:
                                const Icon(LucideIcons.checkCircle2, size: 18),
                            label: const Text('Sahkan'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _memproses
                          ? null
                          : () => _dialogAlasan(
                              'kembalikan', 'Kembalikan ke Gudang'),
                      child: const Text('Kembalikan ke Gudang untuk Revisi'),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}
