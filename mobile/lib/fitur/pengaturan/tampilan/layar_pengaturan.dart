import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/komponen.dart';
import '../../../app/komponen_v2.dart';
import '../../../app/token.dart';
import '../../../inti/galat.dart';
import '../../../inti/klien_api.dart';

class LayarPengaturan extends ConsumerStatefulWidget {
  const LayarPengaturan({super.key});

  @override
  ConsumerState<LayarPengaturan> createState() => _LayarPengaturanState();
}

class _LayarPengaturanState extends ConsumerState<LayarPengaturan> {
  final _namaCtrl = TextEditingController();
  final _batasCtrl = TextEditingController();
  final _tglLapCtrl = TextEditingController();
  final _kepalaCtrl = TextEditingController();
  final _kakiCtrl = TextEditingController();
  final _bankNamaCtrl = TextEditingController();
  final _bankNomorCtrl = TextEditingController();
  final _bankAtasNamaCtrl = TextEditingController();

  String? _qrisLampiranId;
  Uint8List? _qrisBytes;
  bool _mengunggahQris = false;
  bool _menyimpan = false;
  String? _pesan;
  bool _pesanGalat = false;
  bool _memuat = true;

  @override
  void initState() {
    super.initState();
    Future.microtask(_muat);
  }

  @override
  void dispose() {
    _namaCtrl.dispose();
    _batasCtrl.dispose();
    _tglLapCtrl.dispose();
    _kepalaCtrl.dispose();
    _kakiCtrl.dispose();
    _bankNamaCtrl.dispose();
    _bankNomorCtrl.dispose();
    _bankAtasNamaCtrl.dispose();
    super.dispose();
  }

