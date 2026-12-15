import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../../app/token.dart';

const _kanalPengaturan = MethodChannel('pharmapos/pengaturan_aplikasi');

/// Layar pindai barcode dengan dukungan Android & Web (HTTPS/localhost),
/// penanganan izin kamera + buka pengaturan, tombol senter, balik kamera,
/// dan input kode manual.
class LayarPindaiBarcode extends StatefulWidget {
  /// Callback opsional untuk langsung memvalidasi & menambahkan barang.
  /// Kembalikan nama barang jika ditemukan, atau null jika tidak ditemukan.
  final Future<String?> Function(String kode)? onKodeTerpindai;

  const LayarPindaiBarcode({super.key, this.onKodeTerpindai});

  @override
  State<LayarPindaiBarcode> createState() => _LayarPindaiBarcodeState();
}

class _LayarPindaiBarcodeState extends State<LayarPindaiBarcode>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  MobileScannerController? _controller;
  late final AnimationController _animCtrl;
  bool _senterAktif = false;
  bool _sedangProses = false;
  bool _sedangBukaPengaturan = false;
  String? _pesanStatus;
  bool _statusBerhasil = true;

  bool get _webTidakAman {
    if (!kIsWeb) return false;
    final uri = Uri.base;
    final host = uri.host.toLowerCase();
    final aman = uri.scheme == 'https' ||
        host == 'localhost' ||
        host == '127.0.0.1' ||
        host == '[::1]';
    return !aman;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!MediaQuery.of(context).disableAnimations) {
        _animCtrl.repeat(reverse: true);
      }
    });
    if (!_webTidakAman) {
      _controller = MobileScannerController(
        detectionSpeed: DetectionSpeed.normal,
        facing: CameraFacing.back,
        formats: const [
          BarcodeFormat.ean13,
          BarcodeFormat.ean8,
          BarcodeFormat.code128,
          BarcodeFormat.dataMatrix,
          BarcodeFormat.qrCode,
          BarcodeFormat.upcA,
          BarcodeFormat.upcE,
        ],
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _sedangBukaPengaturan &&
        _controller != null) {
      _sedangBukaPengaturan = false;
      _cobaNyalakanKamera();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _animCtrl.dispose();
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _cobaNyalakanKamera() async {
    if (_controller == null) return;
    try {
      await _controller!.start();
      if (mounted) setState(() {});
    } catch (e) {
      // Kamera mungkin tidak tersedia di emulator/pengujian; pengguna bisa input barcode manual
      debugPrint('Gagal memulai kamera pemindai barcode: $e');
    }
  }

  Future<void> _bukaPengaturanAplikasi() async {
    _sedangBukaPengaturan = true;
    try {
      await _kanalPengaturan.invokeMethod<void>('bukaPengaturan');
    } catch (_) {
      _sedangBukaPengaturan = false;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Buka Pengaturan HP → Aplikasi → PharmaPOS → Izin → aktifkan Kamera.',
          ),
        ),
      );
    }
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
          _pesanStatus =
              'Barang tidak ditemukan ($bersih). Pindai ulang atau ketik manual.';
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
          if (_controller != null) ...[
            if (!kIsWeb)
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
      body: _webTidakAman
          ? _tampilanFallbackKamera(
              judul: 'Kamera Butuh HTTPS atau Localhost',
              pesan:
                  'Kamera hanya bisa dipakai lewat alamat https atau localhost. Saat ini halaman dibuka lewat http biasa, silakan ketik kode barcode secara manual.',
              tampilTombolIzin: false,
            )
          : Stack(
              fit: StackFit.expand,
              children: [
                MobileScanner(
                  controller: _controller,
                  errorBuilder: (_, error, __) {
                    final ditolak = error.errorCode ==
                        MobileScannerErrorCode.permissionDenied;
                    return _tampilanFallbackKamera(
                      judul: ditolak
                          ? 'Izin Kamera Diperlukan'
                          : 'Kamera Tidak Tersedia',
                      pesan: ditolak
                          ? 'PharmaPOS butuh kamera untuk memindai barcode obat dan memfoto faktur. Ketuk "Izinkan Kamera" atau buka pengaturan aplikasi.'
                          : 'Kamera gagal dinyalakan (${error.errorDetails?.message ?? error.errorCode.name}). Coba lagi atau ketik kode barcode secara manual.',
                      tampilTombolIzin: true,
                      tampilPengaturan: !kIsWeb && ditolak,
                    );
                  },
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
                        (constraints.maxWidth * 0.76).clamp(200.0, 320.0);
                    final tinggiBingkai =
                        (lebarBingkai * 0.62).clamp(140.0, 220.0);
                    return IgnorePointer(
                      child: Stack(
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
                                          _animCtrl.value *
                                              (tinggiBingkai - 28);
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
                      ),
                    );
                  },
                ),
                // Petunjuk & status di bawah bingkai
                Positioned(
                  left: 20,
                  right: 20,
                  bottom: 24,
                  child: SafeArea(
                    top: false,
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
                        const SizedBox(height: 14),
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
                ),
              ],
            ),
    );
  }

  Widget _tampilanFallbackKamera({
    required String judul,
    required String pesan,
    bool tampilTombolIzin = false,
    bool tampilPengaturan = false,
  }) {
    return Center(
      child: SingleChildScrollView(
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
              Text(judul,
                  style: TokenTipografi.subjudul, textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Text(
                pesan,
                style: TokenTipografi.tabel
                    .copyWith(color: AppColors.textSecondary),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              if (tampilTombolIzin) ...[
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _cobaNyalakanKamera,
                    icon: const Icon(LucideIcons.camera, size: 18),
                    label: const Text('Izinkan Kamera'),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              if (tampilPengaturan) ...[
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _bukaPengaturanAplikasi,
                    icon: const Icon(LucideIcons.settings, size: 18),
                    label: const Text('Buka Pengaturan'),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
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

    canvas.drawPath(
      Path()
        ..moveTo(0, len)
        ..lineTo(0, r)
        ..quadraticBezierTo(0, 0, r, 0)
        ..lineTo(len, 0),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(w - len, 0)
        ..lineTo(w - r, 0)
        ..quadraticBezierTo(w, 0, w, r)
        ..lineTo(w, len),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, h - len)
        ..lineTo(0, h - r)
        ..quadraticBezierTo(0, h, r, h)
        ..lineTo(len, h),
      paint,
    );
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
