import 'dart:convert';
import 'dart:typed_data';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:dio/dio.dart';
import 'package:flutter_localizations/flutter_localizations.dart' as fl;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart' as mui;
import 'package:material_ui/material_ui.dart';
import 'package:pharmapos_mobile/app/komponen_v2.dart';
import 'package:pharmapos_mobile/app/tema.dart';
import 'package:pharmapos_mobile/fitur/ai/tampilan/layar_cek_interaksi_ai.dart';
import 'package:pharmapos_mobile/inti/draf_form.dart';
import 'package:pharmapos_mobile/inti/klien_api.dart';
import 'package:pharmapos_mobile/inti/sesi.dart';

class _PenyimpanMemori implements PenyimpanAman {
  final Map<String, String> data = {};
  @override
  Future<String?> read({required String key}) async => data[key];
  @override
  Future<void> write({required String key, required String value}) async =>
      data[key] = value;
  @override
  Future<void> delete({required String key}) async => data.remove(key);
}

class _AdapterKosong implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async =>
      ResponseBody.fromString(
        jsonEncode({'data': <dynamic>[], 'meta': {'total': 0}}),
        200,
        headers: {
          Headers.contentTypeHeader: ['application/json']
        },
      );
  @override
  void close({bool force = false}) {}
}

class _HostTabUji extends StatefulWidget {
  const _HostTabUji();
  @override
  State<_HostTabUji> createState() => _HostTabUjiState();
}

class _HostTabUjiState extends State<_HostTabUji> {
  int _idx = 0;

  @override
  Widget build(BuildContext context) {
    return ResponsiveScaffold(
      indeksAktif: _idx,
      onPilihTab: (i) => setState(() => _idx = i),
      namaApotek: 'Apotek Uji Draf',
      labelPeran: 'Apoteker',
      tabs: const [
        ItemNavigasiPos(
          label: 'Cek AI',
          ikon: LucideIcons.sparkles,
          layar: LayarCekInteraksiAi(),
        ),
        ItemNavigasiPos(
          label: 'Tab Lain',
          ikon: LucideIcons.info,
          layar: Scaffold(body: Center(child: Text('Halaman Tab Lain'))),
        ),
      ],
    );
  }
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  testWidgets(
    'Isian form Cek AI tetap bertahan saat pindah tab (IndexedStack) dan bersih saat logout',
    (tester) async {
      final penyimpan = _PenyimpanMemori();
      final drafNotifier = DrafFormNotifier(penyimpan);
      final sesi = SesiNotifier(_PenyimpanMemori());
      final dio = Dio(BaseOptions(baseUrl: 'http://fake/api/v1'))
        ..httpClientAdapter = _AdapterKosong();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            drafFormProvider.overrideWith((_) => drafNotifier),
            sesiProvider.overrideWith((_) => sesi),
            klienApiProvider
                .overrideWithValue(KlienApi(sesi: sesi, dioOverride: dio)),
          ],
          child: MediaQuery(
            data: const MediaQueryData(
              size: Size(393, 852),
              disableAnimations: true,
            ),
            child: MaterialApp(
              theme: bangunTemaPos(),
              localizationsDelegates: const [
                mui.GlobalMaterialLocalizations.delegate,
                fl.GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
                mui.DefaultMaterialLocalizations.delegate,
              ],
              home: const _HostTabUji(),
            ),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 200));

      // 1. Isi nama pasien di tab Cek AI
      final kolomPasien = find.byType(TextFormField).first;
      await tester.enterText(kolomPasien, 'Siti Rahma');
      await tester.pump(const Duration(milliseconds: 100));
      expect(drafNotifier.state.cekAi.namaPasien, 'Siti Rahma');

      // 2. Pindah ke Tab Lain
      await tester.tap(find.text('Tab Lain'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Halaman Tab Lain'), findsOneWidget);

      // 3. Kembali ke tab Cek AI -> isian "Siti Rahma" HARUS masih ada!
      await tester.tap(find.text('Cek AI'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Siti Rahma'), findsOneWidget);

      // 4. Logout menghapus semua draf -> pengguna berikutnya tidak melihat draf lama
      await drafNotifier.hapusSemuaDraf();
      expect(drafNotifier.state.cekAi.adaIsi, isFalse);
      expect(penyimpan.data, isEmpty);
    },
    timeout: const Timeout(Duration(seconds: 30)),
  );
}
