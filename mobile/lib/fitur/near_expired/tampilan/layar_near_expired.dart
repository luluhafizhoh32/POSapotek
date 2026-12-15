import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../app/komponen.dart';
import '../../../app/komponen_v2.dart';
import '../../../app/token.dart';
import '../../../inti/format.dart';
import '../../../inti/klien_api.dart';
import '../../../inti/sesi.dart';
import '../../pengajuan/tampilan/layar_pengajuan.dart';
import '../../stok/tampilan/layar_kartu_stok.dart';

class LayarNearExpired extends ConsumerStatefulWidget {
  const LayarNearExpired({super.key});

  @override
  ConsumerState<LayarNearExpired> createState() => _LayarNearExpiredState();
}

class _LayarNearExpiredState extends ConsumerState<LayarNearExpired> {
  Map<String, dynamic>? _data;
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
      final res = await k.kirim(() => k.dio.get('/near-expired'));
      if (mounted) {
        setState(() => _data = res.data['data'] as Map<String, dynamic>);
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  Widget _bagian(String judul, List list, String statusLencana, bool isSg) {
    final isExpired = statusLencana == 'kedaluwarsa';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                judul,
                style: TokenTipografi.subjudul,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: TokenJarak.j2),
            StatusBadge(
              label: '${list.length} batch',
              varian: isExpired ? VarianStatus.danger : VarianStatus.warning,
            ),
          ],
        ),
        const SizedBox(height: TokenJarak.j3),
        if (list.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(TokenJarak.j4),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(TokenRadius.besar),
              border: Border.all(color: AppColors.border),
            ),
            child: const Text('Tidak ada batch pada kategori ini.',
                style: TokenTipografi.keterangan),
          )
        else
          ...list.map((raw) {
            final item = raw as Map<String, dynamic>;
            final brg = item['barang'] as Map<String, dynamic>;
            final sisaHari = (item['sisa_hari'] as num).toInt();
            return Container(
              margin: const EdgeInsets.only(bottom: TokenJarak.j2),
              padding: const EdgeInsets.all(TokenJarak.j3),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(TokenRadius.besar),
                border: Border.all(color: AppColors.border),
                boxShadow: AppShadows.card,
              ),
              child: Row(
                children: [
                  Container(
                    width: 54,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color:
                          isExpired ? AppColors.dangerBg : AppColors.warningBg,
                      borderRadius: BorderRadius.circular(TokenRadius.sedang),
                    ),
                    child: Column(
                      children: [
                        Text(
                          sisaHari < 0 ? 'ED' : '$sisaHari',
                          style: TokenTipografi.angkaTabular(
                                  TokenTipografi.subjudul)
                              .copyWith(
                            fontWeight: FontWeight.w700,
                            color: isExpired
                                ? AppColors.danger
                                : AppColors.warning,
                          ),
                        ),
                        Text(
                          sisaHari < 0 ? 'Lewat' : 'hari',
                          style: TokenTipografi.keterangan.copyWith(
                            fontSize: 10,
                            color: isExpired
                                ? AppColors.danger
                                : AppColors.warning,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: TokenJarak.j3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${brg['nama']} (${item['nomor_batch']})',
                          style: TokenTipografi.dasar
                              .copyWith(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Exp ${formatTanggal(item['tanggal_kedaluwarsa'])} · Stok ${item['stok']} · Risiko ${formatRupiah((item['nilai'] as num).toInt())}',
                          style: TokenTipografi.keterangan,
                        ),
                      ],
                    ),
                  ),
                  Wrap(
                    spacing: 4,
                    children: [
                      TextButton(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => LayarKartuStok(
                                barangIdAwal: (brg['id'] as num).toInt(),
                                batchIdAwal: (item['batch_id'] as num).toInt(),
                                namaBarangAwal: '${brg['nama']}',
                              ),
                            ),
                          );
                        },
                        child: const Text('Kartu Stok'),
                      ),
                      if (isSg)
                        TextButton(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => LayarBuatPengajuan(
                                  alasanAwal:
                                      sisaHari < 0 ? 'kedaluwarsa' : 'rusak',
                                  batchIdAwal: (item['batch_id'] as num).toInt(),
                                  jumlahAwal: (item['stok'] as num).toInt(),
                                ),
                              ),
                            );
                          },
                          child: const Text('Ajukan'),
                        ),
                    ],
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isSg = ref.watch(sesiProvider).pengguna?.peran == 'staf_gudang';

    return Scaffold(
      appBar: AppBarPharma(
        peranLabel: isSg ? 'GUDANG' : 'APOTEKER',
        subjudul: 'Pemantauan Near-Expired & FEFO',
      ),
      body: RefreshIndicator(
        onRefresh: _muat,
        child: _memuat || _data == null
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(TokenJarak.j4),
                children: [
                  _bagian(
                    'Sudah Kedaluwarsa',
                    _data!['sudah_kedaluwarsa'] as List,
                    'kedaluwarsa',
                    isSg,
                  ),
                  const SizedBox(height: TokenJarak.j6),
                  _bagian(
                    'Mendekati Kedaluwarsa',
                    _data!['mendekati'] as List,
                    'mendekati',
                    isSg,
                  ),
                ],
              ),
      ),
    );
  }
}

class LayarDefekta extends ConsumerStatefulWidget {
  const LayarDefekta({super.key});

  @override
  ConsumerState<LayarDefekta> createState() => _LayarDefektaState();
}

