import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../app/komponen.dart';
import '../../../app/token.dart';
import '../../../inti/format.dart';
import '../../../inti/galat.dart';
import '../../../inti/klien_api.dart';

class LayarCekInteraksiAi extends ConsumerStatefulWidget {
  const LayarCekInteraksiAi({super.key});

  @override
  ConsumerState<LayarCekInteraksiAi> createState() =>
      _LayarCekInteraksiAiState();
}

class _LayarCekInteraksiAiState extends ConsumerState<LayarCekInteraksiAi> {
  int _tab = 0; // 0: Verifikasi Resep, 1: Riwayat Terverifikasi
  final _pasienCtrl = TextEditingController(text: 'Budi Santoso, 52 th');
  final _dokterCtrl = TextEditingController(text: 'dr. Rina Kusuma, Sp.PD');
  final _obatInputCtrl = TextEditingController();
  final List<({String nama, String dosis, String jumlah, bool keras})>
      _daftarObat = [
    (
      nama: 'Simvastatin 20 mg',
      dosis: '1×1 malam hari',
      jumlah: '30 tab',
      keras: true,
    ),
    (
      nama: 'Klaritromisin 500 mg',
      dosis: '2×1 sesudah makan',
      jumlah: '14 tab',
      keras: true,
    ),
    (
      nama: 'Amlodipin 5 mg',
      dosis: '1×1 pagi hari',
      jumlah: '30 tab',
      keras: true,
    ),
  ];

  bool _memuat = false;
  bool _menyimpanVerifikasi = false;
  bool _terverifikasi = false;
  bool _ditolak = false;
  String? _alasanPenolakan;
  String? _nomorResepTersimpan;
  DateTime? _waktuVerifikasi;
  String? _galat;
  Map<String, dynamic>? _hasil;

