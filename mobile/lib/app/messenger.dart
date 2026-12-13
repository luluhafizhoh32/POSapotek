import 'package:material_ui/material_ui.dart';

/// Kunci global ScaffoldMessenger agar snackbar bisa dibersihkan serentak
/// saat logout, berpindah tab utama, atau keluar dari layar aktif.
final kunciMessengerGlobal = GlobalKey<ScaffoldMessengerState>();