class _LayarDefektaState extends ConsumerState<LayarDefekta> {
  List<Map<String, dynamic>> _daftar = [];
  bool _memuat = true;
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
      final res = await k.kirim(() => k.dio.get('/laporan/defekta'));
      if (mounted) {
        setState(() => _daftar =
            (res.data['data'] as List).cast<Map<String, dynamic>>());
      }
    } catch (e) {
      if (mounted) {
        setState(() => _galat = 'Gagal memuat daftar defekta.');
      }
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  void _bukaDetailBarang(Map<String, dynamic> d) {
    final stok = ((d['stok_total'] ?? 0) as num).toInt();
    final minStok = ((d['stok_minimum'] ?? 0) as num).toInt();
    final kurang = ((d['jumlah_kurang'] ?? 0) as num).toInt();
    final satuan = '${d['satuan'] ?? 'unit'}';
    final pemasok = d['pemasok_utama'] is Map
        ? '${(d['pemasok_utama'] as Map)['nama'] ?? '-'}'
        : '-';
    tampilkanDialogPos<void>(
      context: context,
      judul: '${d['nama']}',
      isi: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Kode: ${d['kode'] ?? '-'}', style: TokenTipografi.keterangan),
          const SizedBox(height: TokenJarak.j2),
          Text('Stok saat ini: $stok $satuan', style: TokenTipografi.tabel),
          Text('Stok minimum: $minStok $satuan', style: TokenTipografi.tabel),
          Text(
            kurang > 0
                ? 'Saran pemesanan: ± $kurang $satuan'
                : 'Stok habis — segera pesan ulang ke pemasok',
            style: TokenTipografi.tabel.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: TokenJarak.j2),
          Text('Pemasok utama: $pemasok', style: TokenTipografi.keterangan),
        ],
      ),
      tombol: [
        TombolPos(
          label: 'Tutup',
          jenis: JenisTombol.sekunder,
          penuh: false,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final habisCount =
        _daftar.where((d) => ((d['stok_total'] ?? 0) as num).toInt() == 0).length;
    final menipisCount = _daftar.length - habisCount;
    final tersaring = _filterStatus == null
        ? _daftar
        : _daftar.where((d) {
            final habis = ((d['stok_total'] ?? 0) as num).toInt() == 0;
            return _filterStatus == 'habis' ? habis : !habis;
          }).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Defekta (Stok Menipis & Habis)')),
      body: RefreshIndicator(
        onRefresh: _muat,
        child: _memuat
            ? const Center(child: CircularProgressIndicator())
            : _galat != null
                ? ErrorState(pesan: _galat!, onCobaLagi: _muat)
                : _daftar.isEmpty
                    ? ListView(
                        children: const [
                          SizedBox(height: 64),
                          KeadaanKosong(
                            ikon: LucideIcons.packageCheck,
                            judul: 'Semua stok aman',
                            deskripsi:
                                'Tidak ada barang yang habis atau berada di bawah stok minimum saat ini.',
                          ),
                        ],
                      )
                    : ListView(
                        padding: const EdgeInsets.all(TokenJarak.j4),
                        children: [
                          BarisKartuFilter(
                            nilaiAktif: _filterStatus,
                            totalSemua: _daftar.length,
                            onPilih: (v) => setState(() => _filterStatus = v),
                            item: [
                              ItemKartuFilter(
                                nilai: 'habis',
                                label: 'Habis',
                                jumlah: habisCount,
                                warna: AppColors.danger,
                                latar: AppColors.dangerBg,
                              ),
                              ItemKartuFilter(
                                nilai: 'menipis',
                                label: 'Menipis',
                                jumlah: menipisCount,
                                warna: AppColors.warning,
                                latar: AppColors.warningBg,
                              ),
                            ],
                          ),
                          const SizedBox(height: TokenJarak.j3),
                          if (tersaring.isEmpty)
                            const KeadaanKosong(
                              ikon: LucideIcons.packageCheck,
                              judul: 'Tidak ada barang pada kategori ini',
                              deskripsi: 'Ketuk "Tampilkan semua" untuk melihat seluruh defekta.',
                            )
                          else
                          ...tersaring.map((d) {
                            final stok = ((d['stok_total'] ?? 0) as num).toInt();
                            final minStok =
                                ((d['stok_minimum'] ?? 0) as num).toInt();
                            final kurang =
                                ((d['jumlah_kurang'] ?? 0) as num).toInt();
                            final satuan = '${d['satuan'] ?? 'unit'}';
                            final habis = stok == 0;
                            return Padding(
                              padding:
                                  const EdgeInsets.only(bottom: TokenJarak.j2),
                              child: KartuDaftar(
                                ikon: LucideIcons.packageMinus,
                                warnaIkon: habis
                                    ? AppColors.danger
                                    : AppColors.warning,
                                latarIkon: habis
                                    ? AppColors.dangerBg
                                    : AppColors.warningBg,
                                judul: '${d['nama']}',
                                subjudul:
                                    'Stok: $stok $satuan · Min: $minStok $satuan'
                                    '${kurang > 0 ? ' · perlu ± $kurang $satuan' : ''}',
                                onTap: () => _bukaDetailBarang(d),
                                status: StatusBadge(
                                  label: habis ? 'Habis' : 'Menipis',
                                  varian: habis
                                      ? VarianStatus.danger
                                      : VarianStatus.warning,
                                ),
                              ),
                            );
                          }),
                        ],
                      ),
      ),
    );
  }
}
