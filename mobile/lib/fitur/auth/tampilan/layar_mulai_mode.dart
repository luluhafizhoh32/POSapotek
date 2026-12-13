import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import '../../../app/komponen.dart';
import '../../../app/token.dart';
import '../../../data/lokal/mesin_lokal_db.dart';
import '../../../inti/aturan_isian.dart';
import '../../../inti/klien_api.dart';
import '../../../inti/mode_aplikasi.dart';

/// Layar pemilihan mode pertama kali: "Mulai Menggunakan PharmaPOS".
class LayarMulaiMode extends ConsumerStatefulWidget {
  const LayarMulaiMode({super.key});

  @override
  ConsumerState<LayarMulaiMode> createState() => _LayarMulaiModeState();
}

class _LayarMulaiModeState extends ConsumerState<LayarMulaiMode> {
  Future<void> _cobaDemoLangsung() async {
    String pesanProgres = 'Menyiapkan Apotek Sehat Sentosa...';
    double progres = 0.05;
    String? galat;
    bool dimulai = false;

    final berhasil = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setLocal) {
            if (!dimulai) {
              dimulai = true;
              Future.microtask(() async {
                try {
                  final db = ref.read(mesinLokalDbProvider);
                  final sudahAda = await db.sudahAdaApotek();
                  if (!sudahAda) {
                    await db.setupApotekLokal(
                      namaApotek: 'Apotek Sehat Sentosa',
                      alamat: 'Jl. Merdeka No. 10, Kota Fiktif',
                      telepon: '021-5550100',
                      ownerUsername: 'pemilik1',
                      ownerNama: 'Pemilik Demo',
                      ownerSandi: 'Demo12345',
                      isiDataDemo: true,
                      onProgres: (pesan, p) {
                        if (ctx.mounted) {
                          setLocal(() {
                            pesanProgres = pesan;
                            progres = p;
                          });
                        }
                      },
                    );
                  }
                  await ref
                      .read(modeAplikasiProvider.notifier)
                      .aturModeLokal();
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } catch (e) {
                  if (ctx.mounted) {
                    setLocal(() => galat = 'Gagal menyiapkan data demo: $e');
                  }
                }
              });
            }

            return AlertDialog(
              title: const Text('Menyiapkan Mode Demo'),
              content: SizedBox(
                width: 360,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (galat == null) ...[
                      Text(
                        'Membuat Apotek Sehat Sentosa beserta riwayat 3 bulan terakhir (42 obat, PO, penjualan FEFO, resep, opname, dan laporan akuntansi).',
                        style: TokenTipografi.keterangan,
                      ),
                      const SizedBox(height: TokenJarak.j4),
                      LinearProgressIndicator(value: progres),
                      const SizedBox(height: TokenJarak.j2),
                      Text(
                        pesanProgres,
                        style: TokenTipografi.keterangan
                            .copyWith(fontWeight: FontWeight.w600),
                      ),
                    ] else ...[
                      Text(
                        galat!,
                        style: TokenTipografi.keterangan
                            .copyWith(color: AppColors.danger),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                if (galat != null)
                  TombolPos(
                    label: 'Tutup',
                    jenis: JenisTombol.sekunder,
                    penuh: false,
                    onPressed: () => Navigator.pop(ctx, false),
                  ),
              ],
            );
          },
        );
      },
    );

    if (berhasil == true && mounted) {
      context.go('/masuk');
    }
  }

  Future<void> _bukaWizardOffline() async {
    final formKey = GlobalKey<FormState>();
    final namaApotekCtrl = TextEditingController();
    final alamatCtrl = TextEditingController();
    final usernameCtrl = TextEditingController(text: 'owner');
    final namaPemilikCtrl = TextEditingController();
    final sandiCtrl = TextEditingController();
    bool isiDemo = true;
    bool menyimpan = false;
    String? galat;

    final berhasil = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setLocal) {
            return AlertDialog(
              title: const Text('Siapkan Apotek di Perangkat Ini'),
              content: SizedBox(
                width: 420,
                child: SingleChildScrollView(
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Semua data transaksi, stok, dan laporan disimpan langsung di perangkat ini tanpa perlu internet atau server.',
                          style: TokenTipografi.keterangan,
                        ),
                        const SizedBox(height: TokenJarak.j3),
                        if (galat != null) ...[
                          Container(
                            padding: const EdgeInsets.all(TokenJarak.j2),
                            decoration: BoxDecoration(
                              color: AppColors.dangerBg,
                              borderRadius:
                                  BorderRadius.circular(TokenRadius.kecil),
                            ),
                            child: Text(
                              galat!,
                              style: TokenTipografi.keterangan
                                  .copyWith(color: AppColors.danger),
                            ),
                          ),
                          const SizedBox(height: TokenJarak.j3),
                        ],
                        IsianTeksPos(
                          controller: namaApotekCtrl,
                          label: 'Nama Apotek *',
                          placeholder: 'Mis. Apotek Sehat Sentosa',
                          maxLength: 100,
                          validator: (v) => ValidasiIsian.panjang(v, 3, 100,
                              namaKolom: 'Nama apotek'),
                        ),
                        const SizedBox(height: TokenJarak.j3),
                        IsianTeksPos(
                          controller: alamatCtrl,
                          label: 'Alamat Apotek',
                          placeholder: 'Mis. Jl. Merdeka No. 12, Kota Anda',
                          maxLength: 200,
                          validator: (v) => ValidasiIsian.panjang(v, 0, 200,
                              namaKolom: 'Alamat apotek', opsional: true),
                        ),
                        const SizedBox(height: TokenJarak.j3),
                        IsianTeksPos(
                          controller: namaPemilikCtrl,
                          label: 'Nama Pemilik *',
                          placeholder: 'Nama lengkap pemilik apotek',
                          maxLength: 80,
                          validator: (v) =>
                              ValidasiIsian.nama(v, namaKolom: 'Nama pemilik'),
                        ),
                        const SizedBox(height: TokenJarak.j3),
                        IsianTeksPos(
                          controller: usernameCtrl,
                          label: 'Username Owner *',
                          placeholder: 'owner',
                          maxLength: 32,
                          validator: ValidasiIsian.username,
                        ),
                        const SizedBox(height: TokenJarak.j3),
                        IsianKataSandi(
                          controller: sandiCtrl,
                          label: 'Kata Sandi Owner *',
                          placeholder: 'Minimal 8 karakter',
                          cekKekuatan: true,
                        ),
                        const SizedBox(height: TokenJarak.j2),
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          value: isiDemo,
                          onChanged: menyimpan
                              ? null
                              : (v) => setLocal(() => isiDemo = v ?? true),
                          title: const Text(
                            'Isi data contoh untuk demo',
                            style: TextStyle(fontSize: 13),
                          ),
                          subtitle: const Text(
                            'Tambahkan contoh barang, pemasok, batch, & akun kasir/gudang/apoteker demo.',
                            style: TextStyle(fontSize: 11),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                TombolPos(
                  label: 'Batal',
                  jenis: JenisTombol.sekunder,
                  penuh: false,
                  onPressed: menyimpan ? null : () => Navigator.pop(ctx, false),
                ),
                TombolPos(
                  label: menyimpan ? 'Menyiapkan...' : 'Mulai Sekarang',
                  penuh: false,
                  onPressed: menyimpan
                      ? null
                      : () async {
                          if (!(formKey.currentState?.validate() ?? false)) {
                            return;
                          }
                          setLocal(() {
                            menyimpan = true;
                            galat = null;
                          });
                          try {
                            final db = ref.read(mesinLokalDbProvider);
                            await db.setupApotekLokal(
                              namaApotek: namaApotekCtrl.text.trim(),
                              alamat: alamatCtrl.text.trim(),
                              ownerUsername: usernameCtrl.text.trim(),
                              ownerNama: namaPemilikCtrl.text.trim(),
                              ownerSandi: sandiCtrl.text,
                              isiDataDemo: isiDemo,
                            );
                            await ref
                                .read(modeAplikasiProvider.notifier)
                                .aturModeLokal();
                            if (ctx.mounted) Navigator.pop(ctx, true);
                          } catch (e) {
                            setLocal(() {
                              menyimpan = false;
                              galat = 'Gagal menyiapkan basis data lokal: $e';
                            });
                          }
                        },
                ),
              ],
            );
          },
        );
      },
    );

    if (berhasil == true && mounted) {
      context.go('/masuk');
    }
  }

  Future<void> _bukaDialogServer() async {
    final formKey = GlobalKey<FormState>();
    final urlCtrl = TextEditingController(text: defaultApiBaseUrl);
    bool menguji = false;
    String? galat;
    String? info;

    final berhasil = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setLocal) {
            return AlertDialog(
              title: const Text('Hubungkan ke Server'),
              content: SizedBox(
                width: 400,
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Cocok jika apotek memakai beberapa HP/kasir sekaligus dengan server terpusat.',
                        style: TokenTipografi.keterangan,
                      ),
                      const SizedBox(height: TokenJarak.j3),
                      IsianTeksPos(
                        controller: urlCtrl,
                        label: 'Alamat Server *',
                        placeholder: 'http://192.168.1.10:3000/api/v1',
                        maxLength: 200,
                        keyboardType: TextInputType.url,
                        validator: ValidasiIsian.urlServer,
                      ),
                      if (galat != null) ...[
                        const SizedBox(height: TokenJarak.j2),
                        Text(
                          galat!,
                          style: TokenTipografi.keterangan
                              .copyWith(color: AppColors.danger),
                        ),
                      ],
                      if (info != null) ...[
                        const SizedBox(height: TokenJarak.j2),
                        Text(
                          info!,
                          style: TokenTipografi.keterangan
                              .copyWith(color: AppColors.primary),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TombolPos(
                  label: 'Batal',
                  jenis: JenisTombol.sekunder,
                  penuh: false,
                  onPressed: menguji ? null : () => Navigator.pop(ctx, false),
                ),
                TombolPos(
                  label: menguji ? 'Menguji...' : 'Uji & Simpan',
                  penuh: false,
                  onPressed: menguji
                      ? null
                      : () async {
                          if (!(formKey.currentState?.validate() ?? false)) {
                            return;
                          }
                          setLocal(() {
                            menguji = true;
                            galat = null;
                            info = null;
                          });
                          final raw = urlCtrl.text
                              .trim()
                              .replaceAll(RegExp(r'/+$'), '');
                          final base =
                              raw.endsWith('/api/v1') ? raw : '$raw/api/v1';
                          final healthUrl = base.replaceFirst(
                              RegExp(r'/api/v1$'), '/kesehatan');
                          try {
                            final dio = Dio(
                              BaseOptions(
                                connectTimeout: const Duration(seconds: 6),
                                receiveTimeout: const Duration(seconds: 6),
                              ),
                            );
                            await dio.get(healthUrl);
                            await ref
                                .read(modeAplikasiProvider.notifier)
                                .aturModeServer(base);
                            if (ctx.mounted) Navigator.pop(ctx, true);
                          } catch (_) {
                            setLocal(() {
                              menguji = false;
                              galat =
                                  'Server tidak dapat dijangkau. Periksa alamat atau koneksi, atau klik Simpan Tetap di bawah jika server dinyalakan nanti.';
                              info = null;
                            });
                          }
                        },
                ),
                if (galat != null)
                  TombolPos(
                    label: 'Simpan Tetap',
                    jenis: JenisTombol.sekunder,
                    penuh: false,
                    onPressed: () async {
                      if (!(formKey.currentState?.validate() ?? false)) return;
                      await ref
                          .read(modeAplikasiProvider.notifier)
                          .aturModeServer(urlCtrl.text.trim());
                      if (ctx.mounted) Navigator.pop(ctx, true);
                    },
                  ),
              ],
            );
          },
        );
      },
    );

    if (berhasil == true && mounted) {
      context.go('/masuk');
    }
  }

  Future<void> _bukaDialogPulihkan() async {
    final jsonCtrl = TextEditingController();
    bool memulihkan = false;
    String? galat;

    final berhasil = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setLocal) {
            return AlertDialog(
              title: const Text('Pulihkan dari File Cadangan'),
              content: SizedBox(
                width: 420,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(TokenJarak.j3),
                        decoration: BoxDecoration(
                          color: AppColors.warningBg,
                          borderRadius:
                              BorderRadius.circular(TokenRadius.kecil),
                          border: Border.all(color: const Color(0xFFFDE68A)),
                        ),
                        child: Text(
                          'Data di HP lama tidak akan ikut berubah. Gunakan satu HP saja agar data tidak terpisah.',
                          style: TokenTipografi.keterangan.copyWith(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: TokenJarak.j3),
                      Text(
                        'Tempel isi file cadangan (.pharmapos) di bawah ini:',
                        style: TokenTipografi.keterangan,
                      ),
                      const SizedBox(height: TokenJarak.j2),
                      TextField(
                        controller: jsonCtrl,
                        maxLines: 6,
                        decoration: const InputDecoration(
                          hintText: '{"format":"pharmapos_cadangan",...}',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      if (galat != null) ...[
                        const SizedBox(height: TokenJarak.j2),
                        Text(
                          galat!,
                          style: TokenTipografi.keterangan
                              .copyWith(color: AppColors.danger),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TombolPos(
                  label: 'Batal',
                  jenis: JenisTombol.sekunder,
                  penuh: false,
                  onPressed: memulihkan ? null : () => Navigator.pop(ctx, false),
                ),
                TombolPos(
                  label: memulihkan ? 'Memulihkan...' : 'Pulihkan Data',
                  penuh: false,
                  onPressed: memulihkan
                      ? null
                      : () async {
                          final raw = jsonCtrl.text.trim();
                          if (raw.isEmpty) {
                            setLocal(
                                () => galat = 'Isi cadangan tidak boleh kosong.');
                            return;
                          }
                          setLocal(() {
                            memulihkan = true;
                            galat = null;
                          });
                          try {
                            final db = ref.read(mesinLokalDbProvider);
                            await db.pulihkanPaketCadangan(raw);
                            await ref
                                .read(modeAplikasiProvider.notifier)
                                .aturModeLokal();
                            if (ctx.mounted) Navigator.pop(ctx, true);
                          } on FormatException catch (e) {
                            setLocal(() {
                              memulihkan = false;
                              galat = e.message;
                            });
                          } catch (e) {
                            setLocal(() {
                              memulihkan = false;
                              galat = 'File cadangan tidak valid: $e';
                            });
                          }
                        },
                ),
              ],
            );
          },
        );
      },
    );

    if (berhasil == true && mounted) {
      context.go('/masuk');
    }
  }

  @override
  Widget build(BuildContext context) {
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
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(TokenJarak.j5),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(
                      child: Hero(
                        tag: 'pharmapos_logo',
                        child: LogoPharmaPos(ukuran: 72, terbalik: true),
                      ),
                    ),
                    const SizedBox(height: TokenJarak.j4),
                    Text(
                      'Mulai Menggunakan PharmaPOS',
                      textAlign: TextAlign.center,
                      style: TokenTipografi.judul.copyWith(
                        color: Colors.white,
                        fontSize: 22,
                      ),
                    ),
                    const SizedBox(height: TokenJarak.j2),
                    Text(
                      'Pilih cara menjalankan aplikasi sesuai kebutuhan apotek Anda.',
                      textAlign: TextAlign.center,
                      style: TokenTipografi.dasar.copyWith(
                        color: Colors.white.withValues(alpha: 0.88),
                      ),
                    ),
                    const SizedBox(height: TokenJarak.j6),
                    _KartuPilihanMode(
                      ikon: LucideIcons.flaskConical,
                      judul: 'Coba Demo (1 Ketukan)',
                      deskripsi:
                          'Langsung buat Apotek Sehat Sentosa berisi data 3 bulan terakhir & 4 akun peran (Owner, Apoteker, Gudang, Kasir) tanpa isi formulir.',
                      badge: 'Siap Uji',
                      onTap: _cobaDemoLangsung,
                    ),
                    const SizedBox(height: TokenJarak.j3),
                    _KartuPilihanMode(
                      ikon: LucideIcons.smartphone,
                      judul: 'Pakai di Perangkat Ini (Offline)',
                      deskripsi:
                          'Langsung pakai tanpa server atau internet. Cocok untuk satu HP atau tablet di apotek.',
                      badge: 'Direkomendasikan',
                      onTap: _bukaWizardOffline,
                    ),
                    const SizedBox(height: TokenJarak.j3),
                    _KartuPilihanMode(
                      ikon: LucideIcons.server,
                      judul: 'Hubungkan ke Server',
                      deskripsi:
                          'Sambungkan ke server apotek agar beberapa perangkat bisa bekerja bersama dan tersinkron.',
                      onTap: _bukaDialogServer,
                    ),
                    const SizedBox(height: TokenJarak.j3),
                    _KartuPilihanMode(
                      ikon: LucideIcons.archiveRestore,
                      judul: 'Pulihkan dari File Cadangan',
                      deskripsi:
                          'Pindahkan data apotek dari perangkat lama menggunakan file cadangan .pharmapos.',
                      onTap: _bukaDialogPulihkan,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _KartuPilihanMode extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String deskripsi;
  final String? badge;
  final VoidCallback onTap;

  const _KartuPilihanMode({
    required this.ikon,
    required this.judul,
    required this.deskripsi,
    this.badge,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(TokenRadius.besar),
      child: InkWell(
        borderRadius: BorderRadius.circular(TokenRadius.besar),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(TokenJarak.j4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.primaryTint,
                  borderRadius: BorderRadius.circular(TokenRadius.sedang),
                ),
                child: Icon(ikon, color: AppColors.primary, size: 22),
              ),
              const SizedBox(width: TokenJarak.j3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          judul,
                          style: TokenTipografi.subjudul,
                        ),
                        if (badge != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primaryTint,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              badge!,
                              style: TokenTipografi.keterangan.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w700,
                                fontSize: 10,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      deskripsi,
                      style: TokenTipografi.keterangan
                          .copyWith(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: TokenJarak.j2),
              const Icon(LucideIcons.chevronRight,
                  color: AppColors.textMuted, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}
