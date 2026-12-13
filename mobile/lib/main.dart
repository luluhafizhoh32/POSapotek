import 'dart:ui' show PlatformDispatcher;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart' as fl;
import 'package:material_ui/material_ui.dart' as mui;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'app/messenger.dart';
import 'app/router.dart';
import 'app/tema.dart';
import 'app/token.dart';
import 'inti/sesi.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Tangkap galat build widget agar tidak pernah tampil area kosong diam-diam
  ErrorWidget.builder = (FlutterErrorDetails details) {
    return Container(
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.dangerBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.4)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, color: AppColors.danger, size: 28),
          const SizedBox(height: 8),
          const Text(
            'Terjadi kesalahan saat menampilkan data',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            details.exceptionAsString(),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  };

  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
  };

  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    debugPrint('Galat tak tertangani PharmaPOS: $error\n$stack');
    return true;
  };

  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await initializeDateFormatting('id_ID', null);

  runApp(const ProviderScope(child: PosApotekApp()));
}

class PosApotekApp extends ConsumerStatefulWidget {
  const PosApotekApp({super.key});

  @override
  ConsumerState<PosApotekApp> createState() => _PosApotekAppState();
}

class _PosApotekAppState extends ConsumerState<PosApotekApp> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(sesiProvider.notifier).muatAwal());
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'PharmaPOS',
      scaffoldMessengerKey: kunciMessengerGlobal,
      debugShowCheckedModeBanner: false,
      theme: bangunTemaPos(),
      darkTheme: bangunTemaGelapPos(),
      themeMode: ThemeMode.light,
      locale: const Locale('id', 'ID'),
      supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
      localizationsDelegates: const [
        mui.GlobalMaterialLocalizations.delegate,
        fl.GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        mui.DefaultMaterialLocalizations.delegate,
      ],
      routerConfig: router,
    );
  }
}
