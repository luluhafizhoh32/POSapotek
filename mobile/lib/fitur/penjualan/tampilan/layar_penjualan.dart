import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:uuid/uuid.dart';
import '../../../app/komponen.dart';
import '../../../app/komponen_v2.dart';
import '../../../app/token.dart';
import '../../../data/logika/gs1_parser.dart';
import '../../../data/logika/pajak_logika.dart';
import '../../../inti/antrean.dart';
import '../../../inti/aturan_isian.dart';
import '../../../inti/format.dart';
import '../../../inti/galat.dart';
import '../../../inti/klien_api.dart';
import '../../../inti/konversi.dart';
import '../../../inti/printer.dart';
import '../../../inti/sesi.dart';
import '../../antrean/tampilan/layar_antrean.dart';
import '../data/penjualan_repositori.dart';
import '../state/ditahan_provider.dart';
import 'layar_pindai_barcode.dart';

export 'layar_riwayat_penjualan.dart';

class ItemKeranjang {
  final ItemBarangPos barang;
  final int jumlah;
  final String? statusPratinjau;
  final int? stokTersedia;

  const ItemKeranjang({
    required this.barang,
    required this.jumlah,
    this.statusPratinjau,
    this.stokTersedia,
  });

  int get subtotal => barang.hargaJual * jumlah;

  ItemKeranjang copyWith(
          {int? jumlah, String? statusPratinjau, int? stokTersedia}) =>
      ItemKeranjang(
        barang: barang,
        jumlah: jumlah ?? this.jumlah,
        statusPratinjau: statusPratinjau ?? this.statusPratinjau,
        stokTersedia: stokTersedia ?? this.stokTersedia,
      );
}

final pencetakProvider = Provider<IPencetak>((ref) => PencetakBluetooth());

class LayarPenjualan extends ConsumerStatefulWidget {
  final VoidCallback? onBukaNotifikasi;
  final int jumlahNotifikasi;

  const LayarPenjualan({
    super.key,
    this.onBukaNotifikasi,
    this.jumlahNotifikasi = 0,
  });

  @override
  ConsumerState<LayarPenjualan> createState() => _LayarPenjualanState();
}

class _LayarPenjualanState extends ConsumerState<LayarPenjualan> {
  final _cariCtrl = TextEditingController();
  final List<ItemKeranjang> _keranjang = [];
  List<ItemBarangPos> _hasilCari = [];
  String _filterGolongan = 'semua';
  Map<String, String>? _resep;
  int? _resepTerverifikasiId;
  List<Map<String, dynamic>> _resepSiapTebus = [];
  String _kunciIdempoten = const Uuid().v4();
  Timer? _debouncePratinjau;
  bool _sedangOfflineEstimasi = false;
  bool _dariCacheKatalog = false;
  String? _galatKatalog;
  String? _pesanInfo;
  HasilSimpanPenjualan? _hasilBerhasil;
  Map<String, dynamic>? _strukTerakhir;
  bool _tertundaTerakhir = false;
  List<({String nama, int jumlah, int hargaSatuan, int subtotal})>
      _barisTertunda = const [];
  int _totalTertunda = 0;

  // Pengaturan apotek & pajak (untuk pratinjau struk 1:1 di keranjang)
  String _namaApotek = 'Apotek PharmaPOS';
  String _kakiStruk = 'Terima kasih, semoga lekas sembuh';
  bool _statusPkp = false;
  String _npwp = '';
  bool _hargaTermasukPpn = true;
  double _tarifPpnPersen = tarifPpnAcuanBawaan;
  int _dppPembilang = dppPembilangAcuanBawaan;
  int _dppPenyebut = dppPenyebutAcuanBawaan;
  bool _wajibPindaiBatch = false;

