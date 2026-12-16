import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import '../../../app/komponen.dart';
import '../../../app/komponen_v2.dart';
import '../../../app/token.dart';
import '../../../inti/format.dart';
import '../../../inti/galat.dart';
import '../../../inti/klien_api.dart';
import 'layar_aset_anggaran.dart';

/// Menu Owner untuk mencatat pembelian non-obat & pengeluaran operasional
/// (kantong plastik, ATK, alat kebersihan, listrik, sewa, dll).
class LayarPengeluaranLain extends ConsumerStatefulWidget {
  const LayarPengeluaranLain({super.key});

  @override
  ConsumerState<LayarPengeluaranLain> createState() =>
      _LayarPengeluaranLainState();
}

class _LayarPengeluaranLainState extends ConsumerState<LayarPengeluaranLain> {
  static const _kategoriOpsi = <(String, String)>[
    ('5240', 'Perlengkapan, Kantong Plastik, ATK & Kebersihan'),
    ('5230', 'Listrik, Air & Internet'),
    ('5220', 'Sewa Tempat'),
    ('5210', 'Gaji & Tunjangan Pegawai'),
    ('5250', 'Biaya Admin Bank & QRIS'),
    ('5290', 'Beban Operasional Lainnya'),
  ];

  final _jumlahCtrl = TextEditingController();
  final _ketCtrl = TextEditingController();
  String _kategori = '5240';
  String _akunBayar = '1110';
  DateTime _tanggal = DateTime.now();
  Uint8List? _fotoNota;
  String _namaFoto = 'nota.jpg';
  bool _menyimpan = false;
  bool _memuat = true;
  List<Map<String, dynamic>> _riwayat = [];

  @override
  void initState() {
    super.initState();
    Future.microtask(_muat);
  }

  @override
  void dispose() {
    _jumlahCtrl.dispose();
    _ketCtrl.dispose();
    super.dispose();
  }

