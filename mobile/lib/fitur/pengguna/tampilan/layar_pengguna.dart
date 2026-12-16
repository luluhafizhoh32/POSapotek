import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../app/komponen.dart';
import '../../../app/komponen_v2.dart';
import '../../../app/token.dart';
import '../../../data/logika/audit_awam.dart';
import '../../../inti/aturan_isian.dart';
import '../../../inti/format.dart';
import '../../../inti/galat.dart';
import '../../../inti/klien_api.dart';
import '../../../inti/konversi.dart';

class LayarPengguna extends ConsumerStatefulWidget {
  const LayarPengguna({super.key});

  @override
  ConsumerState<LayarPengguna> createState() => _LayarPenggunaState();
}

class _LayarPenggunaState extends ConsumerState<LayarPengguna> {
  List<Map<String, dynamic>> _daftar = [];
  bool _memuat = true;
  String? _filterAktif;

  @override
  void initState() {
    super.initState();
    Future.microtask(_muat);
  }

  Future<void> _muat() async {
    setState(() => _memuat = true);
    try {
      final k = ref.read(klienApiProvider);
      final res = await k.kirim(
          () => k.dio.get('/pengguna', queryParameters: {'per_halaman': 100}));
      if (mounted) {
        setState(() =>
            _daftar = (res.data['data'] as List).cast<Map<String, dynamic>>());
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  Future<void> _tambahPengguna() async {
    final formKey = GlobalKey<FormState>();
    final userCtrl = TextEditingController();
    final namaCtrl = TextEditingController();
    final sandiCtrl = TextEditingController();
    String peran = 'kasir';

    await tampilkanDialogPos<void>(
      context: context,
      judul: 'Tambah Pengguna',
      isi: Form(
        key: formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              IsianTeksPos(
                controller: userCtrl,
                label: 'Username',
                placeholder: '4–30 huruf kecil, angka, . atau _',
                maxLength: 30,
                inputFormatters: FormatIsian.username,
                validator: ValidasiIsian.username,
              ),
              const SizedBox(height: TokenJarak.j2),
              IsianNamaOrang(
                controller: namaCtrl,
                label: 'Nama Lengkap',
                placeholder: 'Nama lengkap pegawai',
              ),
              const SizedBox(height: TokenJarak.j2),
              DropdownButtonFormField<String>(
                initialValue: peran,
                decoration: const InputDecoration(labelText: 'Peran'),
                items: const [
                  DropdownMenuItem(value: 'kasir', child: Text('Kasir')),
                  DropdownMenuItem(
                      value: 'staf_gudang', child: Text('Staf Gudang')),
                  DropdownMenuItem(value: 'apa', child: Text('Apoteker')),
                ],
                onChanged: (v) => peran = v ?? 'kasir',
              ),
              const SizedBox(height: TokenJarak.j2),
              IsianKataSandi(
                controller: sandiCtrl,
                label: 'Kata Sandi Awal',
                cekKekuatan: true,
                tampilkanIndikator: true,
              ),
            ],
          ),
        ),
      ),
      tombol: [
        TombolPos(
          label: 'Batal',
          jenis: JenisTombol.sekunder,
          penuh: false,
          onPressed: () => Navigator.pop(context),
        ),
        TombolPos(
          label: 'Simpan',
          penuh: false,
          onPressed: () async {
            if (!(formKey.currentState?.validate() ?? false)) return;
            final k = ref.read(klienApiProvider);
            await k.kirim(() => k.dio.post('/pengguna', data: {
                  'username': userCtrl.text.trim().toLowerCase(),
                  'nama_lengkap': kapitalTiapKata(namaCtrl.text),
                  'peran': peran,
                  'kata_sandi_awal': sandiCtrl.text,
                }));
            if (mounted) Navigator.pop(context);
            await _muat();
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengguna'),
        actions: [
          IconButton(
              icon: const Icon(LucideIcons.plus), onPressed: _tambahPengguna),
        ],
      ),
      body: _memuat
          ? const SkeletonLoader()
          : PageContainer(
              maxWidth: 820,
              child: Column(
                children: [
                  BarisKartuFilter(
                    nilaiAktif: _filterAktif,
                    totalSemua: _daftar.length,
                    onPilih: (v) => setState(() => _filterAktif = v),
                    item: [
                      ItemKartuFilter(
                        nilai: 'aktif',
                        label: 'Aktif',
                        jumlah: _daftar.where((u) => bacaBool(u['aktif'])).length,
                        warna: AppColors.success,
                        latar: AppColors.successBg,
                      ),
                      ItemKartuFilter(
                        nilai: 'nonaktif',
                        label: 'Nonaktif',
                        jumlah: _daftar.where((u) => !bacaBool(u['aktif'])).length,
                        warna: AppColors.danger,
                        latar: AppColors.dangerBg,
                      ),
                    ],
                  ),
                  const SizedBox(height: TokenJarak.j3),
                  Expanded(
                    child: Builder(
                      builder: (ctx) {
                        final tersaring = _filterAktif == null
                            ? _daftar
                            : _daftar.where((u) {
                                final a = bacaBool(u['aktif']);
                                return _filterAktif == 'aktif' ? a : !a;
                              }).toList();
                        return ListView.separated(
                          itemCount: tersaring.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: TokenJarak.j2),
                          itemBuilder: (ctx, i) {
                            final u = tersaring[i];
                  final id = (u['id'] as num).toInt();
                  final aktif = bacaBool(u['aktif']);
                  final peran = u['peran'] as String;
                  final nama = (u['nama_lengkap'] as String?) ?? '?';
                  return Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: TokenJarak.j4, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(TokenRadius.besar),
                      border: Border.all(color: AppColors.border),
                      boxShadow: AppShadows.card,
                    ),
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: AppColors.primaryTint,
                        foregroundColor: AppColors.primary,
                        child: Text(
                          nama.isNotEmpty ? nama[0].toUpperCase() : '?',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      title: Text('$nama (${u['username']})',
                          style: TokenTipografi.dasar
                              .copyWith(fontWeight: FontWeight.w600)),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Wrap(
                          spacing: 6,
                          children: [
                            StatusBadge(
                                label: peran.toUpperCase(),
                                varian: VarianStatus.info),
                            StatusBadge(
                              label: aktif ? 'Aktif' : 'Nonaktif',
                              varian: aktif
                                  ? VarianStatus.success
                                  : VarianStatus.danger,
                            ),
                          ],
                        ),
                      ),
                      trailing: peran == 'pemilik'
                          ? null
                          : PopupMenuButton<String>(
                          onSelected: (aksi) async {
                            final k = ref.read(klienApiProvider);
                            if (aksi == 'toggle') {
                              await k.kirim(
                                () => k.dio.post(
                                    '/pengguna/$id/${aktif ? 'nonaktifkan' : 'aktifkan'}'),
                              );
                              await _muat();
                            } else if (aksi == 'reset') {
                              final ctrl = TextEditingController();
                              await tampilkanDialogPos<void>(
                                context: context,
                                judul: 'Atur Ulang Kata Sandi',
                                isi: IsianTeksPos(
                                  controller: ctrl,
                                  label: 'Kata Sandi Baru',
                                  sembunyikan: true,
                                ),
                                tombol: [
                                  TombolPos(
                                    label: 'Batal',
                                    jenis: JenisTombol.sekunder,
                                    penuh: false,
                                    onPressed: () => Navigator.pop(context),
                                  ),
                                  TombolPos(
                                    label: 'Simpan',
                                    penuh: false,
                                    onPressed: () async {
                                      try {
                                        await k.kirim(() => k.dio.post(
                                              '/pengguna/$id/reset-sandi',
                                              data: {
                                                'kata_sandi_baru': ctrl.text
                                              },
                                            ));
                                        if (context.mounted) {
                                          Navigator.pop(context);
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                  'Kata sandi berhasil direset.'),
                                            ),
                                          );
                                        }
                                      } catch (e, st) {
                                        debugPrint(
                                            'Gagal reset sandi pengguna: $e\n$st');
                                        if (context.mounted) {
                                          final msg = e is GalatApi
                                              ? e.pesan
                                              : 'Gagal mereset kata sandi.';
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            SnackBar(content: Text(msg)),
                                          );
                                        }
                                      }
                                    },
                                  ),
                                ],
                              );
                            }
                          },
                          itemBuilder: (_) => [
                            PopupMenuItem(
                              value: 'toggle',
                              child: Text(aktif ? 'Nonaktifkan' : 'Aktifkan'),
                            ),
                            const PopupMenuItem(
                              value: 'reset',
                              child: Text('Atur Ulang Kata Sandi'),
                            ),
                          ],
                        ),
                    ),
                  );
                },
              );
                      },
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class LayarJejakAudit extends ConsumerStatefulWidget {
  const LayarJejakAudit({super.key});

  @override
  ConsumerState<LayarJejakAudit> createState() => _LayarJejakAuditState();
}

class _LayarJejakAuditState extends ConsumerState<LayarJejakAudit> {
  List<Map<String, dynamic>> _daftar = [];
  bool _memuat = true;
  String? _filterKategori;
  String? _filterPengguna;

  @override
  void initState() {
    super.initState();
    Future.microtask(_muat);
  }

  Future<void> _muat() async {
    setState(() => _memuat = true);
    try {
      final k = ref.read(klienApiProvider);
      final res = await k.kirim(() =>
          k.dio.get('/jejak-audit', queryParameters: {'per_halaman': 100}));
      if (mounted) {
        setState(() => _daftar =
            (res.data['data'] as List).cast<Map<String, dynamic>>());
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  static String _labelKelompokTanggal(dynamic waktuRaw) {
    final dt = DateTime.tryParse('${waktuRaw ?? ''}')?.toLocal();
    if (dt == null) return 'Lainnya';
    final now = DateTime.now();
    final hariIni = DateTime(now.year, now.month, now.day);
    final tgl = DateTime(dt.year, dt.month, dt.day);
    final diff = hariIni.difference(tgl).inDays;
    if (diff == 0) return 'Hari ini';
    if (diff == 1) return 'Kemarin';
    return formatTanggal(dt.toIso8601String());
  }

  void _bukaDetailAudit(Map<String, dynamic> a) {
    final pengguna = (a['pengguna'] as Map?)?.cast<String, dynamic>();
    final namaPengguna = (pengguna?['nama_lengkap'] ?? 'Sistem').toString();
    final peranPengguna = pengguna?['peran']?.toString();
    final detail = a['detail'] is Map
        ? Map<String, dynamic>.from(a['detail'] as Map)
        : null;
    final berhasil = a['hasil'] == 'berhasil';
    final kalimat = teksAuditAwam(
      '${a['aksi'] ?? ''}',
      detail,
      namaPengguna: namaPengguna,
      peranPengguna: peranPengguna,
    );
    final rincian = ringkasanDetailAudit(detail);

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(TokenJarak.j4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text('Detail Aktivitas', style: TokenTipografi.seksi),
                  ),
                  StatusBadge(
                    label: berhasil ? 'Berhasil' : 'Gagal',
                    varian:
                        berhasil ? VarianStatus.success : VarianStatus.danger,
                  ),
                ],
              ),
              const SizedBox(height: TokenJarak.j3),
              Text(kalimat,
                  style: TokenTipografi.dasar
                      .copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: TokenJarak.j2),
              Text(
                'Pelaku: $namaPengguna${labelPeranAwam(peranPengguna).isNotEmpty ? ' (${labelPeranAwam(peranPengguna)})' : ''}',
                style: TokenTipografi.keterangan,
              ),
              Text(
                'Waktu: ${formatTanggalJam(a['waktu'])}',
                style: TokenTipografi.keterangan,
              ),
              if (rincian.isNotEmpty) ...[
                const Divider(height: 20),
                ...rincian.map((item) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 120,
                            child: Text(item.label,
                                style: TokenTipografi.keterangan),
                          ),
                          Expanded(
                            child: Text(item.nilai,
                                style: TokenTipografi.tabel
                                    .copyWith(fontWeight: FontWeight.w600)),
                          ),
                        ],
                      ),
                    )),
              ],
              const SizedBox(height: TokenJarak.j3),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final daftarNamaPengguna = _daftar
        .map((a) =>
            ((a['pengguna'] as Map?)?['nama_lengkap'] ?? 'Sistem').toString())
        .toSet()
        .toList()
      ..sort();

