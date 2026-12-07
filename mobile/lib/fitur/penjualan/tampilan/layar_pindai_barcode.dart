import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../../app/token.dart';

/// Layar pindai barcode dengan bingkai gelap transparan, garis animasi,
/// tombol senter, balik kamera, dan input kode manual.
class LayarPindaiBarcode extends StatefulWidget {
  /// Callback opsional untuk langsung memvalidasi & menambahkan barang.
  /// Kembalikan nama barang jika ditemukan, atau null jika tidak ditemukan.
  final Future<String?> Function(String kode)? onKodeTerpindai;

  const LayarPindaiBarcode({super.key, this.onKodeTerpindai});

  @override
  State<LayarPindaiBarcode> createState() => _LayarPindaiBarcodeState();
}

class _LayarPindaiBarcodeState extends State<LayarPindaiBarcode>
    with SingleTickerProviderStateMixin {
  MobileScannerController? _controller;
  late final AnimationController _animCtrl;
  bool _senterAktif = false;
  bool _sedangProses = false;
  String? _pesanStatus;
  bool _statusBerhasil = true;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
    if (!kIsWeb) {
      _controller = MobileScannerController(
        detectionSpeed: DetectionSpeed.normal,
        facing: CameraFacing.back,
      );
    }
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _prosesKode(String kode) async {
    final bersih = kode.trim();
    if (bersih.isEmpty || _sedangProses) return;
    setState(() {
      _sedangProses = true;
      _pesanStatus = null;
    });

    if (widget.onKodeTerpindai == null) {
      HapticFeedback.mediumImpact();
      if (mounted) Navigator.of(context).pop(bersih);
      return;
    }

    try {
      final namaBarang = await widget.onKodeTerpindai!(bersih);
      if (!mounted) return;
      if (namaBarang != null) {
        HapticFeedback.mediumImpact();
        setState(() {
          _statusBerhasil = true;
          _pesanStatus = '$namaBarang ditambahkan';
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$namaBarang ditambahkan ke keranjang'),
            backgroundColor: AppColors.success,
            duration: const Duration(seconds: 2),
          ),
        );
        await Future.delayed(const Duration(milliseconds: 900));
        if (mounted) setState(() => _sedangProses = false);
      } else {
        HapticFeedback.vibrate();
        setState(() {
          _statusBerhasil = false;
          _pesanStatus = 'Barang tidak ditemukan ($bersih). Pindai ulang atau ketik manual.';
          _sedangProses = false;
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _statusBerhasil = false;
        _pesanStatus = 'Gagal memeriksa barcode. Coba lagi.';
        _sedangProses = false;
      });
    }
  }

  Future<void> _bukaInputManual() async {
    final ctrl = TextEditingController();
    final kode = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Ketik Kode Barcode / Barang',
                style: TokenTipografi.subjudul),
            const SizedBox(height: 6),
            Text(
              'Masukkan angka di bawah barcode kemasan atau kode barang apotek.',
              style: TokenTipografi.keterangan,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              autofocus: true,
              maxLength: 30,
              textInputAction: TextInputAction.done,
              onSubmitted: (v) => Navigator.of(ctx).pop(v),
              decoration: const InputDecoration(
                counterText: '',
                hintText: 'Contoh: 899000100001 atau PCT500',
                prefixIcon: Icon(LucideIcons.barcode, size: 18),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.of(ctx).pop(ctrl.text),
                child: const Text('Cari & Tambahkan'),
              ),
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();
    if (kode != null && kode.trim().isNotEmpty) {
      await _prosesKode(kode);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Pindai Barcode'),
        actions: [
          if (!kIsWeb && _controller != null) ...[
            IconButton(
              onPressed: () {
                _controller?.toggleTorch();
                setState(() => _senterAktif = !_senterAktif);
              },
              icon: Icon(
                _senterAktif ? LucideIcons.zap : LucideIcons.zapOff,
                color: _senterAktif ? Colors.amber : Colors.white,
              ),
              tooltip: 'Senter',
            ),
            IconButton(
              onPressed: () => _controller?.switchCamera(),
              icon: const Icon(LucideIcons.switchCamera, color: Colors.white),
              tooltip: 'Ganti Kamera',
            ),
          ],
        ],
      ),
      body: kIsWeb
          ? _tampilanFallbackKamera(
              'Pemindai kamera tidak tersedia di versi Web. Gunakan tombol di bawah untuk mengetik kode barcode atau nama barang secara manual.',
            )
          : Stack(
              fit: StackFit.expand,
              children: [
                MobileScanner(
                  controller: _controller,
                  errorBuilder: (_, error, __) => _tampilanFallbackKamera(
                    'Izin kamera tidak aktif atau kamera tidak tersedia. Aktifkan izin kamera atau ketik kode barcode secara manual.',
                  ),
                  onDetect: (capture) {
                    if (_sedangProses) return;
                    final raw = capture.barcodes.firstOrNull?.rawValue;
                    if (raw != null && raw.isNotEmpty) {
                      _prosesKode(raw);
                    }
                  },
                ),
                // Overlay gelap dengan jendela pindai di tengah
                LayoutBuilder(
                  builder: (_, constraints) {
                    final lebarBingkai =
                        (constraints.maxWidth * 0.76).clamp(220.0, 320.0);
                    final tinggiBingkai =
                        (lebarBingkai * 0.62).clamp(150.0, 220.0);
                    return Stack(
                      children: [
                        ColorFiltered(
                          colorFilter: const ColorFilter.mode(
                            Color(0xA6000000),
                            BlendMode.srcOut,
                          ),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Container(
                                decoration: const BoxDecoration(
                                  color: Colors.black,
                                  backgroundBlendMode: BlendMode.dstOut,
                                ),
                              ),
                              Center(
                                child: Container(
                                  width: lebarBingkai,
                                  height: tinggiBingkai,
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Center(
                          child: SizedBox(
                            width: lebarBingkai,
                            height: tinggiBingkai,
                            child: Stack(
                              children: [
                                CustomPaint(
                                  size: Size(lebarBingkai, tinggiBingkai),
                                  painter: _PelukisSudutBingkai(),
                                ),
                                AnimatedBuilder(
                                  animation: _animCtrl,
                                  builder: (_, __) {
                                    final y = 14 +
                                        _animCtrl.value * (tinggiBingkai - 28);
                                    return Positioned(
                                      left: 14,
                                      right: 14,
                                      top: y,
                                      child: Container(
                                        height: 2.5,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF2DD4BF),
                                          borderRadius:
                                              BorderRadius.circular(4),
                                          boxShadow: const [
                                            BoxShadow(
                                              color: Color(0x992DD4BF),
                                              blurRadius: 8,
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
                // Petunjuk & status di bawah bingkai
                Positioned(
                  left: 20,
                  right: 20,
                  bottom: 28,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_pesanStatus != null) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: _statusBerhasil
                                ? AppColors.success
                                : AppColors.danger,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                _statusBerhasil
                                    ? LucideIcons.checkCircle2
                                    : LucideIcons.alertCircle,
                                color: Colors.white,
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _pesanStatus!,
                                  style: TokenTipografi.tabel.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      const Text(
                        'Arahkan barcode ke dalam bingkai',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _bukaInputManual,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.surface,
                            foregroundColor: AppColors.textPrimary,
                          ),
                          icon: const Icon(LucideIcons.keyboard, size: 18),
                          label: const Text('Ketik kode manual'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _tampilanFallbackKamera(String pesan) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 420),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: const BoxDecoration(
                  color: AppColors.primaryTint,
                  shape: BoxShape.circle,
                ),
                child: const Icon(LucideIcons.cameraOff,
                    size: 28, color: AppColors.primary),
              ),
              const SizedBox(height: 16),
              Text('Kamera Tidak Tersedia',
                  style: TokenTipografi.subjudul, textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Text(
                pesan,
                style: TokenTipografi.tabel
                    .copyWith(color: AppColors.textSecondary),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _bukaInputManual,
                  icon: const Icon(LucideIcons.keyboard, size: 18),
                  label: const Text('Ketik kode manual'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PelukisSudutBingkai extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF2DD4BF)
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    const len = 26.0;
    const r = 14.0;
    final w = size.width;
    final h = size.height;

    // Kiri atas
    canvas.drawPath(
      Path()
        ..moveTo(0, len)
        ..lineTo(0, r)
        ..quadraticBezierTo(0, 0, r, 0)
        ..lineTo(len, 0),
      paint,
    );
    // Kanan atas
    canvas.drawPath(
      Path()
        ..moveTo(w - len, 0)
        ..lineTo(w - r, 0)
        ..quadraticBezierTo(w, 0, w, r)
        ..lineTo(w, len),
      paint,
    );
    // Kiri bawah
    canvas.drawPath(
      Path()
        ..moveTo(0, h - len)
        ..lineTo(0, h - r)
        ..quadraticBezierTo(0, h, r, h)
        ..lineTo(len, h),
      paint,
    );
    // Kanan bawah
    canvas.drawPath(
      Path()
        ..moveTo(w - len, h)
        ..lineTo(w - r, h)
        ..quadraticBezierTo(w, h, w, h - r)
        ..lineTo(w, h - len),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
