import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pharmapos_mobile/app/komponen_v2.dart';
import 'package:pharmapos_mobile/inti/format.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  group('Helper format & label bahasa manusia (Fase 0)', () {
    test('formatTanggalPendek & formatBulanTahun & ISO helpers', () {
      final tgl = DateTime(2026, 12, 6);
      expect(formatTanggalPendek(tgl), '6 Des 2026');
      expect(formatBulanTahun(tgl), 'Desember 2026');
      expect(formatBulanTahun('2026-12'), 'Desember 2026');
      expect(formatIsoTanggal(tgl), '2026-12-06');
      expect(formatIsoBulan(tgl), '2026-12');
    });

    test('label bahasa manusia menghilangkan snake_case dan APA', () {
      expect(labelAlasanPengurangan('selisih_opname'), 'Selisih Opname');
      expect(labelAlasanPengurangan('rusak'), 'Barang Rusak');
      expect(labelAlasanPengurangan('retur_pbf'), 'Retur ke PBF');
      expect(labelStatus('siap_ditebus'), 'Siap Ditebus');
      expect(labelStatus('menunggu_ttd'), 'Menunggu Tanda Tangan');
      expect(labelGolongan('bebas_terbatas'), 'Bebas Terbatas');
      expect(labelCaraBayar('qris'), 'QRIS / E-Wallet');
      expect(labelPeran('apa'), 'Apoteker');
      expect(labelPeran('staf_gudang'), 'Staf Gudang');
    });
  });

  group('Widget komponen Fase 0 pada lebar 360px', () {
    testWidgets('KartuDaftar, ChipStatus, IsianJumlah, RingkasanHasil render rapi',
        (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      int qty = 2;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  BannerAntreanOffline(jumlah: 2, onKirimSekarang: () {}),
                  const SizedBox(height: 12),
                  KartuDaftar(
                    ikon: LucideIcons.fileMinus,
                    judul: 'Selisih Opname',
                    subjudul: '2 batch · Rp45.000',
                    meta: const ['PGJ-0001', 'Staf Gudang', '6 Des 2026'],
                    status: ChipStatus.dariKode('menunggu'),
                    onTap: () {},
                  ),
                  const SizedBox(height: 12),
                  StatefulBuilder(
                    builder: (_, setState) => IsianJumlah(
                      nilai: qty,
                      min: 1,
                      maks: 10,
                      satuan: 'strip',
                      onUbah: (v) => setState(() => qty = v),
                    ),
                  ),
                  const SizedBox(height: 12),
                  RingkasanHasil(
                    judul: 'Penerimaan Tersimpan',
                    subjudul: 'Faktur PBF berhasil dicatat',
                    daftarDampak: const [
                      DampakHasil(
                        teks: 'Stok Amoxicillin 500 mg +100 strip (batch B261206-01)',
                      ),
                    ],
                    labelUtama: 'Lihat Stok',
                    onUtama: () {},
                    labelSekunder: 'Selesai',
                    onSekunder: () {},
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.text('Selisih Opname'), findsOneWidget);
      expect(find.text('Menunggu'), findsOneWidget);
      expect(find.text('2 transaksi belum terkirim (offline)'), findsOneWidget);
      expect(find.text('Penerimaan Tersimpan'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
