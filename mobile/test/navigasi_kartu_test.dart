import 'dart:convert';
import 'dart:typed_data';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:dio/dio.dart';
import 'package:flutter_localizations/flutter_localizations.dart' as fl;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart' as mui;
import 'package:material_ui/material_ui.dart';
import 'package:pharmapos_mobile/app/tema.dart';
import 'package:pharmapos_mobile/fitur/laporan/tampilan/layar_laporan.dart';
import 'package:pharmapos_mobile/inti/klien_api.dart';
import 'package:pharmapos_mobile/inti/mode_aplikasi.dart';
import 'package:pharmapos_mobile/inti/sesi.dart';

class _PenyimpanMemori implements PenyimpanAman {
  final Map<String, String> data;
  _PenyimpanMemori([Map<String, String>? awal]) : data = Map.of(awal ?? {});
  @override
  Future<String?> read({required String key}) async => data[key];
  @override
  Future<void> write({required String key, required String value}) async =>
      data[key] = value;
  @override
  Future<void> delete({required String key}) async => data.remove(key);
}

class _AdapterNavigasiFake implements HttpClientAdapter {
  ResponseBody _ok(Object body) => ResponseBody.fromString(
        jsonEncode(body),
        200,
        headers: {
          Headers.contentTypeHeader: ['application/json']
        },
      );

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final p = options.path;
    if (p.contains('/ringkasan')) {
      return _ok({
        'data': {
          'omzet_hari_ini': 1500000,
          'jumlah_transaksi_hari_ini': 12,
          'pengajuan_menunggu': 1,
          'near_expired_batch': 2,
          'defekta_barang': 3,
        },
      });
    }
    if (p.contains('/ai/insight')) {
      return _ok({
        'data': {
          'ringkasan': {'laba_bulan_ini': 4200000},
          'tren_7_hari': [
            {'tanggal': '2026-12-09', 'label': 'Rab', 'omzet': 850000, 'transaksi': 7},
            {'tanggal': '2026-12-10', 'label': 'Kam', 'omzet': 1500000, 'transaksi': 12},
          ],
          'distribusi_pembayaran': [
            {'cara_bayar': 'tunai', 'label': 'Tunai', 'persen': 70},
            {'cara_bayar': 'qris', 'label': 'QRIS', 'persen': 30},
          ],
        },
      });
    }
    if (p.contains('/laporan-keuangan/laba-rugi')) {
      return _ok({
        'data': {
          'periode': '2026-12',
          'total_pendapatan': 1500000,
          'total_hpp': 900000,
          'laba_kotor': 600000,
          'total_beban_operasional': 100000,
          'laba_bersih': 500000,
        },
      });
    }
    return _ok({'data': <dynamic>[], 'meta': {'total': 0}});
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  testWidgets(
    'Kartu Beranda Owner (Omzet, Laba, Grafik, Pengajuan) membuka halaman detail dan kembali dengan benar',
    (tester) async {
      final sesi = SesiNotifier(_PenyimpanMemori({
        'token_akses': 't',
        'token_segar': 's',
        'pengguna_json': jsonEncode({
          'id': 1,
          'username': 'owner',
          'nama_lengkap': 'Pemilik Uji',
          'peran': 'pemilik',
          'wajib_ganti_sandi': false,
          'apotek': {'id': 1, 'kode': 'A1', 'nama': 'Apotek Sehat Sentosa'},
        }),
      }));
      await sesi.muatAwal();
      final mode = ModeAplikasiNotifier(_PenyimpanMemori({'mode_aplikasi': 'lokal'}));
      await mode.muatAwal();
      final dio = Dio(BaseOptions(baseUrl: 'http://fake/api/v1'))
        ..httpClientAdapter = _AdapterNavigasiFake();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            modeAplikasiProvider.overrideWith((_) => mode),
            sesiProvider.overrideWith((_) => sesi),
            klienApiProvider.overrideWithValue(KlienApi(sesi: sesi, dioOverride: dio)),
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
              home: const LayarBerandaPemilik(),
            ),
          ),
        ),
      );

      Future<void> tunggu() async {
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));
      }

      await tunggu();

      // 1. Tekan kartu Omzet Hari Ini -> buka Riwayat Penjualan -> Kembali
      await tester.tap(find.text('Omzet Hari Ini'));
      await tunggu();
      expect(find.text('Riwayat Penjualan'), findsWidgets);
      await tester.tap(find.byTooltip('Kembali'));
      await tunggu();
      expect(find.text('Dashboard Pemilik'), findsOneWidget);

      // 2. Tekan kartu Laba Bulan Ini -> buka Keuangan (Laba Rugi) -> Kembali
      await tester.tap(find.text('Laba Bulan Ini'));
      await tunggu();
      expect(find.text('Laba Rugi'), findsWidgets);
      await tester.pageBack();
      await tunggu();
      expect(find.text('Dashboard Pemilik'), findsOneWidget);

      // 3. Tekan kartu Grafik Penjualan 7 Hari -> buka Detail Penjualan Harian -> Kembali
      await tester.tap(find.text('Grafik Penjualan 7 Hari Terakhir'));
      await tunggu();
      expect(find.text('Detail Penjualan Harian'), findsOneWidget);
      await tester.pageBack();
      await tunggu();
      expect(find.text('Dashboard Pemilik'), findsOneWidget);
    },
    timeout: const Timeout(Duration(seconds: 30)),
  );
}
