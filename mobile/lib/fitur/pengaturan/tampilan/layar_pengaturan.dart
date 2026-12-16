import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/komponen.dart';
import '../../../app/komponen_v2.dart';
import '../../../app/token.dart';
import '../../../data/logika/pajak_logika.dart';
import '../../../inti/aturan_isian.dart';
import '../../../inti/format.dart';
import '../../../inti/galat.dart';
import '../../../inti/klien_api.dart';
import 'kartu_mode_lokal.dart';
import 'layar_tarif_pajak.dart';

class LayarPengaturan extends ConsumerStatefulWidget {
  const LayarPengaturan({super.key});

  @override
  ConsumerState<LayarPengaturan> createState() => _LayarPengaturanState();
}

class _LayarPengaturanState extends ConsumerState<LayarPengaturan> {
  final _formKey = GlobalKey<FormState>();
  final _scrollCtrl = ScrollController();
  final _namaCtrl = TextEditingController();
  final _batasCtrl = TextEditingController();
  final _tglLapCtrl = TextEditingController();
  final _kepalaCtrl = TextEditingController();
  final _kakiCtrl = TextEditingController();
  String _bankTerpilih = 'Bank Riau Kepri';
  final _bankLainCtrl = TextEditingController();
  final _bankNomorCtrl = TextEditingController();
  final _bankAtasNamaCtrl = TextEditingController();

  // Pengaturan Pajak & APJ (tarif aktif dibaca dinamis dari tabel tarif_pajak)
  bool _statusPkp = false;
  final _npwpCtrl = TextEditingController();
  final _namaPkpCtrl = TextEditingController();
  bool _hargaTermasukPpn = true;
  bool _pphFinalAktif = true;
  String _bentukUsaha = 'pt_perorangan';
  double _tarifPpnAktif = tarifPpnAcuanBawaan;
  int _dppPembilangAktif = dppPembilangAcuanBawaan;
  int _dppPenyebutAktif = dppPenyebutAcuanBawaan;
  String _dasarHukumPpnAktif = dasarHukumPpnAcuanBawaan;
  String _tglBerlakuPpnAktif = '';
  double _tarifPphAktif = tarifPphAcuanBawaan;
  int _batasOpAktif = batasBebasOpAcuanBawaan;
  String _dasarHukumPphAktif = dasarHukumPphAcuanBawaan;
  final _namaApjCtrl = TextEditingController();
  final _nomorSipaCtrl = TextEditingController();
  bool _wajibPindaiBatch = false;

