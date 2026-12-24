import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../app/komponen.dart';
import '../../../app/komponen_v2.dart';
import '../../../app/token.dart';
import '../../../inti/format.dart';
import '../../../inti/galat.dart';
import '../../../inti/klien_api.dart';
import '../../../inti/sesi.dart';
import '../../penerimaan/tampilan/layar_surat_pesanan.dart';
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
                          sisaHari <= 0 ? 'ED' : '$sisaHari',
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
                          sisaHari <= 0 ? 'Lewat' : 'hari',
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
                                      sisaHari <= 0 ? 'kedaluwarsa' : 'rusak',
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
  List<Map<String, dynamic>> _pemasok = [];
  final Set<int> _terpilihIds = {};
  bool _memuat = true;
  bool _membuatSp = false;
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
      final resPmk = await k.kirim(() => k.dio.get('/pemasok'));
      if (mounted) {
        setState(() {
          _daftar = (res.data['data'] as List).cast<Map<String, dynamic>>();
          _pemasok = (resPmk.data['data'] as List).cast<Map<String, dynamic>>();
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _galat = 'Gagal memuat daftar defekta.');
      }
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  static String _kelompokSpGolongan(String golongan) {
    final g = golongan.toLowerCase();
    if (g == 'oot') return 'oot';
    if (g == 'prekursor') return 'prekursor';
    if (g == 'psikotropika') return 'psikotropika';
    if (g == 'narkotika') return 'narkotika';
    return 'umum';
  }

  Future<void> _buatSuratPesananDariTerpilih() async {
    final itemDipilih = _daftar
        .where((d) => _terpilihIds.contains((d['id'] as num?)?.toInt()))
        .toList();
    if (itemDipilih.isEmpty) return;
    if (_pemasok.isEmpty) {
      tampilkanGagal(context, 'Tambahkan minimal 1 pemasok (PBF) terlebih dahulu.');
      return;
    }

    int? pemasokId = (itemDipilih.first['pemasok_utama'] is Map)
        ? ((itemDipilih.first['pemasok_utama'] as Map)['id'] as num?)?.toInt()
        : null;
    pemasokId ??= (_pemasok.first['id'] as num).toInt();

    final qtyMap = <int, int>{
      for (final d in itemDipilih)
        (d['id'] as num).toInt():
            (((d['jumlah_kurang'] ?? 10) as num).toInt()).clamp(1, 9999),
    };
    final catatanCtrl = TextEditingController();

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              TokenJarak.j4,
              TokenJarak.j4,
              TokenJarak.j4,
              MediaQuery.of(ctx).viewInsets.bottom + TokenJarak.j4,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Buat Surat Pesanan (SP)', style: TokenTipografi.seksi),
                  const SizedBox(height: 4),
                  const Text(
                    'Obat dengan golongan berbeda (Umum, OOT, Prekursor, Psikotropika, Narkotika) akan dipisah otomatis ke SP masing-masing sesuai aturan BPOM/PMK.',
                    style: TokenTipografi.keterangan,
                  ),
                  const SizedBox(height: TokenJarak.j3),
                  DropdownButtonFormField<int>(
                    initialValue: pemasokId,
                    decoration: const InputDecoration(labelText: 'Pilih Pemasok (PBF)'),
                    items: _pemasok
                        .map((p) => DropdownMenuItem<int>(
                              value: (p['id'] as num).toInt(),
                              child: Text('${p['nama']}'),
                            ))
                        .toList(),
                    onChanged: (v) => setS(() => pemasokId = v),
                  ),
                  const SizedBox(height: TokenJarak.j3),
                  ...itemDipilih.map((d) {
                    final id = (d['id'] as num).toInt();
                    final qty = qtyMap[id] ?? 10;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${d['nama']}',
                                    style: TokenTipografi.tabel
                                        .copyWith(fontWeight: FontWeight.w600)),
                                Text(
                                  'Golongan: ${_kelompokSpGolongan('${d['golongan'] ?? 'umum'}').toUpperCase()} · Satuan: ${d['satuan'] ?? 'strip'}',
                                  style: TokenTipografi.keterangan,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: qty > 1
                                ? () => setS(() => qtyMap[id] = qty - 1)
                                : null,
                            icon: const Icon(LucideIcons.minus, size: 16),
                          ),
                          Text('$qty',
                              style: TokenTipografi.tabel
                                  .copyWith(fontWeight: FontWeight.w700)),
                          IconButton(
                            onPressed: () => setS(() => qtyMap[id] = qty + 1),
                            icon: const Icon(LucideIcons.plus, size: 16),
                          ),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: TokenJarak.j2),
                  IsianTeksPos(
                    controller: catatanCtrl,
                    label: 'Catatan ke PBF (Opsional)',
                    placeholder: 'Misal: Mohon kirim sebelum akhir pekan',
                  ),
                  const SizedBox(height: TokenJarak.j3),
                  TombolPos(
                    label: 'Buat Surat Pesanan',
                    ikon: LucideIcons.filePlus2,
                    onPressed: () => Navigator.pop(ctx, true),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final catatan = catatanCtrl.text.trim();
    Future<void>.delayed(const Duration(milliseconds: 300), catatanCtrl.dispose);
    if (ok != true || pemasokId == null || !mounted) return;

    setState(() => _membuatSp = true);
    try {
      final perGolongan = <String, List<Map<String, dynamic>>>{};
      for (final d in itemDipilih) {
        final id = (d['id'] as num).toInt();
        final gol = _kelompokSpGolongan('${d['golongan'] ?? 'umum'}');
        perGolongan.putIfAbsent(gol, () => []).add({
          'barang_id': id,
          'jumlah': qtyMap[id] ?? 10,
        });
      }
      final k = ref.read(klienApiProvider);
      final nomorDibuat = <String>[];
      for (final entry in perGolongan.entries) {
        final res = await k.kirim(() => k.dio.post('/surat-pesanan', data: {
              'pemasok_id': pemasokId,
              'golongan': entry.key,
              if (catatan.isNotEmpty) 'catatan': catatan,
              'baris': entry.value,
            }));
        nomorDibuat.add('${res.data['data']['nomor']}');
      }
      if (!mounted) return;
      setState(() {
        _terpilihIds.clear();
        _membuatSp = false;
      });
      tampilkanBerhasil(
        context,
        '${nomorDibuat.length} Surat Pesanan dibuat (${nomorDibuat.join(', ')}). Langkah berikutnya: minta Apoteker menandatangani SP.',
      );
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const LayarSuratPesanan()),
      );
    } on GalatApi catch (g) {
      if (mounted) {
        setState(() => _membuatSp = false);
        tampilkanGagal(context, g.pesan);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _membuatSp = false);
        tampilkanGagal(context, 'Gagal membuat Surat Pesanan: $e');
      }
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
      bottomNavigationBar: _terpilihIds.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(TokenJarak.j3),
                child: TombolPos(
                  label: 'Buat Surat Pesanan (${_terpilihIds.length} obat)',
                  ikon: LucideIcons.filePlus2,
                  memuat: _membuatSp,
                  onPressed: _membuatSp ? null : _buatSuratPesananDariTerpilih,
                ),
              ),
            ),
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
                          const PesanPos(
                            jenis: JenisPesan.informasi,
                            teks:
                                'Defekta = daftar obat yang stoknya menipis atau habis dan perlu dipesan lagi. Centang obat di bawah lalu ketuk "Buat Surat Pesanan".',
                          ),
                          const SizedBox(height: TokenJarak.j3),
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
                            final id = (d['id'] as num?)?.toInt();
                            final stok = ((d['stok_total'] ?? 0) as num).toInt();
                            final minStok =
                                ((d['stok_minimum'] ?? 0) as num).toInt();
                            final kurang =
                                ((d['jumlah_kurang'] ?? 0) as num).toInt();
                            final satuan = '${d['satuan'] ?? 'unit'}';
                            final habis = stok == 0;
                            final dicentang =
                                id != null && _terpilihIds.contains(id);
                            return Padding(
                              padding:
                                  const EdgeInsets.only(bottom: TokenJarak.j2),
                              child: Row(
                                children: [
                                  if (id != null)
                                    Checkbox(
                                      value: dicentang,
                                      onChanged: (v) => setState(() {
                                        if (v == true) {
                                          _terpilihIds.add(id);
                                        } else {
                                          _terpilihIds.remove(id);
                                        }
                                      }),
                                    ),
                                  Expanded(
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
                                          'Stok: $stok $satuan · Min: $minStok $satuan · Saran pesan: ${kurang > 0 ? kurang : minStok} $satuan',
                                      onTap: () => _bukaDetailBarang(d),
                                      status: StatusBadge(
                                        label: habis ? 'Habis' : 'Menipis',
                                        varian: habis
                                            ? VarianStatus.danger
                                            : VarianStatus.warning,
                                      ),
                                    ),
                                  ),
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
