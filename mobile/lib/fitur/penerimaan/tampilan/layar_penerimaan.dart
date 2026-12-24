import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:uuid/uuid.dart';
import '../../../app/komponen.dart';
import '../../../app/komponen_v2.dart';
import '../../../app/token.dart';
import '../../../data/logika/pajak_logika.dart';
import '../../../inti/antrean.dart';
import '../../../inti/aturan_isian.dart';
import '../../../inti/format.dart';
import '../../../inti/galat.dart';
import '../../../inti/klien_api.dart';
import '../../../inti/pemilih_foto.dart';
import '../../antrean/tampilan/layar_antrean.dart';
import '../../master/tampilan/layar_form_barang.dart';
import '../../master/tampilan/layar_master.dart';
import '../../opname/tampilan/layar_opname.dart';
import '../../pengajuan/tampilan/layar_pengajuan.dart';
import '../../stok/tampilan/layar_kartu_stok.dart';
import '../../penjualan/tampilan/layar_pindai_barcode.dart';

class _BarisTerima {
  final int barangId;
  final String barangNama;
  final String satuan;
  final String nomorBatch;
  final String tanggalKedaluwarsa;
  final int jumlah;
  final int hargaBeli;
  bool gabungKeBatchAda;

  _BarisTerima({
    required this.barangId,
    required this.barangNama,
    required this.satuan,
    required this.nomorBatch,
    required this.tanggalKedaluwarsa,
    required this.jumlah,
    required this.hargaBeli,
  }) : gabungKeBatchAda = false;

  int get subtotal => jumlah * hargaBeli;
}

class LayarPenerimaan extends ConsumerStatefulWidget {
  const LayarPenerimaan({super.key});

  @override
  ConsumerState<LayarPenerimaan> createState() => _LayarPenerimaanState();
}

class _LayarPenerimaanState extends ConsumerState<LayarPenerimaan> {
  int _tabGudang = 0; // 0: Stok, 1: FEFO, 2: Penerimaan PO
  int _subTabPenerimaan = 0; // 0: Form Baru, 1: Riwayat Penerimaan

  List<Map<String, dynamic>> _pemasok = [];
  List<Map<String, dynamic>> _barang = [];
  List<Map<String, dynamic>> _fefoList = [];
  List<Map<String, dynamic>> _riwayatPenerimaan = [];
  List<Map<String, dynamic>> _daftarSpAktif = [];
  int _jumlahPengajuanMenunggu = 0;
  bool _memuatAwal = true;

  // Filter Stok & FEFO
  String _cariStok = '';
  String _filterStok = 'semua'; // semua | menipis | keras | bebas
  String _cariFefo = '';
  bool _hanyaMendekatiEd = false;

  // Form Penerimaan PO
  bool _dariSuratPesanan = false;
  Map<String, dynamic>? _spTerpilih;
  bool _kondisiSesuai = true;
  Map<String, dynamic>? _pemasokTerpilih;
  final _fakturCtrl = TextEditingController();
  DateTime _tanggalFaktur = DateTime.now();
  String _caraBayarFaktur = 'tempo'; // tempo | tunai | transfer
  DateTime _jatuhTempo = DateTime.now().add(const Duration(days: 30));
  final _refTransferCtrl = TextEditingController();
  final List<_BarisTerima> _baris = [];
  String? _fotoPath;
  Uint8List? _fotoBytes;
  String? _fotoNama;
  String _kunciIdempoten = const Uuid().v4();
  bool _menyimpan = false;
  String? _pesanGalat;
  String? _peringatanFaktur;

