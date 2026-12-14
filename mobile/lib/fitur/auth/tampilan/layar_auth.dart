import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../app/komponen.dart';
import '../../../app/token.dart';
import '../../../data/lokal/mesin_lokal_db.dart';
import '../../../inti/aturan_isian.dart';
import '../../../inti/format.dart';
import '../../../inti/galat.dart';
import '../../../inti/klien_api.dart';
import '../../../inti/mode_aplikasi.dart';
import '../data/auth_repositori.dart';

class LayarMasuk extends ConsumerStatefulWidget {
  const LayarMasuk({super.key});

  @override
  ConsumerState<LayarMasuk> createState() => _LayarMasukState();
}

class _LayarMasukState extends ConsumerState<LayarMasuk>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _usernameCtrl = TextEditingController();
  final _sandiCtrl = TextEditingController();
  bool _memuat = false;
  String? _pesanGalat;
  List<({String label, String username, String peran})> _akunDemo = const [];
  late final AnimationController _animCtrl;
  late final Animation<Offset> _geserKartu;
  late final Animation<double> _opasitasKartu;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _geserKartu = Tween<Offset>(
      begin: const Offset(0, 0.22),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animCtrl, curve: Curves.easeOutCubic));
    _opasitasKartu = CurvedAnimation(
      parent: _animCtrl,
      curve: const Interval(0.1, 1.0, curve: Curves.easeOut),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (MediaQuery.of(context).disableAnimations) {
        _animCtrl.value = 1.0;
      } else {
        _animCtrl.forward();
      }
      _muatAkunDemo();
    });
  }

  Future<void> _muatAkunDemo() async {
    try {
      if (!ref.read(modeAplikasiProvider).adalahLokal) return;
      final db = ref.read(mesinLokalDbProvider);
      final daftar = await db.ambilAkunDemoTersedia();
      if (mounted && daftar.isNotEmpty) {
        setState(() => _akunDemo = daftar);
      }
    } catch (e) {
      // Daftar akun demo cepat bersifat opsional; pengguna tetap bisa mengetik username manual
      debugPrint('Gagal memuat daftar akun demo di layar login: $e');
    }
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    _usernameCtrl.dispose();
    _sandiCtrl.dispose();
    super.dispose();
  }

  Future<void> _aturServerDialog() async {
    final k = ref.read(klienApiProvider);
    final ctrl = TextEditingController(text: k.dio.options.baseUrl);
    final formKey = GlobalKey<FormState>();
    final baru = await tampilkanDialogPos<String>(
      context: context,
      judul: 'Alamat Server Backend',
      isi: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Masukkan URL backend (diawali http:// atau https://):',
              style: TokenTipografi.keterangan,
            ),
            const SizedBox(height: TokenJarak.j2),
            IsianTeksPos(
              controller: ctrl,
              label: 'URL Server',
              placeholder: 'http://192.168.1.10:3000/api/v1',
              maxLength: 200,
              keyboardType: TextInputType.url,
              validator: ValidasiIsian.urlServer,
            ),
          ],
        ),
      ),
      tombol: [
        TombolPos(
          label: 'Pilih Mode',
          jenis: JenisTombol.sekunder,
          penuh: false,
          onPressed: () {
            Navigator.pop(context);
            context.go('/mulai');
          },
        ),
        TombolPos(
          label: 'Batal',
          jenis: JenisTombol.sekunder,
          penuh: false,
          onPressed: () => Navigator.pop(context),
        ),
        TombolPos(
          label: 'Simpan',
          penuh: false,
          onPressed: () {
            if (formKey.currentState?.validate() ?? false) {
              Navigator.pop(context, ctrl.text.trim());
            }
          },
        ),
      ],
    );
    if (baru != null && baru.isNotEmpty && mounted) {
      await ref.read(modeAplikasiProvider.notifier).aturModeServer(baru);
      if (mounted) {
        setState(() {
          _pesanGalat = null;
        });
      }
    }
  }

  bool get _bisaMasuk =>
      ValidasiIsian.username(_usernameCtrl.text) == null &&
      _sandiCtrl.text.isNotEmpty;

  Future<void> _masuk() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _memuat = true;
      _pesanGalat = null;
    });
    try {
      await ref
          .read(authRepositoriProvider)
          .masuk(_usernameCtrl.text.trim().toLowerCase(), _sandiCtrl.text);
    } on GalatApi catch (g) {
      String pesan = g.pesan;
      if (g.kode == 'AKUN_TERKUNCI' && g.detail['terkunci_sampai'] != null) {
        pesan =
            '${g.pesan} Coba lagi setelah pukul ${formatJam(g.detail['terkunci_sampai'])}.';
      }
      if (mounted) {
        setState(() => _pesanGalat = pesan);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _pesanGalat = 'Gagal masuk. Periksa koneksi Anda.');
      }
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lebar = MediaQuery.of(context).size.width;
    final desktop = lebar >= 680;

    final kartuForm = FadeTransition(
      opacity: _opasitasKartu,
      child: SlideTransition(
        position: _geserKartu,
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
            boxShadow: const [
              BoxShadow(
                color: Color(0x1C064E3B),
                blurRadius: 28,
                offset: Offset(0, 10),
              ),
            ],
          ),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Masuk', style: TokenTipografi.judul),
                const SizedBox(height: 4),
                Text(
                  'Gunakan akun yang terdaftar di apotek Anda',
                  style: TokenTipografi.keterangan,
                ),
                const SizedBox(height: TokenJarak.j5),
                if (_pesanGalat != null) ...[
                  PesanPos(jenis: JenisPesan.bahaya, teks: _pesanGalat!),
                  const SizedBox(height: TokenJarak.j3),
                ],
                IsianTeksPos(
                  controller: _usernameCtrl,
                  label: 'Username / ID Pegawai',
                  placeholder: 'Masukkan username Anda',
                  maxLength: 30,
                  keyboardType: TextInputType.text,
                  inputFormatters: FormatIsian.username,
                  validator: ValidasiIsian.username,
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: TokenJarak.j3),
                IsianKataSandi(
                  controller: _sandiCtrl,
                  label: 'Kata Sandi',
                  placeholder: 'Masukkan kata sandi',
                  cekKekuatan: false,
                  onChanged: (_) => setState(() {}),
                  onFieldSubmitted: (_) {
                    if (_bisaMasuk && !_memuat) _masuk();
                  },
                ),
                if (_akunDemo.isNotEmpty) ...[
                  const SizedBox(height: TokenJarak.j3),
                  Container(
                    padding: const EdgeInsets.all(TokenJarak.j3),
                    decoration: BoxDecoration(
                      color: AppColors.primaryTint,
                      borderRadius: BorderRadius.circular(TokenRadius.sedang),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Masuk Cepat Akun Demo (Sandi: Demo12345)',
                          style: TokenTipografi.keterangan.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: TokenJarak.j2),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: _akunDemo.map((a) {
                            final terpilih =
                                _usernameCtrl.text.trim().toLowerCase() ==
                                    a.username;
                            return ChoiceChip(
                              label: Text('${a.label} (${a.username})'),
                              selected: terpilih,
                              onSelected: (_) {
                                setState(() {
                                  _usernameCtrl.text = a.username;
                                  _sandiCtrl.text = 'Demo12345';
                                  _pesanGalat = null;
                                });
                              },
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: TokenJarak.j5),
                // Tombol Masuk gradien hijau penuh lebar
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: (_bisaMasuk && !_memuat)
                        ? const LinearGradient(
                            colors: [Color(0xFF10B981), AppColors.primary],
                          )
                        : null,
                    color: (_bisaMasuk && !_memuat)
                        ? null
                        : AppColors.borderStrong,
                    borderRadius: BorderRadius.circular(TokenRadius.sedang),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(TokenRadius.sedang),
                      onTap: (_bisaMasuk && !_memuat) ? _masuk : null,
                      child: SizedBox(
                        height: 50,
                        child: Center(
                          child: _memuat
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  'Masuk',
                                  style: TokenTipografi.subjudul
                                      .copyWith(color: Colors.white),
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: TokenJarak.j4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      ref.watch(modeAplikasiProvider).adalahLokal
                          ? LucideIcons.smartphone
                          : LucideIcons.lock,
                      size: 14,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        ref.watch(modeAplikasiProvider).adalahLokal
                            ? 'Mode Lokal · data tersimpan di perangkat ini'
                            : 'Terhubung ke server · data tersinkron',
                        style: TokenTipografi.keterangan,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'PharmaPOS v1.0.0 · Kasir & Manajemen Apotek',
                  textAlign: TextAlign.center,
                  style: TokenTipografi.keterangan.copyWith(
                    fontSize: 11,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (desktop) {
      return Scaffold(
        body: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF10B981),
                AppColors.primary,
                Color(0xFF064E3B),
              ],
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                top: 16,
                right: 16,
                child: SafeArea(
                  child: IconButton(
                    onPressed: _aturServerDialog,
                    icon: const Icon(LucideIcons.settings,
                        color: Colors.white, size: 22),
                    tooltip: 'Pengaturan Alamat Server',
                  ),
                ),
              ),
              Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Hero(
                          tag: 'pharmapos_logo',
                          child: LogoPharmaPos(ukuran: 64, terbalik: true),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'PharmaPOS',
                          style: TokenTipografi.judul
                              .copyWith(color: Colors.white, fontSize: 28),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Kasir & Manajemen Apotek',
                          style: TokenTipografi.tabel.copyWith(
                              color: Colors.white.withValues(alpha: 0.88)),
                        ),
                        const SizedBox(height: 24),
                        kartuForm,
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF3F7F5),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 44),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF10B981),
                    AppColors.primary,
                    Color(0xFF064E3B),
                  ],
                ),
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(32),
                  bottomRight: Radius.circular(32),
                ),
              ),
              child: SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    Align(
                      alignment: Alignment.topRight,
                      child: IconButton(
                        onPressed: _aturServerDialog,
                        icon: const Icon(LucideIcons.settings,
                            color: Colors.white, size: 20),
                        tooltip: 'Pengaturan Alamat Server',
                      ),
                    ),
                    const Hero(
                      tag: 'pharmapos_logo',
                      child: LogoPharmaPos(ukuran: 60, terbalik: true),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'PharmaPOS',
                      style: TokenTipografi.judul.copyWith(
                        color: Colors.white,
                        fontSize: 26,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Kasir & Manajemen Apotek',
                      style: TokenTipografi.tabel.copyWith(
                        color: Colors.white.withValues(alpha: 0.9),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Transform.translate(
              offset: const Offset(0, -28),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: kartuForm,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class LayarGantiSandi extends ConsumerStatefulWidget {
  final bool wajib;
  const LayarGantiSandi({super.key, this.wajib = false});

  @override
  ConsumerState<LayarGantiSandi> createState() => _LayarGantiSandiState();
}

class _LayarGantiSandiState extends ConsumerState<LayarGantiSandi> {
  final _formKey = GlobalKey<FormState>();
  final _lamaCtrl = TextEditingController();
  final _baruCtrl = TextEditingController();
  final _konfCtrl = TextEditingController();
  bool _memuat = false;
  String? _pesanGalat;
  String? _pesanSukses;

  @override
  void dispose() {
    _lamaCtrl.dispose();
    _baruCtrl.dispose();
    _konfCtrl.dispose();
    super.dispose();
  }

  bool get _formSiap =>
      _lamaCtrl.text.isNotEmpty &&
      ValidasiIsian.kataSandi(_baruCtrl.text) == null &&
      ValidasiIsian.ulangiKataSandi(_konfCtrl.text, _baruCtrl.text) == null;

  Future<void> _simpan() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _memuat = true;
      _pesanGalat = null;
      _pesanSukses = null;
    });
    try {
      await ref
          .read(authRepositoriProvider)
          .gantiSandi(_lamaCtrl.text, _baruCtrl.text);
      if (mounted) {
        setState(() => _pesanSukses = 'Kata sandi berhasil diperbarui.');
        if (!widget.wajib && Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      }
    } on GalatApi catch (g) {
      if (mounted) setState(() => _pesanGalat = g.pesan);
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ganti Kata Sandi'),
        automaticallyImplyLeading: !widget.wajib,
        actions: widget.wajib
            ? [
                IconButton(
                  icon: const Icon(LucideIcons.logOut),
                  tooltip: 'Keluar',
                  onPressed: () => ref.read(authRepositoriProvider).keluar(),
                ),
              ]
            : null,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(TokenJarak.j4),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.wajib) ...[
                const PesanPos(
                  jenis: JenisPesan.peringatan,
                  teks:
                      'Anda wajib mengganti kata sandi awal sebelum menggunakan aplikasi.',
                ),
                const SizedBox(height: TokenJarak.j4),
              ],
              if (_pesanGalat != null) ...[
                PesanPos(jenis: JenisPesan.bahaya, teks: _pesanGalat!),
                const SizedBox(height: TokenJarak.j4),
              ],
              if (_pesanSukses != null) ...[
                PesanPos(jenis: JenisPesan.berhasil, teks: _pesanSukses!),
                const SizedBox(height: TokenJarak.j4),
              ],
              IsianKataSandi(
                controller: _lamaCtrl,
                label: 'Kata sandi lama',
                placeholder: 'Masukkan kata sandi saat ini',
                cekKekuatan: false,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: TokenJarak.j4),
              IsianKataSandi(
                controller: _baruCtrl,
                label: 'Kata sandi baru',
                cekKekuatan: true,
                tampilkanIndikator: true,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: TokenJarak.j4),
              IsianKataSandi(
                controller: _konfCtrl,
                label: 'Ulangi kata sandi baru',
                placeholder: 'Ketik ulang kata sandi baru',
                cekKekuatan: false,
                validator: (v) =>
                    ValidasiIsian.ulangiKataSandi(v, _baruCtrl.text),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: TokenJarak.j6),
              TombolPos(
                  label: 'Simpan Kata Sandi',
                  memuat: _memuat,
                  onPressed: _formSiap ? _simpan : null),
            ],
          ),
        ),
      ),
    );
  }
}
