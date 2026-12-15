import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import '../../../app/komponen.dart';
import '../../../app/token.dart';
import '../../../data/lokal/mesin_lokal_db.dart';
import '../../../inti/aturan_isian.dart';
import '../../../inti/klien_api.dart';
import '../../master/tampilan/layar_import_barang.dart';
import '../../penjualan/data/penjualan_repositori.dart';
import '../../../inti/mode_aplikasi.dart';
import '../../../inti/sesi.dart';

/// Kartu khusus Mode Lokal di layar Pengaturan (khusus Owner):
/// 1. Cadangkan & Pulihkan data (.pharmapos)
/// 2. Hubungkan ke Server (migrasi satu arah ke backend PostgreSQL)
class KartuModeLokalPengaturan extends ConsumerStatefulWidget {
  const KartuModeLokalPengaturan({super.key});

  @override
  ConsumerState<KartuModeLokalPengaturan> createState() =>
      _KartuModeLokalPengaturanState();
}

class _KartuModeLokalPengaturanState
    extends ConsumerState<KartuModeLokalPengaturan> {
  bool _sedangCadangkan = false;

  Future<void> _cadangkan() async {
    setState(() => _sedangCadangkan = true);
    try {
      final db = ref.read(mesinLokalDbProvider);
      final rawJson = await db.eksporPaketCadangan();
      final tgl = DateTime.now().toIso8601String().sliceSafe(10);
      final namaBerkas = 'cadangan-apotek-$tgl.pharmapos';

      if (kIsWeb) {
        await Clipboard.setData(ClipboardData(text: rawJson));
      } else {
        final bytes = Uint8List.fromList(utf8.encode(rawJson));
        final file = XFile.fromData(
          bytes,
          name: namaBerkas,
          mimeType: 'application/json',
        );
        await Share.shareXFiles(
          [file],
          subject: 'Cadangan Data PharmaPOS ($tgl)',
          text: 'Simpan berkas $namaBerkas di Google Drive, WhatsApp, atau komputer Anda.',
        );
      }

      await ref.read(modeAplikasiProvider.notifier).catatCadanganSekarang();
      if (!mounted) return;
      await tampilkanDialogPos<void>(
        context: context,
        judul: 'Cadangan Berhasil Dibuat',
        isi: Text(
          kIsWeb
              ? 'Isi berkas cadangan telah disalin ke papan klip (clipboard). Simpan ke berkas teks dengan akhiran .pharmapos di tempat yang aman.'
              : 'Berkas $namaBerkas siap dibagikan/disimpan. Pastikan Anda menyimpannya di tempat aman (mis. Google Drive).',
          style: TokenTipografi.dasar,
        ),
        tombol: [
          TombolPos(
            label: 'Selesai',
            penuh: false,
            onPressed: () => Navigator.pop(context),
          ),
        ],
      );
    } catch (e) {
      if (!mounted) return;
      await tampilkanDialogPos<void>(
        context: context,
        judul: 'Gagal Mencadangkan',
        isi: Text('$e', style: TokenTipografi.dasar),
        tombol: [
          TombolPos(
            label: 'Tutup',
            jenis: JenisTombol.sekunder,
            penuh: false,
            onPressed: () => Navigator.pop(context),
          ),
        ],
      );
    } finally {
      if (mounted) setState(() => _sedangCadangkan = false);
    }
  }

  Future<void> _pulihkan() async {
    final jsonCtrl = TextEditingController();
    bool memulihkan = false;
    String? galat;

    final berhasil = await showDialog<Map<String, int>>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setLocal) {
            return AlertDialog(
              title: const Text('Pulihkan Data (.pharmapos)'),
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
                          'Data di HP lama tidak akan ikut berubah. Gunakan satu HP saja agar data tidak terpisah. Seluruh data saat ini di perangkat ini akan diganti dengan isi berkas cadangan.',
                          style: TokenTipografi.keterangan.copyWith(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: TokenJarak.j3),
                      TextField(
                        controller: jsonCtrl,
                        maxLines: 6,
                        decoration: const InputDecoration(
                          hintText: 'Tempel isi berkas .pharmapos di sini...',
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
                  onPressed: memulihkan ? null : () => Navigator.pop(ctx),
                ),
                TombolPos(
                  label: memulihkan ? 'Memulihkan...' : 'Pulihkan',
                  penuh: false,
                  onPressed: memulihkan
                      ? null
                      : () async {
                          final raw = jsonCtrl.text.trim();
                          if (raw.isEmpty) {
                            setLocal(() =>
                                galat = 'Isi cadangan tidak boleh kosong.');
                            return;
                          }
                          setLocal(() {
                            memulihkan = true;
                            galat = null;
                          });
                          try {
                            final db = ref.read(mesinLokalDbProvider);
                            final ringkasan =
                                await db.pulihkanPaketCadangan(raw);
                            if (ctx.mounted) Navigator.pop(ctx, ringkasan);
                          } on FormatException catch (e) {
                            setLocal(() {
                              memulihkan = false;
                              galat = e.message;
                            });
                          } catch (e) {
                            setLocal(() {
                              memulihkan = false;
                              galat = 'Berkas cadangan tidak valid: $e';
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

    if (berhasil != null && mounted) {
      await tampilkanDialogPos<void>(
        context: context,
        judul: 'Pemulihan Berhasil',
        isi: Text(
          'Data apotek berhasil dipulihkan (${berhasil['barang'] ?? 0} barang, ${berhasil['batch_barang'] ?? 0} batch, ${berhasil['penjualan'] ?? 0} transaksi).',
          style: TokenTipografi.dasar,
        ),
        tombol: [
          TombolPos(
            label: 'Selesai',
            penuh: false,
            onPressed: () => Navigator.pop(context),
          ),
        ],
      );
    }
  }

  Future<void> _hubungkanKeServer() async {
    final formKey = GlobalKey<FormState>();
    final urlCtrl = TextEditingController(text: defaultApiBaseUrl);
    final usernameCtrl = TextEditingController(text: 'owner');
    final sandiCtrl = TextEditingController();
    bool memproses = false;
    String? galat;

    final hasil = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setLocal) {
            return AlertDialog(
              title: const Text('Hubungkan ke Server'),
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
                          'Seluruh data di perangkat ini akan dikirim sekali jalan ke apotek kosong di server. Data lokal tetap disimpan sebagai arsip cadangan.',
                          style: TokenTipografi.keterangan,
                        ),
                        const SizedBox(height: TokenJarak.j3),
                        IsianTeksPos(
                          controller: urlCtrl,
                          label: 'Alamat Server *',
                          placeholder: 'https://apotek.contoh.id/api/v1',
                          maxLength: 200,
                          keyboardType: TextInputType.url,
                          validator: ValidasiIsian.urlServer,
                        ),
                        const SizedBox(height: TokenJarak.j3),
                        IsianTeksPos(
                          controller: usernameCtrl,
                          label: 'Username Owner di Server *',
                          placeholder: 'owner',
                          maxLength: 32,
                          validator: ValidasiIsian.username,
                        ),
                        const SizedBox(height: TokenJarak.j3),
                        IsianKataSandi(
                          controller: sandiCtrl,
                          label: 'Kata Sandi Owner di Server *',
                          placeholder: 'Masukkan kata sandi',
                          cekKekuatan: false,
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
              ),
              actions: [
                TombolPos(
                  label: 'Batal',
                  jenis: JenisTombol.sekunder,
                  penuh: false,
                  onPressed: memproses ? null : () => Navigator.pop(ctx),
                ),
                TombolPos(
                  label: memproses ? 'Mengirim Data...' : 'Kirim & Hubungkan',
                  penuh: false,
                  onPressed: memproses
                      ? null
                      : () async {
                          if (!(formKey.currentState?.validate() ?? false)) {
                            return;
                          }
                          setLocal(() {
                            memproses = true;
                            galat = null;
                          });
                          try {
                            final rawUrl = urlCtrl.text
                                .trim()
                                .replaceAll(RegExp(r'/+$'), '');
                            final baseUrl = rawUrl.endsWith('/api/v1')
                                ? rawUrl
                                : '$rawUrl/api/v1';

                            final dioServer = Dio(
                              BaseOptions(
                                baseUrl: baseUrl,
                                connectTimeout: const Duration(seconds: 10),
                                receiveTimeout: const Duration(seconds: 30),
                                headers: {'Content-Type': 'application/json'},
                              ),
                            );

                            // 1. Uji koneksi server
                            await dioServer.get('/kesehatan');

                            // 2. Login Owner di server
                            final loginRes = await dioServer.post(
                              '/auth/masuk',
                              data: {
                                'username': usernameCtrl.text.trim(),
                                'kata_sandi': sandiCtrl.text,
                              },
                            );
                            final loginData =
                                loginRes.data['data'] as Map<String, dynamic>;
                            final tokenAkses =
                                loginData['token_akses'] as String;
                            final tokenSegar =
                                loginData['token_segar'] as String;
                            final penggunaServer = PenggunaSesi.dariJson(
                              loginData['pengguna'] as Map<String, dynamic>,
                            );

                            // 3. Kemas data lokal (.pharmapos) & kirim ke server
                            final db = ref.read(mesinLokalDbProvider);
                            final rawJson = await db.eksporPaketCadangan();
                            final payload =
                                jsonDecode(rawJson) as Map<String, dynamic>;

                            final imporRes = await dioServer.post(
                              '/impor/data-lokal',
                              data: payload,
                              options: Options(
                                headers: {
                                  'Authorization': 'Bearer $tokenAkses',
                                },
                              ),
                            );
                            final ringkasan = (imporRes.data['data']
                                ['ringkasan'] as Map<String, dynamic>);

                            // 4. Beralih ke Mode Server (basis data lokal tetap utuh sebagai arsip!)
                            await ref
                                .read(modeAplikasiProvider.notifier)
                                .aturModeServer(baseUrl);
                            await ref.read(sesiProvider.notifier).simpanMasuk(
                                  tokenAkses: tokenAkses,
                                  tokenSegar: tokenSegar,
                                  pengguna: penggunaServer,
                                );

                            if (ctx.mounted) Navigator.pop(ctx, ringkasan);
                          } on DioException catch (e) {
                            final msg = (e.response?.data is Map &&
                                    e.response?.data['galat'] is Map)
                                ? e.response!.data['galat']['pesan']?.toString()
                                : null;
                            setLocal(() {
                              memproses = false;
                              galat = msg ??
                                  'Tidak dapat terhubung ke server. Periksa alamat URL dan koneksi internet.';
                            });
                          } catch (e) {
                            setLocal(() {
                              memproses = false;
                              galat = 'Gagal memigrasi data: $e';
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

    if (hasil != null && mounted) {
      await tampilkanDialogPos<void>(
        context: context,
        judul: 'Terhubung ke Server!',
        isi: Text(
          'Migrasi selesai (${hasil['pemasok'] ?? 0} pemasok, ${hasil['barang'] ?? 0} barang, ${hasil['batch_barang'] ?? 0} batch, ${hasil['penjualan'] ?? 0} transaksi, ${hasil['jurnal'] ?? 0} jurnal). Aplikasi sekarang berjalan dalam Mode Server.',
          style: TokenTipografi.dasar,
        ),
        tombol: [
          TombolPos(
            label: 'Selesai',
            penuh: false,
            onPressed: () => Navigator.pop(context),
          ),
        ],
      );
    }
  }

  Future<void> _hapusDataContoh() async {
    final konfCtrl = TextEditingController();
    bool menghapus = false;
    String? galat;

    final selesai = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Hapus Data Contoh & Mulai dari Nol'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Tindakan ini akan menghapus semua barang, stok batch, pemasok, transaksi, jurnal, dan akun demo selain Pemilik. Ketik HAPUS untuk melanjutkan.',
                  style: TokenTipografi.keterangan,
                ),
                const SizedBox(height: TokenJarak.j3),
                TextField(
                  controller: konfCtrl,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Ketik HAPUS',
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
          actions: [
            TombolPos(
              label: 'Batal',
              jenis: JenisTombol.sekunder,
              penuh: false,
              onPressed: menghapus ? null : () => Navigator.pop(ctx, false),
            ),
            TombolPos(
              label: menghapus ? 'Menghapus...' : 'Hapus Semua',
              jenis: JenisTombol.bahaya,
              penuh: false,
              onPressed: menghapus
                  ? null
                  : () async {
                      if (konfCtrl.text.trim() != 'HAPUS') {
                        setLocal(() => galat = 'Ketik kata HAPUS dengan tepat.');
                        return;
                      }
                      setLocal(() {
                        menghapus = true;
                        galat = null;
                      });
                      try {
                        final k = ref.read(klienApiProvider);
                        await k.kirim(() => k.dio.post(
                              '/pengaturan/hapus-data-contoh',
                              data: {'konfirmasi': 'HAPUS'},
                            ));
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } catch (e) {
                        setLocal(() {
                          menghapus = false;
                          galat = 'Gagal menghapus data contoh: $e';
                        });
                      }
                    },
            ),
          ],
        ),
      ),
    );
    konfCtrl.dispose();

    if (selesai == true && mounted) {
      await tampilkanDialogPos<void>(
        context: context,
        judul: 'Data Contoh Dihapus',
        isi: const Text(
          'Seluruh data contoh telah dibersihkan. Anda sekarang bisa mulai mencatat barang, stok, dan transaksi apotek Anda dari nol.',
        ),
        tombol: [
          TombolPos(
            label: 'Selesai',
            penuh: false,
            onPressed: () => Navigator.pop(context),
          ),
        ],
      );
    }
  }

  Future<void> _isiUlangDataDemo() async {
    bool sedang = false;
    String? galat;
    final selesai = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Isi Ulang Data Demo (3 Bulan)?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Data demo lama akan dihapus lalu dibuat ulang untuk 3 bulan terakhir sampai hari ini (42 obat, PO, penjualan, resep, opname, beban, dan tutup periode).',
              ),
              if (sedang) ...[
                const SizedBox(height: TokenJarak.j3),
                const LinearProgressIndicator(),
                const SizedBox(height: 6),
                Text('Membuat riwayat transaksi 3 bulan terakhir...',
                    style: TokenTipografi.keterangan),
              ],
              if (galat != null) ...[
                const SizedBox(height: TokenJarak.j2),
                Text(galat!,
                    style: TokenTipografi.keterangan
                        .copyWith(color: AppColors.danger)),
              ],
            ],
          ),
          actions: [
            TombolPos(
              label: 'Batal',
              jenis: JenisTombol.sekunder,
              penuh: false,
              onPressed: sedang ? null : () => Navigator.pop(ctx),
            ),
            TombolPos(
              label: sedang ? 'Memproses...' : 'Buat Ulang Demo',
              penuh: false,
              onPressed: sedang
                  ? null
                  : () async {
                      setLocal(() {
                        sedang = true;
                        galat = null;
                      });
                      try {
                        final k = ref.read(klienApiProvider);
                        final res = await k.kirim(() =>
                            k.dio.post('/pengaturan/isi-ulang-data-demo'));
                        // Segarkan cache katalog barang agar golongan & stok terbaru tersimpan
                        await ref.read(penjualanRepositoriProvider).segarkanCacheBarang();
                        if (ctx.mounted) {
                          Navigator.pop(
                            ctx,
                            (res.data['data']?['ringkasan']
                                    as Map<String, dynamic>?) ??
                                <String, dynamic>{},
                          );
                        }
                      } catch (e) {
                        setLocal(() {
                          sedang = false;
                          galat = 'Gagal membuat ulang data demo: $e';
                        });
                      }
                    },
            ),
          ],
        ),
      ),
    );

    if (selesai != null && mounted) {
      final detik =
          (((selesai['durasi_ms'] as num?)?.toInt() ?? 0) / 1000.0)
              .toStringAsFixed(1);
      await tampilkanDialogPos<void>(
        context: context,
        judul: 'Data Demo 3 Bulan Siap ($detik dtk)',
        isi: Text(
          '• ${selesai['jumlah_barang'] ?? 30} obat · ${selesai['jumlah_transaksi'] ?? 0} transaksi · ${selesai['jumlah_resep'] ?? 0} resep (${selesai['jumlah_pasien_kronis'] ?? 10} pasien kronis)\n'
          '• Defekta: ${selesai['jumlah_defekta'] ?? 0} · Near-Expired: ${selesai['jumlah_near_expired'] ?? 0}\n'
          '• Utang PBF aktif: ${selesai['jumlah_utang_aktif'] ?? 0} · Prediksi stok AI: ${selesai['jumlah_forecast'] ?? 6} barang',
        ),
        tombol: [
          TombolPos(
            label: 'Selesai',
            penuh: false,
            onPressed: () => Navigator.pop(context),
          ),
        ],
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final modeState = ref.watch(modeAplikasiProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (modeState.adalahLokal) ...[
          const SizedBox(height: TokenJarak.j4),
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
                Text('Cadangkan & Pulihkan Data (Mode Lokal)',
                    style: TokenTipografi.subjudul),
                const SizedBox(height: TokenJarak.j2),
                Text(
                  'Data apotek disimpan di perangkat ini. Buat cadangan berkala (.pharmapos) agar data aman jika HP rusak atau berganti.',
                  style: TokenTipografi.keterangan,
                ),
                if (modeState.terakhirCadanganPada != null) ...[
                  const SizedBox(height: TokenJarak.j2),
                  Text(
                    'Cadangan terakhir: ${modeState.terakhirCadanganPada!.sliceSafe(10)}',
                    style: TokenTipografi.keterangan.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: TokenJarak.j3),
                TombolPos(
                  label: 'Cadangkan Data (.pharmapos)',
                  ikon: LucideIcons.download,
                  memuat: _sedangCadangkan,
                  onPressed: _cadangkan,
                ),
                const SizedBox(height: TokenJarak.j2),
                TombolPos(
                  label: 'Pulihkan dari File Cadangan',
                  ikon: LucideIcons.upload,
                  jenis: JenisTombol.sekunder,
                  onPressed: _pulihkan,
                ),
              ],
            ),
          ),
          const SizedBox(height: TokenJarak.j4),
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
                Text('Hubungkan ke Server', style: TokenTipografi.subjudul),
                const SizedBox(height: TokenJarak.j2),
                Text(
                  'Jika apotek sudah memiliki server dan ingin memakai beberapa HP/kasir sekaligus, kirim seluruh data lokal ke server di sini.',
                  style: TokenTipografi.keterangan,
                ),
                const SizedBox(height: TokenJarak.j3),
                TombolPos(
                  label: 'Pindahkan Data & Hubungkan ke Server',
                  ikon: LucideIcons.server,
                  jenis: JenisTombol.sekunder,
                  onPressed: _hubungkanKeServer,
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: TokenJarak.j4),
        Container(
          padding: const EdgeInsets.all(TokenJarak.j4),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(TokenRadius.sedang),
            border: Border.all(color: AppColors.danger.withValues(alpha: 0.35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Mulai dari Nol (Hapus Data Contoh)',
                  style: TokenTipografi.subjudul
                      .copyWith(color: AppColors.danger)),
              const SizedBox(height: TokenJarak.j2),
              Text(
                'Hapus seluruh data contoh (barang, batch, transaksi, jurnal, akun demo selain Pemilik) agar Anda bisa mulai mencatat data apotek asli.',
                style: TokenTipografi.keterangan,
              ),
              const SizedBox(height: TokenJarak.j3),
              TombolPos(
                label: 'Import Barang & Stok Awal (CSV)',
                ikon: LucideIcons.upload,
                jenis: JenisTombol.sekunder,
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                      builder: (_) => const LayarImportBarangCsv()),
                ),
              ),
              if (modeState.adalahLokal) ...[
                const SizedBox(height: TokenJarak.j2),
                TombolPos(
                  label: 'Isi Ulang Data Demo (3 Bulan)',
                  ikon: LucideIcons.flaskConical,
                  jenis: JenisTombol.sekunder,
                  onPressed: _isiUlangDataDemo,
                ),
              ],
              const SizedBox(height: TokenJarak.j2),
              TombolPos(
                label: 'Hapus Data Contoh & Mulai dari Nol',
                ikon: LucideIcons.trash2,
                jenis: JenisTombol.bahaya,
                onPressed: _hapusDataContoh,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

extension on String {
  String sliceSafe(int maxLen) => length <= maxLen ? this : substring(0, maxLen);
}
