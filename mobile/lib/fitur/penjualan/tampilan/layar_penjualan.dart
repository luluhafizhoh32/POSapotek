import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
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
import '../../../inti/printer.dart';
import '../../../inti/sesi.dart';
import '../../antrean/tampilan/layar_antrean.dart';
import '../data/penjualan_repositori.dart';
import '../state/ditahan_provider.dart';
import 'layar_pindai_barcode.dart';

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
  String? _pesanInfo;
  HasilSimpanPenjualan? _hasilBerhasil;
  bool _tertundaTerakhir = false;
  List<({String nama, int jumlah, int hargaSatuan, int subtotal})>
      _barisTertunda = const [];
  int _totalTertunda = 0;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(penjualanRepositoriProvider).segarkanCacheBarang();
      _cariBarang('');
      _muatResepSiapTebus();
    });
  }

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
    } catch (_) {}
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

    for (final k in ketemu) {
      for (int i = 0; i < k.jumlah; i++) {
        _tambahKeKeranjang(k.barang);
      }
    }

    setState(() {
      _resepTerverifikasiId = (r['id'] as num).toInt();
      _resep = {
        'nomor_resep': (r['nomor_resep'] as String?) ?? '-',
        'nama_dokter': (r['nama_dokter'] as String?) ?? '-',
        'nama_pasien': (r['nama_pasien'] as String?) ?? '-',
        'tanggal_resep': formatIsoTanggal(DateTime.now()),
      };
      _pesanInfo = null;
    });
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
    final res = await ref.read(penjualanRepositoriProvider).cariBarang(q: q);
    if (mounted) {
      setState(() => _hasilCari = res);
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
    labelCtrl.dispose();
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

  void _tambahKeKeranjang(ItemBarangPos barang) {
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
    } on GalatApi catch (g) {
      if (g.adalahGalatJaringan && mounted) {
        setState(() => _sedangOfflineEstimasi = true);
      }
    }
  }

  int get _totalKeranjang => _keranjang.fold(0, (a, b) => a + b.subtotal);

  bool get _bisaBayar {
    if (_keranjang.isEmpty) return false;
    if (_sedangOfflineEstimasi) return true;
    return _keranjang
        .every((k) => k.statusPratinjau == null || k.statusPratinjau == 'ok');
  }

  Future<void> _isiResepDialog() async {
    final formKey = GlobalKey<FormState>();
    final noCtrl = TextEditingController(text: _resep?['nomor_resep'] ?? '');
    final dokterCtrl =
        TextEditingController(text: _resep?['nama_dokter'] ?? '');
    final pasienCtrl =
        TextEditingController(text: _resep?['nama_pasien'] ?? '');
    DateTime tanggalResep =
        DateTime.tryParse(_resep?['tanggal_resep'] ?? '') ?? DateTime.now();

    final ok = await tampilkanDialogPos<bool>(
      context: context,
      judul: 'Data Resep Dokter',
      isi: StatefulBuilder(
        builder: (ctx, setStateDialog) => SizedBox(
          width: 320,
          child: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IsianTeksPos(
                    controller: noCtrl,
                    label: 'Nomor Resep',
                    placeholder: 'Contoh: RSP-001',
                    maxLength: 40,
                    textCapitalization: TextCapitalization.characters,
                    inputFormatters: FormatIsian.nomorDokumen,
                    validator: (v) => ValidasiIsian.nomorResep(v),
                  ),
                  const SizedBox(height: TokenJarak.j2),
                  IsianNamaOrang(
                    controller: dokterCtrl,
                    label: 'Nama Dokter',
                    placeholder: 'Contoh: dr. Rina Kusuma, Sp.PD',
                  ),
                  const SizedBox(height: TokenJarak.j2),
                  IsianNamaOrang(
                    controller: pasienCtrl,
                    label: 'Nama Pasien',
                    placeholder: 'Nama lengkap pasien',
                  ),
                  const SizedBox(height: TokenJarak.j2),
                  PilihTanggal(
                    label: 'Tanggal Resep',
                    nilai: tanggalResep,
                    tanggalMaks: DateTime.now(),
                    onPilih: (dt) => setStateDialog(() => tanggalResep = dt),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      tombol: [
        TombolPos(
          label: 'Hapus',
          jenis: JenisTombol.sekunder,
          penuh: false,
          onPressed: () {
            setState(() => _resep = null);
            Navigator.pop(context, false);
          },
        ),
        TombolPos(
          label: 'Simpan Resep',
          penuh: false,
          onPressed: () {
            if (formKey.currentState?.validate() ?? false) {
              Navigator.pop(context, true);
            }
          },
        ),
      ],
    );
    if (ok == true) {
      setState(() {
        _resep = {
          'nomor_resep': noCtrl.text.trim().toUpperCase(),
          'nama_dokter': kapitalTiapKata(dokterCtrl.text),
          'nama_pasien': kapitalTiapKata(pasienCtrl.text),
          'tanggal_resep': formatIsoTanggal(tanggalResep),
        };
      });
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
        resep: _resep,
      ),
    );
    if (!mounted || hasil == null) return;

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
      setState(() {
        _hasilBerhasil = hasil.penjualan;
        _tertundaTerakhir = false;
        _keranjang.clear();
        _resep = null;
        _resepTerverifikasiId = null;
        _kunciIdempoten = const Uuid().v4();
      });
      if (resepId != null) {
        try {
          final k = ref.read(klienApiProvider);
          await k.kirim(
            () => k.dio.post(
              '/resep-terverifikasi/$resepId/tebus',
              data: {'penjualan_id': penjualanId},
            ),
          );
        } catch (_) {}
      }
      _muatResepSiapTebus();
    }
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
                  Container(
                    padding: const EdgeInsets.all(TokenJarak.j3),
                    decoration: BoxDecoration(
                      color: TokenLatar.halaman,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Nomor: ${_hasilBerhasil!.nomor}',
                            style: TokenTipografi.dasar
                                .copyWith(fontWeight: FontWeight.w600)),
                        const SizedBox(height: TokenJarak.j1),
                        Text(
                          'Total: ${formatRupiah(_hasilBerhasil!.total)}',
                          style:
                              TokenTipografi.angkaTabular(TokenTipografi.judul)
                                  .copyWith(color: TokenAksi.utama),
                        ),
                        if (_hasilBerhasil!.kembalian != null) ...[
                          const SizedBox(height: TokenJarak.j1),
                          Text(
                            'Kembalian: ${formatRupiah(_hasilBerhasil!.kembalian!)}',
                            style: TokenTipografi.angkaTabular(
                                    TokenTipografi.seksi)
                                .copyWith(color: TokenStatus.berhasilTeks),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: TokenJarak.j5),
                  TombolPos(
                    label: printerMac == null
                        ? 'Printer belum dipilih'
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
                ],
                const SizedBox(height: TokenJarak.j3),
                TombolPos(
                  label: 'Transaksi Baru',
                  jenis: JenisTombol.sekunder,
                  onPressed: () {
                    setState(() {
                      _hasilBerhasil = null;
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
                          '${_resepSiapTebus.length} Resep Terverifikasi Apoteker Siap Ditebus',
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
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: TokenJarak.j3),
              children: [
                if (_keranjang.isNotEmpty) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Keranjang (${_keranjang.length})',
                          style: TokenTipografi.seksi),
                      Wrap(
                        spacing: 6,
                        children: [
                          ActionChip(
                            avatar: Icon(
                              LucideIcons.fileText,
                              size: 16,
                              color: _resep != null
                                  ? TokenStatus.berhasilTeks
                                  : TokenAksi.utama,
                            ),
                            label: Text(_resep != null ? 'Resep ✓' : 'Resep'),
                            onPressed: _isiResepDialog,
                          ),
                          ActionChip(
                            avatar: const Icon(
                              LucideIcons.pauseCircle,
                              size: 16,
                              color: AppColors.warning,
                            ),
                            label: const Text('Tahan'),
                            onPressed: _tahanTransaksi,
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: TokenJarak.j2),
                  ...List.generate(_keranjang.length, (i) {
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

                    return Container(
                      margin: const EdgeInsets.only(bottom: TokenJarak.j2),
                      padding: const EdgeInsets.all(TokenJarak.j3),
                      decoration: BoxDecoration(
                        color: TokenLatar.latar,
                        borderRadius: BorderRadius.circular(TokenRadius.sedang),
                        border: Border.all(color: WarnaMentah.utama200),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x0D064E3B),
                            blurRadius: 8,
                            offset: Offset(0, 2),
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
                                  item.barang.nama,
                                  style: TokenTipografi.dasar
                                      .copyWith(fontWeight: FontWeight.w600),
                                ),
                              ),
                              Text(
                                formatRupiah(item.subtotal),
                                style: TokenTipografi.angkaTabular(
                                        TokenTipografi.dasar)
                                    .copyWith(fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                          const SizedBox(height: TokenJarak.j1),
                          Row(
                            children: [
                              SizedBox(
                                width: TokenUkuran.targetSentuhMin,
                                height: TokenUkuran.targetSentuhMin,
                                child: IconButton(
                                  onPressed: () =>
                                      _ubahJumlah(i, item.jumlah - 1),
                                  icon: const Icon(LucideIcons.minus),
                                ),
                              ),
                              SizedBox(
                                width: 56,
                                child: Text(
                                  '${item.jumlah}',
                                  textAlign: TextAlign.center,
                                  style: TokenTipografi.angkaTabular(
                                      TokenTipografi.dasar),
                                ),
                              ),
                              SizedBox(
                                width: TokenUkuran.targetSentuhMin,
                                height: TokenUkuran.targetSentuhMin,
                                child: IconButton(
                                  onPressed: () =>
                                      _ubahJumlah(i, item.jumlah + 1),
                                  icon: const Icon(LucideIcons.plus),
                                ),
                              ),
                              const Spacer(),
                              TextButton(
                                onPressed: () => _ubahJumlah(i, 0),
                                child: Text(
                                  'Hapus',
                                  style: TokenTipografi.tabel
                                      .copyWith(color: TokenStatus.bahayaTeks),
                                ),
                              ),
                            ],
                          ),
                          if (pesanBaris != null)
                            Padding(
                              padding:
                                  const EdgeInsets.only(top: TokenJarak.j1),
                              child: Text(
                                pesanBaris,
                                style: TokenTipografi.keterangan
                                    .copyWith(color: TokenStatus.bahayaTeks),
                              ),
                            ),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: TokenJarak.j4),
                ],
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
                }).map(
                  (b) => Padding(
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
                            border: Border.all(color: TokenGaris.pemisah),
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
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: b.golongan == 'keras'
                                      ? TokenStatus.bahayaLatar
                                      : TokenLatar.terpilih,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  LucideIcons.pill,
                                  size: 20,
                                  color: b.golongan == 'keras'
                                      ? TokenStatus.bahayaTeks
                                      : TokenAksi.utama,
                                ),
                              ),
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
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: b.golongan == 'keras'
                                                ? TokenStatus.bahayaLatar
                                                : TokenStatus.berhasilLatar,
                                            borderRadius:
                                                BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            labelGolongan(b.golongan),
                                            style: TokenTipografi.keterangan
                                                .copyWith(
                                              fontWeight: FontWeight.w600,
                                              color: b.golongan == 'keras'
                                                  ? TokenStatus.bahayaTeks
                                                  : TokenStatus.berhasilTeks,
                                            ),
                                          ),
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
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(TokenJarak.j3),
            decoration: const BoxDecoration(
              color: TokenLatar.latar,
              border: Border(top: BorderSide(color: TokenGaris.pemisah)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Total', style: TokenTipografi.keterangan),
                      Text(
                        formatRupiah(_totalKeranjang),
                        style:
                            TokenTipografi.angkaTabular(TokenTipografi.judul),
                      ),
                    ],
                  ),
                ),
                TombolPos(
                  label: 'Bayar',
                  penuh: false,
                  onPressed: _bisaBayar ? _bukaPanelPembayaran : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HasilPanelBayar {
  final HasilSimpanPenjualan? penjualan;
  final bool tertunda;
  const _HasilPanelBayar({this.penjualan, this.tertunda = false});
}

class _PanelPembayaran extends ConsumerStatefulWidget {
  final int total;
  final String kunciIdempoten;
  final List<({int barangId, int jumlah})> baris;
  final bool sedangOffline;
  final Map<String, String>? resep;

  const _PanelPembayaran({
    required this.total,
    required this.kunciIdempoten,
    required this.baris,
    required this.sedangOffline,
    this.resep,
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

  // Data pengaturan pembayaran apotek (QRIS statis & rekening bank)
  String? _qrisLampiranId;
  Uint8List? _qrisBytes;
  String? _bankNama;
  String? _bankNomor;
  String? _bankAtasNama;

  @override
  void initState() {
    super.initState();
    Future.microtask(_muatPengaturanPembayaran);
  }

  Future<void> _muatPengaturanPembayaran() async {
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
            if (mounted && imgRes.data != null) {
              setState(() => _qrisBytes = Uint8List.fromList(imgRes.data!));
            }
          } catch (_) {}
        }
      }
    } catch (_) {
      // Abaikan jika offline atau mock test tidak menyediakan /pengaturan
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
      'baris': widget.baris
          .map((b) => {'barang_id': b.barangId, 'jumlah': b.jumlah})
          .toList(),
      'cara_bayar': 'tunai',
      'uang_diterima': _uangDiterima,
      'pembayaran_nontunai_id': null,
      'waktu_perangkat': DateTime.now().toIso8601String(),
      if (widget.resep != null) 'resep': widget.resep,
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
      if (g.adalahGalatJaringan) {
        await ref.read(antreanProvider.notifier).masukkan(
              jenis: 'penjualan',
              kunciIdempoten: widget.kunciIdempoten,
              payload: payload,
            );
        if (mounted) {
          Navigator.of(context).pop(const _HasilPanelBayar(tertunda: true));
        }
      } else {
        if (mounted) setState(() => _pesanGalat = g.pesan);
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
      'baris': widget.baris
          .map((b) => {'barang_id': b.barangId, 'jumlah': b.jumlah})
          .toList(),
      'cara_bayar': _cara,
      'uang_diterima': null,
      'pembayaran_nontunai_id': null,
      'konfirmasi_nontunai': true,
      if (refText.isNotEmpty) 'referensi_pembayaran': refText,
      if (_cara == 'debit' && bankEdc.isNotEmpty) 'bank_edc': bankEdc,
      'waktu_perangkat': DateTime.now().toIso8601String(),
      if (widget.resep != null) 'resep': widget.resep,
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
      if (mounted) setState(() => _pesanGalat = g.pesan);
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
                      else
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

class LayarRiwayatPenjualan extends ConsumerStatefulWidget {
  const LayarRiwayatPenjualan({super.key});

  @override
  ConsumerState<LayarRiwayatPenjualan> createState() =>
      _LayarRiwayatPenjualanState();
}

class _LayarRiwayatPenjualanState extends ConsumerState<LayarRiwayatPenjualan> {
  List<Map<String, dynamic>> _daftar = [];
  bool _memuat = true;

  @override
  void initState() {
    super.initState();
    Future.microtask(_muat);
  }

  Future<void> _muat() async {
    setState(() => _memuat = true);
    try {
      final res = await ref.read(penjualanRepositoriProvider).daftarRiwayat();
      if (mounted) setState(() => _daftar = res);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final printerMac = ref.watch(sesiProvider).printerMac;

    return Scaffold(
      appBar: AppBar(title: const Text('Riwayat Penjualan')),
      body: RefreshIndicator(
        onRefresh: _muat,
        child: _memuat
            ? const SkeletonLoader()
            : _daftar.isEmpty
                ? const EmptyState(
                    ikon: LucideIcons.receipt,
                    judul: 'Belum ada transaksi',
                    keterangan:
                        'Riwayat penjualan hari ini akan muncul secara otomatis setelah kasir menyelesaikan pembayaran.',
                  )
                : PageContainer(
                    maxWidth: 860,
                    child: ListView.separated(
                      itemCount: _daftar.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(height: TokenJarak.j2),
                      itemBuilder: (ctx, i) {
                        final r = _daftar[i];
                        final caraKode = (r['cara_bayar'] as String?) ?? 'tunai';
                        final caraLabel = labelCaraBayar(caraKode);
                        return Container(
                          padding: const EdgeInsets.all(TokenJarak.j3),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius:
                                BorderRadius.circular(TokenRadius.besar),
                            border: Border.all(color: AppColors.border),
                            boxShadow: AppShadows.card,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      r['nomor'] as String,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TokenTipografi.dasar.copyWith(
                                          fontWeight: FontWeight.w600),
                                    ),
                                    const SizedBox(height: 4),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 4,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Text(formatJam(r['waktu']),
                                            style: TokenTipografi.keterangan),
                                        StatusBadge(
                                          label: caraLabel,
                                          varian: caraKode == 'tunai'
                                              ? VarianStatus.success
                                              : VarianStatus.info,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 130),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerRight,
                                  child: Text(
                                    formatRupiah((r['total'] as num).toInt()),
                                    maxLines: 1,
                                    style: TokenTipografi.angkaTabular(
                                            TokenTipografi.subjudul)
                                        .copyWith(color: AppColors.primary),
                                  ),
                                ),
                              ),
                              if (printerMac != null)
                                IconButton(
                                  icon: const Icon(LucideIcons.printer,
                                      color: AppColors.primary),
                                  onPressed: () async {
                                    final struk = await ref
                                        .read(penjualanRepositoriProvider)
                                        .ambilStruk((r['id'] as num).toInt());
                                    await ref
                                        .read(pencetakProvider)
                                        .cetakStruk(struk, printerMac);
                                  },
                                ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
      ),
    );
  }
}