  Future<void> _muat() async {
    try {
      final k = ref.read(klienApiProvider);
      final res = await k.kirim(() => k.dio.get('/pengaturan'));
      final d = res.data['data'] as Map<String, dynamic>;
      final apotek = d['apotek'] as Map<String, dynamic>;
      _namaCtrl.text = (apotek['nama'] ?? '') as String;
      _batasCtrl.text = '${d['batas_near_expired_hari']}';
      _tglLapCtrl.text = '${d['laporan_bulanan_tanggal']}';
      _kepalaCtrl.text = (d['kepala_struk'] ?? '') as String;
      _kakiCtrl.text = (d['kaki_struk'] ?? '') as String;
      _bankNamaCtrl.text = (d['bank_nama'] ?? '') as String;
      _bankNomorCtrl.text = (d['bank_nomor_rekening'] ?? '') as String;
      _bankAtasNamaCtrl.text = (d['bank_atas_nama'] ?? '') as String;
      final qrisId = d['qris_lampiran_id'] as String?;
      _qrisLampiranId = qrisId;

      if (qrisId != null && qrisId.isNotEmpty) {
        try {
          final img = await k.dio.get<List<int>>(
            '/lampiran/$qrisId',
            options: Options(responseType: ResponseType.bytes),
          );
          if (mounted && img.data != null) {
            setState(() => _qrisBytes = Uint8List.fromList(img.data!));
          }
        } catch (_) {}
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  Future<void> _unggahQris() async {
    final file = await ImagePicker()
        .pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (file == null) return;
    setState(() {
      _mengunggahQris = true;
      _pesan = null;
    });
    try {
      final bytes = await file.readAsBytes();
      final k = ref.read(klienApiProvider);
      final form = FormData.fromMap({
        'jenis': 'qris',
        'berkas': MultipartFile.fromBytes(
          bytes,
          filename: file.name.isNotEmpty ? file.name : 'qris.png',
        ),
      });
      final up = await k.kirim(() => k.dio.post('/lampiran', data: form));
      final idBaru = (up.data['data'] as Map<String, dynamic>)['id'] as String;
      await k.kirim(() => k.dio.put('/pengaturan', data: {
            'qris_lampiran_id': idBaru,
          }));
      if (mounted) {
        setState(() {
          _qrisLampiranId = idBaru;
          _qrisBytes = bytes;
          _pesanGalat = false;
          _pesan = 'Gambar QRIS apotek berhasil diunggah dan aktif di Kasir.';
        });
      }
    } on GalatApi catch (g) {
      if (mounted) {
        setState(() {
          _pesanGalat = true;
          _pesan = g.pesan;
        });
      }
    } finally {
      if (mounted) setState(() => _mengunggahQris = false);
    }
  }

  Future<void> _simpan() async {
    setState(() {
      _menyimpan = true;
      _pesan = null;
    });
    try {
      final k = ref.read(klienApiProvider);
      await k.kirim(() => k.dio.put('/pengaturan', data: {
            'nama': _namaCtrl.text.trim(),
            'batas_near_expired_hari':
                int.tryParse(_batasCtrl.text.trim()) ?? 90,
            'laporan_bulanan_tanggal':
                int.tryParse(_tglLapCtrl.text.trim()) ?? 3,
            'kepala_struk': _kepalaCtrl.text.trim(),
            'kaki_struk': _kakiCtrl.text.trim(),
            'bank_nama': _bankNamaCtrl.text.trim(),
            'bank_nomor_rekening': _bankNomorCtrl.text.trim(),
            'bank_atas_nama': _bankAtasNamaCtrl.text.trim(),
          }));
      if (mounted) {
        setState(() {
          _pesanGalat = false;
          _pesan = 'Pengaturan apotek & rekening pembayaran berhasil disimpan.';
        });
      }
    } on GalatApi catch (g) {
      if (mounted) {
        setState(() {
          _pesanGalat = true;
          _pesan = g.pesan;
        });
      }
    } finally {
      if (mounted) setState(() => _menyimpan = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan Apotek')),
      body: _memuat
          ? const SkeletonLoader(jumlahBaris: 5)
          : PageContainer(
              maxWidth: 720,
              child: ListView(
                children: [
                  if (_pesan != null) ...[
                    PesanPos(
                      jenis: _pesanGalat
                          ? JenisPesan.bahaya
                          : JenisPesan.berhasil,
                      teks: _pesan!,
                    ),
                    const SizedBox(height: TokenJarak.j3),
                  ],
                  Container(
                    padding: const EdgeInsets.all(TokenJarak.j4),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(TokenRadius.besar),
                      border: Border.all(color: AppColors.border),
                      boxShadow: AppShadows.card,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SectionHeader(
                            judul: 'Profil & Operasional Apotek'),
                        const SizedBox(height: TokenJarak.j3),
                        IsianTeksPos(
                            controller: _namaCtrl, label: 'Nama Apotek'),
                        const SizedBox(height: TokenJarak.j3),
                        IsianTeksPos(
                          controller: _batasCtrl,
                          label: 'Batas Near-Expired (hari, 1-365)',
                          keyboardType: TextInputType.number,
                        ),
                        const SizedBox(height: TokenJarak.j3),
                        IsianTeksPos(
                          controller: _tglLapCtrl,
                          label: 'Tanggal Laporan Bulanan (1-28)',
                          keyboardType: TextInputType.number,
                        ),
                        const SizedBox(height: TokenJarak.j3),
                        IsianTeksPos(
                            controller: _kepalaCtrl, label: 'Kepala Struk'),
                        const SizedBox(height: TokenJarak.j3),
                        IsianTeksPos(
                            controller: _kakiCtrl, label: 'Kaki Struk'),
                      ],
                    ),
                  ),
                  const SizedBox(height: TokenJarak.j4),
                  Container(
                    padding: const EdgeInsets.all(TokenJarak.j4),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(TokenRadius.besar),
                      border: Border.all(color: AppColors.border),
                      boxShadow: AppShadows.card,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SectionHeader(
                            judul: 'Pembayaran Non-Tunai (QRIS & Transfer)'),
                        const SizedBox(height: 6),
                        Text(
                          'Gambar QRIS statis dan nomor rekening ini ditampilkan ke pelanggan pada layar pembayaran Kasir.',
                          style: TokenTipografi.keterangan,
                        ),
                        const SizedBox(height: TokenJarak.j3),
                        if (_qrisBytes != null) ...[
                          Center(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.memory(
                                _qrisBytes!,
                                height: 180,
                                fit: BoxFit.contain,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                        OutlinedButton.icon(
                          onPressed: _mengunggahQris ? null : _unggahQris,
                          icon: Icon(
                            _qrisLampiranId != null
                                ? LucideIcons.checkCircle2
                                : LucideIcons.qrCode,
                            size: 18,
                          ),
                          label: Text(
                            _mengunggahQris
                                ? 'Mengunggah QRIS...'
                                : _qrisLampiranId != null
                                    ? 'Ganti Gambar QRIS Statis Apotek'
                                    : 'Unggah Gambar QRIS Statis Apotek',
                          ),
                        ),
                        const SizedBox(height: TokenJarak.j4),
                        IsianTeksPos(
                          controller: _bankNamaCtrl,
                          label: 'Nama Bank Rekening Apotek',
                          placeholder: 'Contoh: Bank Riau Kepri Syariah / BRI',
                        ),
                        const SizedBox(height: TokenJarak.j3),
                        IsianTeksPos(
                          controller: _bankNomorCtrl,
                          label: 'Nomor Rekening Transfer',
                          placeholder: 'Contoh: 104-20-08912',
                        ),
                        const SizedBox(height: TokenJarak.j3),
                        IsianTeksPos(
                          controller: _bankAtasNamaCtrl,
                          label: 'Atas Nama Rekening',
                          placeholder: 'Contoh: Apotek Binaan KADIN Bengkalis',
                        ),
                        const SizedBox(height: TokenJarak.j5),
                        TombolPos(
                          label: 'Simpan Semua Pengaturan',
                          memuat: _menyimpan,
                          onPressed: _simpan,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
