import 'dart:async';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../app/komponen.dart';
import '../../../app/komponen_v2.dart';
import '../../../app/token.dart';
import '../../../inti/aturan_isian.dart';
import '../../../inti/draf_form.dart';
import '../../../inti/format.dart';
import '../../../inti/galat.dart';
import '../../../inti/klien_api.dart';

class _ObatResep {
  final int? barangId;
  final String nama;
  final String dosis;
  final int jumlah;
  final String satuan;
  final bool keras;
  final bool adaDiStok;
  final int? stokTersedia;

  const _ObatResep({
    this.barangId,
    required this.nama,
    required this.dosis,
    required this.jumlah,
    required this.satuan,
    this.keras = false,
    this.adaDiStok = true,
    this.stokTersedia,
  });

  String get labelJumlah => '$jumlah $satuan';
}

class LayarCekInteraksiAi extends ConsumerStatefulWidget {
  const LayarCekInteraksiAi({super.key});

  @override
  ConsumerState<LayarCekInteraksiAi> createState() =>
      _LayarCekInteraksiAiState();
}

class _LayarCekInteraksiAiState extends ConsumerState<LayarCekInteraksiAi> {
  final _formKey = GlobalKey<FormState>();
  int _tab = 0; // 0: Verifikasi Resep, 1: Riwayat
  final _pasienCtrl = TextEditingController();
  final _usiaCtrl = TextEditingController();
  String _satuanUsia = 'tahun';
  final _dokterCtrl = TextEditingController();
  final _sipDokterCtrl = TextEditingController();
  DateTime _tanggalResep = DateTime.now();
  final List<_ObatResep> _daftarObat = [];

  // Resep Masuk dari Kasir (status = menunggu_verifikasi)
  List<Map<String, dynamic>> _resepMasuk = [];
  Map<String, dynamic>? _resepMasukAktif;
  Uint8List? _fotoResepAktif;
  bool _memuatFotoResep = false;

  bool _selesaiVerifikasi = false;
  bool _selesaiTolak = false;
  String? _nomorResepTersimpan;
  String? _alasanPenolakanTersimpan;
  String? _galat;

  // Riwayat state
  List<Map<String, dynamic>> _riwayat = [];
  bool _memuatRiwayat = false;
  String _filterStatusRiwayat = 'semua';
  String _cariPasienRiwayat = '';

  @override
  void initState() {
    super.initState();
    final draf = ref.read(drafFormProvider).cekAi;
    if (draf.adaIsi) {
      _pasienCtrl.text = draf.namaPasien;
      _usiaCtrl.text = draf.usia;
      _satuanUsia = draf.satuanUsia;
      _dokterCtrl.text = draf.namaDokter;
      _daftarObat.addAll(draf.daftarObat.map((m) => _ObatResep(
            barangId: (m['barang_id'] as num?)?.toInt(),
            nama: (m['nama'] as String?) ?? '',
            dosis: (m['dosis'] as String?) ?? '',
            jumlah: (m['jumlah'] as num?)?.toInt() ?? 1,
            satuan: (m['satuan'] as String?) ?? 'strip',
            keras: m['keras'] == true,
            adaDiStok: m['ada_di_stok'] != false,
            stokTersedia: (m['stok_tersedia'] as num?)?.toInt(),
          )));
    }
    Future.microtask(_muatRiwayat);
  }

  void _simpanDrafCekAi() {
    ref.read(drafFormProvider.notifier).simpanCekAi(
          DrafCekAi(
            namaPasien: _pasienCtrl.text,
            usia: _usiaCtrl.text,
            satuanUsia: _satuanUsia,
            namaDokter: _dokterCtrl.text,
            daftarObat: _daftarObat
                .map((o) => {
                      'barang_id': o.barangId,
                      'nama': o.nama,
                      'dosis': o.dosis,
                      'jumlah': o.jumlah,
                      'satuan': o.satuan,
                      'keras': o.keras,
                      'ada_di_stok': o.adaDiStok,
                      'stok_tersedia': o.stokTersedia,
                    })
                .toList(),
          ),
        );
  }

  @override
  void dispose() {
    _pasienCtrl.dispose();
    _usiaCtrl.dispose();
    _dokterCtrl.dispose();
    _sipDokterCtrl.dispose();
    super.dispose();
  }