  // Hasil simpan (untuk RingkasanHasil)
  List<_BarisTerima>? _hasilSimpanBaris;
  String? _hasilSimpanNomor;
  int _hasilSimpanSubtotal = 0;
  int _hasilSimpanPpn = 0;
  int _hasilSimpanTotal = 0;
  bool _hasilSimpanDikapitalisasi = false;
  List<Map<String, dynamic>> _hasilSaranPenataan = const [];
  bool _apotekPkp = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(_muatSemua);
  }

  @override
  void dispose() {
    _fakturCtrl.dispose();
    _refTransferCtrl.dispose();
    super.dispose();
  }

  void _terapkanSuratPesanan(Map<String, dynamic>? sp) {
    setState(() {
      _spTerpilih = sp;
      if (sp == null) return;
      final pid = (sp['pemasok_id'] as num?)?.toInt();
      if (pid != null) {
        final matchP = _pemasok.where((p) => (p['id'] as num?)?.toInt() == pid);
        if (matchP.isNotEmpty) _pemasokTerpilih = matchP.first;
      }
      final spBaris = ((sp['baris'] as List?) ?? const []).whereType<Map>().toList();
      _baris.clear();
      final edDefault = formatIsoTanggal(DateTime.now().add(const Duration(days: 365)));
      for (final b in spBaris) {
        final bid = (b['barang_id'] as num?)?.toInt();
        if (bid == null) continue;
        final jmlPesan = (b['jumlah'] as num?)?.toInt() ?? 1;
        final jmlSudah = (b['jumlah_diterima'] as num?)?.toInt() ?? 0;
        final sisa = (jmlPesan - jmlSudah).clamp(1, jmlPesan);
        final brgMatch = _barang.where((x) => (x['id'] as num?)?.toInt() == bid);
        final hargaJual = brgMatch.isNotEmpty
            ? ((brgMatch.first['harga_jual'] as num?)?.toInt() ?? 10000)
            : 10000;
        _baris.add(_BarisTerima(
          barangId: bid,
          barangNama: '${b['nama'] ?? (brgMatch.isNotEmpty ? brgMatch.first['nama'] : 'Barang #$bid')}',
          satuan: '${b['satuan'] ?? 'strip'}',
          nomorBatch: 'B${DateTime.now().year.toString().substring(2)}${bid.toString().padLeft(2, '0')}A',
          tanggalKedaluwarsa: edDefault,
          jumlah: sisa,
          hargaBeli: (hargaJual * 0.7).round().clamp(500, hargaJual),
        ));
      }
    });
  }

  Future<void> _muatSemua() async {
    setState(() => _memuatAwal = true);
    try {
      final k = ref.read(klienApiProvider);
      final resP = await k.kirim(
          () => k.dio.get('/pemasok', queryParameters: {'per_halaman': 100}));
      final resB = await k.kirim(
          () => k.dio.get('/barang', queryParameters: {'per_halaman': 100}));

      List<Map<String, dynamic>> fefo = [];
      try {
        final resF = await k.kirim(() => k.dio.get('/batch/fefo'));
        final dataF = resF.data['data'] as Map<String, dynamic>;
        fefo = ((dataF['items'] as List?) ?? const [])
            .cast<Map<String, dynamic>>();
      } catch (e) {
        // Daftar FEFO sekunder; form penerimaan utama tetap bisa dipakai
        debugPrint('Gagal memuat daftar FEFO di gudang: $e');
      }

      List<Map<String, dynamic>> riwayat = [];
      try {
        final resR = await k.kirim(() =>
            k.dio.get('/penerimaan', queryParameters: {'per_halaman': 30}));
        riwayat = (resR.data['data'] as List).cast<Map<String, dynamic>>();
      } catch (e) {
        // Tab riwayat sekunder; tab utama tetap tampil
        debugPrint('Gagal memuat riwayat penerimaan: $e');
      }

      int menunggu = 0;
      try {
        final resPg = await k.kirim(() => k.dio.get('/pengajuan-pengurangan'));
        final listPg = (resPg.data['data'] as List).cast<Map<String, dynamic>>();
        menunggu = listPg.where((e) => e['status'] == 'menunggu').length;
      } catch (e) {
        // Lencana pengajuan pengurangan opsional
        debugPrint('Gagal memuat jumlah pengajuan pengurangan: $e');
      }

      bool apotekPkp = _apotekPkp;
      try {
        final resSet = await k.kirim(() => k.dio.get('/pengaturan'));
        final dSet = resSet.data['data'] as Map<String, dynamic>;
        apotekPkp = dSet['status_pkp'] == true;
      } catch (e) {
        // Status PKP opsional; fallback ke nilai terakhir
        debugPrint('Gagal memuat status PKP di penerimaan: $e');
      }

      List<Map<String, dynamic>> spAktif = [];
      try {
        final resSp = await k.kirim(() => k.dio.get('/surat-pesanan'));
        final semuaSp = (resSp.data['data'] as List).cast<Map<String, dynamic>>();
        spAktif = semuaSp.where((s) {
          final st = '${s['status']}';
          return st == 'ditandatangani' ||
              st == 'disetujui' ||
              st == 'dikirim' ||
              st == 'dibagikan' ||
              st == 'diterima_sebagian';
        }).toList();
      } catch (_) {}

      if (mounted) {
        setState(() {
          _pemasok = (resP.data['data'] as List).cast<Map<String, dynamic>>();
          _barang = (resB.data['data'] as List).cast<Map<String, dynamic>>();
          _fefoList = fefo;
          _riwayatPenerimaan = riwayat;
          _daftarSpAktif = spAktif;
          _jumlahPengajuanMenunggu = menunggu;
          _apotekPkp = apotekPkp;
        });
      }
    } catch (e, st) {
      debugPrint('Gagal memuat data awal gudang/penerimaan: $e\n$st');
      if (mounted) {
        setState(() {
          _pesanGalat = e is GalatApi
              ? e.pesan
              : 'Gagal memuat data gudang. Tarik ke bawah untuk mencoba lagi.';
        });
      }
    } finally {
      if (mounted) setState(() => _memuatAwal = false);
    }
  }

  Future<void> _cekFaktur() async {
    final pid = (_pemasokTerpilih?['id'] as num?)?.toInt();
    if (pid == null || _fakturCtrl.text.trim().isEmpty) return;
    try {
      final k = ref.read(klienApiProvider);
      final res = await k.kirim(
        () => k.dio.get(
          '/penerimaan/cek-faktur',
          queryParameters: {
            'pemasok_id': pid,
            'nomor_faktur': _fakturCtrl.text.trim(),
          },
        ),
      );
      final d = res.data['data'] as Map<String, dynamic>;
      if (mounted) {
        setState(() {
          _peringatanFaktur = d['ada'] == true
              ? 'Nomor faktur ini sudah pernah dicatat untuk pemasok ini.'
              : null;
        });
      }
    } catch (e) {
      // Pengecekan duplikat faktur bersifat bantuan non-pemblokir
      debugPrint('Gagal cek duplikat faktur: $e');
    }
  }

  Future<Map<String, dynamic>?> _dialogTambahPemasokBaru(
      BuildContext ctx) async {
    final formKey = GlobalKey<FormState>();
    final kodeCtrl = TextEditingController();
    final namaCtrl = TextEditingController();
    final telpCtrl = TextEditingController();
    final alamatCtrl = TextEditingController();
    String? err;
    Map<String, dynamic>? created;

    await showDialog<void>(
      context: ctx,
      builder: (dCtx) => StatefulBuilder(
        builder: (dCtx, setD) => AlertDialog(
          title: const Text('Tambah Pemasok (PBF) Baru'),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (err != null) ...[
                    PesanPos(jenis: JenisPesan.bahaya, teks: err!),
                    const SizedBox(height: 8),
                  ],
                  IsianKode(
                    controller: kodeCtrl,
                    label: 'Kode Pemasok',
                    placeholder: 'Contoh: PBF03',
                  ),
                  const SizedBox(height: 8),
                  IsianTeksPos(
                    controller: namaCtrl,
                    label: 'Nama Pemasok (PBF)',
                    placeholder: 'Contoh: PT Kimia Farma Trading',
                    maxLength: 120,
                    textCapitalization: TextCapitalization.words,
                    validator: (v) => ValidasiIsian.panjang(
                      v,
                      3,
                      120,
                      namaKolom: 'Nama pemasok',
                    ),
                  ),
                  const SizedBox(height: 8),
                  IsianTelepon(
                    controller: telpCtrl,
                    label: 'Telepon (Opsional)',
                  ),
                  const SizedBox(height: 8),
                  IsianCatatan(
                    controller: alamatCtrl,
                    label: 'Alamat (Opsional)',
                    maxLength: 250,
                    maksBaris: 2,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dCtx),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () async {
                if (!(formKey.currentState?.validate() ?? false)) return;
                try {
                  final k = ref.read(klienApiProvider);
                  final res = await k.kirim(
                    () => k.dio.post('/pemasok', data: {
                      'kode': kodeCtrl.text.trim().toUpperCase(),
                      'nama': rapikanTeks(namaCtrl.text),
                      if (telpCtrl.text.trim().isNotEmpty)
                        'telepon': normalisasiTelepon(telpCtrl.text),
                      if (alamatCtrl.text.trim().isNotEmpty)
                        'alamat': rapikanTeks(alamatCtrl.text),
                    }),
                  );
                  created = res.data['data'] as Map<String, dynamic>;
                  if (dCtx.mounted) Navigator.pop(dCtx);
                } on GalatApi catch (g) {
                  setD(() => err = g.pesan);
                }
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    kodeCtrl.dispose();
    namaCtrl.dispose();
    telpCtrl.dispose();
    alamatCtrl.dispose();

    if (created != null && mounted) {
      setState(() {
        _pemasok = [..._pemasok, created!];
      });
    }
    return created;
  }

  Future<Map<String, dynamic>?> _dialogTambahBarangBaru(
      BuildContext ctx) async {
    final created = await Navigator.of(ctx).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => LayarFormBarang(
          dariPenerimaan: true,
          daftarBarangAda: _barang,
        ),
      ),
    );
    if (created != null && mounted) {
      setState(() => _barang = [..._barang, created]);
    }
    return created;
  }

  String _buatNomorBatchOtomatis() {
    final now = DateTime.now();
    final yy = (now.year % 100).toString().padLeft(2, '0');
    final mm = now.month.toString().padLeft(2, '0');
    final dd = now.day.toString().padLeft(2, '0');
    final urut = (_baris.length + 1).toString().padLeft(2, '0');
    return 'B$yy$mm$dd-$urut';
  }

  Future<void> _tambahBarisSheet() async {
    Map<String, dynamic>? barangTerpilih =
        _barang.isNotEmpty ? _barang.first : null;
    final batchCtrl = TextEditingController(text: _buatNomorBatchOtomatis());
    final besok = DateTime.now().add(const Duration(days: 1));
    DateTime tglEd = DateTime.now().add(const Duration(days: 365));
    int jumlah = 10;
    final hargaCtrl = TextEditingController();
    int hargaInput = 0;
    bool hargaTermasukPpn = false;
    String? errBarang;
    String? errBatch;
    String? errHarga;

    final hasil = await showModalBottomSheet<_BarisTerima>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final sisaHariEd = tglEd.difference(DateTime.now()).inDays;
          final dekatEd = sisaHariEd < 180;
          final hargaBeli = hargaTermasukPpn && hargaInput > 0
              ? hitungPpn(
                  nominal: hargaInput,
                  statusPkp: true,
                  hargaTermasukPpn: true,
                ).subtotalHargaJual
              : hargaInput;
          final subtotal = jumlah * hargaBeli;
          final hargaJualInfo =
              (barangTerpilih?['harga_jual'] as num?)?.toInt();

          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                12,
                16,
                MediaQuery.of(ctx).viewInsets.bottom + 16,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppColors.borderStrong,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Text('Tambah Barang Diterima',
                              style: TokenTipografi.subjudul),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(ctx),
                          icon: const Icon(LucideIcons.x, size: 20),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    PilihDariDaftar<Map<String, dynamic>>(
                      label: 'Pilih Obat / Barang',
                      hint: 'Cari nama obat...',
                      ikon: LucideIcons.pill,
                      daftar: _barang,
                      nilaiTerpilih: barangTerpilih,
                      pesanGalat: errBarang,
                      labelItem: (b) => '${b['nama']}',
                      subjudulItem: (b) =>
                          '${labelGolongan('${b['golongan']}')} · Stok ${b['stok_total'] ?? 0} ${b['satuan'] ?? ''}',
                      labelTambahBaru: 'Barang Baru',
                      onTambahBaru: (sCtx) => _dialogTambahBarangBaru(sCtx),
                      onPilih: (b) => setS(() {
                        barangTerpilih = b;
                        errBarang = null;
                      }),
                    ),
                    const SizedBox(height: TokenJarak.j3),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: IsianKode(
                            controller: batchCtrl,
                            label: 'Nomor Batch',
                            placeholder: 'Otomatis atau ketik sesuai kemasan',
                            maxLength: 30,
                            pesanSalah: errBatch,
                            validator: ValidasiIsian.nomorBatch,
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          height: 48,
                          child: OutlinedButton(
                            onPressed: () async {
                              final kode = await Navigator.of(ctx).push<String>(
                                MaterialPageRoute(
                                  builder: (_) => const LayarPindaiBarcode(),
                                ),
                              );
                              if (kode != null && kode.isNotEmpty) {
                                setS(() => batchCtrl.text = kode);
                              }
                            },
                            child: const Icon(LucideIcons.scanLine, size: 18),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: TokenJarak.j3),
                    PilihTanggal(
                      label: 'Tanggal Kedaluwarsa (ED)',
                      nilai: tglEd,
                      tanggalMin: besok,
                      onPilih: (dt) => setS(() => tglEd = dt),
                    ),
                    if (dekatEd) ...[
                      const SizedBox(height: 6),
                      const PesanPos(
                        jenis: JenisPesan.peringatan,
                        teks:
                            'Perhatian: Tanggal kedaluwarsa kurang dari 6 bulan dari hari ini.',
                      ),
                    ],
                    const SizedBox(height: TokenJarak.j3),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Jumlah Diterima',
                            style: TokenTipografi.tabel
                                .copyWith(fontWeight: FontWeight.w600)),
                        IsianJumlah(
                          nilai: jumlah,
                          min: 1,
                          maks: 99999,
                          satuan: barangTerpilih?['satuan'] as String?,
                          onUbah: (v) => setS(() => jumlah = v),
                        ),
                      ],
                    ),
                    const SizedBox(height: TokenJarak.j3),
                    IsianRupiahPos(
                      controller: hargaCtrl,
                      label: hargaTermasukPpn
                          ? 'Harga Beli Satuan (termasuk PPN)'
                          : 'Harga Beli Satuan (sebelum PPN)',
                      pesanSalah: errHarga,
                      onChangedNominal: (v) => setS(() {
                        hargaInput = v;
                        errHarga = null;
                      }),
                    ),
                    CheckboxListTile(
                      value: hargaTermasukPpn,
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: const Text(
                        'Harga di faktur sudah termasuk PPN',
                        style: TokenTipografi.keterangan,
                      ),
                      onChanged: (v) =>
                          setS(() => hargaTermasukPpn = v ?? false),
                    ),
                    if (hargaTermasukPpn && hargaInput > 0)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          'Dikonversi ke harga sebelum PPN: ${formatRupiah(hargaBeli)} / ${barangTerpilih?['satuan'] ?? 'unit'}',
                          style: TokenTipografi.keterangan.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    if (hargaJualInfo != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Info: Harga jual di kasir saat ini ${formatRupiah(hargaJualInfo)}/${barangTerpilih?['satuan'] ?? 'unit'}',
                        style: TokenTipografi.keterangan,
                      ),
                      if (hargaBeli > 0 && hargaJualInfo <= hargaBeli) ...[
                        const SizedBox(height: 6),
                        const PesanPos(
                          jenis: JenisPesan.peringatan,
                          teks:
                              'Harga jual lebih rendah dari atau sama dengan harga beli.',
                        ),
                      ],
                    ],
                    const SizedBox(height: TokenJarak.j3),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.primaryTint,
                        borderRadius: BorderRadius.circular(TokenRadius.kecil),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Subtotal Baris',
                              style: TokenTipografi.tabel
                                  .copyWith(fontWeight: FontWeight.w600)),
                          Text(
                            formatRupiah(subtotal),
                            style: TokenTipografi.angkaTabular(
                                    TokenTipografi.subjudul)
                                .copyWith(color: AppColors.primary),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: TokenJarak.j4),
                    FilledButton.icon(
                      onPressed: () {
                        bool valid = true;
                        if (barangTerpilih == null) {
                          errBarang = 'Pilih barang terlebih dahulu.';
                          valid = false;
                        }
                        if (batchCtrl.text.trim().isEmpty) {
                          errBatch = 'Nomor batch wajib diisi.';
                          valid = false;
                        }
                        if (hargaBeli <= 0) {
                          errHarga = 'Harga beli harus lebih dari Rp0.';
                          valid = false;
                        }
                        if (!valid) {
                          setS(() {});
                          return;
                        }
                        Navigator.pop(
                          ctx,
                          _BarisTerima(
                            barangId: (barangTerpilih!['id'] as num).toInt(),
                            barangNama: '${barangTerpilih!['nama']}',
                            satuan:
                                (barangTerpilih!['satuan'] as String?) ?? 'unit',
                            nomorBatch: batchCtrl.text.trim(),
                            tanggalKedaluwarsa: formatIsoTanggal(tglEd),
                            jumlah: jumlah,
                            hargaBeli: hargaBeli,
                          ),
                        );
                      },
                      icon: const Icon(LucideIcons.plus, size: 18),
                      label: const Text('Tambahkan ke Daftar Penerimaan'),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    batchCtrl.dispose();
    hargaCtrl.dispose();
    if (hasil != null && mounted) {
      setState(() => _baris.add(hasil));
    }
  }

  Future<void> _pilihFoto() async {
    final hasil = await pilihFotoTerpadu(
      context,
      judul: 'Foto Faktur Penerimaan',
      namaBawaan: 'faktur.jpg',
    );
    if (hasil != null && mounted) {
      setState(() {
        _fotoPath = hasil.path;
        _fotoBytes = hasil.bytes;
        _fotoNama = hasil.nama;
      });
    }
  }

  Future<void> _simpan() async {
    final pid = (_pemasokTerpilih?['id'] as num?)?.toInt();
    if (pid == null ||
        _fakturCtrl.text.trim().isEmpty ||
        _baris.isEmpty ||
        (_fotoPath == null && _fotoBytes == null)) {
      setState(() => _pesanGalat =
          'Lengkapi pemasok, nomor faktur, minimal 1 barang diterima, dan foto faktur.');
      return;
    }
    if (!_kondisiSesuai) {
      setState(() => _pesanGalat =
          'Centang konfirmasi kondisi fisik barang sesuai sebelum menyimpan.');
      return;
    }

    setState(() {
      _menyimpan = true;
      _pesanGalat = null;
    });

    final payload = {
      'pemasok_id': pid,
      if (_dariSuratPesanan && _spTerpilih != null)
        'surat_pesanan_id': (_spTerpilih!['id'] as num).toInt(),
      'nomor_faktur': _fakturCtrl.text.trim(),
      'tanggal_faktur': formatIsoTanggal(_tanggalFaktur),
      'cara_bayar': _caraBayarFaktur,
      if (_caraBayarFaktur == 'tempo')
        'jatuh_tempo': formatIsoTanggal(_jatuhTempo),
      if (_caraBayarFaktur == 'transfer' &&
          _refTransferCtrl.text.trim().isNotEmpty)
        'referensi_pembayaran': _refTransferCtrl.text.trim(),
      'waktu_perangkat': DateTime.now().toIso8601String(),
      'baris': _baris
          .map((b) => {
                'barang_id': b.barangId,
                'nomor_batch': b.nomorBatch,
                'tanggal_kedaluwarsa': b.tanggalKedaluwarsa,
                'jumlah': b.jumlah,
                'harga_beli': b.hargaBeli,
                'gabung_ke_batch_ada': b.gabungKeBatchAda,
              })
          .toList(),
    };

    try {
      final k = ref.read(klienApiProvider);
      final bytes = _fotoBytes ?? await XFile(_fotoPath!).readAsBytes();
      final form = FormData.fromMap({
        'jenis': 'faktur',
        'berkas': MultipartFile.fromBytes(
          bytes,
          filename: _fotoNama ?? 'faktur.jpg',
        ),
      });
      final up = await k.kirim(() => k.dio.post('/lampiran', data: form));
      payload['lampiran_id'] =
          (up.data['data'] as Map<String, dynamic>)['id'] as String;

      final res = await k.kirim(
        () => k.dio.post(
          '/penerimaan',
          data: payload,
          options: Options(headers: {'X-Idempotency-Key': _kunciIdempoten}),
        ),
      );
      final saved = res.data['data'] as Map<String, dynamic>;
      final subtotalDisimpan = _baris.fold<int>(0, (a, b) => a + b.subtotal);
      final pemasokPkp = _pemasokTerpilih?['status_pkp'] != false;
      final rincianSimpan = hitungPpnPembelian(
        subtotalSebelumPpn: subtotalDisimpan,
        apotekPkp: _apotekPkp,
        pemasokPkp: pemasokPkp,
      );
      final totalDisimpan =
          (saved['total'] as num?)?.toInt() ?? rincianSimpan.totalFaktur;
      final ppnDisimpan =
          (saved['ppn_faktur'] as num?)?.toInt() ?? rincianSimpan.ppnFaktur;
      final dikapitalisasi = ((saved['ppn_dikapitalisasi'] as num?)?.toInt() ??
              rincianSimpan.ppnDikapitalisasi) >
          0;
      final barisSalinan = List<_BarisTerima>.of(_baris);

      if (mounted) {
        setState(() {
          _hasilSimpanBaris = barisSalinan;
          _hasilSimpanNomor = (saved['nomor'] as String?) ?? _fakturCtrl.text;
          _hasilSimpanSubtotal = subtotalDisimpan;
          _hasilSimpanPpn = ppnDisimpan;
          _hasilSimpanTotal = totalDisimpan;
          _hasilSimpanDikapitalisasi = dikapitalisasi;
          _hasilSaranPenataan = ((saved['saran_penataan'] as List?) ?? const [])
              .cast<Map<String, dynamic>>();
          _fakturCtrl.clear();
          _refTransferCtrl.clear();
          _spTerpilih = null;
          _baris.clear();
          _fotoPath = null;
          _fotoBytes = null;
          _fotoNama = null;
          _peringatanFaktur = null;
          _kunciIdempoten = const Uuid().v4();
        });
        final labelBayar = switch (_caraBayarFaktur) {
          'tunai' => 'Tunai (lunas dari Kas)',
          'transfer' => 'Transfer (lunas dari Bank)',
          _ => 'Tempo (dicatat ke Utang Usaha PBF)',
        };
        tampilkanBerhasil(
          context,
          'Penerimaan ${_hasilSimpanNomor ?? ''} tersimpan · Cara bayar: $labelBayar.',
        );
        _muatSemua();
      }
    } on GalatApi catch (g) {
      if (g.adalahGalatJaringan) {
        await ref.read(antreanProvider.notifier).masukkan(
              jenis: 'penerimaan',
              kunciIdempoten: _kunciIdempoten,
              payload: payload,
              lampiranPath: _fotoPath,
              lampiranJenis: 'faktur_penerimaan',
            );
        if (mounted) {
          setState(() {
            _baris.clear();
            _fotoPath = null;
            _fotoBytes = null;
            _kunciIdempoten = const Uuid().v4();
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Offline: penerimaan disimpan ke antrean kirim.'),
            ),
          );
        }
      } else if (g.kode == 'BATCH_SUDAH_ADA') {
        if (mounted) {
          setState(() {
            for (final b in _baris) {
              b.gabungKeBatchAda = true;
            }
            _pesanGalat =
                'Nomor batch sudah ada dengan ED & harga sama. Tekan Simpan sekali lagi untuk menggabungkan stok.';
          });
        }
      } else {
        if (mounted) setState(() => _pesanGalat = g.pesan);
      }
    } finally {
      if (mounted) setState(() => _menyimpan = false);
    }
  }

  Future<void> _bukaDetailBarang(Map<String, dynamic> b) async {
    final k = ref.read(klienApiProvider);
    List<Map<String, dynamic>> batches = [];
    try {
      final res =
          await k.kirim(() => k.dio.get('/barang/${b['id']}/batch'));
      batches = (res.data['data'] as List).cast<Map<String, dynamic>>();
    } catch (e, st) {
      debugPrint('Gagal memuat batch barang ${b['id']}: $e\n$st');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gagal memuat daftar batch obat.')),
        );
      }
    }
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.72,
          maxChildSize: 0.92,
          builder: (_, scrollCtrl) => ListView(
            controller: scrollCtrl,
            padding: const EdgeInsets.all(TokenJarak.j4),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('${b['nama']}', style: TokenTipografi.seksi),
                  ),
                  ChipStatus(
                    label: labelGolongan('${b['golongan']}'),
                    varian: b['golongan'] == 'keras'
                        ? VarianStatus.danger
                        : VarianStatus.success,
                    padat: true,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Kode: ${b['kode']} · Harga jual: ${formatRupiah((b['harga_jual'] as num).toInt())}/${b['satuan']} · Min. stok: ${b['stok_minimum']}',
                style: TokenTipografi.keterangan,
              ),
              const SizedBox(height: TokenJarak.j3),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => LayarKartuStok(
                          barangIdAwal: (b['id'] as num).toInt(),
                          namaBarangAwal: '${b['nama']}',
                        ),
                      ),
                    );
                  },
                  icon: const Icon(LucideIcons.clipboardList, size: 16),
                  label: const Text('Buka Kartu Stok'),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        Navigator.of(context)
                            .push(MaterialPageRoute(
                              builder: (_) => LayarFormBarang(
                                barangEdit: b,
                                daftarBarangAda: _barang,
                              ),
                            ))
                            .then((_) => _muatSemua());
                      },
                      icon: const Icon(LucideIcons.pencil, size: 16),
                      label: const Text('Ubah Barang'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final stok = (b['stok_total'] as num?)?.toInt() ?? 0;
                      final ok = await tampilkanDialogPos<bool>(
                        context: ctx,
                        judul: 'Nonaktifkan Barang?',
                        isi: Text(
                          stok > 0
                              ? 'Peringatan: ${b['nama']} masih memiliki stok $stok ${b['satuan']}. Menonaktifkan barang akan menyembunyikannya dari kasir tanpa menghapus riwayat. Lanjutkan?'
                              : 'Barang ${b['nama']} akan disembunyikan dari kasir tanpa menghapus riwayat transaksi.',
                        ),
                        tombol: [
                          TombolPos(
                            label: 'Batal',
                            jenis: JenisTombol.sekunder,
                            penuh: false,
                            onPressed: () => Navigator.pop(ctx, false),
                          ),
                          TombolPos(
                            label: 'Nonaktifkan',
                            jenis: JenisTombol.bahaya,
                            penuh: false,
                            onPressed: () => Navigator.pop(ctx, true),
                          ),
                        ],
                      );
                      if (ok != true) return;
                      try {
                        final k = ref.read(klienApiProvider);
                        await k.kirim(() => k.dio.put('/barang/${b['id']}',
                            data: {'aktif': false}));
                        if (ctx.mounted) Navigator.pop(ctx);
                        _muatSemua();
                      } catch (e, st) {
                        debugPrint('Gagal menonaktifkan barang: $e\n$st');
                        if (mounted) {
                          final msg = e is GalatApi
                              ? e.pesan
                              : 'Gagal menonaktifkan obat.';
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(msg)),
                          );
                        }
                      }
                    },
                    icon: const Icon(LucideIcons.archive,
                        size: 16, color: AppColors.danger),
                    label: const Text('Nonaktifkan',
                        style: TextStyle(color: AppColors.danger)),
                  ),
                ],
              ),
              const SizedBox(height: TokenJarak.j4),
              Text('Daftar Batch Aktif (${batches.length})',
                  style: TokenTipografi.subjudul),
              const SizedBox(height: TokenJarak.j2),
              if (batches.isEmpty)
                const Text('Belum ada batch berstok.',
                    style: TokenTipografi.keterangan)
              else
                ...batches.map((bt) => Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${bt['nomor_batch']}',
                                    style: TokenTipografi.dasar.copyWith(
                                        fontWeight: FontWeight.w600)),
                                Text(
                                  'ED: ${formatTanggalPendek(bt['tanggal_kedaluwarsa'])} · HPP: ${formatRupiah((bt['harga_beli'] as num).toInt())}',
                                  style: TokenTipografi.keterangan,
                                ),
                              ],
                            ),
                          ),
                          Text(
                            '${bt['stok']} ${b['satuan']}',
                            style: TokenTipografi.angkaTabular(
                                    TokenTipografi.dasar)
                                .copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primary),
                          ),
                        ],
                      ),
                    )),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _bukaDetailRiwayatPenerimaan(Map<String, dynamic> p) async {
    final k = ref.read(klienApiProvider);
    Map<String, dynamic>? detail;
    Uint8List? fotoBytes;
    try {
      final res = await k.kirim(() => k.dio.get('/penerimaan/${p['id']}'));
      detail = res.data['data'] as Map<String, dynamic>;
      final lid = detail['lampiran_id'] as String?;
      if (lid != null && lid.isNotEmpty) {
        try {
          final img = await k.dio.get<List<int>>(
            '/lampiran/$lid',
            options: Options(responseType: ResponseType.bytes),
          );
          if (img.data != null) fotoBytes = Uint8List.fromList(img.data!);
        } catch (e) {
          // Foto faktur gagal dimuat; tetap tampilkan rincian teks penerimaan
          debugPrint('Gagal memuat foto faktur $lid: $e');
        }
      }
    } catch (e, st) {
      debugPrint('Gagal memuat detail penerimaan ${p['id']}: $e\n$st');
      if (mounted) {
        final msg = e is GalatApi
            ? e.pesan
            : 'Gagal memuat detail penerimaan barang.';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg)),
        );
      }
    }
    if (!mounted || detail == null) return;

    final baris = (detail['baris'] as List?) ?? const [];
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.78,
          maxChildSize: 0.94,
          builder: (_, scrollCtrl) => ListView(
            controller: scrollCtrl,
            padding: const EdgeInsets.all(TokenJarak.j4),
            children: [
              Text('${detail!['nomor']}', style: TokenTipografi.seksi),
              const SizedBox(height: 4),
              Text(
                'Faktur ${detail['nomor_faktur']} · ${formatTanggalPendek(detail['tanggal_faktur'])}',
                style: TokenTipografi.tabel,
              ),
              Text(
                'Pemasok: ${(detail['pemasok'] as Map?)?['nama'] ?? '-'}',
                style: TokenTipografi.keterangan,
              ),
              const SizedBox(height: TokenJarak.j3),
              Builder(builder: (_) {
                final totalDet = (detail!['total'] as num).toInt();
                final subDet = (detail['subtotal_sebelum_ppn'] as num?)?.toInt() ??
                    baris.fold<int>(
                        0, (s, r) => s + (((r as Map)['subtotal'] as num).toInt()));
                final ppnFakturDet = (detail['ppn_faktur'] as num?)?.toInt() ??
                    (totalDet - subDet).clamp(0, totalDet);
                final ppnMasukanDet =
                    (detail['ppn_masukan'] as num?)?.toInt() ?? 0;
                final ppnKapDet = (detail['ppn_dikapitalisasi'] as num?)?.toInt() ??
                    (ppnFakturDet - ppnMasukanDet).clamp(0, ppnFakturDet);
                return Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _barisFaktur(
                        'Subtotal (sebelum PPN)',
                        formatRupiah(subDet),
                      ),
                      _barisFaktur(
                        'PPN Masukan 11% (efektif)',
                        formatRupiah(ppnFakturDet),
                      ),
                      const Divider(height: 12),
                      _barisFaktur(
                        'Total Faktur',
                        formatRupiah(totalDet),
                        bold: true,
                      ),
                      if (ppnFakturDet > 0) ...[
                        const SizedBox(height: 4),
                        Text(
                          ppnKapDet > 0
                              ? 'Apotek Non-PKP: PPN dikapitalisasi ke harga persediaan & HPP.'
                              : 'Apotek PKP: PPN dikreditkan ke akun PPN Masukan (1150).',
                          style: TokenTipografi.keterangan.copyWith(fontSize: 11),
                        ),
                      ],
                    ],
                  ),
                );
              }),
              if (fotoBytes != null) ...[
                const SizedBox(height: TokenJarak.j3),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.memory(fotoBytes,
                      height: 180, width: double.infinity, fit: BoxFit.cover),
                ),
              ],
              const SizedBox(height: TokenJarak.j4),
              Text('Barang Diterima (${baris.length})',
                  style: TokenTipografi.subjudul),
              const SizedBox(height: TokenJarak.j2),
              ...baris.map((raw) {
                final b = raw as Map<String, dynamic>;
                final brg = b['barang'] as Map<String, dynamic>;
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${brg['nama']}',
                                style: TokenTipografi.dasar
                                    .copyWith(fontWeight: FontWeight.w600)),
                            Text(
                              'Batch ${b['nomor_batch']} · ED ${formatTanggalPendek(b['tanggal_kedaluwarsa'])}',
                              style: TokenTipografi.keterangan,
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('+${b['jumlah']} ${brg['satuan']}',
                              style: TokenTipografi.tabel.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.success)),
                          Text(
                            formatRupiah((b['subtotal'] as num).toInt()),
                            style: TokenTipografi.keterangan,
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final antreanCount = ref
        .watch(antreanProvider)
        .where((e) => e.status == 'tertunda' || e.status == 'gagal')
        .length;

    if (_hasilSimpanBaris != null) {
      return Scaffold(
        appBar: const AppBarPharma(
          peranLabel: 'GUDANG',
          subjudul: 'Penerimaan Tersimpan',
        ),
        body: RingkasanHasil(
          judul: 'Penerimaan Barang Tersimpan',
          subjudul:
              'Nomor $_hasilSimpanNomor · Total Faktur ${formatRupiah(_hasilSimpanTotal)}',
          daftarDampak: [
            DampakHasil(
              ikon: LucideIcons.fileText,
              warna: AppColors.primary,
              teks:
                  'Subtotal (sebelum PPN): ${formatRupiah(_hasilSimpanSubtotal)} · PPN 11%: ${formatRupiah(_hasilSimpanPpn)} · Total Faktur: ${formatRupiah(_hasilSimpanTotal)}',
            ),
            DampakHasil(
              ikon: LucideIcons.percent,
              warna: AppColors.info,
              teks: _hasilSimpanPpn <= 0
                  ? 'Pemasok Non-PKP: tidak ada pemungutan PPN pada faktur ini.'
                  : _hasilSimpanDikapitalisasi
                      ? 'Apotek Non-PKP: PPN ${formatRupiah(_hasilSimpanPpn)} masuk ke harga perolehan persediaan & HPP (Utang PBF = Total Faktur).'
                      : 'Apotek PKP: PPN ${formatRupiah(_hasilSimpanPpn)} dicatat di PPN Masukan (1150) & Utang PBF = Total Faktur.',
            ),
            for (final s in _hasilSaranPenataan)
              DampakHasil(
                ikon: s['posisi'] == 'depan'
                    ? LucideIcons.arrowUpCircle
                    : LucideIcons.layers,
                warna: s['posisi'] == 'depan'
                    ? AppColors.warning
                    : AppColors.primary,
                teks: '${s['saran']}',
              ),
            for (final b in _hasilSimpanBaris!.take(5))
              DampakHasil(
                teks:
                    'Stok ${b.barangNama} +${b.jumlah} ${b.satuan} (batch ${b.nomorBatch}, ED ${formatTanggalPendek(b.tanggalKedaluwarsa)})',
              ),
            if (_hasilSimpanBaris!.length > 5)
              DampakHasil(
                teks: '+${_hasilSimpanBaris!.length - 5} item lainnya ditambahkan ke stok.',
              ),
          ],
          labelUtama: 'Lihat Stok Gudang',
          onUtama: () => setState(() {
            _hasilSimpanBaris = null;
            _tabGudang = 0;
          }),
          labelSekunder: _hasilSaranPenataan.isNotEmpty
              ? 'Salin Lembar Penataan Rak'
              : 'Lihat Riwayat Penerimaan',
          onSekunder: _hasilSaranPenataan.isNotEmpty
              ? () async {
                  final teks = [
                    '=== LEMBAR PENATAAN RAK (FEFO) ===',
                    'Dokumen: ${_hasilSimpanNomor ?? '-'}',
                    for (final s in _hasilSaranPenataan) '• ${s['saran']}',
                  ].join('\n');
                  await Clipboard.setData(ClipboardData(text: teks));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Lembar Penataan Rak disalin, siap dicetak.'),
                      ),
                    );
                  }
                }
              : () => setState(() {
                    _hasilSimpanBaris = null;
                    _tabGudang = 2;
                    _subTabPenerimaan = 1;
                  }),
          labelTersier: 'Terima Barang Lagi',
          onTersier: () => setState(() {
            _hasilSimpanBaris = null;
            _tabGudang = 2;
            _subTabPenerimaan = 0;
          }),
        ),
      );
    }

    return Scaffold(
      appBar: const AppBarPharma(
        peranLabel: 'GUDANG',
        subjudul: 'Gudang & Penerimaan',
      ),
      floatingActionButton: _tabGudang == 0
          ? FloatingActionButton.extended(
              onPressed: () async {
                final baru = await Navigator.of(context).push<Map<String, dynamic>>(
                  MaterialPageRoute(
                    builder: (_) => LayarFormBarang(
                      daftarBarangAda: _barang,
                      onLanjutPenerimaan: () {
                        if (mounted) {
                          setState(() {
                            _tabGudang = 2;
                            _subTabPenerimaan = 0;
                          });
                        }
                      },
                    ),
                  ),
                );
                if (baru != null) _muatSemua();
              },
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              icon: const Icon(LucideIcons.plus),
              label: const Text('Tambah Barang'),
            )
          : null,
      body: Column(
        children: [
          BannerAntreanOffline(
            jumlah: antreanCount,
            onKirimSekarang: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const LayarAntrean()),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
            child: SegmentedButton<int>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: 0,
                  icon: Icon(LucideIcons.package, size: 15),
                  label: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('Stok', maxLines: 1),
                  ),
                ),
                ButtonSegment(
                  value: 1,
                  icon: Icon(LucideIcons.clock, size: 15),
                  label: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('FEFO', maxLines: 1),
                  ),
                ),
                ButtonSegment(
                  value: 2,
                  icon: Icon(LucideIcons.truck, size: 15),
                  label: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('Penerimaan', maxLines: 1),
                  ),
                ),
              ],
              selected: {_tabGudang},
              onSelectionChanged: (s) => setState(() => _tabGudang = s.first),
            ),
          ),
          Expanded(
            child: _memuatAwal
                ? const SkeletonLoader()
                : RefreshIndicator(
                    onRefresh: _muatSemua,
                    child: switch (_tabGudang) {
                      0 => _bangunTabStok(),
                      1 => _bangunTabFefo(),
                      _ => _bangunTabPenerimaan(),
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _bangunTabStok() {
    final stokMenipisCount = _barang.where((b) {
      final stok = (b['stok_total'] as num?)?.toInt() ?? 0;
      final min = (b['stok_minimum'] as num?)?.toInt() ?? 0;
      return stok <= min;
    }).length;
    final dekatEdCount =
        _fefoList.where((e) => e['mendekati_kedaluwarsa'] == true).length;
    final hariIniIso = formatIsoTanggal(DateTime.now());
    final penerimaanHariIni = _riwayatPenerimaan
        .where((r) => '${r['tanggal_faktur'] ?? ''}'.startsWith(hariIniIso))
        .length;

    final q = _cariStok.trim().toLowerCase();
    final tersaring = _barang.where((b) {
      if (_filterStok == 'menipis') {
        final s = (b['stok_total'] as num?)?.toInt() ?? 0;
        final m = (b['stok_minimum'] as num?)?.toInt() ?? 0;
        if (s > m) return false;
      } else if (_filterStok == 'keras' && b['golongan'] != 'keras') {
        return false;
      } else if (_filterStok == 'bebas' &&
          b['golongan'] != 'bebas' &&
          b['golongan'] != 'bebas_terbatas') {
        return false;
      }
      if (q.isNotEmpty) {
        final nama = '${b['nama'] ?? ''}'.toLowerCase();
        final kode = '${b['kode'] ?? ''}'.toLowerCase();
        return nama.contains(q) || kode.contains(q);
      }
      return true;
    }).toList();

    return PageContainer(
      maxWidth: 920,
      child: ListView(
        children: [
          // 4 kartu ringkasan klikable (responsif tanpa tinggi tetap)
          LayoutBuilder(
            builder: (ctx, c) {
              final kolom = c.maxWidth >= 720 ? 4 : 2;
              final lebarKartu = (c.maxWidth - (kolom - 1) * 8) / kolom;
              final kartu = [
                _KartuRingkasGudang(
                  judul: 'Stok Menipis',
                  nilai: '$stokMenipisCount',
                  warna: AppColors.danger,
                  latar: AppColors.dangerBg,
                  ikon: LucideIcons.trendingDown,
                  onTap: () => setState(() => _filterStok =
                      _filterStok == 'menipis' ? 'semua' : 'menipis'),
                ),
                _KartuRingkasGudang(
                  judul: 'Mendekati ED',
                  nilai: '$dekatEdCount',
                  warna: AppColors.warning,
                  latar: AppColors.warningBg,
                  ikon: LucideIcons.alertTriangle,
                  onTap: () => setState(() {
                    _tabGudang = 1;
                    _hanyaMendekatiEd = true;
                  }),
                ),
                _KartuRingkasGudang(
                  judul: 'Pengajuan Menunggu',
                  nilai: '$_jumlahPengajuanMenunggu',
                  warna: AppColors.info,
                  latar: AppColors.infoBg,
                  ikon: LucideIcons.fileMinus,
                  onTap: () => Navigator.of(context)
                      .push(MaterialPageRoute(
                          builder: (_) => const LayarDaftarPengajuan()))
                      .then((_) => _muatSemua()),
                ),
                _KartuRingkasGudang(
                  judul: 'Penerimaan Hari Ini',
                  nilai: '$penerimaanHariIni',
                  warna: AppColors.success,
                  latar: AppColors.successBg,
                  ikon: LucideIcons.packageCheck,
                  onTap: () => setState(() {
                    _tabGudang = 2;
                    _subTabPenerimaan = 1;
                  }),
                ),
              ];
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: kartu
                    .map((k) => SizedBox(width: lebarKartu, child: k))
                    .toList(),
              );
            },
          ),
          const SizedBox(height: TokenJarak.j3),
          // Aksi cepat
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: () => setState(() {
                  _tabGudang = 2;
                  _subTabPenerimaan = 0;
                }),
                icon: const Icon(LucideIcons.packagePlus, size: 16),
                label: const Text('Terima Barang'),
              ),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context)
                    .push(
                        MaterialPageRoute(builder: (_) => const LayarOpname()))
                    .then((_) => _muatSemua()),
                icon: const Icon(LucideIcons.clipboardCheck, size: 16),
                label: const Text('Mulai Opname'),
              ),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context)
                    .push(MaterialPageRoute(
                        builder: (_) => const LayarBuatPengajuan()))
                    .then((_) => _muatSemua()),
                icon: const Icon(LucideIcons.fileMinus, size: 16),
                label: const Text('Ajukan Pengurangan'),
              ),
            ],
          ),
          const SizedBox(height: TokenJarak.j3),
          TextField(
            maxLength: 50,
            onChanged: (v) => setState(() => _cariStok = v),
            decoration: InputDecoration(
              counterText: '',
              hintText: 'Cari nama atau kode obat...',
              prefixIcon: const Icon(LucideIcons.search, size: 18),
              filled: true,
              fillColor: AppColors.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(TokenRadius.kecil),
                borderSide: const BorderSide(color: AppColors.border),
              ),
            ),
          ),
          const SizedBox(height: TokenJarak.j2),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: (_filterStok == 'keras' || _filterStok == 'bebas')
                      ? _filterStok
                      : 'semua',
                  decoration: const InputDecoration(
                    labelText: 'Filter Golongan',
                    isDense: true,
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'semua', child: Text('Semua Golongan')),
                    DropdownMenuItem(value: 'bebas', child: Text('Obat Bebas')),
                    DropdownMenuItem(value: 'keras', child: Text('Obat Keras')),
                  ],
                  onChanged: (v) => setState(() => _filterStok = v ?? 'semua'),
                ),
              ),
              if (_filterStok == 'menipis') ...[
                const SizedBox(width: TokenJarak.j2),
                TextButton.icon(
                  onPressed: () => setState(() => _filterStok = 'semua'),
                  icon: const Icon(LucideIcons.x, size: 14),
                  label: const Text('Reset Menipis'),
                ),
              ],
            ],
          ),
          const SizedBox(height: TokenJarak.j2),
          Wrap(
            spacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                _filterStok == 'menipis'
                    ? 'Menampilkan: Stok Menipis ($stokMenipisCount)'
                    : _filterStok == 'keras'
                        ? 'Menampilkan: Obat Keras'
                        : _filterStok == 'bebas'
                            ? 'Menampilkan: Obat Bebas'
                            : 'Menampilkan semua (${_barang.length})',
                style: TokenTipografi.keterangan
                    .copyWith(fontWeight: FontWeight.w600),
              ),
              if (_filterStok != 'semua')
                InkWell(
                  onTap: () => setState(() => _filterStok = 'semua'),
                  child: Text(
                    '· Tampilkan semua',
                    style: TokenTipografi.keterangan.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: TokenJarak.j3),
          if (tersaring.isEmpty)
            const KeadaanKosong(
              ikon: LucideIcons.packageX,
              judul: 'Tidak ada obat ditemukan',
              deskripsi: 'Ubah kata kunci pencarian atau filter golongan.',
            )
          else
            ...tersaring.map((b) {
              final stok = (b['stok_total'] as num?)?.toInt() ?? 0;
              final min = (b['stok_minimum'] as num?)?.toInt() ?? 0;
              final menipis = stok <= min;
              return Padding(
                padding: const EdgeInsets.only(bottom: TokenJarak.j2),
                child: KartuDaftar(
                  ikon: LucideIcons.pill,
                  warnaIkon: menipis ? AppColors.danger : AppColors.primary,
                  latarIkon: menipis ? AppColors.dangerBg : AppColors.primaryTint,
                  judul: '${b['nama']}',
                  subjudul:
                      '${labelGolongan('${b['golongan']}')} · Jual ${formatRupiah((b['harga_jual'] as num).toInt())}/${b['satuan']}',
                  meta: ['Kode ${b['kode']}', 'Min. stok $min'],
                  status: ChipStatus(
                    label: '$stok ${b['satuan']}',
                    varian:
                        menipis ? VarianStatus.danger : VarianStatus.success,
                    padat: true,
                  ),
                  onTap: () => _bukaDetailBarang(b),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _bangunTabFefo() {
    final q = _cariFefo.trim().toLowerCase();
    final tersaring = _fefoList.where((item) {
      if (_hanyaMendekatiEd && item['mendekati_kedaluwarsa'] != true) {
        return false;
      }
      if (q.isNotEmpty) {
        final brg = item['barang'] as Map<String, dynamic>;
        final nama = '${brg['nama'] ?? ''}'.toLowerCase();
        final batch = '${item['nomor_batch'] ?? ''}'.toLowerCase();
        return nama.contains(q) || batch.contains(q);
      }
      return true;
    }).toList();

    return PageContainer(
      maxWidth: 920,
      child: ListView(
        children: [
          const PesanPos(
            jenis: JenisPesan.informasi,
            teks:
                'Urutan ini dipakai otomatis oleh kasir. Batch nomor 1 diletakkan paling depan di rak.',
          ),
          const SizedBox(height: TokenJarak.j3),
          TextField(
            maxLength: 50,
            onChanged: (v) => setState(() => _cariFefo = v),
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
          const SizedBox(height: TokenJarak.j2),
          Align(
            alignment: Alignment.centerLeft,
            child: FilterChip(
              label: const Text('Hanya yang mendekati kedaluwarsa'),
              selected: _hanyaMendekatiEd,
              selectedColor: AppColors.warningBg,
              onSelected: (v) => setState(() => _hanyaMendekatiEd = v),
            ),
          ),
          const SizedBox(height: TokenJarak.j3),
          if (tersaring.isEmpty)
            const KeadaanKosong(
              ikon: LucideIcons.checkCircle2,
              judul: 'Tidak ada batch pada filter ini',
              deskripsi:
                  'Semua stok aktif yang memiliki tanggal kedaluwarsa akan tampil terurut di sini.',
            )
          else
            ...tersaring.map((item) {
              final brg = item['barang'] as Map<String, dynamic>;
              final sisa = (item['sisa_hari'] as num).toInt();
              final urutan = (item['urutan_fefo'] as num?)?.toInt() ?? 1;
              final (varian, warnaIkon, latarIkon, teksSisa) = sisa <= 30
                  ? (
                      VarianStatus.danger,
                      AppColors.danger,
                      AppColors.dangerBg,
                      sisa <= 0 ? 'Kedaluwarsa' : 'Sisa $sisa hari'
                    )
                  : sisa <= 90
                      ? (
                          VarianStatus.warning,
                          AppColors.warning,
                          AppColors.warningBg,
                          'Sisa $sisa hari'
                        )
                      : (
                          VarianStatus.success,
                          AppColors.success,
                          AppColors.successBg,
                          'Sisa $sisa hari'
                        );

              return Padding(
                padding: const EdgeInsets.only(bottom: TokenJarak.j2),
                child: KartuDaftar(
                  ikon: LucideIcons.clock,
                  warnaIkon: warnaIkon,
                  latarIkon: latarIkon,
                  judul: '${brg['nama']}',
                  subjudul:
                      'Batch ${item['nomor_batch']} · ED ${formatTanggalPendek(item['tanggal_kedaluwarsa'])}',
                  meta: [
                    'Keluar ke-$urutan',
                    'Stok ${item['stok']} ${brg['satuan']}',
                    if (brg['lokasi_rak'] != null &&
                        brg['lokasi_rak'].toString().isNotEmpty)
                      'Rak ${brg['lokasi_rak']}',
                  ],
                  status: ChipStatus(
                    label: teksSisa,
                    varian: varian,
                    padat: true,
                  ),
                  tampilPanah: false,
                  bawah: Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      TextButton.icon(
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
                        icon: const Icon(LucideIcons.clipboardList, size: 15),
                        label: const Text('Kartu Stok'),
                      ),
                      if (sisa <= 90)
                        TextButton.icon(
                          onPressed: () {
                            Navigator.of(context)
                                .push(MaterialPageRoute(
                                  builder: (_) => LayarBuatPengajuan(
                                    alasanAwal: sisa < 0
                                        ? 'kedaluwarsa'
                                        : 'retur_pbf',
                                    batchIdAwal:
                                        (item['batch_id'] as num).toInt(),
                                    jumlahAwal: (item['stok'] as num).toInt(),
                                  ),
                                ))
                                .then((_) => _muatSemua());
                          },
                          icon: const Icon(LucideIcons.fileMinus, size: 15),
                          label: Text(sisa < 0
                              ? 'Ajukan Pengurangan ED'
                              : 'Ajukan Retur PBF'),
                        ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _barisFaktur(String label, String nilai, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: (bold ? TokenTipografi.dasar : TokenTipografi.keterangan)
                  .copyWith(
                color: AppColors.textPrimary,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            nilai,
            style: TokenTipografi.angkaTabular(
              bold ? TokenTipografi.seksi : TokenTipografi.keterangan,
            ).copyWith(
              color: bold ? AppColors.primary : AppColors.textPrimary,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _bangunTabPenerimaan() {
    final totalPenerimaan = _baris.fold<int>(0, (a, b) => a + b.subtotal);

    return PageContainer(
      maxWidth: 820,
      child: ListView(
        children: [
          Row(
            children: [
              ChoiceChip(
                label: const Text('Catat Penerimaan Baru'),
                selected: _subTabPenerimaan == 0,
                selectedColor: AppColors.primaryTint,
                onSelected: (_) => setState(() => _subTabPenerimaan = 0),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: Text('Riwayat (${_riwayatPenerimaan.length})'),
                selected: _subTabPenerimaan == 1,
                selectedColor: AppColors.primaryTint,
                onSelected: (_) => setState(() => _subTabPenerimaan = 1),
              ),
            ],
          ),
          const SizedBox(height: TokenJarak.j3),
          if (_subTabPenerimaan == 1) ...[
            if (_riwayatPenerimaan.isEmpty)
              KeadaanKosong(
                ikon: LucideIcons.truck,
                judul: 'Belum ada riwayat penerimaan',
                deskripsi:
                    'Faktur barang masuk dari PBF yang sudah disimpan akan tercatat di sini.',
                labelAksi: 'Catat Penerimaan Pertama',
                onAksi: () => setState(() => _subTabPenerimaan = 0),
              )
            else
              ..._riwayatPenerimaan.map((p) {
                final pms = p['pemasok'] as Map<String, dynamic>?;
                return Padding(
                  padding: const EdgeInsets.only(bottom: TokenJarak.j2),
                  child: KartuDaftar(
                    ikon: LucideIcons.packageCheck,
                    warnaIkon: AppColors.success,
                    latarIkon: AppColors.successBg,
                    judul: '${pms?['nama'] ?? 'Pemasok'}',
                    subjudul:
                        'Faktur ${p['nomor_faktur']} · ${formatRupiah((p['total'] as num).toInt())}',
                    meta: [
                      '${p['nomor']}',
                      formatTanggalPendek(p['tanggal_faktur']),
                    ],
                    status: const ChipStatus(
                      label: 'Tersimpan',
                      varian: VarianStatus.success,
                      padat: true,
                    ),
                    onTap: () => _bukaDetailRiwayatPenerimaan(p),
                  ),
                );
              }),
          ] else ...[
            if (_pesanGalat != null) ...[
              PesanPos(jenis: JenisPesan.bahaya, teks: _pesanGalat!),
              const SizedBox(height: TokenJarak.j3),
            ],
            // Kartu 1: Info Faktur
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
                  Text('1. Info Faktur Pemasok',
                      style: TokenTipografi.subjudul),
                  const SizedBox(height: TokenJarak.j2),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      ChoiceChip(
                        label: const Text('Tanpa Surat Pesanan'),
                        selected: !_dariSuratPesanan,
                        selectedColor: AppColors.primaryTint,
                        onSelected: (_) => setState(() {
                          _dariSuratPesanan = false;
                          _spTerpilih = null;
                        }),
                      ),
                      ChoiceChip(
                        label: Text(
                            'Dari Surat Pesanan (${_daftarSpAktif.length})'),
                        selected: _dariSuratPesanan,
                        selectedColor: AppColors.primaryTint,
                        onSelected: (_) =>
                            setState(() => _dariSuratPesanan = true),
                      ),
                    ],
                  ),
                  if (_dariSuratPesanan) ...[
                    const SizedBox(height: TokenJarak.j2),
                    if (_daftarSpAktif.isEmpty)
                      const PesanPos(
                        jenis: JenisPesan.informasi,
                        teks:
                            'Belum ada Surat Pesanan yang sudah ditandatangani Apoteker. Buat SP dari menu Defekta lalu minta tanda tangan Apoteker.',
                      )
                    else
                      DropdownButtonFormField<int>(
                        initialValue: (_spTerpilih?['id'] as num?)?.toInt(),
                        decoration: const InputDecoration(
                          labelText: 'Pilih Surat Pesanan (SP)',
                        ),
                        items: _daftarSpAktif
                            .map((s) => DropdownMenuItem<int>(
                                  value: (s['id'] as num).toInt(),
                                  child: Text(
                                    '${s['nomor']} · ${s['pemasok_nama']}',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ))
                            .toList(),
                        onChanged: (id) {
                          final cocok = _daftarSpAktif.where(
                              (s) => (s['id'] as num).toInt() == id);
                          _terapkanSuratPesanan(
                              cocok.isNotEmpty ? cocok.first : null);
                        },
                      ),
                  ],
                  const SizedBox(height: TokenJarak.j3),
                  PilihDariDaftar<Map<String, dynamic>>(
                    label: 'Pemasok (PBF)',
                    hint: 'Pilih pemasok...',
                    ikon: LucideIcons.truck,
                    daftar: _pemasok,
                    nilaiTerpilih: _pemasokTerpilih,
                    labelItem: (p) => '${p['nama']}',
                    subjudulItem: (p) =>
                        '${p['kode'] ?? ''} · ${p['telepon'] ?? '-'}',
                    labelTambahBaru: 'Tambah Pemasok Baru',
                    onTambahBaru: (ctx) => _dialogTambahPemasokBaru(ctx),
                    labelKelola: 'Kelola',
                    onKelola: () => Navigator.of(context)
                        .push(MaterialPageRoute(
                            builder: (_) => const LayarMasterPemasok()))
                        .then((_) => _muatSemua()),
                    onPilih: (p) {
                      setState(() => _pemasokTerpilih = p);
                      _cekFaktur();
                    },
                  ),
                  const SizedBox(height: TokenJarak.j3),
                  IsianTeksPos(
                    controller: _fakturCtrl,
                    label: 'Nomor Faktur PBF',
                    placeholder: 'Contoh: FKT-2026-001',
                    maxLength: 40,
                    textCapitalization: TextCapitalization.characters,
                    inputFormatters: FormatIsian.nomorDokumen,
                    validator: ValidasiIsian.nomorFaktur,
                    onChanged: (_) {
                      setState(() {});
                      _cekFaktur();
                    },
                  ),
                  if (_peringatanFaktur != null) ...[
                    const SizedBox(height: 6),
                    PesanPos(
                        jenis: JenisPesan.peringatan, teks: _peringatanFaktur!),
                  ],
                  const SizedBox(height: TokenJarak.j3),
                  PilihTanggal(
                    label: 'Tanggal Faktur',
                    nilai: _tanggalFaktur,
                    tanggalMaks: DateTime.now(),
                    onPilih: (dt) => setState(() {
                      _tanggalFaktur = dt;
                      _jatuhTempo = dt.add(const Duration(days: 30));
                    }),
                  ),
                  const SizedBox(height: TokenJarak.j3),
                  Text(
                    'Cara Pembayaran Faktur',
                    style: TokenTipografi.tabel
                        .copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      ChoiceChip(
                        label: const Text('Tempo (dibayar nanti)'),
                        selected: _caraBayarFaktur == 'tempo',
                        selectedColor: AppColors.primaryTint,
                        onSelected: (_) =>
                            setState(() => _caraBayarFaktur = 'tempo'),
                      ),
                      ChoiceChip(
                        label: const Text('Tunai'),
                        selected: _caraBayarFaktur == 'tunai',
                        selectedColor: AppColors.primaryTint,
                        onSelected: (_) =>
                            setState(() => _caraBayarFaktur = 'tunai'),
                      ),
                      ChoiceChip(
                        label: const Text('Transfer'),
                        selected: _caraBayarFaktur == 'transfer',
                        selectedColor: AppColors.primaryTint,
                        onSelected: (_) =>
                            setState(() => _caraBayarFaktur = 'transfer'),
                      ),
                    ],
                  ),
                  if (_caraBayarFaktur == 'tempo') ...[
                    const SizedBox(height: TokenJarak.j2),
                    PilihTanggal(
                      label: 'Tanggal Jatuh Tempo (default +30 hari)',
                      nilai: _jatuhTempo,
                      tanggalMin: _tanggalFaktur,
                      onPilih: (dt) => setState(() => _jatuhTempo = dt),
                    ),
                  ] else if (_caraBayarFaktur == 'transfer') ...[
                    const SizedBox(height: TokenJarak.j2),
                    IsianTeksPos(
                      controller: _refTransferCtrl,
                      label: 'Referensi / No. Bukti Transfer (Opsional)',
                      placeholder: 'Contoh: TRF-BRI-20261216',
                      maxLength: 80,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: TokenJarak.j3),
            // Kartu 2: Barang Diterima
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
                        child: Text('2. Barang Diterima (${_baris.length})',
                            style: TokenTipografi.subjudul),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: _tambahBarisSheet,
                        icon: const Icon(LucideIcons.plus, size: 16),
                        label: const Text('Tambah Barang'),
                      ),
                    ],
                  ),
                  const SizedBox(height: TokenJarak.j3),
                  if (_baris.isEmpty)
                    KeadaanKosong(
                      ikon: LucideIcons.packagePlus,
                      judul: 'Belum ada barang ditambahkan',
                      deskripsi:
                          'Ketuk "Tambah Barang" untuk memasukkan obat, batch, dan tanggal kedaluwarsa sesuai faktur.',
                      labelAksi: 'Tambah Barang Pertama',
                      onAksi: _tambahBarisSheet,
                    )
                  else ...[
                    ...List.generate(_baris.length, (i) {
                      final b = _baris[i];
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(b.barangNama,
                                      style: TokenTipografi.dasar.copyWith(
                                          fontWeight: FontWeight.w600)),
                                  Text(
                                    'Batch ${b.nomorBatch} · ED ${formatTanggalPendek(b.tanggalKedaluwarsa)}',
                                    style: TokenTipografi.keterangan,
                                  ),
                                  Text(
                                    '${b.jumlah} ${b.satuan} × ${formatRupiah(b.hargaBeli)} = ${formatRupiah(b.subtotal)}',
                                    style: TokenTipografi.tabel.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.primary),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: () =>
                                  setState(() => _baris.removeAt(i)),
                              icon: const Icon(LucideIcons.trash2,
                                  size: 18, color: AppColors.danger),
                            ),
                          ],
                        ),
                      );
                    }),
                    const Divider(),
                    Builder(builder: (_) {
                      final pemasokPkp = _pemasokTerpilih?['status_pkp'] != false;
                      final rincian = hitungPpnPembelian(
                        subtotalSebelumPpn: totalPenerimaan,
                        apotekPkp: _apotekPkp,
                        pemasokPkp: pemasokPkp,
                      );
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _barisFaktur(
                            'Subtotal (sebelum PPN)',
                            formatRupiah(rincian.subtotalSebelumPpn),
                          ),
                          _barisFaktur(
                            'PPN Masukan 11% (efektif)',
                            pemasokPkp
                                ? formatRupiah(rincian.ppnFaktur)
                                : 'Rp0 (Pemasok Non-PKP)',
                          ),
                          const Divider(height: 12),
                          _barisFaktur(
                            'Total Faktur',
                            formatRupiah(rincian.totalFaktur),
                            bold: true,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            !pemasokPkp
                                ? 'Pemasok Non-PKP: faktur tanpa PPN.'
                                : _apotekPkp
                                    ? 'Apotek PKP: PPN dikreditkan ke PPN Masukan (1150).'
                                    : 'Apotek Non-PKP: PPN dikapitalisasi ke harga persediaan & HPP.',
                            style:
                                TokenTipografi.keterangan.copyWith(fontSize: 11),
                          ),
                        ],
                      );
                    }),
                  ],
                ],
              ),
            ),
            const SizedBox(height: TokenJarak.j3),
            // Kartu 3: Bukti & Konfirmasi
            Container(
              padding: const EdgeInsets.all(TokenJarak.j4),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(TokenRadius.sedang),
                border: Border.all(color: AppColors.border),
                boxShadow: AppShadows.card,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('3. Bukti Faktur & Konfirmasi',
                      style: TokenTipografi.subjudul),
                  const SizedBox(height: TokenJarak.j3),
                  if (_fotoBytes != null) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.memory(_fotoBytes!,
                          height: 150, fit: BoxFit.cover),
                    ),
                    const SizedBox(height: 8),
                  ],
                  OutlinedButton.icon(
                    onPressed: _pilihFoto,
                    icon: Icon(
                      _fotoBytes != null
                          ? LucideIcons.checkCircle2
                          : LucideIcons.camera,
                      size: 18,
                    ),
                    label: Text(_fotoBytes != null
                        ? 'Foto Faktur Terlampir (Ganti)'
                        : 'Unggah Foto Faktur (Wajib)'),
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    value: _kondisiSesuai,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: const Text(
                      'Kondisi fisik, jumlah, dan tanggal kedaluwarsa barang sudah diperiksa dan sesuai faktur.',
                    ),
                    onChanged: (v) =>
                        setState(() => _kondisiSesuai = v ?? false),
                  ),
                  const SizedBox(height: TokenJarak.j3),
                  TombolPos(
                    label: 'Simpan Penerimaan',
                    memuat: _menyimpan,
                    onPressed: (_pemasokTerpilih != null &&
                            ValidasiIsian.nomorFaktur(_fakturCtrl.text) ==
                                null &&
                            _baris.isNotEmpty &&
                            (_fotoPath != null || _fotoBytes != null) &&
                            _kondisiSesuai)
                        ? _simpan
                        : null,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _KartuRingkasGudang extends StatelessWidget {
  final String judul;
  final String nilai;
  final Color warna;
  final Color latar;
  final IconData ikon;
  final VoidCallback onTap;

  const _KartuRingkasGudang({
    required this.judul,
    required this.nilai,
    required this.warna,
    required this.latar,
    required this.ikon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(TokenRadius.sedang),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(TokenRadius.sedang),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(TokenRadius.sedang),
            border: Border.all(color: AppColors.border),
            boxShadow: AppShadows.card,
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: latar,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(ikon, size: 19, color: warna),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nilai,
                      style: TokenTipografi.angkaTabular(TokenTipografi.seksi)
                          .copyWith(color: warna),
                    ),
                    Text(
                      judul,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TokenTipografi.keterangan,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
