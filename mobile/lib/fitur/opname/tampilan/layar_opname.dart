import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
import '../../../inti/konversi.dart';

enum _TahapOpname { menghitung, tinjauan, hasil }

class _BatchOpnameItem {
  final int batchId;
  final String barangNama;
  final String satuan;
  final String nomorBatch;
  final String tanggalKedaluwarsa;
  final int? stokSistem;
  final bool perluCekOpname;
  final String? lokasiRak;
  int? stokFisik;

  _BatchOpnameItem({
    required this.batchId,
    required this.barangNama,
    required this.satuan,
    required this.nomorBatch,
    required this.tanggalKedaluwarsa,
    this.stokSistem,
    this.perluCekOpname = false,
    this.lokasiRak,
  });
}

class _BarisTinjauan {
  final int batchId;
  final String barangNama;
  final String satuan;
  final String nomorBatch;
  final int stokSistem;
  final int stokFisik;
  final int selisih;
  final int nilaiSelisih;
  final TextEditingController keteranganCtrl;

  _BarisTinjauan({
    required this.batchId,
    required this.barangNama,
    required this.satuan,
    required this.nomorBatch,
    required this.stokSistem,
    required this.stokFisik,
    required this.selisih,
    required this.nilaiSelisih,
  }) : keteranganCtrl = TextEditingController();

  void dispose() => keteranganCtrl.dispose();
}

class LayarOpname extends ConsumerStatefulWidget {
  const LayarOpname({super.key});

  @override
  ConsumerState<LayarOpname> createState() => _LayarOpnameState();
}

class _LayarOpnameState extends ConsumerState<LayarOpname> {
  int _tab = 0; // 0: Opname Baru, 1: Riwayat Opname
  _TahapOpname _tahap = _TahapOpname.menghitung;
  bool _tampilInfoOpname = true;
  String _cari = '';

  List<_BatchOpnameItem> _daftar = [];
  List<_BarisTinjauan> _barisTinjauan = [];
  List<Map<String, dynamic>> _riwayat = [];
  String _kunciIdempoten = const Uuid().v4();

  bool _memuat = true;
  bool _memuatTinjauan = false;
  bool _menyimpan = false;
  String? _pesanGalat;
  Map<String, dynamic>? _hasilOpname;

  @override
  void initState() {
    super.initState();
    Future.microtask(_muat);
  }

  @override
  void dispose() {
    for (final t in _barisTinjauan) {
      t.dispose();
    }
    super.dispose();
  }