  Future<void> _muatRiwayat() async {
    setState(() => _memuatRiwayat = true);
    try {
      final k = ref.read(klienApiProvider);
      final res = await k.kirim(() => k.dio.get('/resep-terverifikasi'));
      if (mounted) {
        final semua = (res.data['data'] as List).cast<Map<String, dynamic>>();
        setState(() {
          _resepMasuk = semua
              .where((r) => r['status'] == 'menunggu_verifikasi')
              .toList();
          _riwayat = semua
              .where((r) => r['status'] != 'menunggu_verifikasi')
              .toList();
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _memuatRiwayat = false);
    }
  }

  Future<void> _bukaResepMasuk(Map<String, dynamic> r) async {
    setState(() {
      _resepMasukAktif = r;
      _pasienCtrl.text = (r['nama_pasien'] as String?) ?? '';
      _dokterCtrl.clear();
      _sipDokterCtrl.clear();
      _tanggalResep = DateTime.now();
      _daftarObat.clear();
      _fotoResepAktif = null;
      _galat = null;
    });
    final lampiranId = r['lampiran_id']?.toString();
    if (lampiranId != null && lampiranId.isNotEmpty) {
      setState(() => _memuatFotoResep = true);
      try {
        final k = ref.read(klienApiProvider);
        final imgRes = await k.dio.get<List<int>>(
          '/lampiran/$lampiranId',
          options: Options(responseType: ResponseType.bytes),
        );
        if (mounted && imgRes.data != null && imgRes.data!.isNotEmpty) {
          setState(() => _fotoResepAktif = Uint8List.fromList(imgRes.data!));
        }
      } catch (_) {
      } finally {
        if (mounted) setState(() => _memuatFotoResep = false);
      }
    }
  }

  void _perbesarFotoResep() {
    if (_fotoResepAktif == null) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const SizedBox(width: 16),
                const Expanded(
                  child: Text('Foto Resep (Cubit untuk Perbesar)',
                      style: TokenTipografi.subjudul),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(LucideIcons.x),
                ),
              ],
            ),
            SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.65,
              width: double.infinity,
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 4.0,
                child: Image.memory(_fotoResepAktif!, fit: BoxFit.contain),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _tolakResepMasukLangsung() async {
    final aktif = _resepMasukAktif;
    if (aktif == null) return;
    final alasanCtrl = TextEditingController();
    String? galatDialog;
    final alasan = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => AlertDialog(
          title: const Text('Tolak Resep Masuk'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Alasan penolakan akan dikirim sebagai notifikasi ke Kasir untuk disampaikan kepada pelanggan.',
                style: TokenTipografi.keterangan,
              ),
              const SizedBox(height: 10),
              IsianCatatan(
                controller: alasanCtrl,
                label: 'Alasan Penolakan (Wajib, min. 10 karakter)',
                placeholder: 'Contoh: Foto resep buram / dosis tidak terbaca',
                minLength: 10,
                maxLength: 500,
                wajibIsi: true,
                maksBaris: 3,
              ),
              if (galatDialog != null) ...[
                const SizedBox(height: 6),
                Text(galatDialog!,
                    style: TokenTipografi.keterangan
                        .copyWith(color: AppColors.danger)),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
              onPressed: () {
                final t = alasanCtrl.text.trim();
                if (t.length < 10) {
                  setStateDialog(
                      () => galatDialog = 'Alasan minimal 10 karakter.');
                  return;
                }
                Navigator.pop(ctx, t);
              },
              child: const Text('Tolak Resep'),
            ),
          ],
        ),
      ),
    );
    Future<void>.delayed(const Duration(milliseconds: 300), alasanCtrl.dispose);
    if (alasan == null || !mounted) return;
    try {
      final k = ref.read(klienApiProvider);
      final res = await k.kirim(() => k.dio.post(
            '/resep-terverifikasi/tolak',
            data: {
              'resep_masuk_id': (aktif['id'] as num).toInt(),
              'nama_pasien': aktif['nama_pasien'],
              'alasan_penolakan': alasan,
            },
          ));
      final saved = res.data['data'] as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _nomorResepTersimpan = saved['nomor_resep'] as String?;
        _alasanPenolakanTersimpan = alasan;
        _selesaiTolak = true;
        _selesaiVerifikasi = false;
        _resepMasukAktif = null;
        _fotoResepAktif = null;
      });
      tampilkanBerhasil(
          context, 'Resep ditolak. Alasan penolakan telah dikirim ke Kasir.');
      _muatRiwayat();
    } on GalatApi catch (g) {
      if (mounted) tampilkanGagal(context, g.pesan);
    }
  }

  void _resetResepBaru() {
    setState(() {
      _pasienCtrl.clear();
      _usiaCtrl.clear();
      _satuanUsia = 'tahun';
      _dokterCtrl.clear();
      _sipDokterCtrl.clear();
      _tanggalResep = DateTime.now();
      _daftarObat.clear();
      _resepMasukAktif = null;
      _fotoResepAktif = null;
      _selesaiVerifikasi = false;
      _selesaiTolak = false;
      _nomorResepTersimpan = null;
      _alasanPenolakanTersimpan = null;
      _galat = null;
    });
  }

  int? get _usiaPasienInt {
    final t = _usiaCtrl.text.trim();
    if (t.isEmpty) return null;
    return int.tryParse(t);
  }

  String get _ringkasanPasien {
    final nama = kapitalTiapKata(_pasienCtrl.text);
    final usia = _usiaPasienInt;
    if (usia == null) return nama;
    return '$nama ($usia ${_satuanUsia == 'bulan' ? 'bln' : 'th'})';
  }

  bool get _formResepSiap =>
      ValidasiIsian.nama(_pasienCtrl.text) == null &&
      ValidasiIsian.nama(_dokterCtrl.text) == null &&
      ValidasiIsian.usia(_usiaCtrl.text, satuanBulan: _satuanUsia == 'bulan') ==
          null &&
      _daftarObat.isNotEmpty;

  Future<void> _bukaSheetTambahObat(
      {_ObatResep? editItem, int? editIndex}) async {
    final hasil = await showModalBottomSheet<_ObatResep>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _SheetTambahObatResep(
        klienApi: ref.read(klienApiProvider),
        awal: editItem,
      ),
    );
    if (hasil != null && mounted) {
      setState(() {
        _galat = null;
        if (editIndex != null) {
          _daftarObat[editIndex] = hasil;
        } else {
          _daftarObat.add(hasil);
        }
      });
    }
  }

  Future<void> _cekInteraksiModal() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_daftarObat.isEmpty) {
      setState(() => _galat = 'Tambahkan minimal 1 obat pada resep.');
      return;
    }
    setState(() => _galat = null);

    final namaPasienBersih = kapitalTiapKata(_pasienCtrl.text);
    final namaDokterBersih = kapitalTiapKata(_dokterCtrl.text);

    final hasilKeputusan = await showModalBottomSheet<
        ({String aksi, String? nomor, String? alasan})>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _SheetHasilCekAi(
        klienApi: ref.read(klienApiProvider),
        resepMasukId: (_resepMasukAktif?['id'] as num?)?.toInt(),
        namaPasien: namaPasienBersih,
        usiaPasien: _usiaPasienInt,
        satuanUsia: _satuanUsia,
        namaDokter: namaDokterBersih,
        sipDokter: _sipDokterCtrl.text.trim().isEmpty
            ? null
            : _sipDokterCtrl.text.trim(),
        tanggalResep: formatIsoTanggal(_tanggalResep),
        daftarObat: List.of(_daftarObat),
      ),
    );

    if (hasilKeputusan != null && mounted) {
      setState(() {
        _nomorResepTersimpan = hasilKeputusan.nomor;
        _resepMasukAktif = null;
        _fotoResepAktif = null;
        if (hasilKeputusan.aksi == 'verifikasi') {
          _selesaiVerifikasi = true;
          _selesaiTolak = false;
        } else if (hasilKeputusan.aksi == 'tolak') {
          _selesaiTolak = true;
          _selesaiVerifikasi = false;
          _alasanPenolakanTersimpan = hasilKeputusan.alasan;
        }
      });
      ref.read(drafFormProvider.notifier).hapusCekAi();
      _muatRiwayat();
    }
  }

  void _bukaDetailRiwayat(Map<String, dynamic> r) {
    final obat = (r['daftar_obat'] as List?) ?? const [];
    final peringatan = (r['peringatan_ai'] as List?) ?? const [];
    final namaApoteker = (r['nama_apoteker'] ?? '').toString().trim();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.7,
          maxChildSize: 0.9,
          minChildSize: 0.4,
          builder: (_, scrollCtrl) => ListView(
            controller: scrollCtrl,
            padding: const EdgeInsets.all(TokenJarak.j4),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      (r['nomor_resep'] as String?) ?? '-',
                      style: TokenTipografi.seksi,
                    ),
                  ),
                  ChipStatus.dariKode('${r['status']}'),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Pasien: ${r['nama_pasien']} · Dokter: ${r['nama_dokter']}',
                style: TokenTipografi.tabel,
              ),
              const SizedBox(height: 2),
              Text(
                'Waktu: ${formatTanggalJam(r['diverifikasi_pada'])}',
                style: TokenTipografi.keterangan,
              ),
              if (namaApoteker.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  'Diputuskan oleh: $namaApoteker',
                  style: TokenTipografi.keterangan,
                ),
              ],
              if (r['alasan_penolakan'] != null &&
                  '${r['alasan_penolakan']}'.isNotEmpty) ...[
                const SizedBox(height: TokenJarak.j3),
                PesanPos(
                  jenis: JenisPesan.bahaya,
                  teks: 'Alasan Penolakan: ${r['alasan_penolakan']}',
                ),
              ],
              const SizedBox(height: TokenJarak.j4),
              Text('Daftar Obat (${obat.length})',
                  style: TokenTipografi.subjudul),
              const SizedBox(height: TokenJarak.j2),
              ...obat.map((raw) {
                final Map<String, dynamic> o = raw is Map
                    ? Map<String, dynamic>.from(raw)
                    : {
                        'nama': raw?.toString() ?? '-',
                        'dosis': 'Sesuai anjuran dokter',
                        'jumlah': '1',
                      };
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${o['nama'] ?? '-'}',
                        style: TokenTipografi.dasar
                            .copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${o['dosis'] ?? 'Sesuai anjuran dokter'} · Jumlah: ${o['jumlah'] ?? '1'}',
                        style: TokenTipografi.keterangan,
                      ),
                    ],
                  ),
                );
              }),
              if (r['catatan_klinis'] != null &&
                  '${r['catatan_klinis']}'.trim().isNotEmpty) ...[
                const SizedBox(height: TokenJarak.j2),
                Text('Catatan Klinis: ${r['catatan_klinis']}',
                    style: TokenTipografi.keterangan),
              ],
              if (peringatan.isNotEmpty) ...[
                const SizedBox(height: TokenJarak.j3),
                Text('Catatan Interaksi AI (${peringatan.length})',
                    style: TokenTipografi.subjudul),
                const SizedBox(height: TokenJarak.j2),
                ...peringatan.map((raw) {
                  final Map<String, dynamic> p = raw is Map
                      ? Map<String, dynamic>.from(raw)
                      : {'judul': raw?.toString() ?? 'Peringatan Interaksi'};
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.warningBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${p['judul'] ?? 'Peringatan Interaksi'}',
                          style: TokenTipografi.tabel
                              .copyWith(fontWeight: FontWeight.w700),
                        ),
                        if (p['mekanisme'] != null &&
                            '${p['mekanisme']}'.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text('${p['mekanisme']}',
                              style: TokenTipografi.keterangan),
                        ],
                        if (p['saran'] != null && '${p['saran']}'.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text('Saran: ${p['saran']}',
                              style: TokenTipografi.keterangan
                                  .copyWith(fontWeight: FontWeight.w600)),
                        ],
                      ],
                    ),
                  );
                }),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_selesaiVerifikasi || _selesaiTolak) {
      return Scaffold(
        appBar: const AppBarPharma(
          peranLabel: 'APOTEKER',
          subjudul: 'Verifikasi Resep',
        ),
        body: RingkasanHasil(
          judul: _selesaiVerifikasi
              ? 'Resep Terverifikasi & Dikirim ke Kasir'
              : 'Resep Ditolak',
          subjudul: _nomorResepTersimpan != null
              ? 'Nomor Resep: $_nomorResepTersimpan'
              : null,
          ikon: _selesaiVerifikasi
              ? LucideIcons.checkCircle2
              : LucideIcons.xCircle,
          warnaIkon: _selesaiVerifikasi ? AppColors.success : AppColors.danger,
          latarIkon:
              _selesaiVerifikasi ? AppColors.successBg : AppColors.dangerBg,
          daftarDampak: [
            DampakHasil(
              teks:
                  'Pasien: $_ringkasanPasien · Dokter: ${kapitalTiapKata(_dokterCtrl.text)}',
            ),
            DampakHasil(
              teks: '${_daftarObat.length} item obat tercatat pada resep.',
            ),
            if (_selesaiVerifikasi)
              const DampakHasil(
                ikon: LucideIcons.shoppingCart,
                warna: AppColors.primary,
                teks:
                    'Resep kini muncul di layar Kasir sebagai Resep Siap Ditebus.',
              )
            else if (_alasanPenolakanTersimpan != null)
              DampakHasil(
                ikon: LucideIcons.alertCircle,
                warna: AppColors.danger,
                teks: 'Alasan penolakan: $_alasanPenolakanTersimpan',
              ),
          ],
          labelUtama: 'Verifikasi Resep Baru',
          onUtama: _resetResepBaru,
          labelSekunder: 'Lihat Riwayat Resep',
          onSekunder: () {
            _resetResepBaru();
            setState(() => _tab = 1);
          },
        ),
      );
    }

    return Scaffold(
      appBar: const AppBarPharma(
        peranLabel: 'APOTEKER',
        subjudul: 'Cek Interaksi AI & Resep',
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: SegmentedButton<int>(
                    showSelectedIcon: false,
                    style: const ButtonStyle(
                      padding: WidgetStatePropertyAll(
                        EdgeInsets.symmetric(horizontal: 8),
                      ),
                    ),
                    segments: [
                      const ButtonSegment(
                        value: 0,
                        icon: Icon(LucideIcons.sparkles, size: 15),
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('Verifikasi Baru', maxLines: 1),
                        ),
                      ),
                      ButtonSegment(
                        value: 1,
                        icon: const Icon(LucideIcons.history, size: 15),
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child:
                              Text('Riwayat (${_riwayat.length})', maxLines: 1),
                        ),
                      ),
                    ],
                    selected: {_tab},
                    onSelectionChanged: (s) {
                      setState(() => _tab = s.first);
                      if (s.first == 1) _muatRiwayat();
                    },
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _tab == 0 ? _bangunFormVerifikasi() : _bangunTabRiwayat(),
          ),
        ],
      ),
    );
  }

  Widget _bangunFormVerifikasi() {
    return PageContainer(
      maxWidth: 760,
      child: Form(
        key: _formKey,
        child: ListView(
          children: [
            if (_galat != null) ...[
              PesanPos(jenis: JenisPesan.bahaya, teks: _galat!),
              const SizedBox(height: TokenJarak.j3),
            ],
            if (_resepMasuk.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(TokenJarak.j3),
                decoration: BoxDecoration(
                  color: AppColors.warningBg,
                  borderRadius: BorderRadius.circular(TokenRadius.sedang),
                  border: Border.all(
                      color: AppColors.warning.withValues(alpha: 0.45)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(LucideIcons.inbox,
                            size: 18, color: AppColors.warning),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Resep Masuk (${_resepMasuk.length})',
                            style: TokenTipografi.subjudul
                                .copyWith(color: AppColors.warning),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Ketuk resep di bawah untuk melihat foto resep dari Kasir, lalu salin data dan lakukan Cek Interaksi AI.',
                      style: TokenTipografi.keterangan,
                    ),
                    const SizedBox(height: 8),
                    ..._resepMasuk.map((rm) {
                      final terpilih = _resepMasukAktif?['id'] == rm['id'];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: InkWell(
                          onTap: () => _bukaResepMasuk(rm),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: terpilih
                                  ? AppColors.primaryTint
                                  : AppColors.surface,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: terpilih
                                    ? AppColors.primary
                                    : AppColors.border,
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(LucideIcons.fileImage,
                                    size: 18, color: AppColors.primary),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${rm['nomor_resep']} · ${rm['nama_pasien']}',
                                        style: TokenTipografi.tabel.copyWith(
                                            fontWeight: FontWeight.w700),
                                      ),
                                      if ((rm['catatan_kasir'] ?? '')
                                          .toString()
                                          .isNotEmpty)
                                        Text(
                                          'Catatan: ${rm['catatan_kasir']}',
                                          style: TokenTipografi.keterangan,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                    ],
                                  ),
                                ),
                                Text(
                                  terpilih ? 'Dipilih' : 'Buka',
                                  style: TokenTipografi.keterangan.copyWith(
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: TokenJarak.j3),
            ],
            if (_resepMasukAktif != null) ...[
              Container(
                padding: const EdgeInsets.all(TokenJarak.j3),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(TokenRadius.sedang),
                  border: Border.all(color: AppColors.primary),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Foto Resep Masuk · ${_resepMasukAktif!['nomor_resep']}',
                            style: TokenTipografi.subjudul,
                          ),
                        ),
                        TextButton(
                          onPressed: _tolakResepMasukLangsung,
                          child: Text('Tolak',
                              style: TextStyle(color: AppColors.danger)),
                        ),
                      ],
                    ),
                    if ((_resepMasukAktif!['telepon_pasien'] ?? '')
                        .toString()
                        .isNotEmpty)
                      Text('No. HP: ${_resepMasukAktif!['telepon_pasien']}',
                          style: TokenTipografi.keterangan),
                    if ((_resepMasukAktif!['catatan_kasir'] ?? '')
                        .toString()
                        .isNotEmpty)
                      Text('Catatan Kasir: ${_resepMasukAktif!['catatan_kasir']}',
                          style: TokenTipografi.keterangan),
                    const SizedBox(height: 8),
                    if (_memuatFotoResep)
                      const Center(child: CircularProgressIndicator())
                    else if (_fotoResepAktif != null)
                      GestureDetector(
                        onTap: _perbesarFotoResep,
                        child: Stack(
                          alignment: Alignment.bottomRight,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.memory(
                                _fotoResepAktif!,
                                height: 180,
                                width: double.infinity,
                                fit: BoxFit.cover,
                              ),
                            ),
                            Container(
                              margin: const EdgeInsets.all(8),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.black54,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(LucideIcons.zoomIn,
                                      size: 14, color: Colors.white),
                                  SizedBox(width: 4),
                                  Text('Ketuk untuk perbesar',
                                      style: TextStyle(
                                          color: Colors.white, fontSize: 11)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      const Text('Foto resep tidak tersedia.',
                          style: TokenTipografi.keterangan),
                  ],
                ),
              ),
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
                  Text('Data Pasien & Dokter', style: TokenTipografi.subjudul),
                  const SizedBox(height: TokenJarak.j3),
                  IsianNamaOrang(
                    controller: _pasienCtrl,
                    label: 'Nama Pasien',
                    placeholder: 'Masukkan nama lengkap pasien',
                    onChanged: (_) {
                      setState(() {});
                      _simpanDrafCekAi();
                    },
                  ),
                  const SizedBox(height: TokenJarak.j3),
                  IsianUsia(
                    controller: _usiaCtrl,
                    satuan: _satuanUsia,
                    onUbahSatuan: (s) {
                      setState(() => _satuanUsia = s);
                      _simpanDrafCekAi();
                    },
                    onChanged: (_) {
                      setState(() {});
                      _simpanDrafCekAi();
                    },
                  ),
                  const SizedBox(height: TokenJarak.j3),
                  IsianNamaOrang(
                    controller: _dokterCtrl,
                    label: 'Nama Dokter Penulis Resep',
                    placeholder: 'Contoh: dr. Siti Rahma, Sp.PD',
                    onChanged: (_) {
                      setState(() {});
                      _simpanDrafCekAi();
                    },
                  ),
                  const SizedBox(height: TokenJarak.j3),
                  IsianTeksPos(
                    controller: _sipDokterCtrl,
                    label: 'SIP Dokter (Opsional)',
                    placeholder: 'Contoh: 503/SIP/2026/001',
                    maxLength: 60,
                  ),
                  const SizedBox(height: TokenJarak.j3),
                  PilihTanggal(
                    label: 'Tanggal Resep',
                    nilai: _tanggalResep,
                    tanggalMaks: DateTime.now(),
                    onPilih: (dt) => setState(() => _tanggalResep = dt),
                  ),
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
                boxShadow: AppShadows.card,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Daftar Obat Resep (${_daftarObat.length})',
                          style: TokenTipografi.subjudul,
                        ),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: () => _bukaSheetTambahObat(),
                        icon: const Icon(LucideIcons.plus, size: 16),
                        label: const Text('Tambah Obat'),
                      ),
                    ],
                  ),
                  const SizedBox(height: TokenJarak.j3),
                  if (_daftarObat.isEmpty)
                    KeadaanKosong(
                      ikon: LucideIcons.pill,
                      judul: 'Belum ada obat ditambahkan',
                      deskripsi:
                          'Ketuk "Tambah Obat" untuk mencari obat dari katalog stok apotek.',
                      labelAksi: 'Tambah Obat Pertama',
                      onAksi: () => _bukaSheetTambahObat(),
                    )
                  else
                    ...List.generate(_daftarObat.length, (i) {
                      final o = _daftarObat[i];
                      return Container(
                        margin: const EdgeInsets.only(bottom: TokenJarak.j2),
                        padding: const EdgeInsets.all(TokenJarak.j3),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius:
                              BorderRadius.circular(TokenRadius.kecil),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: o.adaDiStok
                                    ? AppColors.primaryTint
                                    : AppColors.warningBg,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                LucideIcons.pill,
                                size: 18,
                                color: o.adaDiStok
                                    ? AppColors.primary
                                    : AppColors.warning,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          o.nama,
                                          style: TokenTipografi.dasar.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      if (!o.adaDiStok)
                                        const ChipStatus(
                                          label: 'Tidak tersedia di stok',
                                          varian: VarianStatus.warning,
                                          padat: true,
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${o.dosis} · ${o.labelJumlah}',
                                    style: TokenTipografi.keterangan,
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(LucideIcons.pencil, size: 17),
                              tooltip: 'Ubah',
                              onPressed: () => _bukaSheetTambahObat(
                                editItem: o,
                                editIndex: i,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(LucideIcons.trash2,
                                  size: 17, color: AppColors.danger),
                              tooltip: 'Hapus',
                              onPressed: () =>
                                  setState(() => _daftarObat.removeAt(i)),
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),
            const SizedBox(height: TokenJarak.j3),
            const PesanPos(
              jenis: JenisPesan.informasi,
              teks:
                  'Hasil AI adalah saran untuk membantu Apoteker. Keputusan tetap di tangan Apoteker.',
            ),
            const SizedBox(height: TokenJarak.j3),
            TombolPos(
              label: 'Cek Interaksi AI',
              ikon: LucideIcons.sparkles,
              onPressed: _formResepSiap ? _cekInteraksiModal : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _bangunTabRiwayat() {
    final q = _cariPasienRiwayat.trim().toLowerCase();
    final tersaring = _riwayat.where((r) {
      final st = '${r['status']}';
      if (_filterStatusRiwayat != 'semua' && st != _filterStatusRiwayat) {
        return false;
      }
      if (q.isNotEmpty) {
        final pasien = '${r['nama_pasien'] ?? ''}'.toLowerCase();
        final dokter = '${r['nama_dokter'] ?? ''}'.toLowerCase();
        final nomor = '${r['nomor_resep'] ?? ''}'.toLowerCase();
        return pasien.contains(q) || dokter.contains(q) || nomor.contains(q);
      }
      return true;
    }).toList();

    return RefreshIndicator(
      onRefresh: _muatRiwayat,
      child: _memuatRiwayat
          ? const SkeletonLoader()
          : PageContainer(
              maxWidth: 860,
              child: ListView(
                children: [
                  TextField(
                    maxLength: 50,
                    onChanged: (v) => setState(() => _cariPasienRiwayat = v),
                    decoration: InputDecoration(
                      counterText: '',
                      hintText: 'Cari nama pasien, dokter, atau nomor resep...',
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
                  BarisKartuFilter(
                    nilaiAktif: _filterStatusRiwayat == 'semua'
                        ? null
                        : _filterStatusRiwayat,
                    totalSemua: _riwayat.length,
                    onPilih: (v) =>
                        setState(() => _filterStatusRiwayat = v ?? 'semua'),
                    item: [
                      ItemKartuFilter(
                        nilai: 'siap_ditebus',
                        label: 'Siap Ditebus',
                        jumlah: _riwayat
                            .where((r) => '${r['status']}' == 'siap_ditebus')
                            .length,
                        warna: AppColors.info,
                        latar: AppColors.infoBg,
                      ),
                      ItemKartuFilter(
                        nilai: 'ditebus',
                        label: 'Ditebus',
                        jumlah: _riwayat
                            .where((r) => '${r['status']}' == 'ditebus')
                            .length,
                        warna: AppColors.success,
                        latar: AppColors.successBg,
                      ),
                      ItemKartuFilter(
                        nilai: 'ditolak',
                        label: 'Ditolak',
                        jumlah: _riwayat
                            .where((r) => '${r['status']}' == 'ditolak')
                            .length,
                        warna: AppColors.danger,
                        latar: AppColors.dangerBg,
                      ),
                    ],
                  ),
                  const SizedBox(height: TokenJarak.j3),
                  if (tersaring.isEmpty)
                    const KeadaanKosong(
                      ikon: LucideIcons.fileText,
                      judul: 'Belum ada riwayat resep',
                      deskripsi:
                          'Resep yang sudah diverifikasi atau ditolak oleh Apoteker akan tercatat di sini.',
                    )
                  else
                    ...tersaring.map((r) {
                      final st = '${r['status']}';
                      final obat = (r['daftar_obat'] as List?) ?? const [];
                      final (warnaIkon, latarIkon, ikon) = switch (st) {
                        'siap_ditebus' => (
                            AppColors.info,
                            AppColors.infoBg,
                            LucideIcons.clock
                          ),
                        'ditebus' => (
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
                      return Padding(
                        padding: const EdgeInsets.only(bottom: TokenJarak.j2),
                        child: KartuDaftar(
                          ikon: ikon,
                          warnaIkon: warnaIkon,
                          latarIkon: latarIkon,
                          judul: '${r['nama_pasien']}',
                          subjudul: '${r['nama_dokter']} · ${obat.length} obat',
                          meta: [
                            '${r['nomor_resep']}',
                            formatTanggalJam(r['diverifikasi_pada']),
                          ],
                          status: ChipStatus.dariKode(st, padat: true),
                          onTap: () => _bukaDetailRiwayat(r),
                        ),
                      );
                    }),
                ],
              ),
            ),
    );
  }
}

/// Bottom sheet untuk memilih obat dari katalog stok apotek (atau ketik manual jika tidak di stok).
class _SheetTambahObatResep extends StatefulWidget {
  final KlienApi klienApi;
  final _ObatResep? awal;

  const _SheetTambahObatResep({required this.klienApi, this.awal});

  @override
  State<_SheetTambahObatResep> createState() => _SheetTambahObatResepState();
}

class _SheetTambahObatResepState extends State<_SheetTambahObatResep> {
  final _cariCtrl = TextEditingController();
  final _dosisCtrl = TextEditingController();
  Timer? _debounce;
  List<Map<String, dynamic>> _hasil = [];
  bool _memuat = false;

  int? _barangId;
  String _namaTerpilih = '';
  String _satuan = 'strip';
  bool _keras = false;
  bool _adaDiStok = true;
  int? _stokTersedia;
  int _jumlah = 1;
  String _frekuensi = '3×1';
  String _waktuMinum = 'sesudah makan';

  @override
  void initState() {
    super.initState();
    if (widget.awal != null) {
      final a = widget.awal!;
      _barangId = a.barangId;
      _namaTerpilih = a.nama;
      _cariCtrl.text = a.nama;
      _satuan = a.satuan;
      _keras = a.keras;
      _adaDiStok = a.adaDiStok;
      _stokTersedia = a.stokTersedia;
      _jumlah = a.jumlah;
      _dosisCtrl.text = a.dosis;
    } else {
      _dosisCtrl.text = '$_frekuensi $_waktuMinum';
    }
    _cariKatalog('');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _cariCtrl.dispose();
    _dosisCtrl.dispose();
    super.dispose();
  }

  Future<void> _cariKatalog(String q) async {
    setState(() => _memuat = true);
    try {
      final res = await widget.klienApi.kirim(
        () => widget.klienApi.dio.get(
          '/barang',
          queryParameters: {
            if (q.trim().isNotEmpty) 'q': q.trim(),
            'per_halaman': 25,
          },
        ),
      );
      if (mounted) {
        setState(() {
          _hasil = (res.data['data'] as List).cast<Map<String, dynamic>>();
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  void _perbaruiDosisDariChip() {
    _dosisCtrl.text = '$_frekuensi $_waktuMinum';
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.84,
          child: Column(
            children: [
              const SizedBox(height: 8),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderStrong,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.awal == null ? 'Tambah Obat Resep' : 'Ubah Obat',
                        style: TokenTipografi.subjudul,
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(LucideIcons.x, size: 20),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    TextField(
                      controller: _cariCtrl,
                      maxLength: 120,
                      inputFormatters: [FormatIsian.namaBarang],
                      onChanged: (v) {
                        setState(() {
                          _namaTerpilih = rapikanTeks(v);
                          _barangId = null;
                          _adaDiStok = false;
                          _stokTersedia = null;
                        });
                        _debounce?.cancel();
                        _debounce = Timer(const Duration(milliseconds: 250),
                            () => _cariKatalog(v));
                      },
                      decoration: InputDecoration(
                        counterText: '',
                        labelText: 'Cari Obat di Katalog Stok',
                        hintText: 'Ketik nama obat (mis. Amoxicillin)...',
                        prefixIcon: const Icon(LucideIcons.search, size: 18),
                        filled: true,
                        fillColor: AppColors.surfaceAlt,
                        border: OutlineInputBorder(
                          borderRadius:
                              BorderRadius.circular(TokenRadius.kecil),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (_memuat)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Center(child: LinearProgressIndicator()),
                      )
                    else if (_hasil.isNotEmpty && _barangId == null)
                      Container(
                        constraints: const BoxConstraints(maxHeight: 190),
                        decoration: BoxDecoration(
                          border: Border.all(color: AppColors.border),
                          borderRadius:
                              BorderRadius.circular(TokenRadius.kecil),
                        ),
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: _hasil.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (_, i) {
                            final b = _hasil[i];
                            final stok =
                                (b['stok_total'] as num?)?.toInt() ?? 0;
                            return ListTile(
                              dense: true,
                              title: Text(
                                '${b['nama']}',
                                style: TokenTipografi.tabel
                                    .copyWith(fontWeight: FontWeight.w600),
                              ),
                              subtitle: Text(
                                '${labelGolongan('${b['golongan']}')} · Stok $stok ${b['satuan']}',
                                style: TokenTipografi.keterangan,
                              ),
                              trailing: ChipStatus(
                                label: stok > 0 ? 'Tersedia' : 'Habis',
                                varian: stok > 0
                                    ? VarianStatus.success
                                    : VarianStatus.danger,
                                padat: true,
                              ),
                              onTap: () {
                                setState(() {
                                  _barangId = (b['id'] as num).toInt();
                                  _namaTerpilih = '${b['nama']}';
                                  _cariCtrl.text = _namaTerpilih;
                                  _satuan = (b['satuan'] as String?) ?? 'strip';
                                  _keras = b['golongan'] == 'keras' ||
                                      b['golongan'] == 'prekursor';
                                  _adaDiStok = stok > 0;
                                  _stokTersedia = stok;
                                });
                              },
                            );
                          },
                        ),
                      ),
                    if (_barangId != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Row(
                          children: [
                            ChipStatus(
                              label: _adaDiStok
                                  ? 'Terhubung ke katalog (stok $_stokTersedia $_satuan)'
                                  : 'Stok habis di gudang',
                              varian: _adaDiStok
                                  ? VarianStatus.success
                                  : VarianStatus.warning,
                              padat: true,
                            ),
                            const Spacer(),
                            TextButton(
                              onPressed: () => setState(() {
                                _barangId = null;
                                _cariCtrl.clear();
                                _namaTerpilih = '';
                              }),
                              child: const Text('Ganti'),
                            ),
                          ],
                        ),
                      )
                    else if (_namaTerpilih.isNotEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 6),
                        child: ChipStatus(
                          label: 'Obat ketik manual (Tidak tersedia di stok)',
                          varian: VarianStatus.warning,
                          padat: true,
                        ),
                      ),
                    const SizedBox(height: TokenJarak.j4),
                    Text('Aturan Pakai',
                        style: TokenTipografi.tabel
                            .copyWith(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: ['1×1', '2×1', '3×1'].map((f) {
                        return ChoiceChip(
                          label: Text(f),
                          selected: _frekuensi == f,
                          selectedColor: AppColors.primaryTint,
                          onSelected: (_) {
                            setState(() => _frekuensi = f);
                            _perbaruiDosisDariChip();
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        'sesudah makan',
                        'sebelum makan',
                        'malam hari',
                      ].map((w) {
                        return ChoiceChip(
                          label: Text(w),
                          selected: _waktuMinum == w,
                          selectedColor: AppColors.primaryTint,
                          onSelected: (_) {
                            setState(() => _waktuMinum = w);
                            _perbaruiDosisDariChip();
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: TokenJarak.j2),
                    IsianTeksPos(
                      controller: _dosisCtrl,
                      label: 'Catatan Aturan Pakai',
                      placeholder: 'Contoh: 3×1 sesudah makan',
                      maxLength: 250,
                    ),
                    const SizedBox(height: TokenJarak.j4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Jumlah',
                            style: TokenTipografi.tabel
                                .copyWith(fontWeight: FontWeight.w600)),
                        IsianJumlah(
                          nilai: _jumlah,
                          min: 1,
                          satuan: _satuan,
                          onUbah: (v) => setState(() => _jumlah = v),
                        ),
                      ],
                    ),
                    const SizedBox(height: TokenJarak.j4),
                  ],
                ),
              ),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  color: AppColors.surface,
                  border: Border(top: BorderSide(color: AppColors.border)),
                ),
                child: FilledButton(
                  onPressed: ValidasiIsian.namaBarang(_namaTerpilih) != null
                      ? null
                      : () {
                          Navigator.pop(
                            context,
                            _ObatResep(
                              barangId: _barangId,
                              nama: _namaTerpilih.trim(),
                              dosis: _dosisCtrl.text.trim().isEmpty
                                  ? 'Sesuai anjuran dokter'
                                  : _dosisCtrl.text.trim(),
                              jumlah: _jumlah,
                              satuan: _satuan,
                              keras: _keras,
                              adaDiStok: _barangId != null && _adaDiStok,
                              stokTersedia: _stokTersedia,
                            ),
                          );
                        },
                  child: Text(widget.awal == null
                      ? 'Tambahkan ke Resep'
                      : 'Simpan Perubahan'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Modal DraggableScrollableSheet untuk hasil Cek Interaksi AI + tombol Verifikasi / Tolak.
class _SheetHasilCekAi extends StatefulWidget {
  final KlienApi klienApi;
  final int? resepMasukId;
  final String namaPasien;
  final int? usiaPasien;
  final String satuanUsia;
  final String namaDokter;
  final String? sipDokter;
  final String? tanggalResep;
  final List<_ObatResep> daftarObat;

  const _SheetHasilCekAi({
    required this.klienApi,
    this.resepMasukId,
    required this.namaPasien,
    this.usiaPasien,
    this.satuanUsia = 'tahun',
    required this.namaDokter,
    this.sipDokter,
    this.tanggalResep,
    required this.daftarObat,
  });

  @override
  State<_SheetHasilCekAi> createState() => _SheetHasilCekAiState();
}

class _SheetHasilCekAiState extends State<_SheetHasilCekAi> {
  bool _memuat = true;
  bool _menyimpan = false;
  String? _galat;
  Map<String, dynamic>? _hasil;

  @override
  void initState() {
    super.initState();
    _jalankanCek();
  }

  Future<void> _jalankanCek() async {
    setState(() {
      _memuat = true;
      _galat = null;
    });
    try {
      final res = await widget.klienApi.kirim(
        () => widget.klienApi.dio.post(
          '/ai/cek-interaksi',
          data: {
            'daftar_obat': widget.daftarObat.map((o) => o.nama).toList(),
            'nama_pasien': widget.namaPasien,
            'dokter': widget.namaDokter,
          },
        ),
      );
      if (mounted) {
        setState(() => _hasil = res.data['data'] as Map<String, dynamic>);
      }
    } on GalatApi catch (g) {
      if (mounted) setState(() => _galat = g.pesan);
    } catch (_) {
      if (mounted) {
        setState(() => _galat = 'Gagal menghubungi layanan Cek Interaksi AI.');
      }
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  List<Map<String, dynamic>> _payloadDaftarObat() => widget.daftarObat
      .map((o) => {
            if (o.barangId != null) 'barang_id': o.barangId,
            'nama': o.nama,
            'dosis': o.dosis,
            'jumlah': o.labelJumlah,
          })
      .toList();

  Future<void> _verifikasi() async {
    setState(() {
      _menyimpan = true;
      _galat = null;
    });
    try {
      final peringatan =
          (_hasil?['peringatan'] as List?)?.cast<Map<String, dynamic>>() ?? [];
      final res = await widget.klienApi.kirim(
        () => widget.klienApi.dio.post(
          '/resep-terverifikasi',
          data: {
            if (widget.resepMasukId != null)
              'resep_masuk_id': widget.resepMasukId,
            'nama_dokter': widget.namaDokter,
            if (widget.sipDokter != null) 'sip_dokter': widget.sipDokter,
            if (widget.tanggalResep != null)
              'tanggal_resep': widget.tanggalResep,
            'nama_pasien': widget.namaPasien,
            if (widget.usiaPasien != null) 'usia_pasien': widget.usiaPasien,
            if (widget.usiaPasien != null) 'satuan_usia': widget.satuanUsia,
            'daftar_obat': _payloadDaftarObat(),
            'peringatan_ai': peringatan,
            'catatan_klinis': _hasil?['catatan_klinis'],
          },
        ),
      );
      final saved = res.data['data'] as Map<String, dynamic>;
      if (mounted) {
        Navigator.pop(
          context,
          (
            aksi: 'verifikasi',
            nomor: saved['nomor_resep'] as String?,
            alasan: null,
          ),
        );
      }
    } on GalatApi catch (g) {
      if (mounted) setState(() => _galat = g.pesan);
    } finally {
      if (mounted) setState(() => _menyimpan = false);
    }
  }

  Future<void> _tolakResep() async {
    const pilihanCepat = [
      'Interaksi obat berisiko tinggi, perlu konfirmasi dokter',
      'Resep tidak lengkap / tidak terbaca',
      'Dosis tidak wajar',
      'Obat tidak tersedia',
      'Lainnya',
    ];
    String pilihan = pilihanCepat.first;
    final ketCtrl = TextEditingController();
    String? galatDialog;

    final alasan = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => AlertDialog(
          title: const Text('Tolak Resep'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pilih alasan penolakan (min. 10 karakter):',
                  style: TokenTipografi.keterangan,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: pilihanCepat.map((opsi) {
                    return ChoiceChip(
                      label: Text(opsi),
                      selected: pilihan == opsi,
                      onSelected: (_) => setStateDialog(() {
                        pilihan = opsi;
                        galatDialog = null;
                      }),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
                IsianCatatan(
                  controller: ketCtrl,
                  label: pilihan == 'Lainnya'
                      ? 'Alasan Penolakan (Wajib, 10–500 karakter)'
                      : 'Catatan Tambahan (Opsional)',
                  placeholder: 'Tuliskan detail alasan...',
                  minLength: pilihan == 'Lainnya' ? 10 : 0,
                  maxLength: 500,
                  wajibIsi: pilihan == 'Lainnya',
                  maksBaris: 2,
                ),
                if (galatDialog != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    galatDialog!,
                    style: TokenTipografi.keterangan
                        .copyWith(color: AppColors.danger),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
              onPressed: () {
                final tambahan = ketCtrl.text.trim();
                final gabungan = pilihan == 'Lainnya'
                    ? tambahan
                    : (tambahan.isEmpty ? pilihan : '$pilihan ($tambahan)');
                if (gabungan.length < 10) {
                  setStateDialog(
                      () => galatDialog = 'Alasan minimal 10 karakter.');
                  return;
                }
                Navigator.pop(ctx, gabungan);
              },
              child: const Text('Tolak Resep'),
            ),
          ],
        ),
      ),
    );
    ketCtrl.dispose();
    if (alasan == null || !mounted) return;

    setState(() {
      _menyimpan = true;
      _galat = null;
    });
    try {
      final peringatan =
          (_hasil?['peringatan'] as List?)?.cast<Map<String, dynamic>>() ?? [];
      final res = await widget.klienApi.kirim(
        () => widget.klienApi.dio.post(
          '/resep-terverifikasi/tolak',
          data: {
            if (widget.resepMasukId != null)
              'resep_masuk_id': widget.resepMasukId,
            'nama_dokter': widget.namaDokter,
            'nama_pasien': widget.namaPasien,
            if (widget.usiaPasien != null) 'usia_pasien': widget.usiaPasien,
            if (widget.usiaPasien != null) 'satuan_usia': widget.satuanUsia,
            'daftar_obat': _payloadDaftarObat(),
            'peringatan_ai': peringatan,
            'catatan_klinis': _hasil?['catatan_klinis'],
            'alasan_penolakan': alasan,
          },
        ),
      );
      final saved = res.data['data'] as Map<String, dynamic>;
      if (mounted) {
        Navigator.pop(
          context,
          (
            aksi: 'tolak',
            nomor: saved['nomor_resep'] as String?,
            alasan: alasan,
          ),
        );
      }
    } on GalatApi catch (g) {
      if (mounted) setState(() => _galat = g.pesan);
    } finally {
      if (mounted) setState(() => _menyimpan = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final peringatan =
        (_hasil?['peringatan'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final tingkatTertinggi = peringatan.any((p) => p['tingkat'] == 'tinggi')
        ? 'tinggi'
        : peringatan.any((p) => p['tingkat'] == 'sedang')
            ? 'sedang'
            : 'aman';

    final (judulStatus, warnaHeader, latarHeader, ikonHeader) =
        switch (tingkatTertinggi) {
      'tinggi' => (
          'INTERAKSI TINGGI TERDETEKSI',
          AppColors.danger,
          AppColors.dangerBg,
          LucideIcons.alertOctagon
        ),
      'sedang' => (
          'INTERAKSI SEDANG TERDETEKSI',
          AppColors.warning,
          AppColors.warningBg,
          LucideIcons.alertTriangle
        ),
      _ => (
          'AMAN · TIDAK ADA INTERAKSI BERISIKO',
          AppColors.success,
          AppColors.successBg,
          LucideIcons.shieldCheck
        ),
    };

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (_, scrollCtrl) => Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderStrong,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 10, 8),
                child: Row(
                  children: [
                    const Icon(LucideIcons.sparkles,
                        size: 20, color: AppColors.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('Hasil Analisis Interaksi AI',
                          style: TokenTipografi.subjudul),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(LucideIcons.x, size: 20),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: _memuat
                    ? const Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(),
                            SizedBox(height: 12),
                            Text('Menganalisis kombinasi obat...'),
                          ],
                        ),
                      )
                    : ListView(
                        controller: scrollCtrl,
                        padding: const EdgeInsets.all(TokenJarak.j4),
                        children: [
                          if (_galat != null) ...[
                            PesanPos(jenis: JenisPesan.bahaya, teks: _galat!),
                            const SizedBox(height: TokenJarak.j3),
                          ],
                          // Header status besar
                          Container(
                            padding: const EdgeInsets.all(TokenJarak.j4),
                            decoration: BoxDecoration(
                              color: latarHeader,
                              borderRadius:
                                  BorderRadius.circular(TokenRadius.sedang),
                              border: Border.all(
                                  color: warnaHeader.withValues(alpha: 0.35)),
                            ),
                            child: Row(
                              children: [
                                Icon(ikonHeader, size: 30, color: warnaHeader),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        judulStatus,
                                        style: TokenTipografi.dasar.copyWith(
                                          fontWeight: FontWeight.w800,
                                          color: warnaHeader,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Pasien: ${widget.namaPasien} · ${widget.daftarObat.length} obat diperiksa',
                                        style: TokenTipografi.keterangan
                                            .copyWith(
                                                color: AppColors.textPrimary),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: TokenJarak.j3),
                          if (peringatan.isEmpty)
                            Container(
                              padding: const EdgeInsets.all(TokenJarak.j4),
                              decoration: BoxDecoration(
                                color: AppColors.background,
                                borderRadius:
                                    BorderRadius.circular(TokenRadius.sedang),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: const Text(
                                'Tidak ditemukan interaksi obat bermakna secara klinis pada daftar obat yang dimasukkan. Tetap periksa dosis dan riwayat alergi pasien.',
                              ),
                            )
                          else
                            ...peringatan.map((p) {
                              final tingkat = '${p['tingkat'] ?? 'rendah'}';
                              return Card(
                                margin: const EdgeInsets.only(
                                    bottom: TokenJarak.j2),
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius:
                                      BorderRadius.circular(TokenRadius.sedang),
                                  side:
                                      const BorderSide(color: AppColors.border),
                                ),
                                child: ExpansionTile(
                                  initiallyExpanded: tingkat == 'tinggi',
                                  title: Text(
                                    '${p['judul'] ?? 'Peringatan Interaksi'}',
                                    style: TokenTipografi.dasar.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  trailing: ChipStatus.dariKode(
                                    tingkat,
                                    labelKustom: tingkat == 'tinggi'
                                        ? 'Risiko Tinggi'
                                        : tingkat == 'sedang'
                                            ? 'Risiko Sedang'
                                            : 'Risiko Rendah',
                                    padat: true,
                                  ),
                                  childrenPadding:
                                      const EdgeInsets.fromLTRB(16, 0, 16, 14),
                                  children: [
                                    if (p['mekanisme'] != null) ...[
                                      Align(
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          'Mekanisme:',
                                          style: TokenTipografi.keterangan
                                              .copyWith(
                                                  fontWeight: FontWeight.w700),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Align(
                                        alignment: Alignment.centerLeft,
                                        child: Text('${p['mekanisme']}',
                                            style: TokenTipografi.tabel),
                                      ),
                                      const SizedBox(height: 8),
                                    ],
                                    if (p['saran'] != null) ...[
                                      Align(
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          'Saran Klinis:',
                                          style: TokenTipografi.keterangan
                                              .copyWith(
                                                  fontWeight: FontWeight.w700),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Align(
                                        alignment: Alignment.centerLeft,
                                        child: Text('${p['saran']}',
                                            style: TokenTipografi.tabel),
                                      ),
                                    ],
                                  ],
                                ),
                              );
                            }),
                          const SizedBox(height: TokenJarak.j3),
                          const PesanPos(
                            jenis: JenisPesan.informasi,
                            teks:
                                'Catatan: Hasil Cek Interaksi AI bersifat alat bantu skrining. Keputusan klinis dan pengesahan resep tetap menjadi tanggung jawab Apoteker.',
                          ),
                        ],
                      ),
              ),
              if (!_memuat && _hasil != null)
                Container(
                  padding: const EdgeInsets.all(TokenJarak.j3),
                  decoration: const BoxDecoration(
                    color: AppColors.surface,
                    border: Border(top: BorderSide(color: AppColors.border)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _menyimpan ? null : _tolakResep,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.danger,
                            side: const BorderSide(color: AppColors.danger),
                            minimumSize: const Size(0, 48),
                          ),
                          icon: const Icon(LucideIcons.xCircle, size: 17),
                          label: const Text('Tolak Resep'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: FilledButton.icon(
                          onPressed: _menyimpan ? null : _verifikasi,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.success,
                            minimumSize: const Size(0, 48),
                          ),
                          icon: const Icon(LucideIcons.checkCircle2, size: 17),
                          label: const Text('Verifikasi & Kirim ke Kasir'),
                        ),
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
