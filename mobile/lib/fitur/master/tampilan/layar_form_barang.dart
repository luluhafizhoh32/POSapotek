import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import '../../../app/komponen.dart';
import '../../../app/komponen_v2.dart';
import '../../../app/token.dart';
import '../../../inti/aturan_isian.dart';
import '../../../inti/format.dart';
import '../../../inti/galat.dart';
import '../../../inti/klien_api.dart';
import '../../penjualan/tampilan/layar_pindai_barcode.dart';

/// Layar penuh reusable untuk Tambah / Ubah Barang (dipakai di Stok Obat Gudang & Penerimaan PO).
class LayarFormBarang extends ConsumerStatefulWidget {
  final bool dariPenerimaan;
  final Map<String, dynamic>? barangEdit;
  final List<Map<String, dynamic>> daftarBarangAda;
  final VoidCallback? onLanjutPenerimaan;

  const LayarFormBarang({
    super.key,
    this.dariPenerimaan = false,
    this.barangEdit,
    this.daftarBarangAda = const [],
    this.onLanjutPenerimaan,
  });

  @override
  ConsumerState<LayarFormBarang> createState() => _LayarFormBarangState();
}

class _LayarFormBarangState extends ConsumerState<LayarFormBarang> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _namaCtrl;
  late final TextEditingController _kodeCtrl;
  late final TextEditingController _barcodeCtrl;
  late final TextEditingController _hargaJualCtrl;
  late final TextEditingController _hargaBeliRefCtrl;
  late final TextEditingController _stokMinCtrl;
  late final TextEditingController _lokasiRakCtrl;

  // Stok awal opsional
  bool _adaStokAwal = false;
  late final TextEditingController _batchCtrl;
  DateTime? _tanggalEd;
  int _jumlahAwal = 1;
  late final TextEditingController _hargaBeliAwalCtrl;

  String _kategori = 'generik';
  String _golongan = 'bebas';
  String _satuan = 'strip';
  bool _wajibResep = false;
  bool _menyimpan = false;
  String? _galat;
  Map<String, dynamic>? _hasilTersimpan;

  bool get _adalahEdit => widget.barangEdit != null;

  @override
  void initState() {
    super.initState();
    final b = widget.barangEdit;
    final urutan = widget.daftarBarangAda.length + 1;
    final kodeOtomatis = 'BRG-${urutan.toString().padLeft(4, '0')}';

    _namaCtrl = TextEditingController(text: b?['nama']?.toString() ?? '');
    _kodeCtrl =
        TextEditingController(text: b?['kode']?.toString() ?? kodeOtomatis);
    _barcodeCtrl = TextEditingController(text: b?['barcode']?.toString() ?? '');
    _hargaJualCtrl = TextEditingController(
      text: b?['harga_jual'] != null
          ? formatRibuan((b!['harga_jual'] as num).toInt())
          : '',
    )..addListener(() => setState(() {}));
    _hargaBeliRefCtrl = TextEditingController()
      ..addListener(() => setState(() {}));
    _stokMinCtrl = TextEditingController(
      text: '${(b?['stok_minimum'] as num?)?.toInt() ?? 10}',
    );
    _lokasiRakCtrl =
        TextEditingController(text: b?['lokasi_rak']?.toString() ?? '');

    final now = DateTime.now();
    _batchCtrl = TextEditingController(
      text:
          'SA-${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}',
    );
    _tanggalEd = DateTime(now.year + 1, now.month, now.day);
    _hargaBeliAwalCtrl = TextEditingController();

    if (b != null) {
      _kategori = (b['kategori'] as String?) ?? 'generik';
      _golongan = (b['golongan'] as String?) ?? 'bebas';
      _satuan = daftarSatuanObat.contains(b['satuan'])
          ? b['satuan'] as String
          : 'strip';
      _wajibResep = b['wajib_resep'] == true ||
          _golongan == 'keras' ||
          _golongan == 'narkotika' ||
          _golongan == 'psikotropika';
    }
  }

  @override
  void dispose() {
    _namaCtrl.dispose();
    _kodeCtrl.dispose();
    _barcodeCtrl.dispose();
    _hargaJualCtrl.dispose();
    _hargaBeliRefCtrl.dispose();
    _stokMinCtrl.dispose();
    _lokasiRakCtrl.dispose();
    _batchCtrl.dispose();
    _hargaBeliAwalCtrl.dispose();
    super.dispose();
  }

  String? get _peringatanSerupa {
    final q = _namaCtrl.text.trim().toLowerCase();
    if (q.length < 4 || _adalahEdit) return null;
    for (final b in widget.daftarBarangAda) {
      final nama = '${b['nama'] ?? ''}';
      if (nama.toLowerCase().contains(q) || q.contains(nama.toLowerCase())) {
        return 'Barang serupa sudah ada: $nama';
      }
    }
    return null;
  }

  Future<void> _pindaiBarcode() async {
    final kode = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const LayarPindaiBarcode()),
    );
    if (kode != null && kode.trim().isNotEmpty && mounted) {
      setState(() => _barcodeCtrl.text = kode.trim());
    }
  }

  Future<void> _simpan() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final hargaJual = parseRupiahInput(_hargaJualCtrl.text);
    if (hargaJual <= 0 || hargaJual > 999999999) {
      setState(() => _galat = 'Harga jual harus antara Rp1–Rp999.999.999.');
      return;
    }

    Map<String, dynamic>? stokAwalPayload;
    if (_adaStokAwal && !widget.dariPenerimaan && !_adalahEdit) {
      final hargaBeliAwal = parseRupiahInput(_hargaBeliAwalCtrl.text);
      if (_batchCtrl.text.trim().isEmpty || _tanggalEd == null) {
        setState(() =>
            _galat = 'Lengkapi nomor batch dan tanggal kedaluwarsa stok awal.');
        return;
      }
      if (hargaBeliAwal <= 0) {
        setState(() => _galat = 'Harga beli stok awal wajib diisi (> Rp0).');
        return;
      }
      stokAwalPayload = {
        'nomor_batch': _batchCtrl.text.trim().toUpperCase(),
        'tanggal_kedaluwarsa': formatIsoTanggal(_tanggalEd!),
        'jumlah': _jumlahAwal,
        'harga_beli': hargaBeliAwal,
      };
    }

    setState(() {
      _menyimpan = true;
      _galat = null;
    });

    try {
      final k = ref.read(klienApiProvider);
      final payload = <String, dynamic>{
        if (!_adalahEdit) 'kode': _kodeCtrl.text.trim().toUpperCase(),
        'nama': rapikanTeks(_namaCtrl.text),
        if (_barcodeCtrl.text.trim().isNotEmpty)
          'barcode': _barcodeCtrl.text.trim(),
        'kategori': _kategori,
        'golongan': _golongan,
        'satuan': _satuan,
        'harga_jual': hargaJual,
        'stok_minimum': int.tryParse(_stokMinCtrl.text.trim()) ?? 10,
        if (_lokasiRakCtrl.text.trim().isNotEmpty)
          'lokasi_rak': _lokasiRakCtrl.text.trim(),
        'wajib_resep': _wajibResep,
        if (stokAwalPayload != null) 'stok_awal': stokAwalPayload,
      };

      final res = _adalahEdit
          ? await k.kirim(
              () => k.dio.put('/barang/${widget.barangEdit!['id']}',
                  data: payload),
            )
          : await k.kirim(() => k.dio.post('/barang', data: payload));

      final created = Map<String, dynamic>.from(res.data['data'] as Map);
      if (!mounted) return;

      if (widget.dariPenerimaan || _adalahEdit) {
        Navigator.of(context).pop(created);
      } else {
        setState(() {
          _hasilTersimpan = created;
          _menyimpan = false;
        });
      }
    } on GalatApi catch (g) {
      if (mounted) {
        setState(() {
          _galat = g.pesan;
          _menyimpan = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _galat = 'Gagal menyimpan barang: $e';
          _menyimpan = false;
        });
      }
    }
  }

  void _resetBaru() {
    final urutan = widget.daftarBarangAda.length + 2;
    setState(() {
      _hasilTersimpan = null;
      _namaCtrl.clear();
      _kodeCtrl.text = 'BRG-${urutan.toString().padLeft(4, '0')}';
      _barcodeCtrl.clear();
      _hargaJualCtrl.clear();
      _hargaBeliRefCtrl.clear();
      _hargaBeliAwalCtrl.clear();
      _adaStokAwal = false;
      _jumlahAwal = 1;
      _galat = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_hasilTersimpan != null) {
      final nama = '${_hasilTersimpan!['nama'] ?? ''}';
      return Scaffold(
        appBar: AppBar(title: const Text('Barang Tersimpan')),
        body: RingkasanHasil(
          judul: 'Barang Ditambahkan ke Katalog',
          subjudul: _adaStokAwal
              ? '$nama · Stok awal $_jumlahAwal $_satuan'
              : '$nama · Siap diterima dari PBF',
          daftarDampak: [
            DampakHasil(
              teks: 'Kode ${_hasilTersimpan!['kode'] ?? _kodeCtrl.text} · '
                  '${formatRupiah(parseRupiahInput(_hargaJualCtrl.text))}/$_satuan',
            ),
            if (_adaStokAwal)
              DampakHasil(
                ikon: LucideIcons.packageCheck,
                warna: AppColors.primary,
                teks:
                    'Stok awal $_jumlahAwal $_satuan (batch ${_batchCtrl.text.trim()}) dan jurnal persediaan tercatat otomatis.',
              ),
          ],
          labelUtama: 'Kembali ke Stok Obat',
          onUtama: () => Navigator.of(context).pop(_hasilTersimpan),
          labelSekunder: 'Tambah Barang Lagi',
          onSekunder: _resetBaru,
          labelTersier: widget.onLanjutPenerimaan != null
              ? 'Terima Barang dari PBF'
              : null,
          onTersier: widget.onLanjutPenerimaan != null
              ? () {
                  Navigator.of(context).pop(_hasilTersimpan);
                  widget.onLanjutPenerimaan!();
                }
              : null,
        ),
      );
    }

    final hargaJual = parseRupiahInput(_hargaJualCtrl.text);
    final hargaBeliRef = parseRupiahInput(_hargaBeliRefCtrl.text);
    final adaMargin = hargaJual > 0 && hargaBeliRef > 0;
    final marginPersen =
        adaMargin ? ((hargaJual - hargaBeliRef) * 100 / hargaBeliRef) : 0.0;
    final marginNegatif = adaMargin && hargaJual <= hargaBeliRef;

    return Scaffold(
      appBar: AppBar(
        title: Text(_adalahEdit ? 'Ubah Barang' : 'Barang Baru'),
      ),
      body: SafeArea(
        child: PageContainer(
          maxWidth: 760,
          child: Form(
            key: _formKey,
            child: ListView(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(context).bottom + 24,
              ),
              children: [
                if (_galat != null) ...[
                  PesanPos(jenis: JenisPesan.bahaya, teks: _galat!),
                  const SizedBox(height: TokenJarak.j3),
                ],
                // 1. Kartu Identitas
                _kartuSeksi(
                  'Identitas Barang',
                  [
                    IsianTeksPos(
                      controller: _namaCtrl,
                      label: 'Nama Barang *',
                      placeholder: 'Contoh: Cetirizine 10 mg',
                      maxLength: 120,
                      validator: (v) => ValidasiIsian.panjang(v, 3, 120,
                          namaKolom: 'Nama barang'),
                      onChanged: (_) => setState(() {}),
                    ),
                    if (_peringatanSerupa != null) ...[
                      const SizedBox(height: 6),
                      PesanPos(
                        jenis: JenisPesan.peringatan,
                        teks: _peringatanSerupa!,
                      ),
                    ],
                    const SizedBox(height: TokenJarak.j3),
                    if (_adalahEdit)
                      IsianTeksPos(
                        controller: _kodeCtrl,
                        label: 'Kode Barang',
                        readOnly: true,
                      )
                    else
                      IsianKode(
                        controller: _kodeCtrl,
                        label: 'Kode Barang *',
                        placeholder: 'BRG-0001',
                      ),
                    const SizedBox(height: TokenJarak.j3),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: IsianTeksPos(
                            controller: _barcodeCtrl,
                            label: 'Barcode Kemasan (Opsional)',
                            placeholder: 'Pindai atau ketik angka barcode',
                            maxLength: 50,
                            validator: (v) => ValidasiIsian.barcode(v),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 2),
                          child: OutlinedButton.icon(
                            onPressed: _pindaiBarcode,
                            icon: const Icon(LucideIcons.scanBarcode, size: 18),
                            label: const Text('Pindai'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: TokenJarak.j3),
                    DropdownButtonFormField<String>(
                      initialValue: _kategori,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Kategori'),
                      items: const [
                        DropdownMenuItem(
                            value: 'generik', child: Text('Generik')),
                        DropdownMenuItem(value: 'paten', child: Text('Paten')),
                      ],
                      onChanged: (v) =>
                          setState(() => _kategori = v ?? 'generik'),
                    ),
                    const SizedBox(height: TokenJarak.j3),
                    DropdownButtonFormField<String>(
                      initialValue: _golongan,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Golongan'),
                      items: const [
                        DropdownMenuItem(
                            value: 'bebas', child: Text('Obat Bebas')),
                        DropdownMenuItem(
                            value: 'bebas_terbatas',
                            child: Text('Obat Bebas Terbatas')),
                        DropdownMenuItem(
                            value: 'keras', child: Text('Obat Keras')),
                        DropdownMenuItem(
                            value: 'prekursor', child: Text('Prekursor')),
                        DropdownMenuItem(
                            value: 'psikotropika', child: Text('Psikotropika')),
                        DropdownMenuItem(
                            value: 'narkotika', child: Text('Narkotika')),
                      ],
                      onChanged: (v) {
                        final g = v ?? 'bebas';
                        setState(() {
                          _golongan = g;
                          _wajibResep = g == 'keras' ||
                              g == 'narkotika' ||
                              g == 'psikotropika';
                        });
                      },
                    ),
                  ],
                ),
                const SizedBox(height: TokenJarak.j3),
                // 2. Satuan & Harga
                _kartuSeksi(
                  'Satuan & Harga',
                  [
                    DropdownButtonFormField<String>(
                      initialValue: _satuan,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Satuan *'),
                      items: daftarSatuanObat
                          .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                          .toList(),
                      onChanged: (v) => setState(() => _satuan = v ?? 'strip'),
                    ),
                    const SizedBox(height: TokenJarak.j3),
                    IsianRupiahPos(
                      controller: _hargaJualCtrl,
                      label: 'Harga Jual *',
                    ),
                    const SizedBox(height: TokenJarak.j3),
                    IsianTeksPos(
                      controller: _hargaBeliRefCtrl,
                      label: 'Harga Beli Referensi (Opsional)',
                      placeholder: 'Contoh: 10.000',
                      keyboardType: TextInputType.number,
                      inputFormatters: [FormatIsian.hanyaAngka],
                      awalan: const Text('Rp '),
                    ),
                    if (adaMargin) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: marginNegatif
                              ? AppColors.dangerBg
                              : AppColors.successBg,
                          borderRadius:
                              BorderRadius.circular(TokenRadius.kecil),
                        ),
                        child: Text(
                          marginNegatif
                              ? 'Peringatan: Harga jual lebih rendah atau sama dengan harga beli (margin ${marginPersen.toStringAsFixed(1)}%).'
                              : 'Estimasi margin: +${marginPersen.toStringAsFixed(1)}% (${formatRupiah(hargaJual - hargaBeliRef)}/$_satuan)',
                          style: TokenTipografi.keterangan.copyWith(
                            color: marginNegatif
                                ? AppColors.danger
                                : AppColors.success,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: TokenJarak.j3),
                // 3. Pengaturan Stok
                _kartuSeksi(
                  'Pengaturan Stok',
                  [
                    IsianTeksPos(
                      controller: _stokMinCtrl,
                      label: 'Stok Minimum (Batas Defekta)',
                      keyboardType: TextInputType.number,
                      inputFormatters: [FormatIsian.hanyaAngka],
                      maxLength: 5,
                      validator: (v) => ValidasiIsian.rentangAngka(v, 0, 99999,
                          namaKolom: 'Stok minimum'),
                    ),
                    const SizedBox(height: TokenJarak.j3),
                    IsianTeksPos(
                      controller: _lokasiRakCtrl,
                      label: 'Lokasi Rak (Opsional)',
                      placeholder: 'Contoh: Rak A-2',
                      maxLength: 40,
                    ),
                    const SizedBox(height: TokenJarak.j2),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _wajibResep,
                      onChanged: (v) => setState(() => _wajibResep = v),
                      title: const Text('Wajib Resep Dokter'),
                      subtitle: const Text(
                        'Otomatis aktif untuk golongan obat keras, psikotropika, dan narkotika.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
                // 4. Stok Awal (Opsional — hanya saat tambah barang langsung dari Stok Obat)
                if (!widget.dariPenerimaan && !_adalahEdit) ...[
                  const SizedBox(height: TokenJarak.j3),
                  _kartuSeksi(
                    'Stok Awal (Opsional)',
                    [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _adaStokAwal,
                        onChanged: (v) => setState(() => _adaStokAwal = v),
                        title: const Text('Sudah ada stok fisik?'),
                        subtitle: const Text(
                          'Aktifkan untuk langsung mencatat batch & jurnal persediaan saldo awal.',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                      if (_adaStokAwal) ...[
                        const SizedBox(height: TokenJarak.j2),
                        IsianKode(
                          controller: _batchCtrl,
                          label: 'Nomor Batch *',
                          placeholder: 'SA-20261210',
                        ),
                        const SizedBox(height: TokenJarak.j3),
                        PilihTanggal(
                          label: 'Tanggal Kedaluwarsa *',
                          nilai: _tanggalEd,
                          tanggalMin: DateTime.now(),
                          onPilih: (d) => setState(() => _tanggalEd = d),
                        ),
                        const SizedBox(height: TokenJarak.j3),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Jumlah Stok Awal ($_satuan)',
                                style: TokenTipografi.tabel
                                    .copyWith(fontWeight: FontWeight.w600)),
                            IsianJumlah(
                              nilai: _jumlahAwal,
                              min: 1,
                              maks: 99999,
                              onUbah: (v) => setState(() => _jumlahAwal = v),
                            ),
                          ],
                        ),
                        const SizedBox(height: TokenJarak.j3),
                        IsianRupiahPos(
                          controller: _hargaBeliAwalCtrl,
                          label: 'Harga Beli per $_satuan *',
                        ),
                      ],
                    ],
                  ),
                ],
                const SizedBox(height: TokenJarak.j5),
                TombolPos(
                  label: _adalahEdit ? 'Simpan Perubahan' : 'Simpan Barang Baru',
                  ikon: LucideIcons.check,
                  memuat: _menyimpan,
                  onPressed: _simpan,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _kartuSeksi(String judul, List<Widget> isi) {
    return Container(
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
          Text(judul, style: TokenTipografi.subjudul),
          const SizedBox(height: TokenJarak.j3),
          ...isi,
        ],
      ),
    );
  }
}