  String? _qrisLampiranId;
  Uint8List? _qrisBytes;
  bool _mengunggahQris = false;
  bool _menyimpan = false;
  String? _pesan;
  bool _pesanGalat = false;
  String? _galatMuat;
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
    _bankLainCtrl.dispose();
    _bankNomorCtrl.dispose();
    _bankAtasNamaCtrl.dispose();
    _npwpCtrl.dispose();
    _namaPkpCtrl.dispose();
    _namaApjCtrl.dispose();
    _nomorSipaCtrl.dispose();
    super.dispose();
  }

  Future<void> _muat() async {
    setState(() {
      _memuat = true;
      _galatMuat = null;
    });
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
      final bankSrv = ((d['bank_nama'] ?? '') as String).trim();
      if (bankSrv.isEmpty) {
        _bankTerpilih = 'Bank Riau Kepri';
      } else if (daftarBankIndonesia.contains(bankSrv)) {
        _bankTerpilih = bankSrv;
      } else {
        _bankTerpilih = 'Lainnya';
        _bankLainCtrl.text = bankSrv;
      }
      _bankNomorCtrl.text =
          ((d['bank_nomor_rekening'] ?? '') as String).replaceAll(RegExp(r'[^0-9]'), '');
      _bankAtasNamaCtrl.text = (d['bank_atas_nama'] ?? '') as String;
      _statusPkp = d['status_pkp'] == true;
      _npwpCtrl.text = (d['npwp'] ?? '') as String;
      _namaPkpCtrl.text = (d['nama_pkp'] ?? '') as String;
      _hargaTermasukPpn = d['harga_termasuk_ppn'] != false;
      _tarifPpnAktif = (d['tarif_ppn_persen'] as num?)?.toDouble() ?? tarifPpnAcuanBawaan;
      _dppPembilangAktif = (d['dpp_pembilang'] as num?)?.toInt() ?? dppPembilangAcuanBawaan;
      _dppPenyebutAktif = (d['dpp_penyebut'] as num?)?.toInt() ?? dppPenyebutAcuanBawaan;
      _dasarHukumPpnAktif = (d['dasar_hukum_ppn'] ?? dasarHukumPpnAcuanBawaan).toString();
      _tglBerlakuPpnAktif = (d['tanggal_berlaku_ppn'] ?? '').toString();
      _pphFinalAktif = d['pph_final_aktif'] != false;
      _tarifPphAktif = (d['tarif_pph_persen'] as num?)?.toDouble() ?? tarifPphAcuanBawaan;
      _batasOpAktif = (d['batas_bebas_tahunan_op'] as num?)?.toInt() ?? batasBebasOpAcuanBawaan;
      _dasarHukumPphAktif = (d['dasar_hukum_pph'] ?? dasarHukumPphAcuanBawaan).toString();
      final bu = (d['bentuk_usaha'] ?? 'pt_perorangan').toString();
      _bentukUsaha =
          (bu == 'orang_pribadi' || bu == 'pt_perorangan') ? bu : 'pt_perorangan';
      _namaApjCtrl.text = (d['nama_apj'] ?? '') as String;
      _nomorSipaCtrl.text = (d['nomor_sipa'] ?? '') as String;
      _wajibPindaiBatch = d['wajib_pindai_batch'] == true;
      final qrisId = d['qris_lampiran_id'] as String?;
      _qrisLampiranId = (qrisId != null && qrisId.isNotEmpty) ? qrisId : null;
      _qrisBytes = null;

      if (_qrisLampiranId != null) {
        try {
          final img = await k.dio.get<List<int>>(
            '/lampiran/$_qrisLampiranId',
            options: Options(responseType: ResponseType.bytes),
          );
          if (mounted && img.data != null && img.data!.isNotEmpty) {
            setState(() => _qrisBytes = Uint8List.fromList(img.data!));
          }
        } catch (e, st) {
          debugPrint('[Pengaturan] Gagal memuat pratinjau gambar QRIS: $e\n$st');
        }
      }
    } on GalatApi catch (g) {
      debugPrint('[Pengaturan] GalatApi muat pengaturan: ${g.kode} - ${g.pesan}');
      if (mounted) setState(() => _galatMuat = g.pesan);
    } catch (e, st) {
      debugPrint('[Pengaturan] Gagal memuat pengaturan: $e\n$st');
      if (mounted) {
        setState(() => _galatMuat = 'Gagal memuat pengaturan apotek. Periksa koneksi lalu coba lagi.');
      }
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  Future<void> _pilihSumberDanUnggahQris() async {
    final sumber = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text(
                'Pilih Sumber Gambar QRIS',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text('Gunakan gambar QRIS yang tajam agar mudah dipindai pelanggan'),
            ),
            ListTile(
              leading: const Icon(LucideIcons.image),
              title: const Text('Pilih dari Galeri'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(LucideIcons.camera),
              title: const Text('Ambil Foto dengan Kamera'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (sumber == null || !mounted) return;
    await _unggahQrisDariSumber(sumber);
  }

  Future<void> _unggahQrisDariSumber(ImageSource sumber) async {
    try {
      final file = await ImagePicker().pickImage(
        source: sumber,
        maxWidth: 1000,
        imageQuality: 92,
      );
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      final nama = file.name.isNotEmpty ? file.name : 'qris.png';
      await unggahQrisBytes(bytes, nama);
    } on PlatformException catch (e, st) {
      debugPrint('[Pengaturan] Izin kamera/galeri ditolak: $e\n$st');
      if (mounted) {
        setState(() {
          _pesanGalat = true;
          _pesan =
              'Izin akses ${sumber == ImageSource.camera ? 'kamera' : 'galeri'} ditolak. Aktifkan izin di Pengaturan HP lalu coba lagi.';
        });
      }
    } catch (e, st) {
      debugPrint('[Pengaturan] Gagal memilih gambar QRIS: $e\n$st');
      if (mounted) {
        setState(() {
          _pesanGalat = true;
          _pesan = 'Gagal membuka pemilih gambar: $e';
        });
      }
    }
  }

  /// Unggah byte gambar QRIS (dipakai dari pemilih gambar maupun uji otomatis).
  Future<void> unggahQrisBytes(Uint8List bytes, String namaBerkas) async {
    if (bytes.isEmpty) {
      setState(() {
        _pesanGalat = true;
        _pesan = 'Berkas gambar kosong atau tidak dapat dibaca.';
      });
      return;
    }
    if (bytes.length > 5 * 1024 * 1024) {
      setState(() {
        _pesanGalat = true;
        _pesan = 'Ukuran gambar terlalu besar (maksimal 5 MB). Pilih gambar yang lebih kecil.';
      });
      return;
    }

    setState(() {
      _mengunggahQris = true;
      _pesan = null;
    });
    try {
      final k = ref.read(klienApiProvider);
      final form = FormData.fromMap({
        'jenis': 'qris',
        'berkas': MultipartFile.fromBytes(
          bytes,
          filename: namaBerkas.isNotEmpty ? namaBerkas : 'qris.png',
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
          _pesan = 'Gambar QRIS apotek berhasil diunggah dan aktif di layar pembayaran Kasir.';
        });
        tampilkanBerhasil(
          context,
          'Gambar QRIS berhasil diunggah dan aktif di layar Kasir.',
        );
      }
    } on GalatApi catch (g, st) {
      debugPrint('[Pengaturan] GalatApi unggah QRIS: ${g.kode} - ${g.pesan}\n$st');
      if (mounted) {
        setState(() {
          _pesanGalat = true;
          _pesan = g.pesan;
        });
        tampilkanGagal(context, g.pesan);
      }
    } catch (e, st) {
      debugPrint('[Pengaturan] Galat tak terduga saat unggah QRIS: $e\n$st');
      if (mounted) {
        setState(() {
          _pesanGalat = true;
          _pesan = 'Gagal mengunggah gambar QRIS: $e';
        });
      }
    } finally {
      if (mounted) setState(() => _mengunggahQris = false);
    }
  }

  Future<void> _hapusQris() async {
    final yakin = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Gambar QRIS?'),
        content: const Text(
          'Gambar QRIS tidak akan ditampilkan lagi pada layar pembayaran Kasir sampai Anda mengunggah yang baru.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus QRIS'),
          ),
        ],
      ),
    );
    if (yakin != true || !mounted) return;

    setState(() {
      _mengunggahQris = true;
      _pesan = null;
    });
    try {
      final k = ref.read(klienApiProvider);
      await k.kirim(() => k.dio.put('/pengaturan', data: {
            'qris_lampiran_id': null,
          }));
      if (mounted) {
        setState(() {
          _qrisLampiranId = null;
          _qrisBytes = null;
          _pesanGalat = false;
          _pesan = 'Gambar QRIS berhasil dihapus.';
        });
      }
    } on GalatApi catch (g) {
      if (mounted) {
        setState(() {
          _pesanGalat = true;
          _pesan = g.pesan;
        });
      }
    } catch (e, st) {
      debugPrint('[Pengaturan] Gagal menghapus QRIS: $e\n$st');
      if (mounted) {
        setState(() {
          _pesanGalat = true;
          _pesan = 'Gagal menghapus gambar QRIS: $e';
        });
      }
    } finally {
      if (mounted) setState(() => _mengunggahQris = false);
    }
  }

  Future<void> _simpan() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      setState(() {
        _pesanGalat = true;
        _pesan = 'Ada isian yang belum benar. Periksa kolom bertanda merah.';
      });
      tampilkanGagal(
        context,
        'Ada isian yang belum benar. Periksa kolom bertanda merah.',
      );
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          0,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOut,
        );
      }
      return;
    }
    setState(() {
      _menyimpan = true;
      _pesan = null;
    });
    final namaBankFinal = _bankTerpilih == 'Lainnya'
        ? rapikanTeks(_bankLainCtrl.text)
        : _bankTerpilih;
    try {
      final k = ref.read(klienApiProvider);
      await k.kirim(() => k.dio.put('/pengaturan', data: {
            'nama': rapikanTeks(_namaCtrl.text),
            'batas_near_expired_hari':
                int.tryParse(_batasCtrl.text.trim()) ?? 90,
            'laporan_bulanan_tanggal':
                int.tryParse(_tglLapCtrl.text.trim()) ?? 3,
            'kepala_struk': _kepalaCtrl.text.trim(),
            'kaki_struk': _kakiCtrl.text.trim(),
            'bank_nama': namaBankFinal,
            'bank_nomor_rekening':
                _bankNomorCtrl.text.replaceAll(RegExp(r'[^0-9]'), ''),
            'bank_atas_nama': kapitalTiapKata(_bankAtasNamaCtrl.text),
            'status_pkp': _statusPkp,
            'npwp': _npwpCtrl.text.trim(),
            'nama_pkp': rapikanTeks(_namaPkpCtrl.text),
            'harga_termasuk_ppn': _hargaTermasukPpn,
            'pph_final_aktif': _pphFinalAktif,
            'bentuk_usaha': _bentukUsaha,
            'nama_apj': rapikanTeks(_namaApjCtrl.text),
            'nomor_sipa': _nomorSipaCtrl.text.trim(),
            'wajib_pindai_batch': _wajibPindaiBatch,
          }));
      if (mounted) {
        setState(() {
          _pesanGalat = false;
          _pesan = 'Pengaturan berhasil disimpan.';
        });
        tampilkanBerhasil(context, 'Pengaturan berhasil disimpan.');
      }
    } on GalatApi catch (g) {
      if (mounted) {
        setState(() {
          _pesanGalat = true;
          _pesan = g.pesan;
        });
        tampilkanGagal(context, g.pesan);
      }
    } catch (e) {
      if (mounted) {
        final msg = 'Gagal menyimpan pengaturan: $e';
        setState(() {
          _pesanGalat = true;
          _pesan = msg;
        });
        tampilkanGagal(context, msg);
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
          : _galatMuat != null
              ? ErrorState(pesan: _galatMuat!, onCobaLagi: _muat)
              : PageContainer(
              maxWidth: 720,
              child: Form(
                key: _formKey,
                child: ListView(
                  controller: _scrollCtrl,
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
                      child: Material(
                        type: MaterialType.transparency,
                        child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SectionHeader(
                              judul: 'Profil & Operasional Apotek'),
                          const SizedBox(height: TokenJarak.j3),
                          IsianTeksPos(
                            controller: _namaCtrl,
                            label: 'Nama Apotek',
                            maxLength: 120,
                            textCapitalization: TextCapitalization.words,
                            validator: (v) => ValidasiIsian.panjang(
                              v,
                              3,
                              120,
                              namaKolom: 'Nama apotek',
                            ),
                          ),
                          const SizedBox(height: TokenJarak.j3),
                          IsianTeksPos(
                            controller: _batasCtrl,
                            label: 'Batas Near-Expired (1–365 hari)',
                            maxLength: 3,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FormatIsian.hanyaAngka,
                              FormatIsian.batasAngkaMaks(365),
                            ],
                            validator: (v) => ValidasiIsian.rentangAngka(
                              v,
                              1,
                              365,
                              namaKolom: 'Batas near-expired',
                              satuan: 'hari',
                            ),
                          ),
                          const SizedBox(height: TokenJarak.j3),
                          IsianTeksPos(
                            controller: _tglLapCtrl,
                            label: 'Tanggal Laporan Bulanan (1–28)',
                            maxLength: 2,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FormatIsian.hanyaAngka,
                              FormatIsian.batasAngkaMaks(28),
                            ],
                            validator: (v) => ValidasiIsian.rentangAngka(
                              v,
                              1,
                              28,
                              namaKolom: 'Tanggal laporan',
                            ),
                          ),
                          const SizedBox(height: TokenJarak.j3),
                          IsianTeksPos(
                            controller: _kepalaCtrl,
                            label: 'Kepala Struk (maks 3 baris × 32 karakter)',
                            maksBaris: 3,
                            maxLength: 98,
                            tampilkanPenghitung: true,
                            inputFormatters: [FormatIsian.batasStruk58mm()],
                            validator: (v) => ValidasiIsian.struk58mm(
                              v,
                              namaKolom: 'Kepala struk',
                            ),
                          ),
                          const SizedBox(height: TokenJarak.j3),
                          IsianTeksPos(
                            controller: _kakiCtrl,
                            label: 'Kaki Struk (maks 3 baris × 32 karakter)',
                            maksBaris: 3,
                            maxLength: 98,
                            tampilkanPenghitung: true,
                            inputFormatters: [FormatIsian.batasStruk58mm()],
                            validator: (v) => ValidasiIsian.struk58mm(
                              v,
                              namaKolom: 'Kaki struk',
                            ),
                          ),
                        ],
                      ),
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
                      child: Material(
                        type: MaterialType.transparency,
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
                              child: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: Image.memory(
                                    _qrisBytes!,
                                    height: 220,
                                    fit: BoxFit.contain,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            const PesanPos(
                              jenis: JenisPesan.berhasil,
                              teks: 'QRIS aktif di layar pembayaran Kasir.',
                            ),
                            const SizedBox(height: 10),
                          ],
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: _mengunggahQris
                                      ? null
                                      : _pilihSumberDanUnggahQris,
                                  icon: Icon(
                                    _qrisLampiranId != null
                                        ? LucideIcons.refreshCw
                                        : LucideIcons.qrCode,
                                    size: 18,
                                  ),
                                  label: Text(
                                    _mengunggahQris
                                        ? 'Memproses QRIS...'
                                        : _qrisLampiranId != null
                                            ? 'Ganti QRIS'
                                            : 'Unggah Gambar QRIS',
                                  ),
                                ),
                              ),
                              if (_qrisLampiranId != null) ...[
                                const SizedBox(width: 8),
                                OutlinedButton.icon(
                                  onPressed: _mengunggahQris ? null : _hapusQris,
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.danger,
                                  ),
                                  icon: const Icon(LucideIcons.trash2, size: 16),
                                  label: const Text('Hapus QRIS'),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: TokenJarak.j4),
                          DropdownButtonFormField<String>(
                            initialValue: _bankTerpilih,
                            decoration: const InputDecoration(
                              labelText: 'Nama Bank Rekening Apotek',
                            ),
                            items: daftarBankIndonesia
                                .map((b) =>
                                    DropdownMenuItem(value: b, child: Text(b)))
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setState(() => _bankTerpilih = v);
                            },
                          ),
                          if (_bankTerpilih == 'Lainnya') ...[
                            const SizedBox(height: TokenJarak.j2),
                            IsianTeksPos(
                              controller: _bankLainCtrl,
                              label: 'Nama Bank Lainnya',
                              maxLength: 80,
                              validator: (v) => ValidasiIsian.panjang(
                                v,
                                3,
                                80,
                                namaKolom: 'Nama bank',
                              ),
                            ),
                          ],
                          const SizedBox(height: TokenJarak.j3),
                          IsianTeksPos(
                            controller: _bankNomorCtrl,
                            label: 'Nomor Rekening Transfer (8–16 digit)',
                            placeholder: 'Contoh: 1042008912',
                            maxLength: 16,
                            keyboardType: TextInputType.number,
                            inputFormatters: [FormatIsian.hanyaAngka],
                            validator: (v) =>
                                ValidasiIsian.nomorRekening(v, opsional: true),
                          ),
                          const SizedBox(height: TokenJarak.j3),
                          IsianNamaOrang(
                            controller: _bankAtasNamaCtrl,
                            label: 'Atas Nama Rekening',
                            placeholder: 'Contoh: Apotek Sehat Sentosa',
                            opsional: true,
                          ),
                        ],
                      ),
                      ),
                    ),
                    const SizedBox(height: TokenJarak.j4),
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(TokenRadius.besar),
                        border: Border.all(color: AppColors.border),
                        boxShadow: AppShadows.card,
                      ),
                      child: Material(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(TokenRadius.besar),
                        child: Padding(
                          padding: const EdgeInsets.all(TokenJarak.j4),
                          child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SectionHeader(
                              judul: 'Pajak & Apoteker Penanggung Jawab'),
                          const SizedBox(height: 6),
                          Text(
                            'Tarif aktif: PPN ${formatRingkasanTarifPpn(tarifPersen: _tarifPpnAktif, dppPembilang: _dppPembilangAktif, dppPenyebut: _dppPenyebutAktif, dasarHukum: _dasarHukumPpnAktif)} & PPh Final UMKM ${formatPersenRingkas(_tarifPphAktif)} ($_dasarHukumPphAktif).',
                            style: TokenTipografi.keterangan,
                          ),
                          const SizedBox(height: TokenJarak.j2),
                          OutlinedButton.icon(
                            onPressed: () async {
                              await Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const LayarTarifPajak(),
                                ),
                              );
                              await _muat();
                            },
                            icon: const Icon(LucideIcons.percent, size: 16),
                            label: const Text('Atur Tarif & Riwayat Pajak'),
                          ),
                          const SizedBox(height: TokenJarak.j3),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Status PKP (Pengusaha Kena Pajak)'),
                            subtitle: const Text(
                              'Aktifkan jika apotek memungut PPN dan menerbitkan struk ber-NPWP',
                            ),
                            value: _statusPkp,
                            onChanged: (v) => setState(() => _statusPkp = v),
                          ),
                          if (_statusPkp) ...[
                            const SizedBox(height: TokenJarak.j2),
                            IsianTeksPos(
                              controller: _npwpCtrl,
                              label: 'NPWP Apotek (16 digit)',
                              placeholder: 'Contoh: 9999000012340000',
                              maxLength: 25,
                              onChanged: (_) => setState(() {}),
                              validator: (v) {
                                final teks = (v ?? '').trim();
                                if (teks.isEmpty) {
                                  return _statusPkp
                                      ? 'NPWP wajib diisi untuk apotek PKP.'
                                      : null;
                                }
                                final digit =
                                    teks.replaceAll(RegExp(r'[^0-9]'), '');
                                if (digit.length != 16 && digit.length != 15) {
                                  return 'NPWP harus 16 digit (atau 15 digit format lama).';
                                }
                                return null;
                              },
                            ),
                            if (_npwpCtrl.text
                                    .replaceAll(RegExp(r'[^0-9]'), '')
                                    .length ==
                                15) ...[
                              const SizedBox(height: TokenJarak.j2),
                              const PesanPos(
                                jenis: JenisPesan.peringatan,
                                teks:
                                    'NPWP terdeteksi 15 digit (format lama). Tetap dapat disimpan, namun disarankan menggunakan format 16 digit.',
                              ),
                            ],
                            const SizedBox(height: TokenJarak.j3),
                            IsianTeksPos(
                              controller: _namaPkpCtrl,
                              label: 'Nama Wajib Pajak / PKP',
                              placeholder: 'Contoh: PT Apotek Sehat Sentosa',
                              maxLength: 120,
                            ),
                            const SizedBox(height: TokenJarak.j2),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Harga Jual Sudah Termasuk PPN'),
                              subtitle: const Text(
                                'Disarankan untuk apotek ritel agar harga rak = harga bayar',
                              ),
                              value: _hargaTermasukPpn,
                              onChanged: (v) =>
                                  setState(() => _hargaTermasukPpn = v),
                            ),
                            PesanPos(
                              jenis: JenisPesan.informasi,
                              teks:
                                  'Tarif PPN aktif: ${formatRingkasanTarifPpn(tarifPersen: _tarifPpnAktif, dppPembilang: _dppPembilangAktif, dppPenyebut: _dppPenyebutAktif, dasarHukum: _dasarHukumPpnAktif)}${_tglBerlakuPpnAktif.isNotEmpty ? ' · berlaku sejak $_tglBerlakuPpnAktif' : ''}.',
                            ),
                          ],
                          const Divider(height: 24, color: AppColors.border),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                                'PPh Final UMKM ${formatPersenRingkas(_tarifPphAktif)} ($_dasarHukumPphAktif)'),
                            subtitle: const Text(
                              'Dicatat sebagai beban bulanan, tidak ditampilkan di struk pelanggan',
                            ),
                            value: _pphFinalAktif,
                            onChanged: (v) => setState(() => _pphFinalAktif = v),
                          ),
                          const Divider(height: 16),
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Wajib pindai batch saat penjualan'),
                            subtitle: const Text(
                              'Kasir wajib memindai barcode batch (GS1 DataMatrix/GS1-128) atau konfirmasi batch FEFO sebelum Bayar aktif',
                            ),
                            value: _wajibPindaiBatch,
                            onChanged: (v) => setState(() => _wajibPindaiBatch = v),
                          ),
                          if (_pphFinalAktif) ...[
                            const SizedBox(height: TokenJarak.j2),
                            DropdownButtonFormField<String>(
                              isExpanded: true,
                              initialValue: _bentukUsaha,
                              decoration: const InputDecoration(
                                labelText: 'Bentuk Usaha Wajib Pajak',
                              ),
                              items: [
                                DropdownMenuItem(
                                  value: 'pt_perorangan',
                                  child: Text(
                                    'PT Perorangan / Badan (${formatPersenRingkas(_tarifPphAktif)} seluruh omzet)',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: 'orang_pribadi',
                                  child: Text(
                                    'Orang Pribadi (bebas s.d. ${formatRupiah(_batasOpAktif)}/thn)',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                              onChanged: (v) {
                                if (v != null) {
                                  setState(() => _bentukUsaha = v);
                                }
                              },
                            ),
                          ],
                          const Divider(height: 24, color: AppColors.border),
                          IsianTeksPos(
                            controller: _namaApjCtrl,
                            label: 'Nama Apoteker Penanggung Jawab (APJ)',
                            placeholder: 'Contoh: apt. Siti Rahma, S.Farm',
                            maxLength: 100,
                          ),
                          const SizedBox(height: TokenJarak.j3),
                          IsianTeksPos(
                            controller: _nomorSipaCtrl,
                            label: 'Nomor SIPA',
                            placeholder: 'Contoh: 19920512/SIPA-14.03/2024/2018',
                            maxLength: 80,
                          ),
                          const SizedBox(height: TokenJarak.j4),
                          if (_pesan != null) ...[
                            PesanPos(
                              jenis: _pesanGalat
                                  ? JenisPesan.bahaya
                                  : JenisPesan.berhasil,
                              teks: _pesan!,
                            ),
                            const SizedBox(height: TokenJarak.j3),
                          ],
                          TombolPos(
                            label: 'Simpan Semua Pengaturan',
                            memuat: _menyimpan,
                            onPressed: _menyimpan ? null : _simpan,
                          ),
                        ],
                      ),
                        ),
                      ),
                    ),
                    const KartuModeLokalPengaturan(),
                  ],
                ),
              ),
            ),
    );
  }
}