    final tersaring = _daftar.where((a) {
      if (_filterKategori != null &&
          kategoriAudit('${a['aksi'] ?? ''}') != _filterKategori) {
        return false;
      }
      if (_filterPengguna != null) {
        final nama =
            ((a['pengguna'] as Map?)?['nama_lengkap'] ?? 'Sistem').toString();
        if (nama != _filterPengguna) return false;
      }
      return true;
    }).toList();

    // Kelompokkan per tanggal
    final kelompok = <String, List<Map<String, dynamic>>>{};
    for (final a in tersaring) {
      final grp = _labelKelompokTanggal(a['waktu']);
      kelompok.putIfAbsent(grp, () => []).add(a);
    }

    int hitungKat(String kat) => _daftar
        .where((a) => kategoriAudit('${a['aksi'] ?? ''}') == kat)
        .length;

    return Scaffold(
      appBar: AppBar(title: const Text('Jejak Audit')),
      body: _memuat
          ? const SkeletonLoader()
          : _daftar.isEmpty
              ? const EmptyState(
                  ikon: LucideIcons.shieldCheck,
                  judul: 'Belum ada jejak audit',
                  keterangan: 'Aktivitas penting pengguna tercatat otomatis.',
                )
              : RefreshIndicator(
                  onRefresh: _muat,
                  child: PageContainer(
                    maxWidth: 820,
                    child: ListView(
                      children: [
                        BarisKartuFilter(
                          nilaiAktif: _filterKategori,
                          totalSemua: _daftar.length,
                          onPilih: (v) => setState(() => _filterKategori = v),
                          item: [
                            ItemKartuFilter(
                              nilai: 'penjualan',
                              label: 'Penjualan',
                              jumlah: hitungKat('penjualan'),
                              warna: AppColors.primary,
                              latar: AppColors.primaryTint,
                            ),
                            ItemKartuFilter(
                              nilai: 'stok',
                              label: 'Stok',
                              jumlah: hitungKat('stok'),
                              warna: AppColors.info,
                              latar: AppColors.infoBg,
                            ),
                            ItemKartuFilter(
                              nilai: 'resep',
                              label: 'Resep',
                              jumlah: hitungKat('resep'),
                              warna: AppColors.success,
                              latar: AppColors.successBg,
                            ),
                            ItemKartuFilter(
                              nilai: 'keuangan',
                              label: 'Keuangan',
                              jumlah: hitungKat('keuangan'),
                              warna: AppColors.warning,
                              latar: AppColors.warningBg,
                            ),
                            ItemKartuFilter(
                              nilai: 'pengaturan',
                              label: 'Pengaturan',
                              jumlah: hitungKat('pengaturan'),
                              warna: AppColors.textSecondary,
                              latar: AppColors.border,
                            ),
                            ItemKartuFilter(
                              nilai: 'akun',
                              label: 'Akun',
                              jumlah: hitungKat('akun'),
                              warna: AppColors.primary,
                              latar: AppColors.primaryTint,
                            ),
                          ],
                        ),
                        if (daftarNamaPengguna.length > 1) ...[
                          const SizedBox(height: TokenJarak.j2),
                          DropdownButtonFormField<String?>(
                            initialValue: _filterPengguna,
                            decoration: const InputDecoration(
                              labelText: 'Filter Pengguna',
                              isDense: true,
                            ),
                            items: [
                              const DropdownMenuItem<String?>(
                                value: null,
                                child: Text('Semua Pengguna'),
                              ),
                              ...daftarNamaPengguna.map(
                                (n) => DropdownMenuItem<String?>(
                                  value: n,
                                  child: Text(n),
                                ),
                              ),
                            ],
                            onChanged: (v) =>
                                setState(() => _filterPengguna = v),
                          ),
                        ],
                        const SizedBox(height: TokenJarak.j3),
                        if (tersaring.isEmpty)
                          const EmptyState(
                            ikon: LucideIcons.searchX,
                            judul: 'Tidak ada aktivitas pada filter ini',
                            keterangan:
                                'Pilih kategori lain atau tampilkan semua aktivitas.',
                          )
                        else
                          ...kelompok.entries.expand((entry) => [
                                Padding(
                                  padding: const EdgeInsets.only(
                                      top: TokenJarak.j2, bottom: TokenJarak.j2),
                                  child: Text(
                                    entry.key,
                                    style: TokenTipografi.tabel.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                                ...entry.value.map((a) {
                                  final pengguna = (a['pengguna'] as Map?)
                                      ?.cast<String, dynamic>();
                                  final nama =
                                      pengguna?['nama_lengkap']?.toString();
                                  final prn = pengguna?['peran']?.toString();
                                  final detail = a['detail'] is Map
                                      ? Map<String, dynamic>.from(
                                          a['detail'] as Map)
                                      : null;
                                  final berhasil = a['hasil'] == 'berhasil';
                                  final kalimat = teksAuditAwam(
                                    '${a['aksi'] ?? ''}',
                                    detail,
                                    namaPengguna: nama,
                                    peranPengguna: prn,
                                  );
                                  return Padding(
                                    padding: const EdgeInsets.only(
                                        bottom: TokenJarak.j2),
                                    child: InkWell(
                                      onTap: () => _bukaDetailAudit(a),
                                      borderRadius: BorderRadius.circular(
                                          TokenRadius.sedang),
                                      child: Container(
                                        padding:
                                            const EdgeInsets.all(TokenJarak.j3),
                                        decoration: BoxDecoration(
                                          color: AppColors.surface,
                                          borderRadius: BorderRadius.circular(
                                              TokenRadius.sedang),
                                          border: Border.all(
                                              color: AppColors.border),
                                        ),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    kalimat,
                                                    style: TokenTipografi.tabel
                                                        .copyWith(
                                                            fontWeight:
                                                                FontWeight
                                                                    .w600),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    formatTanggalJam(
                                                        a['waktu']),
                                                    style: TokenTipografi
                                                        .keterangan,
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            StatusBadge(
                                              label: berhasil
                                                  ? 'Berhasil'
                                                  : 'Gagal',
                                              varian: berhasil
                                                  ? VarianStatus.success
                                                  : VarianStatus.danger,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                }),
                              ]),
                      ],
                    ),
                  ),
                ),
    );
  }
}