  // Pratinjau FEFO & konfirmasi batch fisik
  String? _versiAlokasiFefo;
  Map<int, Map<String, dynamic>> _alokasiFefoPerBarang = {};
  final Set<int> _konfirmasiBatchBarang = {};
  final Map<int, ({int batchId, String nomorBatch, String alasan})> _overrideBatch = {};

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(penjualanRepositoriProvider).segarkanCacheBarang();
      _cariBarang('');
      _muatResepSiapTebus();
      _muatPengaturanPajak();
    });
  }

  Future<void> _muatPengaturanPajak() async {
    try {
      final k = ref.read(klienApiProvider);
      final res = await k.kirim(() => k.dio.get('/pengaturan'));
      final d = res.data['data'] as Map<String, dynamic>;
      final apotek = (d['apotek'] as Map?)?.cast<String, dynamic>() ?? const {};
      if (!mounted) return;
      setState(() {
        _namaApotek = (apotek['nama'] ?? 'Apotek PharmaPOS').toString();
        _kakiStruk = (d['kaki_struk'] ?? 'Terima kasih, semoga lekas sembuh').toString();
        _statusPkp = d['status_pkp'] == true;
        _npwp = (d['npwp'] ?? '').toString();
        _hargaTermasukPpn = d['harga_termasuk_ppn'] != false;
        _tarifPpnPersen = (d['tarif_ppn_persen'] as num?)?.toDouble() ?? tarifPpnAcuanBawaan;
        _dppPembilang = (d['dpp_pembilang'] as num?)?.toInt() ?? dppPembilangAcuanBawaan;
        _dppPenyebut = (d['dpp_penyebut'] as num?)?.toInt() ?? dppPenyebutAcuanBawaan;
        _wajibPindaiBatch = d['wajib_pindai_batch'] == true;
      });
    } catch (e) {
      // Pengaturan struk/PPN kasir opsional; fallback ke nilai default jika gagal dimuat
      debugPrint('Gagal memuat pengaturan struk/PPN di kasir: $e');
    }
  }

  int get _subtotalKeranjang =>
      _keranjang.fold<int>(0, (acc, k) => acc + k.subtotal);

  int get _totalUnitKeranjang =>
      _keranjang.fold<int>(0, (acc, k) => acc + k.jumlah);

  RincianPpn get _rincianPpnKeranjang => hitungPpn(
        nominal: _subtotalKeranjang,
        statusPkp: _statusPkp,
        hargaTermasukPpn: _hargaTermasukPpn,
        tarifPpnPersen: _tarifPpnPersen,
        dppPembilang: _dppPembilang,
        dppPenyebut: _dppPenyebut,
      );

  Future<void> _muatResepSiapTebus() async {
    try {
      final k = ref.read(klienApiProvider);
      final res = await k.kirim(
        () => k.dio.get(
          '/resep-terverifikasi',
          queryParameters: {'status': 'siap_ditebus'},
        ),
      );
      if (mounted) {
        setState(() {
          _resepSiapTebus =
              (res.data['data'] as List).cast<Map<String, dynamic>>();
        });
      }
    } catch (e) {
      // Daftar resep siap tebus bersifat pelengkap; kasir tetap bisa melayani penjualan bebas
      debugPrint('Gagal memuat daftar resep siap tebus: $e');
    }
  }

  Future<void> _pilihResepTerverifikasi(Map<String, dynamic> r) async {
    final repo = ref.read(penjualanRepositoriProvider);
    final daftarObat = (r['daftar_obat'] as List?) ?? const [];
    final ketemu = <({ItemBarangPos barang, int jumlah})>[];
    final bermasalah = <String>[];

    final semuaKatalog = await repo.cariBarang(q: '');

    for (final raw in daftarObat) {
      final o = raw as Map<String, dynamic>;
      final nama = (o['nama'] as String? ?? '').trim();
      final barangId = (o['barang_id'] as num?)?.toInt();
      final qtyMatch =
          RegExp(r'\d+').firstMatch((o['jumlah'] ?? '1').toString());
      final qty = int.tryParse(qtyMatch?.group(0) ?? '1') ?? 1;
      if (nama.isEmpty && barangId == null) continue;

      ItemBarangPos? cocok;
      if (barangId != null) {
        final byId = semuaKatalog.where((b) => b.id == barangId);
        if (byId.isNotEmpty) cocok = byId.first;
      }
      if (cocok == null && nama.isNotEmpty) {
        final byExact = await repo.cariBarang(q: nama);
        if (byExact.isNotEmpty) {
          cocok = byExact.first;
        } else {
          final kataPertama = nama.split(' ').first;
          final byFirst = await repo.cariBarang(q: kataPertama);
          if (byFirst.isNotEmpty) cocok = byFirst.first;
        }
      }

      if (cocok == null) {
        bermasalah.add('$nama (tidak ada di katalog stok)');
      } else if (cocok.stokTotal < qty) {
        bermasalah.add(
          '${cocok.nama} (butuh $qty, stok tersedia ${cocok.stokTotal})',
        );
      } else {
        ketemu.add((barang: cocok, jumlah: qty));
      }
    }

    if (!mounted) return;

    if (bermasalah.isNotEmpty) {
      final lanjut = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Sebagian Obat Tidak Tersedia'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Beberapa obat pada resep ini belum tersedia atau stoknya kurang:',
              ),
              const SizedBox(height: 10),
              for (final item in bermasalah)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('• '),
                      Expanded(child: Text(item)),
                    ],
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Batalkan'),
            ),
            if (ketemu.isNotEmpty)
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Lanjut tanpa obat ini'),
              ),
          ],
        ),
      );
      if (lanjut != true || !mounted) return;
    }

    setState(() {
      _resepTerverifikasiId = (r['id'] as num).toInt();
      _resep = {
        'nomor_resep': (r['nomor_resep'] as String?) ?? '-',
        'nama_dokter': (r['nama_dokter'] as String?) ?? '-',
        'nama_pasien': (r['nama_pasien'] as String?) ?? '-',
        'tanggal_resep': (r['tanggal_resep'] as String?) ?? formatIsoTanggal(DateTime.now()),
      };
      _pesanInfo = null;
    });
    for (final k in ketemu) {
      for (int i = 0; i < k.jumlah; i++) {
        _tambahKeKeranjang(k.barang, lewatiCekResep: true);
      }
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Resep ${r['nomor_resep']} (${ketemu.length} obat) dimasukkan ke keranjang.',
          ),
        ),
      );
    }
  }

  Future<void> _bukaDaftarResepSiapTebus() async {
    await _muatResepSiapTebus();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(TokenRadius.sedang)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(TokenJarak.j4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Resep Siap Tebus (${_resepSiapTebus.length})',
                    style: TokenTipografi.seksi,
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(LucideIcons.x, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: TokenJarak.j2),
              if (_resepSiapTebus.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: TokenJarak.j5),
                  child: Text(
                    'Belum ada resep terverifikasi dari Apoteker yang menunggu ditebus.',
                    textAlign: TextAlign.center,
                    style: TokenTipografi.tabel,
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 380),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: _resepSiapTebus.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: TokenJarak.j2),
                    itemBuilder: (_, i) {
                      final r = _resepSiapTebus[i];
                      final obat = (r['daftar_obat'] as List?) ?? const [];
                      return Container(
                        padding: const EdgeInsets.all(TokenJarak.j3),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: TokenGaris.pemisah),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  (r['nomor_resep'] as String?) ?? '-',
                                  style: TokenTipografi.dasar
                                      .copyWith(fontWeight: FontWeight.w700),
                                ),
                                const ChipStatus(
                                  label: 'Terverifikasi Apoteker',
                                  varian: VarianStatus.success,
                                  padat: true,
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Pasien: ${r['nama_pasien']} · Dokter: ${r['nama_dokter']}',
                              style: TokenTipografi.tabel,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${obat.length} obat · ${formatTanggalJam(r['diverifikasi_pada'])}',
                              style: TokenTipografi.keterangan,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              obat
                                  .map((o) {
                                    final m = o as Map<String, dynamic>;
                                    return '${m['nama']} (${m['jumlah'] ?? '1'})';
                                  })
                                  .join(', '),
                              style: TokenTipografi.keterangan,
                            ),
                            const SizedBox(height: TokenJarak.j2),
                            TombolPos(
                              label: 'Masukkan ke Keranjang',
                              ikon: LucideIcons.shoppingCart,
                              onPressed: () {
                                Navigator.pop(ctx);
                                _pilihResepTerverifikasi(r);
                              },
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _cariCtrl.dispose();
    _debouncePratinjau?.cancel();
    super.dispose();
  }

  Future<void> _cariBarang(String q) async {
    try {
      final repo = ref.read(penjualanRepositoriProvider);
      final res = await repo.cariBarang(q: q);
      if (mounted) {
        setState(() {
          _hasilCari = res;
          _dariCacheKatalog = repo.terakhirDariCache;
          _galatKatalog = null;
        });
      }
    } catch (e, st) {
      debugPrint('Gagal memuat katalog barang di Kasir: $e\n$st');
      if (mounted) {
        setState(() {
          _galatKatalog = e is GalatApi
              ? e.pesan
              : 'Gagal memuat daftar obat. Periksa koneksi lalu coba lagi.';
        });
      }
    }
  }

  Future<void> _pindaiBarcode() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LayarPindaiBarcode(
          onKodeTerpindai: (kode) async {
            final repo = ref.read(penjualanRepositoriProvider);
            var res = await repo.cariBarang(barcode: kode);
            if (res.isEmpty) {
              res = await repo.cariBarang(q: kode);
            }
            if (res.isEmpty) return null;
            if (mounted) _tambahKeKeranjang(res.first);
            return res.first.nama;
          },
        ),
      ),
    );
  }

  Future<void> _tahanTransaksi() async {
    if (_keranjang.isEmpty) return;
    final labelCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tahan Transaksi'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Simpan keranjang sementara tanpa memotong stok. Anda dapat melanjutkannya dari tab Ditahan.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: labelCtrl,
              autofocus: true,
              maxLength: 80,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                counterText: '',
                labelText: 'Nama / catatan pelanggan (opsional)',
                hintText: 'Contoh: Ibu baju merah',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Tahan'),
          ),
        ],
      ),
    );
    final label = labelCtrl.text.trim();
    Future<void>.delayed(const Duration(milliseconds: 300), labelCtrl.dispose);
    if (ok != true || !mounted) return;

    final items = _keranjang
        .map((k) => {
              'id': k.barang.id,
              'kode': k.barang.kode,
              'barcode': k.barang.barcode,
              'nama': k.barang.nama,
              'golongan': k.barang.golongan,
              'satuan': k.barang.satuan,
              'harga_jual': k.barang.hargaJual,
              'stok_total': k.barang.stokTotal,
              'jumlah': k.jumlah,
            })
        .toList();
    await ref.read(ditahanProvider.notifier).tahanKeranjang(
          label: label.isEmpty ? 'Pelanggan (${formatJam(DateTime.now())})' : label,
          items: items,
        );
    if (!mounted) return;
    setState(() {
      _keranjang.clear();
      _resep = null;
      _resepTerverifikasiId = null;
      _kunciIdempoten = const Uuid().v4();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Transaksi ditahan. Buka tab Ditahan untuk melanjutkan.'),
      ),
    );
  }

  static const _golonganWajibResep = {
    'keras',
    'prekursor',
    'psikotropika',
    'narkotika',
  };

  bool _apakahWajibResep(String golongan) =>
      _golonganWajibResep.contains(golongan.toLowerCase());

  List<String> get _daftarNamaObatWajibResep => _keranjang
      .where((k) => _apakahWajibResep(k.barang.golongan))
      .map((k) => k.barang.nama)
      .toList();

  bool get _butuhIsiResep =>
      _daftarNamaObatWajibResep.isNotEmpty && _resepTerverifikasiId == null;

  Widget _logoGolonganObat(String golongan) {
    final g = golongan.toLowerCase();
    switch (g) {
      case 'bebas':
        return Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: const Color(0xFFDCFCE7),
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              color: const Color(0xFF16A34A),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.black87, width: 1.8),
            ),
          ),
        );
      case 'bebas_terbatas':
        return Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: const Color(0xFFDBEAFE),
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              color: const Color(0xFF2563EB),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.black87, width: 1.8),
            ),
          ),
        );
      case 'keras':
      case 'psikotropika':
        return Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: const Color(0xFFFEE2E2),
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: const Color(0xFFDC2626),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.black87, width: 1.8),
            ),
            alignment: Alignment.center,
            child: const Text(
              'K',
              style: TextStyle(
                color: Colors.black,
                fontWeight: FontWeight.w900,
                fontSize: 13,
                height: 1,
              ),
            ),
          ),
        );
      case 'prekursor':
      case 'oot':
        return Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: const Color(0xFFFEF3C7),
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: const Color(0xFFD97706),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.black87, width: 1.8),
            ),
            alignment: Alignment.center,
            child: const Text(
              'K',
              style: TextStyle(
                color: Colors.black,
                fontWeight: FontWeight.w900,
                fontSize: 13,
                height: 1,
              ),
            ),
          ),
        );
      case 'narkotika':
        return Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: const Color(0xFFFEE2E2),
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFDC2626), width: 2),
            ),
            alignment: Alignment.center,
            child: const Text(
              '+',
              style: TextStyle(
                color: Color(0xFFDC2626),
                fontWeight: FontWeight.w900,
                fontSize: 15,
                height: 1,
              ),
            ),
          ),
        );
      default:
        return Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: TokenLatar.terpilih,
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(LucideIcons.pill, size: 20, color: TokenAksi.utama),
        );
    }
  }

  ({Color latar, Color teks}) _warnaBadgeGolongan(String golongan) {
    switch (golongan.toLowerCase()) {
      case 'bebas':
        return (latar: const Color(0xFFDCFCE7), teks: const Color(0xFF166534));
      case 'bebas_terbatas':
        return (latar: const Color(0xFFDBEAFE), teks: const Color(0xFF1E40AF));
      case 'keras':
      case 'psikotropika':
      case 'narkotika':
        return (latar: TokenStatus.bahayaLatar, teks: TokenStatus.bahayaTeks);
      case 'prekursor':
      case 'oot':
        return (latar: const Color(0xFFFEF3C7), teks: const Color(0xFF92400E));
      default:
        return (latar: TokenStatus.berhasilLatar, teks: TokenStatus.berhasilTeks);
    }
  }

  Future<void> _konfirmasiObatWajibResep(ItemBarangPos barang) async {
    final pilihan = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Obat keras wajib verifikasi Apoteker'),
        content: Text(
          '${barang.nama} termasuk ${labelGolongan(barang.golongan)}.\n\n'
          'Sesuai aturan pelayanan kefarmasian, obat keras hanya bisa dijual dari resep yang sudah dikaji dan diverifikasi oleh Apoteker.\n\n'
          'Jika pelanggan membawa resep kertas, pilih "Terima Resep dari Pelanggan" untuk dikirim ke Apoteker. Jika sudah diverifikasi, pilih "Pilih Resep Terverifikasi".',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'batal'),
            child: const Text('Batal'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx, 'terima_resep'),
            child: const Text('Terima Resep dari Pelanggan'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, 'pilih_resep'),
            child: const Text('Pilih Resep Terverifikasi'),
          ),
        ],
      ),
    );
    if (!mounted || pilihan == null || pilihan == 'batal') return;
    if (pilihan == 'pilih_resep') {
      await _bukaDaftarResepSiapTebus();
      return;
    }
    if (pilihan == 'terima_resep') {
      await _bukaDialogTerimaResep();
    }
  }

  void _tambahKeKeranjang(
    ItemBarangPos barang, {
    bool tampilkanSnackbar = true,
    bool lewatiCekResep = false,
  }) {
    if (!lewatiCekResep &&
        _apakahWajibResep(barang.golongan) &&
        _resepTerverifikasiId == null) {
      _konfirmasiObatWajibResep(barang);
      return;
    }
    final idx = _keranjang.indexWhere((k) => k.barang.id == barang.id);
    final jumlahBaru = idx >= 0 ? _keranjang[idx].jumlah + 1 : 1;
    if (barang.stokTotal > 0 && jumlahBaru > barang.stokTotal) {
      setState(() {
        _pesanInfo =
            'Stok ${barang.nama} tersisa ${barang.stokTotal} ${barang.satuan}.';
      });
      return;
    }
    setState(() {
      _pesanInfo = null;
      if (idx >= 0) {
        _keranjang[idx] = _keranjang[idx].copyWith(jumlah: jumlahBaru);
      } else {
        _keranjang.add(ItemKeranjang(barang: barang, jumlah: 1));
      }
    });
    _jadwalkanPratinjau();
    if (tampilkanSnackbar && mounted) {
      final messenger = ScaffoldMessenger.maybeOf(context);
      messenger?.hideCurrentSnackBar();
      messenger?.showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 3),
          persist: false,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 84),
          content: Text('${barang.nama} ditambahkan'),
          action: SnackBarAction(
            label: 'Batal',
            onPressed: () {
              final cur = _keranjang.indexWhere((k) => k.barang.id == barang.id);
              if (cur >= 0) _ubahJumlah(cur, _keranjang[cur].jumlah - 1);
            },
          ),
        ),
      );
    }
  }

  void _ubahJumlah(int index, int jumlahBaru) {
    final item = _keranjang[index];
    if (jumlahBaru > 0 &&
        item.barang.stokTotal > 0 &&
        jumlahBaru > item.barang.stokTotal) {
      setState(() {
        _pesanInfo =
            'Stok ${item.barang.nama} tersisa ${item.barang.stokTotal} ${item.barang.satuan}.';
      });
      return;
    }
    setState(() {
      _pesanInfo = null;
      if (jumlahBaru <= 0) {
        _keranjang.removeAt(index);
      } else {
        _keranjang[index] = _keranjang[index].copyWith(jumlah: jumlahBaru);
      }
    });
    _jadwalkanPratinjau();
  }

  void _jadwalkanPratinjau() {
    _debouncePratinjau?.cancel();
    if (_keranjang.isEmpty) return;
    _debouncePratinjau =
        Timer(const Duration(milliseconds: 300), _jalankanPratinjau);
  }

  Future<void> _jalankanPratinjau() async {
    if (_keranjang.isEmpty) return;
    try {
      final res = await ref.read(penjualanRepositoriProvider).pratinjau(
            _keranjang
                .map((k) => (barangId: k.barang.id, jumlah: k.jumlah))
                .toList(),
          );
      if (!mounted) return;
      setState(() {
        _sedangOfflineEstimasi = false;
        for (int i = 0; i < _keranjang.length; i++) {
          final p = res.perBarang[_keranjang[i].barang.id];
          if (p != null) {
            _keranjang[i] = _keranjang[i].copyWith(
              statusPratinjau: p.status,
              stokTersedia: p.stokTersedia,
            );
          }
        }
      });
      await _muatPratinjauFefo();
    } on GalatApi catch (g) {
      if (g.adalahGalatJaringan && mounted) {
        setState(() => _sedangOfflineEstimasi = true);
      }
    }
  }

  Future<void> _muatPratinjauFefo() async {
    if (_keranjang.isEmpty) {
      if (mounted) {
        setState(() {
          _versiAlokasiFefo = null;
          _alokasiFefoPerBarang = {};
        });
      }
      return;
    }
    try {
      final k = ref.read(klienApiProvider);
      final res = await k.kirim(
        () => k.dio.post('/penjualan/pratinjau-fefo', data: {
          'baris': _keranjang
              .map((it) => {'barang_id': it.barang.id, 'jumlah': it.jumlah})
              .toList(),
        }),
      );
      final d = (res.data['data'] as Map?)?.cast<String, dynamic>();
      if (d == null || !mounted) return;
      final peta = <int, Map<String, dynamic>>{};
      for (final raw in (d['item'] as List? ?? const [])) {
        final m = Map<String, dynamic>.from(raw as Map);
        peta[bacaInt(m['barang_id'])] = m;
      }
      setState(() {
        _versiAlokasiFefo = d['versi_alokasi']?.toString();
        _alokasiFefoPerBarang = peta;
      });
    } catch (e) {
      // Pratinjau FEFO bersifat bantuan visual saat offline / endpoint belum siap
      debugPrint('[Kasir] Gagal memuat pratinjau FEFO: $e');
    }
  }

  bool get _semuaBatchTerkonfirmasi {
    if (!_wajibPindaiBatch) return true;
    return _keranjang.every((k) => _konfirmasiBatchBarang.contains(k.barang.id));
  }

  int get _totalKeranjang => _rincianPpnKeranjang.totalDibayar;

  bool get _bisaBayar {
    if (_keranjang.isEmpty) return false;
    if (_butuhIsiResep) return false;
    if (!_semuaBatchTerkonfirmasi) return false;
    if (_sedangOfflineEstimasi) return true;
    return _keranjang
        .every((k) => k.statusPratinjau == null || k.statusPratinjau == 'ok');
  }

  Future<void> _dialogPilihAtauOverrideBatch(
    BuildContext sheetCtx,
    ItemKeranjang item,
    Map<String, dynamic> infoFefo,
    StateSetter setSheetState, {
    String? batchTerpindai,
  }) async {
    final pengambilan =
        ((infoFefo['pengambilan'] as List?) ?? const []).cast<Map<String, dynamic>>();
    final semuaBatch =
        ((infoFefo['semua_batch_tersedia'] as List?) ?? const []).cast<Map<String, dynamic>>();
    final fefoPertama = pengambilan.isNotEmpty ? pengambilan.first : null;
    final nomorFefo = fefoPertama?['nomor_batch']?.toString() ?? '-';
    final edFefo = fefoPertama?['tanggal_kedaluwarsa']?.toString() ?? '-';

    Map<String, dynamic>? dipilih;
    if (batchTerpindai != null) {
      final cocok = semuaBatch
          .where((b) =>
              b['nomor_batch'].toString().toUpperCase() ==
              batchTerpindai.trim().toUpperCase())
          .toList();
      if (cocok.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Batch "$batchTerpindai" bukan milik ${item.barang.nama} atau tidak ditemukan.',
            ),
          ),
        );
        return;
      }
      dipilih = cocok.first;
    } else {
      dipilih = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (dCtx) => SimpleDialog(
          title: Text('Pilih Batch · ${item.barang.nama}'),
          children: semuaBatch
              .map((b) => SimpleDialogOption(
                    onPressed: () => Navigator.of(dCtx).pop(b),
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text('${b['nomor_batch']}'),
                      subtitle: Text(
                        'ED ${b['tanggal_kedaluwarsa']} · Stok ${b['stok']}'
                        '${bacaBool(b['kedaluwarsa']) ? ' (KEDALUWARSA)' : ''}',
                      ),
                    ),
                  ))
              .toList(),
        ),
      );
    }
    if (dipilih == null || !mounted) return;

    if (bacaBool(dipilih['kedaluwarsa'])) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Batch kedaluwarsa ditolak dan tidak boleh dijual.'),
        ),
      );
      return;
    }

    final batchIdPilih = bacaInt(dipilih['batch_id']);
    final nomorPilih = '${dipilih['nomor_batch']}';
    final fefoBatchId = fefoPertama != null ? bacaInt(fefoPertama['batch_id']) : null;

    if (fefoBatchId != null && batchIdPilih == fefoBatchId) {
      setState(() {
        _overrideBatch.remove(item.barang.id);
        _konfirmasiBatchBarang.add(item.barang.id);
      });
      if (sheetCtx.mounted) setSheetState(() {});
      return;
    }

    // Bukan batch FEFO -> tampilkan dialog peringatan & alasan wajib
    const daftarAlasan = [
      'Kemasan batch FEFO rusak',
      'Permintaan dokter/pasien',
      'Batch FEFO tidak ditemukan di rak',
    ];
    String alasanDipilih = daftarAlasan.first;
    final konfirmasiOverride = await showDialog<bool>(
      context: context,
      builder: (dCtx) => StatefulBuilder(
        builder: (dCtx, setD) => AlertDialog(
          title: const Text('Bukan Batch FEFO'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Bukan batch FEFO. Ambil Batch $nomorFefo (ED $edFefo) lebih dulu.',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              const Text('Jika tetap memakai batch ini, pilih alasan wajib:'),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                initialValue: alasanDipilih,
                isExpanded: true,
                items: daftarAlasan
                    .map((a) => DropdownMenuItem(value: a, child: Text(a)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setD(() => alasanDipilih = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dCtx).pop(false),
              child: const Text('Ambil yang benar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dCtx).pop(true),
              child: const Text('Gunakan batch ini'),
            ),
          ],
        ),
      ),
    );
    if (konfirmasiOverride == true && mounted) {
      setState(() {
        _overrideBatch[item.barang.id] = (
          batchId: batchIdPilih,
          nomorBatch: nomorPilih,
          alasan: alasanDipilih,
        );
        _konfirmasiBatchBarang.add(item.barang.id);
      });
      if (sheetCtx.mounted) setSheetState(() {});
    }
  }

  Widget _bangunInstruksiFefoBaris(
    BuildContext sheetCtx,
    ItemKeranjang item,
    StateSetter setSheetState,
  ) {
    final info = _alokasiFefoPerBarang[item.barang.id];
    if (info == null) return const SizedBox.shrink();
    final pengambilan =
        ((info['pengambilan'] as List?) ?? const []).cast<Map<String, dynamic>>();
    if (pengambilan.isEmpty) return const SizedBox.shrink();
    final ov = _overrideBatch[item.barang.id];
    final terkonfirmasi = _konfirmasiBatchBarang.contains(item.barang.id);

    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: ov != null
              ? AppColors.warning
              : terkonfirmasi
                  ? AppColors.success
                  : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (ov != null)
            Text(
              'Override Batch: ${ov.nomorBatch} (${ov.alasan})',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.warning,
              ),
            )
          else
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: pengambilan.map((p) {
                final sisaHari = bacaInt(p['sisa_hari'], bawaan: 365);
                final warna = sisaHari <= 30
                    ? AppColors.danger
                    : sisaHari <= 90
                        ? AppColors.warning
                        : AppColors.primary;
                final rak = p['lokasi_rak']?.toString();
                final teksRak = (rak != null && rak.isNotEmpty) ? ' · Rak $rak' : '';
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  decoration: BoxDecoration(
                    color: warna.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'Ambil: ${p['jumlah']} dari Batch ${p['nomor_batch']} · ED ${formatTanggalPendek(p['tanggal_kedaluwarsa'])}$teksRak',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: warna,
                    ),
                  ),
                );
              }).toList(),
            ),
          if (_wajibPindaiBatch) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    String? kodeScan;
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => LayarPindaiBarcode(
                          onKodeTerpindai: (kode) async {
                            kodeScan = kode;
                            return kode;
                          },
                        ),
                      ),
                    );
                    if (kodeScan == null || !mounted || !sheetCtx.mounted) return;
                    final gs1 = parseGs1Barcode(kodeScan!);
                    final nomorBatch = gs1?.nomorBatch ?? kodeScan!.trim();
                    await _dialogPilihAtauOverrideBatch(
                      sheetCtx,
                      item,
                      info,
                      setSheetState,
                      batchTerpindai: nomorBatch,
                    );
                  },
                  icon: const Icon(LucideIcons.scanBarcode, size: 14),
                  label: const Text('Pindai Batch', style: TextStyle(fontSize: 12)),
                ),
                TextButton(
                  onPressed: () => _dialogPilihAtauOverrideBatch(
                    sheetCtx,
                    item,
                    info,
                    setSheetState,
                  ),
                  child: const Text('Pilih Manual', style: TextStyle(fontSize: 12)),
                ),
                InkWell(
                  onTap: () {
                    setState(() {
                      if (terkonfirmasi) {
                        _konfirmasiBatchBarang.remove(item.barang.id);
                      } else {
                        _konfirmasiBatchBarang.add(item.barang.id);
                      }
                    });
                    if (sheetCtx.mounted) setSheetState(() {});
                  },
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        terkonfirmasi
                            ? LucideIcons.checkSquare
                            : LucideIcons.square,
                        size: 16,
                        color: terkonfirmasi ? AppColors.success : AppColors.textSecondary,
                      ),
                      const SizedBox(width: 4),
                      const Text(
                        'Sudah diambil sesuai batch',
                        style: TextStyle(fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  String _formatLembarAmbilBarang() {
    final buf = StringBuffer();
    buf.writeln('=== LEMBAR AMBIL BARANG (FEFO) ===');
    buf.writeln('Apotek : $_namaApotek');
    if (_hasilBerhasil != null) {
      buf.writeln('No. Trx: ${_hasilBerhasil!.nomor}');
    }
    buf.writeln('----------------------------------');
    final baris = ((_strukTerakhir?['baris'] as List?) ?? const [])
        .cast<Map<String, dynamic>>();
    for (final b in baris) {
      buf.writeln('- ${b['nama'] ?? b['barang_nama'] ?? '-'} (${b['jumlah']} unit)');
      final batches = ((b['batch'] as List?) ?? (b['pengambilan'] as List?) ?? const [])
          .cast<Map<String, dynamic>>();
      for (final bt in batches) {
        buf.writeln(
          '   Ambil ${bt['jumlah']} dari Batch ${bt['nomor_batch'] ?? '-'} · ED ${bt['tanggal_kedaluwarsa'] ?? '-'}',
        );
      }
    }
    return buf.toString();
  }

  Widget _barisStruk(String label, String nilai, {bool bold = false, Color? warna}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: TokenTipografi.keterangan.copyWith(
                color: AppColors.textPrimary,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            nilai,
            style: TokenTipografi.angkaTabular(TokenTipografi.keterangan).copyWith(
              color: warna ?? AppColors.textPrimary,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  String _formatTeksStruk(Map<String, dynamic> struk) {
    final ap = (struk['apotek'] as Map?)?.cast<String, dynamic>() ?? const {};
    final statusPkp = ap['status_pkp'] == true || struk['status_pkp_saat_transaksi'] == true;
    final baris = (struk['baris'] as List?) ?? const [];
    final total = (struk['total'] as num?)?.toInt() ?? 0;
    final ppn = (struk['ppn_nominal'] as num?)?.toInt() ?? 0;
    final dpp = (struk['dpp_nilai_lain'] as num?)?.toInt() ?? 0;
    final subtotal = (struk['subtotal_harga_jual'] as num?)?.toInt() ?? (total - ppn);
    final sb = StringBuffer()
      ..writeln(ap['nama'] ?? _namaApotek)
      ..writelnIfNotEmpty(ap['alamat']?.toString())
      ..writelnIfNotEmpty(statusPkp ? 'NPWP: ${ap['npwp'] ?? ''}' : null)
      ..writelnIfNotEmpty(
        (ap['nama_apj']?.toString() ?? '').isNotEmpty
            ? 'APJ: ${ap['nama_apj']} ${(ap['nomor_sipa']?.toString() ?? '').isNotEmpty ? '(${ap['nomor_sipa']})' : ''}'
            : null,
      )
      ..writeln('--------------------------------')
      ..writeln('No: ${struk['nomor'] ?? '-'}')
      ..writeln('Bayar: ${struk['cara_bayar'] ?? '-'}')
      ..writeln('--------------------------------');
    for (final raw in baris) {
      final b = (raw as Map).cast<String, dynamic>();
      sb.writeln('${b['nama']}');
      sb.writeln('  ${b['jumlah']} x ${formatRupiah((b['harga_satuan'] as num).toInt())} = ${formatRupiah((b['subtotal'] as num).toInt())}');
    }
    sb.writeln('--------------------------------');
    if (statusPkp && ppn > 0) {
      final labelPpn =
          'PPN ${formatPersenRingkas((ap['tarif_ppn_persen'] as num?) ?? _tarifPpnPersen)}';
      sb.writeln('Harga Jual    : ${formatRupiah(subtotal)}');
      sb.writeln('DPP (${ap['dpp_pembilang'] ?? _dppPembilang}/${ap['dpp_penyebut'] ?? _dppPenyebut})   : ${formatRupiah(dpp)}');
      sb.writeln('${labelPpn.padRight(14)}: ${formatRupiah(ppn)}');
    }
    sb.writeln('TOTAL         : ${formatRupiah(total)}');
    if (struk['uang_diterima'] != null) {
      sb.writeln('Diterima      : ${formatRupiah((struk['uang_diterima'] as num).toInt())}');
      sb.writeln('Kembalian     : ${formatRupiah((struk['kembalian'] as num?)?.toInt() ?? 0)}');
    }
    sb.writeln('--------------------------------');
    sb.writeln(ap['kaki_struk'] ?? _kakiStruk);
    return sb.toString();
  }

  Future<void> _bukaSheetKeranjang() async {
    if (_keranjang.isEmpty) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final rincian = _rincianPpnKeranjang;
          return SafeArea(
            child: SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.88,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.borderStrong,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      TokenJarak.j4,
                      0,
                      TokenJarak.j4,
                      TokenJarak.j2,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Keranjang (${_keranjang.length} barang · $_totalUnitKeranjang unit)',
                                style: TokenTipografi.seksi,
                              ),
                              Text(
                                _statusPkp && _npwp.isNotEmpty
                                    ? '$_namaApotek · NPWP $_npwp'
                                    : _namaApotek,
                                style: TokenTipografi.keterangan,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Tutup',
                          onPressed: () => Navigator.of(ctx).pop(),
                          icon: const Icon(LucideIcons.x),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: TokenJarak.j4),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        ActionChip(
                          avatar: Icon(
                            LucideIcons.fileText,
                            size: 16,
                            color: _resep != null
                                ? TokenStatus.berhasilTeks
                                : TokenAksi.utama,
                          ),
                          label: Text(_resep != null ? 'Resep ✓' : 'Isi Resep'),
                          onPressed: () async {
                            await _isiResepDialog();
                            if (ctx.mounted) setSheetState(() {});
                          },
                        ),
                        ActionChip(
                          avatar: const Icon(
                            LucideIcons.pauseCircle,
                            size: 16,
                            color: AppColors.warning,
                          ),
                          label: const Text('Tahan'),
                          onPressed: () async {
                            Navigator.of(ctx).pop();
                            await _tahanTransaksi();
                          },
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 16, color: AppColors.border),
                  Expanded(
                    child: _keranjang.isEmpty
                        ? const KeadaanKosong(
                            ikon: LucideIcons.shoppingCart,
                            judul: 'Keranjang kosong',
                            deskripsi: 'Tambahkan obat dari daftar barang.',
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.symmetric(
                              horizontal: TokenJarak.j4,
                            ),
                            itemCount: _keranjang.length,
                            itemBuilder: (_, i) {
                              final item = _keranjang[i];
                              String? pesanBaris;
                              if (item.statusPratinjau == 'stok_tidak_cukup') {
                                pesanBaris =
                                    'Stok tidak cukup (sisa ${item.stokTersedia ?? 0})';
                              } else if (item.statusPratinjau ==
                                  'semua_batch_kedaluwarsa') {
                                pesanBaris = 'Semua batch kedaluwarsa';
                              } else if (item.statusPratinjau == 'barang_nonaktif') {
                                pesanBaris = 'Barang nonaktif';
                              }
                              return Dismissible(
                                key: ValueKey('cart_${item.barang.id}'),
                                direction: DismissDirection.endToStart,
                                background: Container(
                                  alignment: Alignment.centerRight,
                                  padding: const EdgeInsets.only(right: 16),
                                  margin: const EdgeInsets.only(bottom: TokenJarak.j2),
                                  decoration: BoxDecoration(
                                    color: AppColors.dangerBg,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Icon(
                                    LucideIcons.trash2,
                                    color: AppColors.danger,
                                  ),
                                ),
                                onDismissed: (_) {
                                  _ubahJumlah(i, 0);
                                  if (_keranjang.isEmpty && ctx.mounted) {
                                    Navigator.of(ctx).pop();
                                  } else if (ctx.mounted) {
                                    setSheetState(() {});
                                  }
                                },
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: TokenJarak.j2),
                                  padding: const EdgeInsets.all(TokenJarak.j3),
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceAlt,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              item.barang.nama,
                                              style: TokenTipografi.dasar
                                                  .copyWith(fontWeight: FontWeight.w600),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            formatRupiah(item.subtotal),
                                            style: TokenTipografi.angkaTabular(
                                                    TokenTipografi.dasar)
                                                .copyWith(fontWeight: FontWeight.w700),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Row(
                                        children: [
                                          Text(
                                            '${formatRupiah(item.barang.hargaJual)} / ${item.barang.satuan}',
                                            style: TokenTipografi.keterangan,
                                          ),
                                          const Spacer(),
                                          IconButton(
                                            visualDensity: VisualDensity.compact,
                                            onPressed: () {
                                              _ubahJumlah(i, item.jumlah - 1);
                                              if (_keranjang.isEmpty && ctx.mounted) {
                                                Navigator.of(ctx).pop();
                                              } else if (ctx.mounted) {
                                                setSheetState(() {});
                                              }
                                            },
                                            icon: const Icon(LucideIcons.minus, size: 16),
                                          ),
                                          SizedBox(
                                            width: 30,
                                            child: Text(
                                              '${item.jumlah}',
                                              textAlign: TextAlign.center,
                                              style: TokenTipografi.angkaTabular(
                                                      TokenTipografi.dasar)
                                                  .copyWith(fontWeight: FontWeight.w700),
                                            ),
                                          ),
                                          IconButton(
                                            visualDensity: VisualDensity.compact,
                                            onPressed: () {
                                              _ubahJumlah(i, item.jumlah + 1);
                                              if (ctx.mounted) setSheetState(() {});
                                            },
                                            icon: const Icon(LucideIcons.plus, size: 16),
                                          ),
                                        ],
                                      ),
                                      if (pesanBaris != null)
                                        Text(
                                          pesanBaris,
                                          style: TokenTipografi.keterangan
                                              .copyWith(color: TokenStatus.bahayaTeks),
                                        ),
                                      _bangunInstruksiFefoBaris(ctx, item, setSheetState),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                  // Ringkasan Pratinjau Struk (1:1 dengan Struk Digital)
                  Container(
                    padding: const EdgeInsets.fromLTRB(
                      TokenJarak.j4,
                      TokenJarak.j3,
                      TokenJarak.j4,
                      TokenJarak.j3,
                    ),
                    decoration: const BoxDecoration(
                      color: AppColors.surface,
                      border: Border(top: BorderSide(color: AppColors.border)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_statusPkp) ...[
                          _barisStruk(
                            'Subtotal (Harga Jual)',
                            formatRupiah(rincian.subtotalHargaJual),
                          ),
                          _barisStruk(
                            'DPP Nilai Lain (${rincian.dppPembilang}/${rincian.dppPenyebut})',
                            formatRupiah(rincian.dppNilaiLain),
                          ),
                          _barisStruk(
                            'PPN ${formatPersenRingkas(rincian.tarifPpnPersen)}',
                            formatRupiah(rincian.ppn),
                          ),
                          const Divider(height: 12, color: AppColors.border),
                        ],
                        _barisStruk(
                          'TOTAL',
                          formatRupiah(rincian.totalDibayar),
                          bold: true,
                          warna: AppColors.primary,
                        ),
                        if (_statusPkp && _hargaTermasukPpn)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              'Harga sudah termasuk PPN (PMK 131/2024)',
                              style: TokenTipografi.keterangan.copyWith(fontSize: 11),
                            ),
                          ),
                        if (_butuhIsiResep) ...[
                          const SizedBox(height: TokenJarak.j2),
                          PesanPos(
                            jenis: JenisPesan.peringatan,
                            teks:
                                'Obat keras (${_daftarNamaObatWajibResep.join(', ')}) hanya bisa dijual dari resep yang sudah diverifikasi Apoteker.',
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () async {
                                  Navigator.of(ctx).pop();
                                  await _bukaDaftarResepSiapTebus();
                                },
                                icon: const Icon(LucideIcons.fileCheck2, size: 15),
                                label: const Text('Pilih Resep Terverifikasi'),
                              ),
                              OutlinedButton.icon(
                                onPressed: () async {
                                  Navigator.of(ctx).pop();
                                  await _bukaDialogTerimaResep();
                                },
                                icon: const Icon(LucideIcons.camera, size: 15),
                                label: const Text('Terima Resep dari Pelanggan'),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: TokenJarak.j3),
                        TombolPos(
                          label: _butuhIsiResep
                              ? 'Pilih Resep Terverifikasi untuk Bayar'
                              : !_semuaBatchTerkonfirmasi
                                  ? 'Konfirmasi Semua Batch FEFO Dulu'
                                  : 'Bayar ${formatRupiah(rincian.totalDibayar)}',
                          ikon: LucideIcons.wallet,
                          onPressed: _bisaBayar
                              ? () {
                                  Navigator.of(ctx).pop();
                                  _bukaPanelPembayaran();
                                }
                              : null,
                        ),
                        const SizedBox(height: 6),
                        TextButton(
                          onPressed: () {
                            setState(() {
                              _keranjang.clear();
                              _resep = null;
                              _resepTerverifikasiId = null;
                            });
                            Navigator.of(ctx).pop();
                          },
                          child: Text(
                            'Kosongkan Keranjang',
                            style: TokenTipografi.keterangan
                                .copyWith(color: AppColors.danger),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _bukaDialogTerimaResep({Uint8List? fotoAwalBytes}) async {
    final formKey = GlobalKey<FormState>();
    final pasienCtrl = TextEditingController();
    final hpCtrl = TextEditingController();
    final catatanCtrl = TextEditingController();
    Uint8List? fotoBytes = fotoAwalBytes;
    String namaBerkas = 'resep.jpg';
    bool mengirim = false;
    String? galatDialog;

    Future<void> pilihFoto(
      ImageSource sumber,
      void Function(void Function()) setStateDialog,
    ) async {
      try {
        final picker = ImagePicker();
        final picked = await picker.pickImage(
          source: sumber,
          imageQuality: 80,
          maxWidth: 1600,
        );
        if (picked == null) return;
        final b = await picked.readAsBytes();
        if (b.isEmpty) {
          setStateDialog(() => galatDialog = 'Foto tidak dapat dibaca.');
          return;
        }
        setStateDialog(() {
          fotoBytes = b;
          namaBerkas = picked.name.isNotEmpty ? picked.name : 'resep.jpg';
          galatDialog = null;
        });
      } catch (e) {
        setStateDialog(() => galatDialog = 'Gagal mengambil foto: $e');
      }
    }

    final berhasil = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              TokenJarak.j4,
              TokenJarak.j4,
              TokenJarak.j4,
              MediaQuery.of(ctx).viewInsets.bottom + TokenJarak.j4,
            ),
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Terima Resep dari Pelanggan',
                            style: TokenTipografi.seksi,
                          ),
                        ),
                        IconButton(
                          onPressed: mengirim ? null : () => Navigator.pop(ctx, false),
                          icon: const Icon(LucideIcons.x, size: 18),
                        ),
                      ],
                    ),
                    Text(
                      'Foto resep kertas pelanggan untuk dikirim ke Apoteker. Apoteker akan mengkaji resep dan mengirimnya kembali saat siap ditebus.',
                      style: TokenTipografi.keterangan,
                    ),
                    const SizedBox(height: TokenJarak.j3),
                    if (galatDialog != null) ...[
                      PesanPos(jenis: JenisPesan.bahaya, teks: galatDialog!),
                      const SizedBox(height: TokenJarak.j2),
                    ],
                    IsianNamaOrang(
                      controller: pasienCtrl,
                      label: 'Nama Pasien',
                      placeholder: 'Nama lengkap pasien',
                    ),
                    const SizedBox(height: TokenJarak.j2),
                    IsianTeksPos(
                      controller: hpCtrl,
                      label: 'Nomor HP (Opsional)',
                      placeholder: 'Contoh: 081234567890',
                      keyboardType: TextInputType.phone,
                      maxLength: 20,
                    ),
                    const SizedBox(height: TokenJarak.j2),
                    Text(
                      'Foto Resep (Wajib)',
                      style: TokenTipografi.tabel.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    if (fotoBytes != null) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.memory(
                          fotoBytes!,
                          height: 150,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: mengirim
                                ? null
                                : () => pilihFoto(ImageSource.camera, setStateDialog),
                            icon: const Icon(LucideIcons.camera, size: 16),
                            label: const Text('Kamera'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: mengirim
                                ? null
                                : () => pilihFoto(ImageSource.gallery, setStateDialog),
                            icon: const Icon(LucideIcons.image, size: 16),
                            label: const Text('Galeri'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: TokenJarak.j2),
                    IsianCatatan(
                      controller: catatanCtrl,
                      label: 'Catatan Singkat (Opsional)',
                      placeholder: 'Misal: pasien menunggu di ruang tunggu',
                      wajibIsi: false,
                      maksBaris: 2,
                    ),
                    const SizedBox(height: TokenJarak.j3),
                    TombolPos(
                      label: 'Kirim ke Apoteker',
                      ikon: LucideIcons.send,
                      memuat: mengirim,
                      onPressed: mengirim
                          ? null
                          : () async {
                              if (!(formKey.currentState?.validate() ?? false)) {
                                setStateDialog(() => galatDialog =
                                    'Periksa nama pasien yang bertanda merah.');
                                return;
                              }
                              if (fotoBytes == null || fotoBytes!.isEmpty) {
                                setStateDialog(() => galatDialog =
                                    'Foto resep wajib diambil dari kamera atau galeri.');
                                return;
                              }
                              setStateDialog(() {
                                mengirim = true;
                                galatDialog = null;
                              });
                              try {
                                final k = ref.read(klienApiProvider);
                                final form = FormData.fromMap({
                                  'jenis': 'resep',
                                  'berkas': MultipartFile.fromBytes(
                                    fotoBytes!,
                                    filename: namaBerkas,
                                  ),
                                });
                                final up = await k.kirim(
                                  () => k.dio.post('/lampiran', data: form),
                                );
                                final lampiranId =
                                    (up.data['data'] as Map<String, dynamic>)['id']
                                        .toString();
                                await k.kirim(
                                  () => k.dio.post(
                                    '/resep-terverifikasi/terima',
                                    data: {
                                      'nama_pasien': kapitalTiapKata(pasienCtrl.text),
                                      if (hpCtrl.text.trim().isNotEmpty)
                                        'telepon_pasien': hpCtrl.text.trim(),
                                      'lampiran_id': lampiranId,
                                      if (catatanCtrl.text.trim().isNotEmpty)
                                        'catatan_kasir': catatanCtrl.text.trim(),
                                    },
                                  ),
                                );
                                if (ctx.mounted) Navigator.pop(ctx, true);
                              } on GalatApi catch (g) {
                                setStateDialog(() {
                                  mengirim = false;
                                  galatDialog = g.pesan;
                                });
                              } catch (e) {
                                setStateDialog(() {
                                  mengirim = false;
                                  galatDialog = 'Gagal mengirim resep: $e';
                                });
                              }
                            },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    Future<void>.delayed(const Duration(milliseconds: 300), () {
      pasienCtrl.dispose();
      hpCtrl.dispose();
      catatanCtrl.dispose();
    });
    if (berhasil == true && mounted) {
      tampilkanBerhasil(
        context,
        'Resep dikirim ke Apoteker. Tunggu hingga resep siap ditebus.',
      );
    }
  }

  Future<void> _bukaPanelPembayaran() async {
    final hasil = await showModalBottomSheet<_HasilPanelBayar>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(TokenRadius.sedang)),
      ),
      builder: (ctx) => _PanelPembayaran(
        total: _totalKeranjang,
        kunciIdempoten: _kunciIdempoten,
        baris: _keranjang
            .map((k) => (barangId: k.barang.id, jumlah: k.jumlah))
            .toList(),
        sedangOffline: _sedangOfflineEstimasi,
        resepTerverifikasiId: _resepTerverifikasiId,
        versiAlokasi: _versiAlokasiFefo,
        overrideBatch: Map.of(_overrideBatch),
      ),
    );
    if (!mounted || hasil == null) return;

    if (hasil.mintaPilihResep) {
      await _bukaDaftarResepSiapTebus();
      return;
    }

    if (hasil.tertunda) {
      setState(() {
        _tertundaTerakhir = true;
        _barisTertunda = _keranjang
            .map((k) => (
                  nama: k.barang.nama,
                  jumlah: k.jumlah,
                  hargaSatuan: k.barang.hargaJual,
                  subtotal: k.subtotal,
                ))
            .toList();
        _totalTertunda = _totalKeranjang;
        _keranjang.clear();
        _kunciIdempoten = const Uuid().v4();
      });
    } else if (hasil.penjualan != null) {
      final resepId = _resepTerverifikasiId;
      final penjualanId = hasil.penjualan!.id;
      Map<String, dynamic>? strukData;
      try {
        final k = ref.read(klienApiProvider);
        final resStruk = await k.kirim(() => k.dio.get('/penjualan/$penjualanId/struk'));
        strukData = (resStruk.data['data'] as Map?)?.cast<String, dynamic>();
      } catch (e) {
        // Fallback ke ringkasan lokal bila endpoint /struk gagal dimuat
        debugPrint('Gagal memuat data struk penjualan #$penjualanId: $e');
      }
      if (!mounted) return;
      setState(() {
        _hasilBerhasil = hasil.penjualan;
        _strukTerakhir = strukData;
        _tertundaTerakhir = false;
        _keranjang.clear();
        _resep = null;
        _resepTerverifikasiId = null;
        _versiAlokasiFefo = null;
        _alokasiFefoPerBarang = {};
        _konfirmasiBatchBarang.clear();
        _overrideBatch.clear();
        _kunciIdempoten = const Uuid().v4();
      });
      _muatResepSiapTebus();
    }
  }

  Widget _bangunKartuStrukDigital() {
    final s = _strukTerakhir;
    final ap = (s?['apotek'] as Map?)?.cast<String, dynamic>() ?? const {};
    final statusPkp =
        ap['status_pkp'] == true || s?['status_pkp_saat_transaksi'] == true;
    final total =
        (s?['total'] as num?)?.toInt() ?? _hasilBerhasil?.total ?? 0;
    final ppn = (s?['ppn_nominal'] as num?)?.toInt() ?? 0;
    final dpp = (s?['dpp_nilai_lain'] as num?)?.toInt() ?? 0;
    final subtotal =
        (s?['subtotal_harga_jual'] as num?)?.toInt() ?? (total - ppn);
    final baris = (s?['baris'] as List?) ?? const [];
    final resep = (s?['resep'] as Map?)?.cast<String, dynamic>();
    final kembalian =
        (s?['kembalian'] as num?)?.toInt() ?? _hasilBerhasil?.kembalian;

    return Container(
      padding: const EdgeInsets.all(TokenJarak.j4),
      decoration: BoxDecoration(
        color: TokenLatar.halaman,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            (ap['nama'] ?? _namaApotek).toString(),
            textAlign: TextAlign.center,
            style: TokenTipografi.dasar.copyWith(fontWeight: FontWeight.w700),
          ),
          if ((ap['alamat'] ?? '').toString().isNotEmpty)
            Text(
              ap['alamat'].toString(),
              textAlign: TextAlign.center,
              style: TokenTipografi.keterangan,
            ),
          if (statusPkp && (ap['npwp'] ?? '').toString().isNotEmpty)
            Text(
              'NPWP: ${ap['npwp']}',
              textAlign: TextAlign.center,
              style: TokenTipografi.keterangan,
            ),
          if ((ap['nama_apj'] ?? '').toString().isNotEmpty)
            Text(
              'APJ: ${ap['nama_apj']}${(ap['nomor_sipa'] ?? '').toString().isNotEmpty ? ' · SIPA ${ap['nomor_sipa']}' : ''}',
              textAlign: TextAlign.center,
              style: TokenTipografi.keterangan.copyWith(fontSize: 11),
            ),
          const Divider(height: 16, color: AppColors.border),
          _barisStruk('Nomor Struk', _hasilBerhasil?.nomor ?? (s?['nomor'] ?? '-').toString()),
          if (s?['cara_bayar'] != null)
            _barisStruk('Metode Bayar', s!['cara_bayar'].toString().toUpperCase()),
          if (resep != null)
            _barisStruk(
              'Resep Dokter',
              '${resep['nomor_resep'] ?? '-'} (${resep['nama_pasien'] ?? '-'})',
            ),
          if (baris.isNotEmpty) ...[
            const Divider(height: 14, color: AppColors.border),
            for (final raw in baris)
              _barisStruk(
                '${(raw as Map)['nama']} (${raw['jumlah']}×)',
                formatRupiah((raw['subtotal'] as num).toInt()),
              ),
          ],
          const Divider(height: 14, color: AppColors.border),
          if (statusPkp && ppn > 0) ...[
            _barisStruk('Subtotal (Harga Jual)', formatRupiah(subtotal)),
            _barisStruk(
              'DPP Nilai Lain (${ap['dpp_pembilang'] ?? 11}/${ap['dpp_penyebut'] ?? 12})',
              formatRupiah(dpp),
            ),
            _barisStruk(
              'PPN ${formatPersenRingkas((ap['tarif_ppn_persen'] as num?) ?? _tarifPpnPersen)}',
              formatRupiah(ppn),
            ),
            const Divider(height: 12, color: AppColors.border),
          ],
          _barisStruk(
            'TOTAL',
            formatRupiah(total),
            bold: true,
            warna: TokenAksi.utama,
          ),
          if (s?['uang_diterima'] != null)
            _barisStruk(
              'Uang Diterima',
              formatRupiah((s!['uang_diterima'] as num).toInt()),
            ),
          if (kembalian != null)
            _barisStruk(
              'Kembalian',
              formatRupiah(kembalian),
              bold: true,
              warna: TokenStatus.berhasilTeks,
            ),
          const SizedBox(height: 6),
          Text(
            (ap['kaki_struk'] ?? _kakiStruk).toString(),
            textAlign: TextAlign.center,
            style: TokenTipografi.keterangan.copyWith(fontSize: 11),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final printerMac = ref.watch(sesiProvider).printerMac;
    final antreanCount = ref
        .watch(antreanProvider)
        .where((e) => e.status == 'tertunda' || e.status == 'gagal')
        .length;

    // Pulihkan keranjang dari tab Ditahan jika ada
    ref.listen<List<Map<String, dynamic>>?>(keranjangDipulihkanProvider,
        (prev, next) {
      if (next != null && next.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          setState(() {
            _keranjang.clear();
            for (final m in next) {
              _keranjang.add(
                ItemKeranjang(
                  barang: ItemBarangPos(
                    id: (m['id'] as num).toInt(),
                    kode: (m['kode'] as String?) ?? '',
                    barcode: m['barcode'] as String?,
                    nama: (m['nama'] as String?) ?? '',
                    golongan: (m['golongan'] as String?) ?? 'bebas',
                    satuan: (m['satuan'] as String?) ?? 'strip',
                    hargaJual: (m['harga_jual'] as num).toInt(),
                    stokTotal: (m['stok_total'] as num?)?.toInt() ?? 0,
                  ),
                  jumlah: (m['jumlah'] as num).toInt(),
                ),
              );
            }
          });
          ref.read(keranjangDipulihkanProvider.notifier).state = null;
          _jadwalkanPratinjau();
        });
      }
    });

    if (_hasilBerhasil != null || _tertundaTerakhir) {
      return Scaffold(
        appBar: const AppBarPharma(
          peranLabel: 'KASIR',
          subjudul: 'Konfirmasi Transaksi',
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(TokenJarak.j4),
          child: Container(
            padding: const EdgeInsets.all(TokenJarak.j5),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: TokenGaris.pemisah),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x12064E3B),
                  blurRadius: 18,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_tertundaTerakhir) ...[
                  const PesanPos(
                    jenis: JenisPesan.informasi,
                    teks:
                        'Transaksi tertunda. Akan dikirim otomatis saat tersambung.',
                  ),
                  const SizedBox(height: TokenJarak.j4),
                  Text(
                    formatRupiah(_totalTertunda),
                    textAlign: TextAlign.center,
                    style:
                        TokenTipografi.angkaTabular(TokenTipografi.ringkasan),
                  ),
                  const SizedBox(height: TokenJarak.j5),
                  TombolPos(
                    label: printerMac == null
                        ? 'Printer belum dipilih'
                        : 'Cetak Bukti Sementara',
                    jenis: JenisTombol.sekunder,
                    onPressed: printerMac == null
                        ? null
                        : () => ref.read(pencetakProvider).cetakBuktiSementara(
                              baris: _barisTertunda,
                              total: _totalTertunda,
                              alamatMac: printerMac,
                            ),
                  ),
                ] else if (_hasilBerhasil != null) ...[
                  Center(
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: const BoxDecoration(
                        color: TokenStatus.berhasilLatar,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        LucideIcons.checkCircle2,
                        size: 36,
                        color: TokenStatus.berhasilTeks,
                      ),
                    ),
                  ),
                  const SizedBox(height: TokenJarak.j3),
                  const Text(
                    'Penjualan berhasil disimpan.',
                    textAlign: TextAlign.center,
                    style: TokenTipografi.seksi,
                  ),
                  const SizedBox(height: TokenJarak.j2),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: TokenStatus.berhasilLatar,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '✓ Stok FEFO otomatis dikurangi',
                        style: TokenTipografi.keterangan.copyWith(
                          color: TokenStatus.berhasilTeks,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: TokenJarak.j4),
                  _bangunKartuStrukDigital(),
                  const SizedBox(height: TokenJarak.j4),
                  Row(
                    children: [
                      Expanded(
                        child: TombolPos(
                          label: printerMac == null
                              ? 'Cetak (Belum ada printer)'
                              : 'Cetak Struk',
                          ikon: LucideIcons.printer,
                          onPressed: printerMac == null
                              ? null
                              : () async {
                                  final struk = await ref
                                      .read(penjualanRepositoriProvider)
                                      .ambilStruk(_hasilBerhasil!.id);
                                  await ref
                                      .read(pencetakProvider)
                                      .cetakStruk(struk, printerMac);
                                },
                        ),
                      ),
                      if (_strukTerakhir != null) ...[
                        const SizedBox(width: TokenJarak.j2),
                        OutlinedButton.icon(
                          onPressed: () async {
                            await Clipboard.setData(
                              ClipboardData(text: _formatTeksStruk(_strukTerakhir!)),
                            );
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Teks struk disalin, siap dibagikan.'),
                                ),
                              );
                            }
                          },
                          icon: const Icon(LucideIcons.share2, size: 16),
                          label: const Text('Bagikan'),
                        ),
                      ],
                    ],
                  ),
                  if (_strukTerakhir != null) ...[
                    const SizedBox(height: TokenJarak.j2),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          await Clipboard.setData(
                            ClipboardData(text: _formatLembarAmbilBarang()),
                          );
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Lembar Ambil Barang (FEFO) disalin, siap dicetak/diberikan ke petugas rak.',
                                ),
                              ),
                            );
                          }
                        },
                        icon: const Icon(LucideIcons.clipboardList, size: 16),
                        label: const Text('Cetak Lembar Ambil Barang (FEFO)'),
                      ),
                    ),
                  ],
                ],
                const SizedBox(height: TokenJarak.j3),
                TombolPos(
                  label: 'Transaksi Baru',
                  jenis: JenisTombol.sekunder,
                  onPressed: () {
                    setState(() {
                      _hasilBerhasil = null;
                      _strukTerakhir = null;
                      _tertundaTerakhir = false;
                    });
                  },
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBarPharma(
        peranLabel: 'KASIR',
        subjudul: 'Kasir POS',
        onBukaNotifikasi: widget.onBukaNotifikasi,
        jumlahNotifikasi: widget.jumlahNotifikasi,
      ),
      body: Column(
        children: [
          BannerAntreanOffline(
            jumlah: antreanCount,
            onKirimSekarang: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const LayarAntrean()),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(TokenJarak.j3),
            child: Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: TokenUkuran.tinggiIsian,
                    child: TextField(
                      controller: _cariCtrl,
                      maxLength: 50,
                      onChanged: _cariBarang,
                      style: TokenTipografi.dasar,
                      decoration: InputDecoration(
                        counterText: '',
                        hintText: 'Cari obat atau pindai barcode',
                        hintStyle: TokenTipografi.dasar
                            .copyWith(color: TokenTeks.placeholder),
                        filled: true,
                        fillColor: TokenLatar.latar,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: TokenJarak.j3),
                        enabledBorder: OutlineInputBorder(
                          borderRadius:
                              BorderRadius.circular(TokenRadius.kecil),
                          borderSide: const BorderSide(color: TokenGaris.isian),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius:
                              BorderRadius.circular(TokenRadius.kecil),
                          borderSide: const BorderSide(
                            color: TokenAksi.fokus,
                            width: TokenGarisTebal.t2,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: TokenJarak.j2),
                TombolPos(
                  label: 'Pindai',
                  ikon: LucideIcons.scanLine,
                  jenis: JenisTombol.sekunder,
                  penuh: false,
                  onPressed: _pindaiBarcode,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              TokenJarak.j3,
              0,
              TokenJarak.j3,
              TokenJarak.j2,
            ),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _bukaDialogTerimaResep,
                    icon: const Icon(LucideIcons.camera, size: 15),
                    label: const Text(
                      'Terima Resep dari Pelanggan',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_resepSiapTebus.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                TokenJarak.j3,
                0,
                TokenJarak.j3,
                TokenJarak.j2,
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: _bukaDaftarResepSiapTebus,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: TokenJarak.j3,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primaryTint,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        LucideIcons.fileCheck2,
                        size: 18,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: TokenJarak.j2),
                      Expanded(
                        child: Text(
                          '${_resepSiapTebus.length} Resep dari Apoteker Siap Ditebus',
                          style: TokenTipografi.tabel.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const Icon(
                        LucideIcons.chevronRight,
                        size: 18,
                        color: AppColors.primary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (_pesanInfo != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: TokenJarak.j3),
              child: PesanPos(jenis: JenisPesan.peringatan, teks: _pesanInfo!),
            ),
          if (_sedangOfflineEstimasi)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: TokenJarak.j3),
              child: PesanPos(
                jenis: JenisPesan.informasi,
                teks: 'Stok belum diperiksa (offline).',
              ),
            ),
          if (_dariCacheKatalog)
            const Padding(
              padding: EdgeInsets.fromLTRB(TokenJarak.j3, 4, TokenJarak.j3, 4),
              child: PesanPos(
                jenis: JenisPesan.informasi,
                teks: 'Data katalog dari cache (offline).',
              ),
            ),
          if (_galatKatalog != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(TokenJarak.j3, 4, TokenJarak.j3, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PesanPos(jenis: JenisPesan.bahaya, teks: _galatKatalog!),
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed: () => _cariBarang(_cariCtrl.text.trim()),
                      icon: const Icon(LucideIcons.refreshCw, size: 14),
                      label: const Text('Coba Lagi'),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                TokenJarak.j3,
                0,
                TokenJarak.j3,
                _keranjang.isNotEmpty ? 84 : TokenJarak.j4,
              ),
              children: [
                Text('Daftar Barang', style: TokenTipografi.seksi),
                const SizedBox(height: TokenJarak.j2),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ('semua', 'Semua'),
                      ('bebas', 'Obat Bebas'),
                      ('keras', 'Obat Keras'),
                      ('lainnya', 'Lainnya'),
                    ].map((f) {
                      final dipilih = _filterGolongan == f.$1;
                      return Padding(
                        padding: const EdgeInsets.only(right: TokenJarak.j2),
                        child: ChoiceChip(
                          label: Text(f.$2),
                          selected: dipilih,
                          selectedColor: TokenLatar.terpilih,
                          onSelected: (_) =>
                              setState(() => _filterGolongan = f.$1),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: TokenJarak.j2),
                ..._hasilCari.where((b) {
                  if (_filterGolongan == 'semua') return true;
                  if (_filterGolongan == 'bebas') {
                    return b.golongan == 'bebas' ||
                        b.golongan == 'bebas_terbatas';
                  }
                  if (_filterGolongan == 'keras') {
                    return b.golongan == 'keras';
                  }
                  return b.golongan != 'bebas' &&
                      b.golongan != 'bebas_terbatas' &&
                      b.golongan != 'keras';
                }).map((b) {
                  final idxKeranjang =
                      _keranjang.indexWhere((k) => k.barang.id == b.id);
                  final qtyDiKeranjang =
                      idxKeranjang >= 0 ? _keranjang[idxKeranjang].jumlah : 0;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: TokenJarak.j2),
                    child: Material(
                      color: TokenLatar.latar,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => _tambahKeKeranjang(b),
                        child: Container(
                          constraints: const BoxConstraints(
                              minHeight: TokenUkuran.tinggiBarisDaftar),
                          padding: const EdgeInsets.all(TokenJarak.j3),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: qtyDiKeranjang > 0
                                  ? AppColors.primary
                                  : TokenGaris.pemisah,
                              width: qtyDiKeranjang > 0 ? 1.5 : 1,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x0A064E3B),
                                blurRadius: 8,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              _logoGolonganObat(b.golongan),
                              const SizedBox(width: TokenJarak.j3),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      b.nama,
                                      style: TokenTipografi.dasar.copyWith(
                                          fontWeight: FontWeight.w600),
                                    ),
                                    const SizedBox(height: 3),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Text(
                                          '${b.satuan} · Stok ${b.stokTotal}',
                                          style: TokenTipografi.keterangan,
                                        ),
                                        Builder(
                                          builder: (_) {
                                            final w = _warnaBadgeGolongan(b.golongan);
                                            return Container(
                                              padding: const EdgeInsets.symmetric(
                                                  horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: w.latar,
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                labelGolongan(b.golongan),
                                                style: TokenTipografi.keterangan
                                                    .copyWith(
                                                  fontWeight: FontWeight.w600,
                                                  color: w.teks,
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: TokenJarak.j2),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    formatRupiah(b.hargaJual),
                                    style: TokenTipografi.angkaTabular(
                                            TokenTipografi.tabel)
                                        .copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: TokenAksi.utama,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  if (qtyDiKeranjang > 0)
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        InkWell(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          onTap: () => _ubahJumlah(
                                            idxKeranjang,
                                            qtyDiKeranjang - 1,
                                          ),
                                          child: Container(
                                            width: 28,
                                            height: 28,
                                            decoration: BoxDecoration(
                                              color: AppColors.surfaceAlt,
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              border: Border.all(
                                                color: AppColors.borderStrong,
                                              ),
                                            ),
                                            child: const Icon(
                                              LucideIcons.minus,
                                              size: 14,
                                            ),
                                          ),
                                        ),
                                        SizedBox(
                                          width: 26,
                                          child: Text(
                                            '$qtyDiKeranjang',
                                            textAlign: TextAlign.center,
                                            style: TokenTipografi.angkaTabular(
                                                    TokenTipografi.tabel)
                                                .copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        InkWell(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          onTap: () => _tambahKeKeranjang(
                                            b,
                                            tampilkanSnackbar: false,
                                          ),
                                          child: Container(
                                            width: 28,
                                            height: 28,
                                            decoration: BoxDecoration(
                                              color: TokenAksi.utama,
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: const Icon(
                                              LucideIcons.plus,
                                              size: 14,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ],
                                    )
                                  else
                                    Container(
                                      width: 30,
                                      height: 30,
                                      decoration: BoxDecoration(
                                        color: TokenAksi.utama,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Icon(
                                        LucideIcons.plus,
                                        size: 16,
                                        color: Colors.white,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
          if (_keranjang.isNotEmpty)
            Material(
              color: AppColors.surface,
              elevation: 8,
              child: InkWell(
                onTap: _bukaSheetKeranjang,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: TokenJarak.j4,
                    vertical: TokenJarak.j3,
                  ),
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: AppColors.border)),
                  ),
                  child: Row(
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: AppColors.primaryTint,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              LucideIcons.shoppingCart,
                              color: AppColors.primary,
                              size: 20,
                            ),
                          ),
                          Positioned(
                            right: -5,
                            top: -5,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '$_totalUnitKeranjang',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: TokenJarak.j3),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${_keranjang.length} barang · $_totalUnitKeranjang unit',
                              style: TokenTipografi.keterangan,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              formatRupiah(_totalKeranjang),
                              style: TokenTipografi.angkaTabular(
                                      TokenTipografi.seksi)
                                  .copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w700,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: TokenJarak.j2),
                      FilledButton(
                        onPressed: _bukaSheetKeranjang,
                        child: const Text('Lihat Keranjang'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

extension _StringBufferPosExt on StringBuffer {
  void writelnIfNotEmpty(String? teks) {
    if (teks != null && teks.trim().isNotEmpty) {
      writeln(teks.trim());
    }
  }
}

class _HasilPanelBayar {
  final HasilSimpanPenjualan? penjualan;
  final bool tertunda;
  final bool mintaPilihResep;
  const _HasilPanelBayar({
    this.penjualan,
    this.tertunda = false,
    this.mintaPilihResep = false,
  });
}

class _PanelPembayaran extends ConsumerStatefulWidget {
  final int total;
  final String kunciIdempoten;
  final List<({int barangId, int jumlah})> baris;
  final bool sedangOffline;
  final int? resepTerverifikasiId;
  final String? versiAlokasi;
  final Map<int, ({int batchId, String nomorBatch, String alasan})> overrideBatch;

  const _PanelPembayaran({
    required this.total,
    required this.kunciIdempoten,
    required this.baris,
    required this.sedangOffline,
    this.resepTerverifikasiId,
    this.versiAlokasi,
    this.overrideBatch = const {},
  });

  @override
  ConsumerState<_PanelPembayaran> createState() => _PanelPembayaranState();
}

class _PanelPembayaranState extends ConsumerState<_PanelPembayaran> {
  String _cara = 'tunai';
  String _bankEdcTerpilih = daftarBankIndonesia.first;
  final _uangCtrl = TextEditingController();
  final _refCtrl = TextEditingController();
  int _uangDiterima = 0;
  bool _memuat = false;
  bool _memuatPengaturan = true;
  String? _pesanGalat;
  bool _galatResepWajib = false;
  String? _versiAlokasiAktif;

  @override
  void initState() {
    super.initState();
    _versiAlokasiAktif = widget.versiAlokasi;
    Future.microtask(_muatPengaturanPembayaran);
  }

  List<Map<String, dynamic>> _bangunPayloadBaris() {
    return widget.baris.map((b) {
      final ov = widget.overrideBatch[b.barangId];
      return {
        'barang_id': b.barangId,
        'jumlah': b.jumlah,
        if (ov != null) 'batch_dipilih_id': ov.batchId,
        if (ov != null) 'alasan_bukan_fefo': ov.alasan,
      };
    }).toList();
  }

  Future<bool> _tanganiAlokasiBerubah(GalatApi g) async {
    final detail = g.detail;
    final versiBaru = detail['versi_alokasi']?.toString();
    final itemBaru = ((detail['item'] as List?) ?? const []).cast<Map<String, dynamic>>();
    final ringkasan = itemBaru.map((it) {
      final ambil = ((it['pengambilan'] as List?) ?? const [])
          .cast<Map<String, dynamic>>()
          .map((p) => '${p['jumlah']}× Batch ${p['nomor_batch']}')
          .join(', ');
      return '• ${it['nama_barang']}: $ambil';
    }).join('\n');

    final setuju = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Stok Batch Berubah'),
        content: Text(
          'Stok batch berubah. Ambil sesuai instruksi terbaru:\n\n$ringkasan',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Konfirmasi & Lanjutkan'),
          ),
        ],
      ),
    );
    if (setuju == true && mounted) {
      setState(() => _versiAlokasiAktif = versiBaru);
      return true;
    }
    return false;
  }

  // Data pengaturan pembayaran apotek (QRIS statis & rekening bank)
  String? _qrisLampiranId;
  Uint8List? _qrisBytes;
  String? _galatGambarQris;
  String? _bankNama;
  String? _bankNomor;
  String? _bankAtasNama;

  Future<void> _muatPengaturanPembayaran() async {
    if (mounted) {
      setState(() {
        _memuatPengaturan = true;
        _galatGambarQris = null;
      });
    }
    try {
      final k = ref.read(klienApiProvider);
      final res = await k.kirim(() => k.dio.get('/pengaturan'));
      final data = res.data['data'] as Map<String, dynamic>?;
      if (data != null && mounted) {
        final qrisId = data['qris_lampiran_id'] as String?;
        setState(() {
          _qrisLampiranId = qrisId;
          _bankNama = data['bank_nama'] as String?;
          _bankNomor = data['bank_nomor_rekening'] as String?;
          _bankAtasNama = data['bank_atas_nama'] as String?;
        });
        if (qrisId != null && qrisId.isNotEmpty) {
          try {
            final imgRes = await k.dio.get<List<int>>(
              '/lampiran/$qrisId',
              options: Options(responseType: ResponseType.bytes),
            );
            if (mounted && imgRes.data != null && imgRes.data!.isNotEmpty) {
              setState(() => _qrisBytes = Uint8List.fromList(imgRes.data!));
            } else if (mounted) {
              setState(() => _galatGambarQris = 'Gambar QRIS kosong atau tidak ditemukan.');
            }
          } catch (e, st) {
            debugPrint('Gagal memuat gambar QRIS di Kasir: $e\n$st');
            if (mounted) {
              setState(() => _galatGambarQris = 'Gambar QRIS gagal dimuat. Coba lagi.');
            }
          }
        }
      }
    } catch (e, st) {
      // Tetap izinkan pembayaran tunai/debit jika /pengaturan gagal dimuat
      debugPrint('Gagal memuat pengaturan pembayaran di Kasir: $e\n$st');
    } finally {
      if (mounted) setState(() => _memuatPengaturan = false);
    }
  }

  @override
  void dispose() {
    _uangCtrl.dispose();
    _refCtrl.dispose();
    super.dispose();
  }

  void _setNominal(int nilai) {
    _uangCtrl.text = formatRibuan(nilai);
    setState(() => _uangDiterima = nilai);
  }

  Future<void> _simpanTunai() async {
    setState(() {
      _memuat = true;
      _pesanGalat = null;
    });
    final payload = {
      'baris': _bangunPayloadBaris(),
      'cara_bayar': 'tunai',
      'uang_diterima': _uangDiterima,
      'pembayaran_nontunai_id': null,
      'waktu_perangkat': DateTime.now().toIso8601String(),
      if (widget.resepTerverifikasiId != null)
        'resep_terverifikasi_id': widget.resepTerverifikasiId,
      if (_versiAlokasiAktif != null && widget.overrideBatch.isEmpty)
        'versi_alokasi': _versiAlokasiAktif,
    };

    try {
      final hasil = await ref.read(penjualanRepositoriProvider).simpanPenjualan(
            kunciIdempoten: widget.kunciIdempoten,
            payload: payload,
          );
      if (mounted) {
        Navigator.of(context).pop(_HasilPanelBayar(penjualan: hasil));
      }
    } on GalatApi catch (g) {
      if (g.kode == 'ALOKASI_BERUBAH' && mounted) {
        final lanjut = await _tanganiAlokasiBerubah(g);
        if (lanjut) {
          await _simpanTunai();
          return;
        }
      } else if (g.adalahGalatJaringan) {
        await ref.read(antreanProvider.notifier).masukkan(
              jenis: 'penjualan',
              kunciIdempoten: widget.kunciIdempoten,
              payload: payload,
            );
        if (mounted) {
          Navigator.of(context).pop(const _HasilPanelBayar(tertunda: true));
        }
      } else {
        if (mounted) {
          setState(() {
            _pesanGalat = g.pesan;
            _galatResepWajib = g.kode == 'RESEP_BELUM_DIVERIFIKASI';
          });
        }
      }
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  Future<void> _simpanNontunaiKonfirmasi() async {
    if (widget.sedangOffline) {
      setState(() => _pesanGalat =
          'Pembayaran non-tunai membutuhkan koneksi internet.');
      return;
    }
    final bankEdc = _bankEdcTerpilih;
    final refText = rapikanTeks(_refCtrl.text);

    if (_cara == 'debit' && ValidasiIsian.referensiEdc(refText) != null) {
      setState(() => _pesanGalat = ValidasiIsian.referensiEdc(refText));
      return;
    }
    if (_cara == 'transfer' &&
        ValidasiIsian.panjang(refText, 3, 50,
                namaKolom: 'Nama pengirim / referensi') !=
            null) {
      setState(() => _pesanGalat = ValidasiIsian.panjang(refText, 3, 50,
          namaKolom: 'Nama pengirim / referensi'));
      return;
    }

    setState(() {
      _memuat = true;
      _pesanGalat = null;
    });
    final payload = {
      'baris': _bangunPayloadBaris(),
      'cara_bayar': _cara,
      'uang_diterima': null,
      'pembayaran_nontunai_id': null,
      'konfirmasi_nontunai': true,
      if (refText.isNotEmpty) 'referensi_pembayaran': refText,
      if (_cara == 'debit' && bankEdc.isNotEmpty) 'bank_edc': bankEdc,
      'waktu_perangkat': DateTime.now().toIso8601String(),
      if (widget.resepTerverifikasiId != null)
        'resep_terverifikasi_id': widget.resepTerverifikasiId,
      if (_versiAlokasiAktif != null && widget.overrideBatch.isEmpty)
        'versi_alokasi': _versiAlokasiAktif,
    };

    try {
      final hasil = await ref.read(penjualanRepositoriProvider).simpanPenjualan(
            kunciIdempoten: widget.kunciIdempoten,
            payload: payload,
          );
      if (mounted) {
        Navigator.of(context).pop(_HasilPanelBayar(penjualan: hasil));
      }
    } on GalatApi catch (g) {
      if (g.kode == 'ALOKASI_BERUBAH' && mounted) {
        final lanjut = await _tanganiAlokasiBerubah(g);
        if (lanjut) {
          await _simpanNontunaiKonfirmasi();
          return;
        }
      } else if (mounted) {
        setState(() {
          _pesanGalat = g.pesan;
          _galatResepWajib = g.kode == 'RESEP_WAJIB';
        });
      }
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final kembalian = _uangDiterima - widget.total;
    final kurang = _uangDiterima < widget.total;
    final qrisSiap = _qrisLampiranId != null && _qrisLampiranId!.isNotEmpty;
    final rekeningSiap = (_bankNama ?? '').isNotEmpty &&
        (_bankNomor ?? '').isNotEmpty;

    return Padding(
      padding: EdgeInsets.only(
        left: TokenJarak.j4,
        right: TokenJarak.j4,
        top: TokenJarak.j4,
        bottom: MediaQuery.of(context).viewInsets.bottom + TokenJarak.j4,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Pembayaran · ${formatRupiah(widget.total)}',
                style: TokenTipografi.seksi),
            const SizedBox(height: TokenJarak.j3),
            if (_pesanGalat != null) ...[
              PesanPos(jenis: JenisPesan.bahaya, teks: _pesanGalat!),
              if (_galatResepWajib) ...[
                const SizedBox(height: TokenJarak.j2),
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context)
                      .pop(const _HasilPanelBayar(mintaPilihResep: true)),
                  icon: const Icon(LucideIcons.fileCheck2, size: 15),
                  label: const Text('Pilih Resep Terverifikasi'),
                ),
              ],
              const SizedBox(height: TokenJarak.j3),
            ],
            Wrap(
              spacing: TokenJarak.j2,
              runSpacing: TokenJarak.j2,
              children: const [
                ('tunai', 'Tunai'),
                ('qris', 'QRIS / E-Wallet'),
                ('debit', 'Debit'),
                ('transfer', 'Transfer'),
              ].map((c) {
                final terpilih = _cara == c.$1;
                return TombolPos(
                  label: c.$2,
                  penuh: false,
                  jenis: terpilih ? JenisTombol.utama : JenisTombol.sekunder,
                  onPressed: () {
                    setState(() {
                      _cara = c.$1;
                      _pesanGalat = null;
                      _refCtrl.clear();
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: TokenJarak.j4),
            if (_cara == 'tunai') ...[
              IsianRupiahPos(
                controller: _uangCtrl,
                label: 'Uang diterima',
                onChangedNominal: (v) => setState(() => _uangDiterima = v),
              ),
              const SizedBox(height: TokenJarak.j2),
              Wrap(
                spacing: TokenJarak.j2,
                runSpacing: 6,
                children: [
                  ActionChip(
                      label: const Text('Uang pas'),
                      onPressed: () => _setNominal(widget.total)),
                  ActionChip(
                      label: const Text('Rp20.000'),
                      onPressed: () => _setNominal(20000)),
                  ActionChip(
                      label: const Text('Rp50.000'),
                      onPressed: () => _setNominal(50000)),
                  ActionChip(
                      label: const Text('Rp100.000'),
                      onPressed: () => _setNominal(100000)),
                ],
              ),
              const SizedBox(height: TokenJarak.j3),
              Container(
                padding: const EdgeInsets.all(TokenJarak.j3),
                decoration: BoxDecoration(
                  color: kurang ? AppColors.dangerBg : AppColors.successBg,
                  borderRadius: BorderRadius.circular(TokenRadius.sedang),
                ),
                child: Text(
                  kurang
                      ? 'Kurang ${formatRupiah(widget.total - _uangDiterima)}'
                      : 'Kembalian: ${formatRupiah(kembalian)}',
                  style: TokenTipografi.angkaTabular(TokenTipografi.seksi)
                      .copyWith(
                    color: kurang ? AppColors.danger : AppColors.success,
                  ),
                ),
              ),
              const SizedBox(height: TokenJarak.j4),
              TombolPos(
                label: 'Simpan Penjualan',
                memuat: _memuat,
                onPressed: kurang ? null : _simpanTunai,
              ),
            ] else if (_cara == 'qris') ...[
              if (_memuatPengaturan)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (!qrisSiap)
                const PesanPos(
                  jenis: JenisPesan.peringatan,
                  teks:
                      'QRIS apotek belum diatur, hubungi Owner untuk mengunggah gambar QRIS di menu Pengaturan.',
                )
              else ...[
                Container(
                  padding: const EdgeInsets.all(TokenJarak.j3),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(TokenRadius.sedang),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: [
                      Text(
                        'Minta pelanggan memindai QRIS apotek ini sebesar ${formatRupiah(widget.total)}',
                        textAlign: TextAlign.center,
                        style: TokenTipografi.tabel
                            .copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: TokenJarak.j3),
                      if (_qrisBytes != null)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.memory(
                            _qrisBytes!,
                            height: 220,
                            fit: BoxFit.contain,
                          ),
                        )
                      else if (_galatGambarQris != null) ...[
                        PesanPos(
                          jenis: JenisPesan.bahaya,
                          teks: _galatGambarQris!,
                        ),
                        const SizedBox(height: TokenJarak.j2),
                        TombolPos(
                          label: 'Muat Ulang QRIS',
                          jenis: JenisTombol.sekunder,
                          onPressed: _muatPengaturanPembayaran,
                        ),
                      ] else
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 20),
                          child: Text('Memuat gambar QRIS...'),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: TokenJarak.j3),
                IsianTeksPos(
                  controller: _refCtrl,
                  label: 'Nomor Referensi / Catatan (Opsional)',
                  placeholder: 'Contoh: QRIS-BCA-01',
                  maxLength: 50,
                  inputFormatters: FormatIsian.nomorDokumen,
                ),
              ],
              const SizedBox(height: TokenJarak.j4),
              TombolPos(
                label: 'Pembayaran Sudah Diterima',
                memuat: _memuat,
                onPressed: qrisSiap ? _simpanNontunaiKonfirmasi : null,
              ),
            ] else if (_cara == 'debit') ...[
              Container(
                padding: const EdgeInsets.all(TokenJarak.j3),
                decoration: BoxDecoration(
                  color: AppColors.infoBg,
                  borderRadius: BorderRadius.circular(TokenRadius.sedang),
                ),
                child: Row(
                  children: [
                    const Icon(LucideIcons.creditCard,
                        size: 20, color: AppColors.info),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Gesek atau tap kartu debit pelanggan di mesin EDC sebesar ${formatRupiah(widget.total)}, lalu catat data struk EDC di bawah.',
                        style: TokenTipografi.tabel
                            .copyWith(color: AppColors.textPrimary),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: TokenJarak.j3),
              DropdownButtonFormField<String>(
                initialValue: _bankEdcTerpilih,
                decoration: const InputDecoration(
                  labelText: 'Nama Bank Kartu / EDC',
                ),
                items: daftarBankIndonesia
                    .map((b) => DropdownMenuItem(value: b, child: Text(b)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _bankEdcTerpilih = v);
                },
              ),
              const SizedBox(height: TokenJarak.j2),
              IsianTeksPos(
                controller: _refCtrl,
                label: 'Nomor Approval / Referensi EDC',
                placeholder: 'Contoh: APPR482910 (6–20 huruf/angka)',
                maxLength: 20,
                textCapitalization: TextCapitalization.characters,
                inputFormatters: FormatIsian.referensiEdc,
                validator: ValidasiIsian.referensiEdc,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: TokenJarak.j4),
              TombolPos(
                label: 'Pembayaran Sudah Diterima',
                memuat: _memuat,
                onPressed: ValidasiIsian.referensiEdc(_refCtrl.text) == null
                    ? _simpanNontunaiKonfirmasi
                    : null,
              ),
            ] else if (_cara == 'transfer') ...[
              if (_memuatPengaturan)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (!rekeningSiap)
                const PesanPos(
                  jenis: JenisPesan.peringatan,
                  teks:
                      'Rekening transfer apotek belum diatur, hubungi Owner untuk mengisi data rekening di menu Pengaturan.',
                )
              else
                Container(
                  padding: const EdgeInsets.all(TokenJarak.j3),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(TokenRadius.sedang),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Rekening Tujuan Transfer',
                          style: TokenTipografi.keterangan),
                      const SizedBox(height: 4),
                      Text(
                        _bankNama!,
                        style: TokenTipografi.dasar
                            .copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              _bankNomor!,
                              style: TokenTipografi.angkaTabular(
                                      TokenTipografi.subjudul)
                                  .copyWith(color: AppColors.primary),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () {
                              Clipboard.setData(
                                  ClipboardData(text: _bankNomor!));
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Nomor rekening disalin'),
                                ),
                              );
                            },
                            icon: const Icon(LucideIcons.copy, size: 15),
                            label: const Text('Salin'),
                          ),
                        ],
                      ),
                      if ((_bankAtasNama ?? '').isNotEmpty)
                        Text(
                          'a.n. $_bankAtasNama',
                          style: TokenTipografi.tabel
                              .copyWith(color: AppColors.textSecondary),
                        ),
                      const Divider(height: 16),
                      Text(
                        'Nominal transfer: ${formatRupiah(widget.total)}',
                        style: TokenTipografi.dasar
                            .copyWith(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: TokenJarak.j3),
              IsianTeksPos(
                controller: _refCtrl,
                label: 'Nama Pengirim / Nomor Referensi',
                placeholder: 'Contoh: Budi Santoso / Ref 99201',
                maxLength: 50,
                validator: (v) => ValidasiIsian.panjang(
                  v,
                  3,
                  50,
                  namaKolom: 'Nama pengirim / referensi',
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: TokenJarak.j4),
              TombolPos(
                label: 'Pembayaran Sudah Diterima',
                memuat: _memuat,
                onPressed: rekeningSiap &&
                        ValidasiIsian.panjang(_refCtrl.text, 3, 50) == null
                    ? _simpanNontunaiKonfirmasi
                    : null,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