  Future<void> _muat() async {
    setState(() {
      _memuat = true;
      _pesanGalat = null;
    });
    try {
      final k = ref.read(klienApiProvider);
      final res = await k.kirim(
        () => k.dio.get(
          '/opname/daftar-batch',
          queryParameters: {'dengan_stok': 'true'},
        ),
      );
      final list = (res.data['data'] as List).cast<Map<String, dynamic>>();

      List<Map<String, dynamic>> riwayat = [];
      try {
        final resR = await k.kirim(
            () => k.dio.get('/opname', queryParameters: {'per_halaman': 30}));
        riwayat = (resR.data['data'] as List).cast<Map<String, dynamic>>();
      } catch (e) {
        // Tab riwayat opname bersifat sekunder; tab input opname utama tetap tampil
        debugPrint('Gagal memuat riwayat opname: $e');
      }

      if (mounted) {
        setState(() {
          _daftar = list.map((b) {
            final brg = b['barang'] as Map<String, dynamic>;
            return _BatchOpnameItem(
              batchId: (b['batch_id'] as num).toInt(),
              barangNama: '${brg['nama']}',
              satuan: (brg['satuan'] as String?) ?? 'unit',
              nomorBatch: '${b['nomor_batch']}',
              tanggalKedaluwarsa: '${b['tanggal_kedaluwarsa']}',
              stokSistem: (b['stok_sistem'] as num?)?.toInt(),
              perluCekOpname: bacaBool(b['perlu_cek_opname']),
              lokasiRak: brg['lokasi_rak']?.toString(),
            );
          }).toList();
          _riwayat = riwayat;
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  Future<void> _lanjutTinjauan() async {
    final belum = _daftar.where((b) => b.stokFisik == null).toList();
    if (belum.isNotEmpty) {
      setState(() => _pesanGalat =
          'Masih ada ${belum.length} batch yang belum dihitung. Gunakan tombol "Sesuai" jika jumlah fisik sama dengan sistem.');
      return;
    }

    setState(() {
      _memuatTinjauan = true;
      _pesanGalat = null;
    });
    try {
      final k = ref.read(klienApiProvider);
      final res = await k.kirim(
        () => k.dio.post(
          '/opname/tinjau',
          data: {
            'baris': _daftar
                .map((b) => {'batch_id': b.batchId, 'stok_fisik': b.stokFisik!})
                .toList(),
          },
        ),
      );
      final data = res.data['data'] as Map<String, dynamic>;
      final rows = (data['baris'] as List).cast<Map<String, dynamic>>();

      for (final old in _barisTinjauan) {
        old.dispose();
      }
      if (mounted) {
        setState(() {
          _barisTinjauan = rows.map((r) {
            final brg = r['barang'] as Map<String, dynamic>;
            return _BarisTinjauan(
              batchId: (r['batch_id'] as num).toInt(),
              barangNama: '${brg['nama']}',
              satuan: (brg['satuan'] as String?) ?? 'unit',
              nomorBatch: '${r['nomor_batch']}',
              stokSistem: (r['stok_sistem'] as num).toInt(),
              stokFisik: (r['stok_fisik'] as num).toInt(),
              selisih: (r['selisih'] as num).toInt(),
              nilaiSelisih: (r['nilai_selisih'] as num).toInt(),
            );
          }).toList();
          _tahap = _TahapOpname.tinjauan;
        });
      }
    } on GalatApi catch (g) {
      if (mounted) setState(() => _pesanGalat = g.pesan);
    } finally {
      if (mounted) setState(() => _memuatTinjauan = false);
    }
  }

  Future<void> _simpanOpname() async {
    setState(() {
      _menyimpan = true;
      _pesanGalat = null;
    });
    final petaKet = {
      for (final t in _barisTinjauan) t.batchId: t.keteranganCtrl.text.trim(),
    };
    final payload = {
      'baris': _daftar
          .map((b) => {
                'batch_id': b.batchId,
                'stok_fisik': b.stokFisik!,
                if ((petaKet[b.batchId] ?? '').isNotEmpty)
                  'keterangan': petaKet[b.batchId],
              })
          .toList(),
      'waktu_perangkat': DateTime.now().toIso8601String(),
    };

    try {
      final k = ref.read(klienApiProvider);
      final res = await k.kirim(
        () => k.dio.post(
          '/opname',
          data: payload,
          options: Options(headers: {'Idempotency-Key': _kunciIdempoten}),
        ),
      );
      if (mounted) {
        setState(() {
          _hasilOpname = res.data['data'] as Map<String, dynamic>;
          _tahap = _TahapOpname.hasil;
          _kunciIdempoten = const Uuid().v4();
        });
        _muat();
      }
    } on GalatApi catch (g) {
      if (g.adalahGalatJaringan) {
        await ref.read(antreanProvider.notifier).masukkan(
              jenis: 'opname',
              kunciIdempoten: _kunciIdempoten,
              payload: payload,
            );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Offline: hasil opname masuk antrean kirim.'),
            ),
          );
          setState(() {
            _tahap = _TahapOpname.menghitung;
            _kunciIdempoten = const Uuid().v4();
          });
        }
      } else {
        if (mounted) setState(() => _pesanGalat = g.pesan);
      }
    } finally {
      if (mounted) setState(() => _menyimpan = false);
    }
  }

  Widget _indikatorLangkah() {
    final aktif = switch (_tahap) {
      _TahapOpname.menghitung => 0,
      _TahapOpname.tinjauan => 1,
      _TahapOpname.hasil => 2,
    };
    const langkah = [
      '1. Hitung Fisik',
      '2. Cek Selisih',
      '3. Kirim ke Apoteker',
      '4. Disahkan',
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: List.generate(langkah.length, (i) {
          final selesai = i < aktif;
          final sedang = i == aktif;
          return Row(
            children: [
              if (i > 0)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4),
                  child: Icon(LucideIcons.chevronRight,
                      size: 14, color: AppColors.textMuted),
                ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: sedang
                      ? AppColors.primary
                      : selesai
                          ? AppColors.successBg
                          : AppColors.surfaceAlt,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  langkah[i],
                  style: TokenTipografi.keterangan.copyWith(
                    color: sedang
                        ? Colors.white
                        : selesai
                            ? AppColors.success
                            : AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_tahap == _TahapOpname.hasil && _hasilOpname != null) {
      final adaPengajuan = _hasilOpname!['pengajuan_pengurangan'] != null;
      final selisihList =
          _barisTinjauan.where((t) => t.selisih != 0).toList();
      return Scaffold(
        appBar: AppBar(title: const Text('Hasil Stok Opname')),
        body: RingkasanHasil(
          judul: 'Stok Opname Berhasil Dicatat',
          subjudul: 'Nomor Opname: ${_hasilOpname!['nomor'] ?? '-'}',
          daftarDampak: [
            DampakHasil(
              teks: '${_daftar.length} batch telah diperiksa dan dicatat.',
            ),
            if (selisihList.isEmpty)
              const DampakHasil(
                teks: 'Seluruh stok fisik sesuai dengan catatan sistem.',
              )
            else ...[
              DampakHasil(
                ikon: LucideIcons.alertTriangle,
                warna: AppColors.warning,
                teks: 'Ditemukan ${selisihList.length} batch dengan selisih stok.',
              ),
              if (adaPengajuan)
                const DampakHasil(
                  ikon: LucideIcons.clock,
                  warna: AppColors.warning,
                  teks:
                      'Selisih kurang otomatis dibuatkan Pengajuan Pengurangan untuk disahkan Apoteker. Stok kurang belum berubah sebelum disahkan.',
                ),
            ],
          ],
          labelUtama: 'Lihat Riwayat Opname',
          onUtama: () => setState(() {
            _tahap = _TahapOpname.menghitung;
            _tab = 1;
          }),
          labelSekunder: 'Mulai Opname Baru',
          onSekunder: () {
            setState(() {
              _tahap = _TahapOpname.menghitung;
              _hasilOpname = null;
            });
            _muat();
          },
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Stok Opname'),
        leading: _tahap == _TahapOpname.tinjauan
            ? IconButton(
                icon: const Icon(LucideIcons.arrowLeft),
                onPressed: () =>
                    setState(() => _tahap = _TahapOpname.menghitung),
              )
            : null,
      ),
      body: Column(
        children: [
          if (_tahap == _TahapOpname.menghitung)
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(bottom: BorderSide(color: AppColors.border)),
              ),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.surfaceAlt,
                  borderRadius: BorderRadius.circular(TokenRadius.sedang),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    for (final item in [
                      (0, 'Opname Baru', LucideIcons.clipboardCheck),
                      (1, 'Riwayat (${_riwayat.length})', LucideIcons.history),
                    ])
                      Expanded(
                        child: InkWell(
                          borderRadius:
                              BorderRadius.circular(TokenRadius.kecil),
                          onTap: () => setState(() => _tab = item.$1),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 9),
                            decoration: BoxDecoration(
                              color: _tab == item.$1
                                  ? AppColors.primary
                                  : Colors.transparent,
                              borderRadius:
                                  BorderRadius.circular(TokenRadius.kecil),
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    item.$3,
                                    size: 15,
                                    color: _tab == item.$1
                                        ? AppColors.textOnPrimary
                                        : AppColors.textSecondary,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    item.$2,
                                    maxLines: 1,
                                    style: TokenTipografi.tabel.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: _tab == item.$1
                                          ? AppColors.textOnPrimary
                                          : AppColors.textSecondary,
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
              ),
            ),
          Expanded(
            child: _memuat
                ? const SkeletonLoader()
                : _tab == 1
                    ? _bangunRiwayat()
                    : _tahap == _TahapOpname.menghitung
                        ? _bangunLangkahHitung()
                        : _bangunLangkahTinjauan(),
          ),
        ],
      ),
    );
  }

  Widget _bangunLangkahHitung() {
    final terhitung = _daftar.where((b) => b.stokFisik != null).length;
    final q = _cari.trim().toLowerCase();
    final tersaring = _daftar.where((b) {
      if (q.isEmpty) return true;
      return b.barangNama.toLowerCase().contains(q) ||
          b.nomorBatch.toLowerCase().contains(q);
    }).toList();

    return Column(
      children: [
        Expanded(
          child: PageContainer(
            maxWidth: 860,
            child: ListView(
              children: [
                _indikatorLangkah(),
                const SizedBox(height: TokenJarak.j3),
                if (_tampilInfoOpname) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.infoBg,
                      borderRadius: BorderRadius.circular(TokenRadius.sedang),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(LucideIcons.info,
                            size: 18, color: AppColors.info),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Hitung stok fisik di rak untuk setiap batch. Ketuk "Sesuai" jika jumlah fisik sama dengan stok sistem.',
                            style: TokenTipografi.tabel,
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: () =>
                              setState(() => _tampilInfoOpname = false),
                          icon: const Icon(LucideIcons.x, size: 16),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: TokenJarak.j3),
                ],
                if (_pesanGalat != null) ...[
                  PesanPos(jenis: JenisPesan.bahaya, teks: _pesanGalat!),
                  const SizedBox(height: TokenJarak.j3),
                ],
                // Progres & Cari
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Progres: $terhitung / ${_daftar.length} batch dihitung',
                      style: TokenTipografi.tabel
                          .copyWith(fontWeight: FontWeight.w700),
                    ),
                    if (_daftar.isNotEmpty && terhitung < _daftar.length)
                      TextButton(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () {
                          setState(() {
                            for (final b in _daftar) {
                              b.stokFisik ??= b.stokSistem ?? 0;
                            }
                          });
                        },
                        child: const Text('Tandai Semua Sesuai'),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value: _daftar.isEmpty ? 0 : terhitung / _daftar.length,
                  backgroundColor: AppColors.surfaceAlt,
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(999),
                ),
                const SizedBox(height: TokenJarak.j3),
                TextField(
                  maxLength: 50,
                  onChanged: (v) => setState(() => _cari = v),
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: 'Cari nama obat atau nomor batch...',
                    prefixIcon: const Icon(LucideIcons.search, size: 18),
                    filled: true,
                    fillColor: AppColors.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(TokenRadius.kecil),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                  ),
                ),
                const SizedBox(height: TokenJarak.j3),
                if (tersaring.isEmpty)
                  const KeadaanKosong(
                    ikon: LucideIcons.package,
                    judul: 'Tidak ada batch aktif',
                    deskripsi: 'Belum ada batch berstok untuk diopname.',
                  )
                else
                  ...tersaring.map((b) {
                    final sis = b.stokSistem ?? 0;
                    final fisik = b.stokFisik;
                    final selisih = fisik != null ? fisik - sis : null;
                    return Container(
                      margin: const EdgeInsets.only(bottom: TokenJarak.j2),
                      padding: const EdgeInsets.all(TokenJarak.j3),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(TokenRadius.sedang),
                        border: Border.all(
                          color: selisih == null
                              ? AppColors.border
                              : selisih == 0
                                  ? AppColors.success
                                  : selisih > 0
                                      ? AppColors.info
                                      : AppColors.danger,
                        ),
                        boxShadow: AppShadows.card,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      b.barangNama,
                                      style: TokenTipografi.dasar.copyWith(
                                          fontWeight: FontWeight.w700),
                                    ),
                                    Text(
                                      'Batch ${b.nomorBatch} · ED ${formatTanggalPendek(b.tanggalKedaluwarsa)}'
                                      '${b.lokasiRak != null && b.lokasiRak!.isNotEmpty ? ' · Rak ${b.lokasiRak}' : ''}',
                                      style: TokenTipografi.keterangan,
                                    ),
                                    if (b.perluCekOpname) ...[
                                      const SizedBox(height: 4),
                                      const ChipStatus(
                                        label: 'Dilaporkan tidak ditemukan di rak — wajib cek!',
                                        varian: VarianStatus.danger,
                                        padat: true,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              if (selisih != null)
                                ChipStatus(
                                  label: selisih == 0
                                      ? 'Sesuai'
                                      : selisih > 0
                                          ? 'Lebih +$selisih'
                                          : 'Kurang $selisih',
                                  varian: selisih == 0
                                      ? VarianStatus.success
                                      : selisih > 0
                                          ? VarianStatus.info
                                          : VarianStatus.danger,
                                  padat: true,
                                ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            alignment: WrapAlignment.spaceBetween,
                            children: [
                              Text(
                                'Stok sistem: $sis ${b.satuan}',
                                style: TokenTipografi.tabel
                                    .copyWith(color: AppColors.textSecondary),
                              ),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  OutlinedButton(
                                    onPressed: () =>
                                        setState(() => b.stokFisik = sis),
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10),
                                      minimumSize: const Size(0, 34),
                                    ),
                                    child: const Text('Sesuai'),
                                  ),
                                  IsianJumlah(
                                    nilai: fisik ?? sis,
                                    min: 0,
                                    maks: 99999,
                                    padat: true,
                                    onUbah: (v) =>
                                        setState(() => b.stokFisik = v),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(TokenJarak.j3),
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: SizedBox(
            width: double.infinity,
            child: TombolPos(
              label: 'Lanjut Cek Selisih ($terhitung/${_daftar.length})',
              memuat: _memuatTinjauan,
              onPressed: _daftar.isEmpty ? null : _lanjutTinjauan,
            ),
          ),
        ),
      ],
    );
  }

  Widget _bangunLangkahTinjauan() {
    final berselisih = _barisTinjauan.where((t) => t.selisih != 0).toList();
    final totalNilaiSelisih =
        berselisih.fold<int>(0, (sum, t) => sum + t.nilaiSelisih);

    return Column(
      children: [
        Expanded(
          child: PageContainer(
            maxWidth: 860,
            child: ListView(
              children: [
                _indikatorLangkah(),
                const SizedBox(height: TokenJarak.j3),
                if (_pesanGalat != null) ...[
                  PesanPos(jenis: JenisPesan.bahaya, teks: _pesanGalat!),
                  const SizedBox(height: TokenJarak.j3),
                ],
                Container(
                  padding: const EdgeInsets.all(TokenJarak.j4),
                  decoration: BoxDecoration(
                    color: berselisih.isEmpty
                        ? AppColors.successBg
                        : AppColors.warningBg,
                    borderRadius: BorderRadius.circular(TokenRadius.sedang),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        berselisih.isEmpty
                            ? 'Semua ${_barisTinjauan.length} batch sesuai!'
                            : '${berselisih.length} batch memiliki selisih stok',
                        style: TokenTipografi.subjudul,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        berselisih.isEmpty
                            ? 'Tidak ada perbedaan antara stok fisik dan sistem.'
                            : 'Total dampak nilai selisih: ${formatRupiah(totalNilaiSelisih)}. Selisih kurang akan dikirim ke Apoteker untuk pengesahan.',
                        style: TokenTipografi.tabel,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: TokenJarak.j3),
                ...berselisih.map((t) {
                  return Container(
                    margin: const EdgeInsets.only(bottom: TokenJarak.j3),
                    padding: const EdgeInsets.all(TokenJarak.j3),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(TokenRadius.sedang),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${t.barangNama} (${t.nomorBatch})',
                                style: TokenTipografi.dasar
                                    .copyWith(fontWeight: FontWeight.w700),
                              ),
                            ),
                            ChipStatus(
                              label: t.selisih > 0
                                  ? '+${t.selisih} ${t.satuan}'
                                  : '${t.selisih} ${t.satuan}',
                              varian: t.selisih > 0
                                  ? VarianStatus.info
                                  : VarianStatus.danger,
                              padat: true,
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Sistem ${t.stokSistem} → Fisik ${t.stokFisik} · Nilai ${formatRupiah(t.nilaiSelisih)}',
                          style: TokenTipografi.keterangan,
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            'Barang rusak',
                            'Selisih hitung',
                            'Kedaluwarsa',
                            'Hilang',
                          ].map((alasan) {
                            return ActionChip(
                              label: Text(alasan),
                              onPressed: () => setState(
                                  () => t.keteranganCtrl.text = alasan),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 6),
                        IsianCatatan(
                          controller: t.keteranganCtrl,
                          label: 'Keterangan Selisih (Opsional)',
                          placeholder: 'Tuliskan penyebab selisih...',
                          maxLength: 250,
                          maksBaris: 2,
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(TokenJarak.j3),
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: SizedBox(
            width: double.infinity,
            child: TombolPos(
              label: berselisih.any((t) => t.selisih < 0)
                  ? 'Simpan & Kirim Selisih ke Apoteker'
                  : 'Simpan Hasil Opname',
              memuat: _menyimpan,
              onPressed: _simpanOpname,
            ),
          ),
        ),
      ],
    );
  }

  Widget _bangunRiwayat() {
    if (_riwayat.isEmpty) {
      return KeadaanKosong(
        ikon: LucideIcons.clipboardList,
        judul: 'Belum ada riwayat opname',
        deskripsi: 'Hasil stok opname yang sudah disimpan akan tercatat di sini.',
        labelAksi: 'Mulai Opname',
        onAksi: () => setState(() => _tab = 0),
      );
    }
    return RefreshIndicator(
      onRefresh: _muat,
      child: PageContainer(
        maxWidth: 860,
        child: ListView.separated(
          itemCount: _riwayat.length,
          separatorBuilder: (_, __) => const SizedBox(height: TokenJarak.j2),
          itemBuilder: (_, i) {
            final r = _riwayat[i];
            final jumlahSelisih = (r['jumlah_selisih'] as num?)?.toInt() ?? 0;
            return KartuDaftar(
              ikon: LucideIcons.clipboardCheck,
              warnaIkon: jumlahSelisih > 0
                  ? AppColors.warning
                  : AppColors.success,
              latarIkon: jumlahSelisih > 0
                  ? AppColors.warningBg
                  : AppColors.successBg,
              judul: '${r['nomor']}',
              subjudul: jumlahSelisih == 0
                  ? 'Semua batch sesuai sistem'
                  : '$jumlahSelisih batch berselisih',
              meta: [
                formatTanggalJam(r['waktu']),
                if (r['dibuat_oleh_nama'] != null) '${r['dibuat_oleh_nama']}',
              ],
              status: ChipStatus(
                label: jumlahSelisih == 0 ? 'Sesuai' : 'Ada Selisih',
                varian: jumlahSelisih == 0
                    ? VarianStatus.success
                    : VarianStatus.warning,
                padat: true,
              ),
              tampilPanah: false,
            );
          },
        ),
      ),
    );
  }
}
