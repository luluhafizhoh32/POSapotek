import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart' as fl;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart' as mui;
import 'package:material_ui/material_ui.dart';
import 'package:pharmapos_mobile/app/komponen.dart';
import 'package:pharmapos_mobile/app/tema.dart';
import 'package:pharmapos_mobile/fitur/master/tampilan/layar_form_barang.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  testWidgets(
    'Form Barang: Harga Jual & Harga Beli Referensi format 55555 -> 55.555 dan hitung margin benar',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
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
              home: const LayarFormBarang(),
            ),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 200));

      final rupiahFields = find.byType(IsianRupiahPos);
      expect(rupiahFields, findsNWidgets(2));

      final hargaJualField = find.descendant(
        of: rupiahFields.at(0),
        matching: find.byType(TextField),
      );
      final hargaBeliField = find.descendant(
        of: rupiahFields.at(1),
        matching: find.byType(TextField),
      );

      await tester.ensureVisible(hargaJualField);
      await tester.enterText(hargaJualField, '55555');
      await tester.pump();

      await tester.ensureVisible(hargaBeliField);
      await tester.enterText(hargaBeliField, '55555');
      await tester.pump();

      // Keduanya tampil 55.555 dan muncul peringatan margin <= 0%
      expect(find.text('55.555'), findsNWidgets(2));
      expect(find.textContaining('Harga jual lebih rendah atau sama'),
          findsOneWidget);

      // Ubah harga jual jadi 70000 -> tampil 70.000 & margin positif
      await tester.enterText(hargaJualField, '70000');
      await tester.pump();
      expect(find.text('70.000'), findsOneWidget);
      expect(find.textContaining('Estimasi margin: +26.0%'), findsOneWidget);
    },
    timeout: const Timeout(Duration(seconds: 30)),
  );
}
