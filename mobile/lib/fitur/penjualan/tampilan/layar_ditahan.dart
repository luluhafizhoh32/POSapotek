import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import '../../../app/komponen_v2.dart';
import '../../../app/token.dart';
import '../../../inti/drift_db.dart';
import '../../../inti/format.dart';
import '../state/ditahan_provider.dart';

class LayarDitahan extends ConsumerStatefulWidget {
  final VoidCallback? onLanjutkanKeKasir;
  const LayarDitahan({super.key, this.onLanjutkanKeKasir});

  @override
  ConsumerState<LayarDitahan> createState() => _LayarDitahanState();
}

class _LayarDitahanState extends ConsumerState<LayarDitahan> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(ditahanProvider.notifier).muat());
  }

  Future<void> _lanjutkan(KeranjangDitahan item) async {
    final items = await ref.read(ditahanProvider.notifier).ambilDanHapus(item);
    ref.read(keranjangDipulihkanProvider.notifier).state = items;
    widget.onLanjutkanKeKasir?.call();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Transaksi "${item.label}" dilanjutkan ke keranjang.'),
        ),
      );
    }
  }

  Future<void> _hapus(KeranjangDitahan item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Transaksi Ditahan?'),
        content: Text(
          'Keranjang "${item.label}" (${item.jumlahItem} item) akan dihapus. Stok tidak berubah karena transaksi belum dibayar.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(ditahanProvider.notifier).hapus(item.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final daftar = ref.watch(ditahanProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Transaksi Ditahan')),
      body: PageContainer(
        child: daftar.isEmpty
            ? KeadaanKosong(
                ikon: LucideIcons.pauseCircle,
                judul: 'Belum ada transaksi ditahan',
                deskripsi:
                    'Tekan tombol "Tahan" di keranjang kasir saat pelanggan ingin mengambil obat tambahan atau menunda pembayaran.',
                labelAksi: widget.onLanjutkanKeKasir != null
                    ? 'Kembali ke Kasir'
                    : null,
                onAksi: widget.onLanjutkanKeKasir,
              )
            : ListView.separated(
                itemCount: daftar.length,
                separatorBuilder: (_, __) =>
                    const SizedBox(height: TokenJarak.j3),
                itemBuilder: (_, i) {
                  final d = daftar[i];
                  List<dynamic> decoded = const [];
                  try {
                    decoded = jsonDecode(d.payloadJson) as List<dynamic>;
                  } catch (e) {
                    // Fallback jika payload keranjang ditahan lama tidak valid JSON
                    debugPrint('Gagal parse payload keranjang ditahan: $e');
                  }
                  final ringkasanObat = decoded
                      .take(3)
                      .map((e) =>
                          '${e['nama']} ×${(e['jumlah'] as num).toInt()}')
                      .join(', ');
                  final sisa = decoded.length > 3
                      ? ' +${decoded.length - 3} lainnya'
                      : '';

                  return KartuDaftar(
                    ikon: LucideIcons.shoppingBag,
                    warnaIkon: AppColors.warning,
                    latarIkon: AppColors.warningBg,
                    judul: d.label,
                    subjudul: '$ringkasanObat$sisa',
                    meta: [
                      '${d.jumlahItem} item',
                      formatRupiah(d.totalEstimasi),
                      formatTanggalJam(d.dibuatPada),
                    ],
                    status: const ChipStatus(
                      label: 'Ditahan',
                      varian: VarianStatus.warning,
                      padat: true,
                    ),
                    tampilPanah: false,
                    onTap: () => _lanjutkan(d),
                    bawah: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _hapus(d),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.danger,
                              side: const BorderSide(color: AppColors.danger),
                            ),
                            icon: const Icon(LucideIcons.trash2, size: 16),
                            label: const Text('Hapus'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: FilledButton.icon(
                            onPressed: () => _lanjutkan(d),
                            icon: const Icon(LucideIcons.play, size: 16),
                            label: const Text('Lanjutkan'),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
      ),
    );
  }
}