  List<Map<String, dynamic>> _riwayat = [];
  bool _memuatRiwayat = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(_muatRiwayat);
  }

  Future<void> _muatRiwayat() async {
    setState(() => _memuatRiwayat = true);
    try {
      final k = ref.read(klienApiProvider);
      final res = await k.kirim(() => k.dio.get('/resep-terverifikasi'));
      if (mounted) {
        setState(() {
          _riwayat = (res.data['data'] as List).cast<Map<String, dynamic>>();
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _memuatRiwayat = false);
    }
  }

  Future<void> _verifikasiDanSimpan() async {
    final dokter = _dokterCtrl.text.trim();
    final pasien = _pasienCtrl.text.trim();
    if (dokter.isEmpty || pasien.isEmpty || _daftarObat.isEmpty) {
      setState(() => _galat =
          'Lengkapi nama dokter, nama pasien, dan minimal 1 obat sebelum verifikasi.');
      return;
    }

    setState(() {
      _menyimpanVerifikasi = true;
      _galat = null;
    });

    try {
      final k = ref.read(klienApiProvider);
      final peringatan =
          (_hasil?['peringatan'] as List?)?.cast<Map<String, dynamic>>() ?? [];
      final res = await k.kirim(
        () => k.dio.post(
          '/resep-terverifikasi',
          data: {
            'nama_dokter': dokter,
            'nama_pasien': pasien,
            'daftar_obat': _daftarObat
                .map((o) => {
                      'nama': o.nama,
                      'dosis': o.dosis,
                      'jumlah': o.jumlah,
                    })
                .toList(),
            'peringatan_ai': peringatan,
            'catatan_klinis': _hasil?['catatan_klinis'],
          },
        ),
      );
      final saved = res.data['data'] as Map<String, dynamic>;
      if (mounted) {
        setState(() {
          _terverifikasi = true;
          _nomorResepTersimpan = saved['nomor_resep'] as String?;
          _waktuVerifikasi = DateTime.now();
        });
        _muatRiwayat();
      }
    } on GalatApi catch (g) {
      if (mounted) setState(() => _galat = g.pesan);
    } catch (_) {
      if (mounted) {
        setState(() => _galat =
            'Gagal menyimpan verifikasi resep ke server. Pastikan backend berjalan.');
      }
    } finally {
      if (mounted) setState(() => _menyimpanVerifikasi = false);
    }
  }

  void _resetResepBaru() {
    setState(() {
      _pasienCtrl.clear();
      _dokterCtrl.clear();
      _obatInputCtrl.clear();
      _daftarObat.clear();
      _hasil = null;
      _terverifikasi = false;
      _ditolak = false;
      _alasanPenolakan = null;
      _nomorResepTersimpan = null;
      _waktuVerifikasi = null;
      _galat = null;
    });
  }

  Future<void> _tolakResepDialog() async {
    final dokter = _dokterCtrl.text.trim();
    final pasien = _pasienCtrl.text.trim();
    if (dokter.isEmpty || pasien.isEmpty || _daftarObat.isEmpty) {
      setState(() => _galat =
          'Lengkapi nama dokter, nama pasien, dan minimal 1 obat sebelum menolak resep.');
      return;
    }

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

    final hasilAlasan = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(TokenRadius.sedang)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => SafeArea(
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
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Tolak Resep', style: TokenTipografi.seksi),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(LucideIcons.x, size: 18),
                      ),
                    ],
                  ),
                  Text(
                    'Pilih alasan penolakan resep (min. 10 karakter):',
                    style: TokenTipografi.keterangan,
                  ),
                  const SizedBox(height: TokenJarak.j2),
                  Wrap(
                    spacing: TokenJarak.j2,
                    runSpacing: TokenJarak.j1,
                    children: pilihanCepat.map((opsi) {
                      final dipilih = pilihan == opsi;
                      return ChoiceChip(
                        label: Text(opsi),
                        selected: dipilih,
                        onSelected: (_) {
                          setModalState(() {
                            pilihan = opsi;
                            galatDialog = null;
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: TokenJarak.j3),
                  IsianTeksPos(
                    controller: ketCtrl,
                    label: pilihan == 'Lainnya'
                        ? 'Keterangan Alasan Penolakan (Wajib)'
                        : 'Catatan Tambahan (Opsional)',
                    placeholder: 'Tuliskan detail alasan penolakan...',
                    maksBaris: 2,
                  ),
                  if (galatDialog != null) ...[
                    const SizedBox(height: TokenJarak.j2),
                    PesanPos(jenis: JenisPesan.bahaya, teks: galatDialog!),
                  ],
                  const SizedBox(height: TokenJarak.j4),
                  TombolPos(
                    label: 'Konfirmasi Tolak Resep',
                    jenis: JenisTombol.bahaya,
                    ikon: LucideIcons.xCircle,
                    onPressed: () {
                      final tambahan = ketCtrl.text.trim();
                      if (pilihan == 'Lainnya' && tambahan.length < 10) {
                        setModalState(() => galatDialog =
                            'Untuk pilihan Lainnya, isi keterangan minimal 10 karakter.');
                        return;
                      }
                      final gabungan = pilihan == 'Lainnya'
                          ? tambahan
                          : (tambahan.isEmpty
                              ? pilihan
                              : '$pilihan ($tambahan)');
                      if (gabungan.length < 10) {
                        setModalState(() => galatDialog =
                            'Alasan penolakan minimal 10 karakter.');
                        return;
                      }
                      Navigator.pop(ctx, gabungan);
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    ketCtrl.dispose();
    if (hasilAlasan == null || !mounted) return;

    setState(() {
      _menyimpanVerifikasi = true;
      _galat = null;
    });

    try {
      final k = ref.read(klienApiProvider);
      final peringatan =
          (_hasil?['peringatan'] as List?)?.cast<Map<String, dynamic>>() ?? [];
      final res = await k.kirim(
        () => k.dio.post(
          '/resep-terverifikasi/tolak',
          data: {
            'nama_dokter': dokter,
            'nama_pasien': pasien,
            'daftar_obat': _daftarObat
                .map((o) => {
                      'nama': o.nama,
                      'dosis': o.dosis,
                      'jumlah': o.jumlah,
                    })
                .toList(),
            'peringatan_ai': peringatan,
            'catatan_klinis': _hasil?['catatan_klinis'],
            'alasan_penolakan': hasilAlasan,
          },
        ),
      );
      final saved = res.data['data'] as Map<String, dynamic>;
      if (mounted) {
        setState(() {
          _ditolak = true;
          _terverifikasi = false;
          _alasanPenolakan = hasilAlasan;
          _nomorResepTersimpan = saved['nomor_resep'] as String?;
          _waktuVerifikasi = DateTime.now();
        });
        _muatRiwayat();
      }
    } on GalatApi catch (g) {
      if (mounted) setState(() => _galat = g.pesan);
    } catch (_) {
      if (mounted) {
        setState(() => _galat =
            'Gagal menyimpan penolakan resep ke server. Pastikan backend berjalan.');
      }
    } finally {
      if (mounted) setState(() => _menyimpanVerifikasi = false);
    }
  }

  @override
  void dispose() {
    _pasienCtrl.dispose();
    _dokterCtrl.dispose();
    _obatInputCtrl.dispose();
    super.dispose();
  }

  void _tambahObat() {
    final teks = _obatInputCtrl.text.trim();
    if (teks.isEmpty) return;
    setState(() {
      _daftarObat.add((
        nama: teks,
        dosis: 'Sesuai anjuran dokter',
        jumlah: '10 tab',
        keras: true,
      ));
      _obatInputCtrl.clear();
      _hasil = null;
      _terverifikasi = false;
    });
  }

  Future<void> _cekInteraksi() async {
    if (_daftarObat.isEmpty) {
      setState(() => _galat = 'Tambahkan minimal 1 obat untuk diperiksa.');
      return;
    }
    setState(() {
      _memuat = true;
      _galat = null;
      _terverifikasi = false;
    });
    try {
      final k = ref.read(klienApiProvider);
      final res = await k.kirim(
        () => k.dio.post(
          '/ai/cek-interaksi',
          data: {
            'daftar_obat': _daftarObat.map((e) => e.nama).toList(),
            'nama_pasien': _pasienCtrl.text.trim(),
            'dokter': _dokterCtrl.text.trim(),
          },
        ),
      );
      if (mounted) {
        setState(() => _hasil = res.data['data'] as Map<String, dynamic>);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _galat =
            'Gagal memeriksa interaksi obat. Pastikan server backend aktif.');
      }
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  Widget _buildTabBar() {
    return Container(
      margin: const EdgeInsets.fromLTRB(
        TokenJarak.j4,
        TokenJarak.j3,
        TokenJarak.j4,
        0,
      ),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(TokenRadius.sedang),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          (0, 'Verifikasi Resep'),
          (1, 'Riwayat (${_riwayat.length})'),
        ].map((t) {
          final aktif = _tab == t.$1;
          return Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(TokenRadius.kecil),
              onTap: () {
                setState(() => _tab = t.$1);
                if (t.$1 == 1) _muatRiwayat();
              },
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  color: aktif ? AppColors.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(TokenRadius.kecil),
                ),
                child: Text(
                  t.$2,
                  textAlign: TextAlign.center,
                  style: TokenTipografi.tabel.copyWith(
                    fontWeight: FontWeight.w600,
                    color: aktif
                        ? AppColors.textOnPrimary
                        : AppColors.textSecondary,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildRiwayatView() {
    if (_memuatRiwayat && _riwayat.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_riwayat.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(TokenJarak.j6),
          child: Text(
            'Belum ada resep yang diverifikasi. Resep yang sudah diverifikasi akan tersimpan di sini dan diteruskan ke Kasir POS.',
            textAlign: TextAlign.center,
            style: TokenTipografi.tabel.copyWith(color: TokenTeks.sekunder),
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _muatRiwayat,
      child: ListView.separated(
        padding: const EdgeInsets.all(TokenJarak.j4),
        itemCount: _riwayat.length,
        separatorBuilder: (_, __) => const SizedBox(height: TokenJarak.j3),
        itemBuilder: (_, i) {
          final r = _riwayat[i];
          final status = (r['status'] as String?) ?? 'siap_ditebus';
          final obat = (r['daftar_obat'] as List?) ?? const [];
          final alasanTolak = r['alasan_penolakan'] as String?;
          final (labelStatus, fgStatus, bgStatus) = switch (status) {
            'ditebus' => (
                'Sudah Ditebus',
                TokenStatus.berhasilTeks,
                TokenStatus.berhasilLatar,
              ),
            'ditolak' => (
                'Ditolak',
                TokenStatus.bahayaTeks,
                TokenStatus.bahayaLatar,
              ),
            _ => (
                'Siap Ditebus di Kasir',
                TokenStatus.informasiTeks,
                TokenStatus.informasiLatar,
              ),
          };

          return Container(
            padding: const EdgeInsets.all(TokenJarak.j4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: TokenGaris.pemisah),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        (r['nomor_resep'] as String?) ?? '-',
                        style: TokenTipografi.dasar.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: bgStatus,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        labelStatus,
                        style: TokenTipografi.keterangan.copyWith(
                          fontWeight: FontWeight.w700,
                          color: fgStatus,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Pasien: ${r['nama_pasien']} · Dokter: ${r['nama_dokter']}',
                  style: TokenTipografi.tabel,
                ),
                const SizedBox(height: 4),
                Text(
                  obat
                      .map((o) => (o as Map<String, dynamic>)['nama'])
                      .join(', '),
                  style: TokenTipografi.keterangan,
                ),
                if (status == 'ditolak' &&
                    alasanTolak != null &&
                    alasanTolak.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: TokenStatus.bahayaLatar,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Alasan penolakan: $alasanTolak',
                      style: TokenTipografi.keterangan.copyWith(
                        color: TokenStatus.bahayaTeks,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                  'Diputuskan oleh ${r['nama_apoteker'] ?? 'Apoteker'} · ${formatTanggalJam(r['diverifikasi_pada'] as String? ?? '')}',
                  style: TokenTipografi.keterangan
                      .copyWith(color: TokenTeks.sekunder),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final peringatan =
        (_hasil?['peringatan'] as List?)?.cast<Map<String, dynamic>>() ?? [];

    if ((_terverifikasi || _ditolak) && _tab == 0) {
      final waktu = _waktuVerifikasi ?? DateTime.now();
      final jamStr =
          '${waktu.hour.toString().padLeft(2, '0')}:${waktu.minute.toString().padLeft(2, '0')}';

      return Scaffold(
        appBar: AppBarPharma(
          peranLabel: 'APOTEKER',
          subjudul: _ditolak ? 'Resep Ditolak' : 'Hasil Verifikasi Resep',
        ),
        body: ListView(
          padding: const EdgeInsets.all(TokenJarak.j4),
          children: [
            Container(
              padding: const EdgeInsets.all(TokenJarak.j4),
              decoration: BoxDecoration(
                color: _ditolak
                    ? TokenStatus.bahayaLatar
                    : TokenStatus.berhasilLatar,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: (_ditolak
                          ? TokenStatus.bahayaTeks
                          : TokenStatus.berhasilTeks)
                      .withValues(alpha: 0.35),
                ),
              ),
              child: Column(
                children: [
                  Icon(
                    _ditolak ? LucideIcons.xCircle : LucideIcons.checkCircle2,
                    size: 44,
                    color: _ditolak
                        ? TokenStatus.bahayaTeks
                        : TokenStatus.berhasilTeks,
                  ),
                  const SizedBox(height: TokenJarak.j2),
                  Text(
                    _ditolak
                        ? 'Resep Ditolak oleh Apoteker'
                        : 'Resep Terverifikasi & Dikirim ke Kasir POS',
                    textAlign: TextAlign.center,
                    style: TokenTipografi.seksi.copyWith(
                      color: _ditolak
                          ? TokenStatus.bahayaTeks
                          : TokenStatus.berhasilTeks,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _ditolak
                        ? 'No. Resep: ${_nomorResepTersimpan ?? '-'} · Pukul $jamStr · Tidak diteruskan ke Kasir'
                        : 'No. Resep: ${_nomorResepTersimpan ?? '-'} · Pukul $jamStr · Status: Siap Ditebus',
                    textAlign: TextAlign.center,
                    style: TokenTipografi.keterangan.copyWith(
                      color: _ditolak
                          ? TokenStatus.bahayaTeks
                          : TokenStatus.berhasilTeks,
                    ),
                  ),
                  if (_ditolak && _alasanPenolakan != null) ...[
                    const SizedBox(height: TokenJarak.j2),
                    Text(
                      'Alasan: $_alasanPenolakan',
                      textAlign: TextAlign.center,
                      style: TokenTipografi.tabel.copyWith(
                        color: TokenStatus.bahayaTeks,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: TokenJarak.j4),
            Container(
              padding: const EdgeInsets.all(TokenJarak.j4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: TokenGaris.pemisah),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Ringkasan Resep', style: TokenTipografi.seksi),
                  const SizedBox(height: TokenJarak.j2),
                  Text(
                    'Dokter: ${_dokterCtrl.text.trim().isEmpty ? '-' : _dokterCtrl.text.trim()}',
                    style: TokenTipografi.dasar,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Pasien: ${_pasienCtrl.text.trim().isEmpty ? '-' : _pasienCtrl.text.trim()}',
                    style: TokenTipografi.dasar,
                  ),
                  const Divider(height: TokenJarak.j4),
                  Text(
                    'Daftar Obat (${_daftarObat.length} item)',
                    style: TokenTipografi.tabel.copyWith(
                      fontWeight: FontWeight.w700,
                      color: TokenTeks.sekunder,
                    ),
                  ),
                  const SizedBox(height: TokenJarak.j2),
                  ..._daftarObat.map(
                    (o) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${o.nama} · ${o.dosis}',
                              style: TokenTipografi.tabel,
                            ),
                          ),
                          Text(
                            o.jumlah,
                            style: TokenTipografi.tabel.copyWith(
                              fontWeight: FontWeight.w600,
                              color: TokenTeks.sekunder,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Divider(height: TokenJarak.j4),
                  Text(
                    _ditolak
                        ? 'Resep ditolak. Hubungi dokter penulis resep untuk konfirmasi.'
                        : 'Resep diverifikasi apoteker · Siap ditebus',
                    style: TokenTipografi.keterangan.copyWith(
                      color: _ditolak
                          ? TokenStatus.bahayaTeks
                          : TokenStatus.berhasilTeks,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: TokenJarak.j5),
            TombolPos(
              label: 'Lihat Riwayat Resep',
              ikon: LucideIcons.clipboardList,
              onPressed: () {
                setState(() {
                  _terverifikasi = false;
                  _ditolak = false;
                  _tab = 1;
                });
                _muatRiwayat();
              },
            ),
            const SizedBox(height: TokenJarak.j2),
            TombolPos(
              label: 'Periksa Resep Baru',
              jenis: JenisTombol.sekunder,
              ikon: LucideIcons.plus,
              onPressed: _resetResepBaru,
            ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: const AppBarPharma(
        peranLabel: 'APOTEKER',
        subjudul: 'Resep Dokter & AI Safety',
      ),
      body: Column(
        children: [
          _buildTabBar(),
          Expanded(
            child: _tab == 1
                ? _buildRiwayatView()
                : ListView(
                    padding: const EdgeInsets.all(TokenJarak.j4),
                    children: [
                      // Header Resep Dokter seperti di video
                      Container(
                        padding: const EdgeInsets.all(TokenJarak.j4),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: TokenGaris.pemisah),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x0A064E3B),
                              blurRadius: 10,
                              offset: Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('Resep Dokter',
                                    style: TokenTipografi.seksi),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: _terverifikasi
                                        ? TokenStatus.berhasilLatar
                                        : TokenStatus.peringatanLatar,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    _terverifikasi
                                        ? '✓ Terverifikasi'
                                        : 'Menunggu Verifikasi',
                                    style: TokenTipografi.keterangan.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: _terverifikasi
                                          ? TokenStatus.berhasilTeks
                                          : TokenStatus.peringatanTeks,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: TokenJarak.j3),
                            IsianTeksPos(
                                controller: _dokterCtrl,
                                label: 'Dokter Penulis Resep'),
                            const SizedBox(height: TokenJarak.j2),
                            IsianTeksPos(
                                controller: _pasienCtrl, label: 'Pasien'),
                          ],
                        ),
                      ),
                      const SizedBox(height: TokenJarak.j4),

                      // Daftar Obat Resep
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Daftar Obat (${_daftarObat.length} item)',
                              style: TokenTipografi.dasar
                                  .copyWith(fontWeight: FontWeight.w700)),
                          Text('No. Resep: R-2458',
                              style: TokenTipografi.keterangan),
                        ],
                      ),
                      const SizedBox(height: TokenJarak.j2),
                      Row(
                        children: [
                          Expanded(
                            child: IsianTeksPos(
                              controller: _obatInputCtrl,
                              label: 'Tambah Obat ke Resep',
                              placeholder: 'cth: Warfarin 2 mg / Ibuprofen',
                            ),
                          ),
                          const SizedBox(width: TokenJarak.j2),
                          Padding(
                            padding: const EdgeInsets.only(top: 22),
                            child: TombolPos(
                              label: 'Tambah',
                              jenis: JenisTombol.sekunder,
                              penuh: false,
                              onPressed: _tambahObat,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: TokenJarak.j3),
                      ..._daftarObat.asMap().entries.map((e) {
                        final item = e.value;
                        return Container(
                          margin: const EdgeInsets.only(bottom: TokenJarak.j2),
                          padding: const EdgeInsets.symmetric(
                            horizontal: TokenJarak.j3,
                            vertical: TokenJarak.j3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: TokenGaris.pemisah),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: item.keras
                                      ? TokenStatus.bahayaTeks
                                      : TokenAksi.utama,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: TokenJarak.j3),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(item.nama,
                                        style: TokenTipografi.dasar.copyWith(
                                            fontWeight: FontWeight.w600)),
                                    Text(item.dosis,
                                        style: TokenTipografi.keterangan),
                                  ],
                                ),
                              ),
                              Text(item.jumlah,
                                  style: TokenTipografi.tabel.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: TokenTeks.sekunder)),
                              IconButton(
                                icon: const Icon(LucideIcons.x, size: 18),
                                onPressed: () {
                                  setState(() {
                                    _daftarObat.removeAt(e.key);
                                    _hasil = null;
                                  });
                                },
                              ),
                            ],
                          ),
                        );
                      }),
                      const SizedBox(height: TokenJarak.j3),
                      if (_galat != null) ...[
                        PesanPos(jenis: JenisPesan.bahaya, teks: _galat!),
                        const SizedBox(height: TokenJarak.j3),
                      ],

                      // Tombol Ungu Gradient Cek Interaksi AI seperti di video
                      Container(
                        height: 50,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF7C3AED), Color(0xFF6D28D9)],
                          ),
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x337C3AED),
                              blurRadius: 12,
                              offset: Offset(0, 4),
                            ),
                          ],
                        ),
                        child: ElevatedButton.icon(
                          onPressed: _memuat ? null : _cekInteraksi,
                          icon: _memuat
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(LucideIcons.sparkles,
                                  color: Colors.white),
                          label: const Text(
                            'Cek Interaksi AI',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),

                      // Panel Hasil AI Drug Safety Checker (Kartu Ungu seperti video)
                      if (_hasil != null) ...[
                        const SizedBox(height: TokenJarak.j4),
                        Container(
                          padding: const EdgeInsets.all(TokenJarak.j4),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Color(0xFF7C3AED), Color(0xFF5B21B6)],
                            ),
                            borderRadius: BorderRadius.circular(18),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x2E7C3AED),
                                blurRadius: 16,
                                offset: Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(LucideIcons.sparkles,
                                      color: Colors.white, size: 20),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'AI Drug Safety Checker',
                                      style: TokenTipografi.dasar.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '100%',
                                    style: TokenTipografi.tabel.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: const LinearProgressIndicator(
                                  value: 1.0,
                                  minHeight: 6,
                                  backgroundColor: Color(0x40FFFFFF),
                                  color: Color(0xFF34D399),
                                ),
                              ),
                              const SizedBox(height: TokenJarak.j3),
                              if (peringatan.isEmpty)
                                Container(
                                  padding: const EdgeInsets.all(TokenJarak.j3),
                                  decoration: BoxDecoration(
                                    color: TokenStatus.berhasilLatar,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    _hasil!['catatan_klinis'] as String,
                                    style: TokenTipografi.tabel.copyWith(
                                      color: TokenStatus.berhasilTeks,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                )
                              else
                                ...peringatan.map((p) {
                                  final tinggi = p['tingkat'] == 'tinggi';
                                  return Container(
                                    margin: const EdgeInsets.only(
                                        bottom: TokenJarak.j2),
                                    padding:
                                        const EdgeInsets.all(TokenJarak.j3),
                                    decoration: BoxDecoration(
                                      color: tinggi
                                          ? const Color(0xFFFEF3C7)
                                          : Colors.white,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Icon(
                                              LucideIcons.alertTriangle,
                                              size: 16,
                                              color: tinggi
                                                  ? TokenStatus.bahayaTeks
                                                  : TokenStatus.peringatanTeks,
                                            ),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                'INTERAKSI ${(p['tingkat'] as String).toUpperCase()}: ${p['judul']}',
                                                style: TokenTipografi.tabel
                                                    .copyWith(
                                                  fontWeight: FontWeight.w700,
                                                  color: tinggi
                                                      ? TokenStatus.bahayaTeks
                                                      : TokenStatus
                                                          .peringatanTeks,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(p['mekanisme'] as String,
                                            style: TokenTipografi.keterangan
                                                .copyWith(
                                                    color: TokenTeks.utama)),
                                        const SizedBox(height: 6),
                                        Text(
                                          'Saran: ${p['saran']}',
                                          style: TokenTipografi.keterangan
                                              .copyWith(
                                            fontWeight: FontWeight.w700,
                                            color: TokenTeks.utama,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }),
                              const SizedBox(height: TokenJarak.j2),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  (_hasil?['disclaimer'] as String?) ??
                                      'Hasil AI bersifat pendukung keputusan. Perubahan terapi hanya oleh dokter penulis resep.',
                                  style: TokenTipografi.keterangan.copyWith(
                                    color: Colors.white.withValues(alpha: 0.95),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              const SizedBox(height: TokenJarak.j3),
                              if (_terverifikasi)
                                Container(
                                  width: double.infinity,
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 12),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                        color: TokenStatus.berhasilTeks,
                                        width: 2),
                                  ),
                                  child: Column(
                                    children: [
                                      Text(
                                        '✓ VERIFIKASI APOTEKER',
                                        style: TokenTipografi.dasar.copyWith(
                                          color: TokenStatus.berhasilTeks,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 1,
                                        ),
                                      ),
                                      Text(
                                        'Resep diverifikasi apoteker · Siap ditebus',
                                        style: TokenTipografi.keterangan,
                                      ),
                                    ],
                                  ),
                                )
                              else
                                Row(
                                  children: [
                                    Expanded(
                                      child: TombolPos(
                                        label: 'Verifikasi',
                                        ikon: LucideIcons.checkCircle2,
                                        memuat: _menyimpanVerifikasi,
                                        onPressed: _verifikasiDanSimpan,
                                      ),
                                    ),
                                    const SizedBox(width: TokenJarak.j2),
                                    Expanded(
                                      child: TombolPos(
                                        label: 'Tolak Resep',
                                        jenis: JenisTombol.bahaya,
                                        ikon: LucideIcons.xCircle,
                                        onPressed: _menyimpanVerifikasi
                                            ? null
                                            : _tolakResepDialog,
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
