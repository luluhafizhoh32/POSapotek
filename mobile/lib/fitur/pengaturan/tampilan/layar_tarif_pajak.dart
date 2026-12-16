import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import '../../../app/komponen.dart';
import '../../../app/komponen_v2.dart';
import '../../../app/token.dart';
import '../../../data/logika/pajak_logika.dart';
import '../../../inti/format.dart';
import '../../../inti/galat.dart';
import '../../../inti/klien_api.dart';

class LayarTarifPajak extends ConsumerStatefulWidget {
  const LayarTarifPajak({super.key});

  @override
  ConsumerState<LayarTarifPajak> createState() => _LayarTarifPajakState();
}

class _LayarTarifPajakState extends ConsumerState<LayarTarifPajak> {
  Map<String, dynamic>? _aktifPpn;
  Map<String, dynamic>? _aktifPph;
  List<Map<String, dynamic>> _riwayat = [];
  String _tanggalAcuan = '';
  bool _memuat = true;
  bool _memproses = false;
  String? _galat;
  String? _pesanSukses;

  @override
  void initState() {
    super.initState();
    Future.microtask(_muat);
  }

  Future<void> _muat() async {
    if (mounted) {
      setState(() {
        _memuat = true;
        _galat = null;
      });
    }
    try {
      final k = ref.read(klienApiProvider);
      final res = await k.kirim(() => k.dio.get('/tarif-pajak'));
      final data = res.data['data'] as Map<String, dynamic>;
      if (mounted) {
        setState(() {
          _tanggalAcuan = (data['tanggal_acuan'] ?? '').toString();
          _aktifPpn = (data['aktif_ppn'] as Map?)?.cast<String, dynamic>();
          _aktifPph = (data['aktif_pph_final'] as Map?)?.cast<String, dynamic>();
          _riwayat = ((data['riwayat'] as List?) ?? const [])
              .cast<Map<String, dynamic>>();
        });
      }
    } catch (e, st) {
      debugPrint('Gagal memuat tarif pajak: $e\n$st');
      if (mounted) {
        setState(() {
          _galat = e is GalatApi
              ? e.pesan
              : 'Gagal memuat daftar tarif pajak. Coba lagi.';
        });
      }
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  Future<void> _bukaFormTarif({Map<String, dynamic>? ubahData}) async {
    final berhasil = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _SheetFormTarifPajak(ubahData: ubahData),
    );
    if (berhasil == true) {
      if (mounted) {
        setState(() {
          _pesanSukses = ubahData == null
              ? 'Tarif pajak baru berhasil disimpan.'
              : 'Tarif pajak berhasil diperbarui.';
        });
      }
      await _muat();
    }
  }

  Future<void> _hapusTarif(Map<String, dynamic> item) async {
    final konfirmasi = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Jadwal Tarif?'),
        content: Text(
          'Tarif ${item['jenis'] == 'ppn' ? 'PPN' : 'PPh Final'} '
          '(${formatPersenRingkas((item['tarif_persen'] as num).toDouble())}, '
          'berlaku mulai ${item['berlaku_mulai']}) akan dihapus.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus', style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
    if (konfirmasi != true) return;

    setState(() {
      _memproses = true;
      _galat = null;
      _pesanSukses = null;
    });
    try {
      final k = ref.read(klienApiProvider);
      await k.kirim(() => k.dio.delete('/tarif-pajak/${item['id']}'));
      if (mounted) {
        setState(() => _pesanSukses = 'Jadwal tarif pajak berhasil dihapus.');
      }
      await _muat();
    } catch (e, st) {
      debugPrint('Gagal hapus tarif pajak: $e\n$st');
      if (mounted) {
        setState(() {
          _galat = e is GalatApi ? e.pesan : 'Gagal menghapus tarif pajak.';
        });
      }
    } finally {
      if (mounted) setState(() => _memproses = false);
    }
  }

  Future<void> _kembalikanBawaan() async {
    final konfirmasi = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Kembalikan ke Acuan Bawaan?'),
        content: const Text(
          'Akan menambahkan tarif acuan bawaan (PPN 12% × DPP 11/12 & PPh Final 0,5%) '
          'berlaku mulai hari ini. Transaksi lama tetap aman dan tidak berubah.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Kembalikan'),
          ),
        ],
      ),
    );
    if (konfirmasi != true) return;

    setState(() {
      _memproses = true;
      _galat = null;
      _pesanSukses = null;
    });
    try {
      final k = ref.read(klienApiProvider);
      await k.kirim(() => k.dio.post('/tarif-pajak/kembalikan-bawaan'));
      if (mounted) {
        setState(() =>
            _pesanSukses = 'Tarif pajak berhasil dikembalikan ke acuan bawaan.');
      }
      await _muat();
    } catch (e, st) {
      debugPrint('Gagal kembalikan tarif bawaan: $e\n$st');
      if (mounted) {
        setState(() {
          _galat = e is GalatApi
              ? e.pesan
              : 'Gagal mengembalikan tarif pajak bawaan.';
        });
      }
    } finally {
      if (mounted) setState(() => _memproses = false);
    }
  }

  Widget _kartuAktif({
    required String judul,
    required String nilaiUtama,
    required String detail,
    required String berlakuMulai,
    required String dasarHukum,
  }) {
    return Container(
      padding: const EdgeInsets.all(TokenJarak.j4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(TokenRadius.besar),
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
                  judul,
                  style: TokenTipografi.tabel.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              const StatusBadge(label: 'Aktif', varian: VarianStatus.success),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            nilaiUtama,
            style: TokenTipografi.subjudul.copyWith(
              color: AppColors.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(detail, style: TokenTipografi.keterangan),
          const SizedBox(height: 4),
          Text(
            'Dasar hukum: $dasarHukum · Berlaku sejak $berlakuMulai',
            style: TokenTipografi.keterangan.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ppn = _aktifPpn;
    final pph = _aktifPph;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Tarif & Riwayat Pajak')),
      body: _memuat
          ? const SkeletonLoader(jumlahBaris: 4)
          : _galat != null && _riwayat.isEmpty
              ? ErrorState(pesan: _galat!, onCobaLagi: _muat)
              : ListView(
                  padding: const EdgeInsets.all(TokenJarak.j4),
                  children: [
                    if (_pesanSukses != null) ...[
                      PesanPos(jenis: JenisPesan.berhasil, teks: _pesanSukses!),
                      const SizedBox(height: TokenJarak.j3),
                    ],
                    if (_galat != null) ...[
                      PesanPos(jenis: JenisPesan.bahaya, teks: _galat!),
                      const SizedBox(height: TokenJarak.j3),
                    ],
                    if (ppn != null) ...[
                      _kartuAktif(
                        judul: 'PPN Aktif Saat Ini',
                        nilaiUtama: formatRingkasanTarifPpn(
                          tarifPersen: (ppn['tarif_persen'] as num).toDouble(),
                          dppPembilang: (ppn['dpp_pembilang'] as num?)?.toInt() ?? 1,
                          dppPenyebut: (ppn['dpp_penyebut'] as num?)?.toInt() ?? 1,
                        ),
                        detail:
                            'Berlaku otomatis untuk transaksi penjualan & pembelian mulai tanggal berlaku.',
                        berlakuMulai: (ppn['berlaku_mulai'] ?? '-').toString(),
                        dasarHukum: (ppn['dasar_hukum'] ?? '-').toString(),
                      ),
                      const SizedBox(height: TokenJarak.j3),
                    ],
                    if (pph != null) ...[
                      _kartuAktif(
                        judul: 'PPh Final UMKM Aktif',
                        nilaiUtama: formatPersenRingkas(
                            (pph['tarif_persen'] as num).toDouble()),
                        detail:
                            'Batas bebas OP: ${formatRupiah((pph['batas_bebas_tahunan_op'] as num?)?.toInt() ?? 0)}/thn · '
                            'Batas UMKM: ${formatRupiah((pph['batas_omzet_umkm'] as num?)?.toInt() ?? batasOmzetUmkmAcuanBawaan)}/thn',
                        berlakuMulai: (pph['berlaku_mulai'] ?? '-').toString(),
                        dasarHukum: (pph['dasar_hukum'] ?? '-').toString(),
                      ),
                      const SizedBox(height: TokenJarak.j4),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: TombolPos(
                            label: 'Tambah Tarif Baru',
                            ikon: LucideIcons.plus,
                            memuat: _memproses,
                            onPressed: () => _bukaFormTarif(),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: TokenJarak.j2),
                    TombolPos(
                      label: 'Kembalikan ke Acuan Bawaan',
                      jenis: JenisTombol.sekunder,
                      ikon: LucideIcons.rotateCcw,
                      memuat: _memproses,
                      onPressed: _kembalikanBawaan,
                    ),
                    const SizedBox(height: TokenJarak.j5),
                    const SectionHeader(judul: 'Riwayat & Jadwal Tarif Pajak'),
                    const SizedBox(height: TokenJarak.j2),
                    if (_riwayat.isEmpty)
                      const EmptyState(
                        ikon: LucideIcons.percent,
                        judul: 'Belum ada riwayat tarif',
                        keterangan: 'Tambahkan tarif pajak baru atau kembalikan ke acuan bawaan.',
                      )
                    else
                      ..._riwayat.map((item) {
                        final isPpn = item['jenis'] == 'ppn';
                        final tgl = (item['berlaku_mulai'] ?? '').toString();
                        final bisaDiubah = item['bisa_diubah'] == true;
                        final aktifId = isPpn ? (_aktifPpn?['id']) : (_aktifPph?['id']);
                        final sedangAktif = aktifId != null && aktifId == item['id'];
                        final labelStatus = bisaDiubah
                            ? 'Akan Berlaku'
                            : (sedangAktif ? 'Berlaku' : 'Riwayat');
                        final varianStatus = bisaDiubah
                            ? VarianStatus.info
                            : (sedangAktif
                                ? VarianStatus.success
                                : VarianStatus.neutral);
                        final ringkasan = isPpn
                            ? formatRingkasanTarifPpn(
                                tarifPersen: (item['tarif_persen'] as num).toDouble(),
                                dppPembilang: (item['dpp_pembilang'] as num?)?.toInt() ?? 1,
                                dppPenyebut: (item['dpp_penyebut'] as num?)?.toInt() ?? 1,
                              )
                            : 'PPh Final ${formatPersenRingkas((item['tarif_persen'] as num).toDouble())} '
                                '(OP bebas ${formatRupiah((item['batas_bebas_tahunan_op'] as num?)?.toInt() ?? 0)})';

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
                                      '${isPpn ? 'PPN' : 'PPh Final'} · ${item['dasar_hukum']}',
                                      style: TokenTipografi.tabel
                                          .copyWith(fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                  StatusBadge(label: labelStatus, varian: varianStatus),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(ringkasan, style: TokenTipografi.keterangan),
                              const SizedBox(height: 2),
                              Text(
                                () {
                                  final cat = '${item['catatan'] ?? ''}'.trim();
                                  return 'Berlaku mulai: $tgl${cat.isNotEmpty ? ' · $cat' : ''}';
                                }(),
                                style: TokenTipografi.keterangan
                                    .copyWith(color: AppColors.textSecondary),
                              ),
                              if (bisaDiubah) ...[
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    TextButton.icon(
                                      onPressed: () => _bukaFormTarif(ubahData: item),
                                      icon: const Icon(LucideIcons.pencil, size: 15),
                                      label: const Text('Ubah'),
                                    ),
                                    TextButton.icon(
                                      onPressed: () => _hapusTarif(item),
                                      icon: const Icon(LucideIcons.trash2,
                                          size: 15, color: AppColors.danger),
                                      label: const Text('Hapus',
                                          style: TextStyle(color: AppColors.danger)),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        );
                      }),
                    if (_tanggalAcuan.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: TokenJarak.j2),
                        child: Text(
                          'Tanggal acuan sistem: $_tanggalAcuan. Tarif yang sudah berlaku tidak dapat diedit atau dihapus agar struk & laporan lama tetap konsisten.',
                          style: TokenTipografi.keterangan
                              .copyWith(color: AppColors.textSecondary),
                        ),
                      ),
                  ],
                ),
    );
  }
}

class _SheetFormTarifPajak extends ConsumerStatefulWidget {
  final Map<String, dynamic>? ubahData;
  const _SheetFormTarifPajak({this.ubahData});

  @override
  ConsumerState<_SheetFormTarifPajak> createState() =>
      _SheetFormTarifPajakState();
}

class _SheetFormTarifPajakState extends ConsumerState<_SheetFormTarifPajak> {
  String _jenis = 'ppn';
  final _tarifCtrl = TextEditingController(text: '12');
  final _pembilangCtrl = TextEditingController(text: '11');
  final _penyebutCtrl = TextEditingController(text: '12');
  final _batasOpCtrl = TextEditingController(text: '500000000');
  final _batasUmkmCtrl = TextEditingController(text: '4800000000');
  final _tglCtrl = TextEditingController();
  final _dasarHukumCtrl = TextEditingController();
  final _catatanCtrl = TextEditingController();
  bool _menyimpan = false;
  String? _galat;

  @override
  void initState() {
    super.initState();
    final u = widget.ubahData;
    if (u != null) {
      _jenis = (u['jenis'] ?? 'ppn').toString();
      _tarifCtrl.text = '${u['tarif_persen'] ?? (_jenis == 'ppn' ? 12 : 0.5)}';
      _pembilangCtrl.text = '${u['dpp_pembilang'] ?? 11}';
      _penyebutCtrl.text = '${u['dpp_penyebut'] ?? 12}';
      _batasOpCtrl.text = '${u['batas_bebas_tahunan_op'] ?? 500000000}';
      _batasUmkmCtrl.text = '${u['batas_omzet_umkm'] ?? 4800000000}';
      _tglCtrl.text = (u['berlaku_mulai'] ?? '').toString();
      _dasarHukumCtrl.text = (u['dasar_hukum'] ?? '').toString();
      _catatanCtrl.text = (u['catatan'] ?? '').toString();
    } else {
      final besok = DateTime.now().add(const Duration(days: 1));
      _tglCtrl.text =
          '${besok.year}-${besok.month.toString().padLeft(2, '0')}-${besok.day.toString().padLeft(2, '0')}';
    }
  }

  @override
  void dispose() {
    _tarifCtrl.dispose();
    _pembilangCtrl.dispose();
    _penyebutCtrl.dispose();
    _batasOpCtrl.dispose();
    _batasUmkmCtrl.dispose();
    _tglCtrl.dispose();
    _dasarHukumCtrl.dispose();
    _catatanCtrl.dispose();
    super.dispose();
  }

  double get _tarifVal =>
      double.tryParse(_tarifCtrl.text.trim().replaceAll(',', '.')) ?? 0;
  int get _pembVal => int.tryParse(_pembilangCtrl.text.trim()) ?? 1;
  int get _penyVal => int.tryParse(_penyebutCtrl.text.trim()) ?? 1;
  int get _batasOpVal =>
      int.tryParse(_batasOpCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
  int get _batasUmkmVal =>
      int.tryParse(_batasUmkmCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ??
      batasOmzetUmkmAcuanBawaan;

  String _teksPratinjau() {
    if (_jenis == 'ppn') {
      final r = hitungPpn(
        nominal: 100000,
        statusPkp: true,
        hargaTermasukPpn: false,
        tarifPpnPersen: _tarifVal,
        dppPembilang: _pembVal <= 0 ? 1 : _pembVal,
        dppPenyebut: _penyVal <= 0 ? 1 : _penyVal,
      );
      return 'Pratinjau: Harga jual Rp 100.000 → DPP ${formatRupiah(r.dppNilaiLain)}, '
          'PPN ${formatRupiah(r.ppn)}, Total ${formatRupiah(r.totalDibayar)}';
    } else {
      final r = hitungPphFinalBulanan(
        aktif: true,
        bentukUsaha: 'pt_perorangan',
        omzetBulanIni: 50000000,
        tarifPersen: _tarifVal,
        batasBebasTahunanOp: _batasOpVal,
        batasOmzetUmkm: _batasUmkmVal,
      );
      return 'Pratinjau: Omzet Rp 50.000.000/bulan → PPh Final ${formatRupiah(r.pphTerutang)} '
          '(tarif ${formatPersenRingkas(_tarifVal)})';
    }
  }

  Future<void> _pilihTanggal() async {
    final awal = DateTime.tryParse(_tglCtrl.text.trim()) ?? DateTime.now();
    final dipilih = await showDatePicker(
      context: context,
      initialDate: awal,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (dipilih != null && mounted) {
      setState(() {
        _tglCtrl.text =
            '${dipilih.year}-${dipilih.month.toString().padLeft(2, '0')}-${dipilih.day.toString().padLeft(2, '0')}';
      });
    }
  }

  Future<void> _simpan() async {
    final tarif = double.tryParse(_tarifCtrl.text.trim().replaceAll(',', '.'));
    if (tarif == null || tarif < 0 || (_jenis == 'ppn' && tarif > 25) || (_jenis == 'pph_final' && tarif > 5)) {
      setState(() => _galat = _jenis == 'ppn'
          ? 'Tarif PPN harus antara 0% sampai 25%.'
          : 'Tarif PPh Final harus antara 0% sampai 5%.');
      return;
    }
    if (_jenis == 'ppn' && (_penyVal <= 0 || _pembVal <= 0 || _pembVal > _penyVal)) {
      setState(() => _galat = 'Pembilang DPP harus > 0 dan tidak melebihi penyebut.');
      return;
    }
    if (_dasarHukumCtrl.text.trim().length < 2) {
      setState(() => _galat = 'Dasar hukum wajib diisi (mis. PMK baru atau PP baru).');
      return;
    }

    setState(() {
      _menyimpan = true;
      _galat = null;
    });
    try {
      final k = ref.read(klienApiProvider);
      final payload = <String, dynamic>{
        'jenis': _jenis,
        'tarif_persen': tarif,
        if (_jenis == 'ppn') 'dpp_pembilang': _pembVal,
        if (_jenis == 'ppn') 'dpp_penyebut': _penyVal,
        if (_jenis == 'pph_final') 'batas_bebas_tahunan_op': _batasOpVal,
        if (_jenis == 'pph_final') 'batas_omzet_umkm': _batasUmkmVal,
        'berlaku_mulai': _tglCtrl.text.trim(),
        'dasar_hukum': _dasarHukumCtrl.text.trim(),
        'catatan': _catatanCtrl.text.trim(),
      };
      if (widget.ubahData != null) {
        await k.kirim(
          () => k.dio.put('/tarif-pajak/${widget.ubahData!['id']}', data: payload),
        );
      } else {
        await k.kirim(() => k.dio.post('/tarif-pajak', data: payload));
      }
      if (mounted) {
        tampilkanBerhasil(context, 'Jadwal tarif pajak berhasil disimpan.');
        Navigator.pop(context, true);
      }
    } catch (e, st) {
      debugPrint('Gagal menyimpan tarif pajak: $e\n$st');
      if (mounted) {
        final msg = e is GalatApi ? e.pesan : 'Gagal menyimpan tarif pajak.';
        setState(() => _galat = msg);
        tampilkanGagal(context, msg);
      }
    } finally {
      if (mounted) setState(() => _menyimpan = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: TokenJarak.j4,
          right: TokenJarak.j4,
          top: TokenJarak.j4,
          bottom: MediaQuery.of(context).viewInsets.bottom + TokenJarak.j4,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.ubahData == null ? 'Tambah Tarif Pajak Baru' : 'Ubah Jadwal Tarif Pajak',
                style: TokenTipografi.subjudul,
              ),
              const SizedBox(height: TokenJarak.j3),
              if (_galat != null) ...[
                PesanPos(jenis: JenisPesan.bahaya, teks: _galat!),
                const SizedBox(height: TokenJarak.j3),
              ],
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'ppn', label: Text('PPN')),
                  ButtonSegment(value: 'pph_final', label: Text('PPh Final UMKM')),
                ],
                selected: {_jenis},
                onSelectionChanged: (s) {
                  setState(() {
                    _jenis = s.first;
                    if (widget.ubahData == null) {
                      _tarifCtrl.text = _jenis == 'ppn' ? '12' : '0.5';
                    }
                  });
                },
              ),
              const SizedBox(height: TokenJarak.j3),
              IsianTeksPos(
                controller: _tarifCtrl,
                label: _jenis == 'ppn' ? 'Tarif PPN Formal (%)' : 'Tarif PPh Final (%)',
                placeholder: _jenis == 'ppn' ? 'Contoh: 12' : 'Contoh: 0.5',
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setState(() {}),
              ),
              if (_jenis == 'ppn') ...[
                const SizedBox(height: TokenJarak.j3),
                Row(
                  children: [
                    Expanded(
                      child: IsianTeksPos(
                        controller: _pembilangCtrl,
                        label: 'Pembilang DPP',
                        placeholder: '11',
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: TokenJarak.j3),
                    Expanded(
                      child: IsianTeksPos(
                        controller: _penyebutCtrl,
                        label: 'Penyebut DPP',
                        placeholder: '12',
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: TokenJarak.j2),
                Wrap(
                  spacing: 8,
                  children: [
                    ActionChip(
                      label: const Text('DPP 11/12 (Nilai Lain)'),
                      onPressed: () => setState(() {
                        _pembilangCtrl.text = '11';
                        _penyebutCtrl.text = '12';
                      }),
                    ),
                    ActionChip(
                      label: const Text('DPP 1/1 (Penuh)'),
                      onPressed: () => setState(() {
                        _pembilangCtrl.text = '1';
                        _penyebutCtrl.text = '1';
                      }),
                    ),
                  ],
                ),
              ] else ...[
                const SizedBox(height: TokenJarak.j3),
                IsianTeksPos(
                  controller: _batasOpCtrl,
                  label: 'Batas Bebas Pajak OP per Tahun (Rp)',
                  placeholder: '500000000',
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: TokenJarak.j3),
                IsianTeksPos(
                  controller: _batasUmkmCtrl,
                  label: 'Batas Omzet UMKM per Tahun (Rp)',
                  placeholder: '4800000000',
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                ),
              ],
              const SizedBox(height: TokenJarak.j3),
              Row(
                children: [
                  Expanded(
                    child: IsianTeksPos(
                      controller: _tglCtrl,
                      label: 'Berlaku Mulai (YYYY-MM-DD)',
                      placeholder: '2027-01-01',
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Pilih Tanggal',
                    onPressed: _pilihTanggal,
                    icon: const Icon(LucideIcons.calendar),
                  ),
                ],
              ),
              const SizedBox(height: TokenJarak.j3),
              IsianTeksPos(
                controller: _dasarHukumCtrl,
                label: 'Dasar Hukum',
                placeholder: _jenis == 'ppn' ? 'Contoh: PMK 131/2024' : 'Contoh: PP 20/2026',
              ),
              const SizedBox(height: TokenJarak.j3),
              IsianTeksPos(
                controller: _catatanCtrl,
                label: 'Catatan (Opsional)',
                placeholder: 'Penyesuaian aturan terbaru',
              ),
              const SizedBox(height: TokenJarak.j3),
              PesanPos(
                jenis: JenisPesan.informasi,
                teks: _teksPratinjau(),
              ),
              const SizedBox(height: TokenJarak.j4),
              TombolPos(
                label: 'Simpan Tarif Pajak',
                memuat: _menyimpan,
                onPressed: _simpan,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
