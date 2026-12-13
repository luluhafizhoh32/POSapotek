import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pharmapos_mobile/app/komponen_v2.dart';
import 'package:pharmapos_mobile/app/token.dart';

void main() {
  testWidgets(
      'BarisKartuFilter: ketuk kartu memfilter daftar, ketuk ulang reset, tanpa chip dobel & tanpa overflow 320px 1.3x',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final semuaItem = [
      ('menunggu', 'Item Menunggu 1'),
      ('disahkan', 'Item Disahkan 1'),
      ('disahkan', 'Item Disahkan 2'),
      ('disahkan', 'Item Disahkan 3'),
      ('ditolak', 'Item Ditolak 1'),
    ];
    String? aktif;

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(1.3),
          ),
          child: Scaffold(
            body: StatefulBuilder(
              builder: (ctx, setLocal) {
                final tersaring = aktif == null
                    ? semuaItem
                    : semuaItem.where((e) => e.$1 == aktif).toList();
                return Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      BarisKartuFilter(
                        nilaiAktif: aktif,
                        totalSemua: semuaItem.length,
                        onPilih: (v) => setLocal(() => aktif = v),
                        item: [
                          ItemKartuFilter(
                            nilai: 'menunggu',
                            label: 'Menunggu',
                            jumlah: semuaItem
                                .where((e) => e.$1 == 'menunggu')
                                .length,
                            warna: AppColors.warning,
                            latar: AppColors.warningBg,
                          ),
                          ItemKartuFilter(
                            nilai: 'disahkan',
                            label: 'Disahkan',
                            jumlah: semuaItem
                                .where((e) => e.$1 == 'disahkan')
                                .length,
                            warna: AppColors.success,
                            latar: AppColors.successBg,
                          ),
                          ItemKartuFilter(
                            nilai: 'ditolak',
                            label: 'Ditolak',
                            jumlah: semuaItem
                                .where((e) => e.$1 == 'ditolak')
                                .length,
                            warna: AppColors.danger,
                            latar: AppColors.dangerBg,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ...tersaring.map((e) => Text(e.$2)),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );

    // Awal: tampil semua (5), tidak ada ChoiceChip dobel
    expect(find.byType(ChoiceChip), findsNothing);
    expect(find.text('Menampilkan semua (5)'), findsOneWidget);
    expect(find.text('Item Menunggu 1'), findsOneWidget);
    expect(find.text('Item Disahkan 1'), findsOneWidget);

    // Ketuk kartu Menunggu -> hanya 1 item tampil & muncul tombol Tampilkan semua
    await tester.tap(find.text('Menunggu'));
    await tester.pump();
    expect(find.text('Menampilkan: Menunggu (1)'), findsOneWidget);
    expect(find.text('· Tampilkan semua'), findsOneWidget);
    expect(find.text('Item Menunggu 1'), findsOneWidget);
    expect(find.text('Item Disahkan 1'), findsNothing);

    // Ketuk kartu Menunggu sekali lagi -> kembali ke semua
    await tester.tap(find.text('Menunggu'));
    await tester.pump();
    expect(find.text('Menampilkan semua (5)'), findsOneWidget);
    expect(find.text('Item Disahkan 1'), findsOneWidget);

    // Ketuk Disahkan lalu ketuk Tampilkan semua
    await tester.tap(find.text('Disahkan'));
    await tester.pump();
    expect(find.text('Menampilkan: Disahkan (3)'), findsOneWidget);
    expect(find.text('Item Menunggu 1'), findsNothing);

    await tester.tap(find.text('· Tampilkan semua'));
    await tester.pump();
    expect(find.text('Menampilkan semua (5)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