  Future<void> _muat() async {
    setState(() => _memuat = true);
    try {
      final k = ref.read(klienApiProvider);
      final res = await k.kirim(() => k.dio.get('/pengeluaran-lain'));
      if (mounted) {
        setState(() {
          _riwayat = (res.data['data'] as List).cast<Map<String, dynamic>>();
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  Future<void> _pilihFotoNota(ImageSource sumber) async {
    try {
      final picked = await ImagePicker().pickImage(
        source: sumber,
        imageQuality: 80,
        maxWidth: 1600,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (mounted && bytes.isNotEmpty) {
        setState(() {
          _fotoNota = bytes;
          _namaFoto = picked.name.isNotEmpty ? picked.name : 'nota.jpg';
        });
      }
    } catch (e) {
      if (mounted) tampilkanGagal(context, 'Gagal mengambil foto nota: $e');
    }
  }

  Future<void> _simpan() async {
    final jumlah = parseRupiahInput(_jumlahCtrl.text);
    final ket = _ketCtrl.text.trim();
    if (jumlah <= 0) {
      tampilkanGagal(context, 'Masukkan jumlah pengeluaran yang valid.');
      return;
    }
    if (ket.length < 3) {
      tampilkanGagal(context, 'Keterangan pengeluaran minimal 3 karakter.');
      return;
    }
    setState(() => _menyimpan = true);
    try {
      final k = ref.read(klienApiProvider);
      String? lampiranId;
      if (_fotoNota != null && _fotoNota!.isNotEmpty) {
        final form = FormData.fromMap({
          'jenis': 'nota_beban',
          'berkas': MultipartFile.fromBytes(_fotoNota!, filename: _namaFoto),
        });
        final up = await k.kirim(() => k.dio.post('/lampiran', data: form));
        lampiranId = (up.data['data'] as Map<String, dynamic>)['id'].toString();
      }
      await k.kirim(() => k.dio.post('/pengeluaran-lain', data: {
            'tanggal': formatIsoTanggal(_tanggal),
            'kategori_akun_kode': _kategori,
            'jumlah': jumlah,
            'akun_bayar_kode': _akunBayar,
            'keterangan': ket,
            if (lampiranId != null) 'lampiran_id': lampiranId,
          }));
      if (!mounted) return;
      setState(() {
        _jumlahCtrl.clear();
        _ketCtrl.clear();
        _fotoNota = null;
      });
      tampilkanBerhasil(
        context,
        'Pengeluaran ${formatRupiah(jumlah)} berhasil dicatat dan jurnal akuntansi otomatis dibuat.',
      );
      await _muat();
    } on GalatApi catch (g) {
      if (mounted) tampilkanGagal(context, g.pesan);
    } catch (e) {
      if (mounted) tampilkanGagal(context, 'Gagal menyimpan pengeluaran: $e');
    } finally {
      if (mounted) setState(() => _menyimpan = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Catat Pengeluaran / Pembelian Lain')),
      body: RefreshIndicator(
        onRefresh: _muat,
        child: ListView(
          padding: const EdgeInsets.all(TokenJarak.j4),
          children: [
            const PesanPos(
              jenis: JenisPesan.informasi,
              teks:
                  'Gunakan menu ini untuk pembelian non-obat (kantong plastik, ATK, alat kebersihan, listrik, air, sewa). Jurnal akuntansi dibuat otomatis.',
            ),
            const SizedBox(height: TokenJarak.j2),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const LayarAsetAnggaran()),
              ),
              icon: const Icon(LucideIcons.monitor, size: 15),
              label: const Text(
                'Beli peralatan besar (kulkas obat / komputer)? Catat di Aset Tetap',
              ),
            ),
            const SizedBox(height: TokenJarak.j3),
            Container(
              padding: const EdgeInsets.all(TokenJarak.j4),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(TokenRadius.sedang),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: _kategori,
                    isExpanded: true,
                    decoration:
                        const InputDecoration(labelText: 'Kategori Beban'),
                    items: _kategoriOpsi
                        .map((o) => DropdownMenuItem(
                              value: o.$1,
                              child: Text(o.$2,
                                  overflow: TextOverflow.ellipsis),
                            ))
                        .toList(),
                    onChanged: (v) => setState(() => _kategori = v ?? '5240'),
                  ),
                  const SizedBox(height: TokenJarak.j3),
                  IsianRupiahPos(
                    controller: _jumlahCtrl,
                    label: 'Jumlah (Rp)',
                  ),
                  const SizedBox(height: TokenJarak.j3),
                  PilihTanggal(
                    label: 'Tanggal Pengeluaran',
                    nilai: _tanggal,
                    tanggalMaks: DateTime.now(),
                    onPilih: (dt) => setState(() => _tanggal = dt),
                  ),
                  const SizedBox(height: TokenJarak.j3),
                  Text('Dibayar Dari',
                      style: TokenTipografi.tabel
                          .copyWith(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Kas Tunai (1110)'),
                        selected: _akunBayar == '1110',
                        selectedColor: AppColors.primaryTint,
                        onSelected: (_) => setState(() => _akunBayar = '1110'),
                      ),
                      ChoiceChip(
                        label: const Text('Bank / Rekening (1120)'),
                        selected: _akunBayar == '1120',
                        selectedColor: AppColors.primaryTint,
                        onSelected: (_) => setState(() => _akunBayar = '1120'),
                      ),
                    ],
                  ),
                  const SizedBox(height: TokenJarak.j3),
                  IsianTeksPos(
                    controller: _ketCtrl,
                    label: 'Keterangan',
                    placeholder: 'Contoh: Beli kantong plastik klip & kertas struk',
                    maxLength: 200,
                  ),
                  const SizedBox(height: TokenJarak.j3),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _pilihFotoNota(ImageSource.camera),
                          icon: const Icon(LucideIcons.camera, size: 15),
                          label: const Text('Foto Nota (Opsional)'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _pilihFotoNota(ImageSource.gallery),
                          icon: const Icon(LucideIcons.image, size: 15),
                          label: const Text('Galeri'),
                        ),
                      ),
                    ],
                  ),
                  if (_fotoNota != null) ...[
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.memory(_fotoNota!,
                          height: 110, fit: BoxFit.cover),
                    ),
                  ],
                  const SizedBox(height: TokenJarak.j4),
                  TombolPos(
                    label: 'Simpan Pengeluaran',
                    ikon: LucideIcons.checkCircle2,
                    memuat: _menyimpan,
                    onPressed: _menyimpan ? null : _simpan,
                  ),
                ],
              ),
            ),
            const SizedBox(height: TokenJarak.j4),
            Text('Riwayat Pengeluaran (${_riwayat.length})',
                style: TokenTipografi.subjudul),
            const SizedBox(height: TokenJarak.j2),
            if (_memuat)
              const Center(child: CircularProgressIndicator())
            else if (_riwayat.isEmpty)
              const KeadaanKosong(
                ikon: LucideIcons.receipt,
                judul: 'Belum ada pengeluaran dicatat',
                deskripsi:
                    'Catatan pengeluaran non-obat yang Anda simpan akan tampil di sini.',
              )
            else
              ..._riwayat.map((p) => Padding(
                    padding: const EdgeInsets.only(bottom: TokenJarak.j2),
                    child: KartuDaftar(
                      ikon: LucideIcons.receipt,
                      warnaIkon: AppColors.warning,
                      latarIkon: AppColors.warningBg,
                      judul: '${p['keterangan']}',
                      subjudul:
                          '${p['kategori_nama'] ?? p['kategori_akun_kode']} · ${formatTanggal(p['tanggal'])} · ${p['akun_bayar_kode'] == '1110' ? 'Kas' : 'Bank'}',
                      status: Text(
                        formatRupiah((p['jumlah'] as num).toInt()),
                        style: TokenTipografi.tabel
                            .copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                  )),
          ],
        ),
      ),
    );
  }
}
