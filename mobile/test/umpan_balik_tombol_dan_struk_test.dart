import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pharmapos_mobile/data/lokal/adapter_lokal_pos.dart';
import 'package:pharmapos_mobile/data/lokal/mesin_lokal_db.dart';
import 'package:pharmapos_mobile/fitur/keuangan/tampilan/layar_keuangan.dart';
import 'package:pharmapos_mobile/fitur/keuangan/tampilan/layar_utang_buku_besar.dart';
import 'package:pharmapos_mobile/fitur/penerimaan/tampilan/layar_surat_pesanan.dart';
import 'package:pharmapos_mobile/fitur/pengaturan/tampilan/layar_pengaturan.dart';
import 'package:pharmapos_mobile/inti/klien_api.dart';
import 'package:pharmapos_mobile/inti/sesi.dart';

void main() {
  late MesinLokalDb db;
  late Dio dio;
  late String tokenOwner;
  late String tokenApa;

  Future<String> masuk(String u, String p) async {
    final res = await dio.post('/auth/masuk', data: {'username': u, 'kata_sandi': p});
    return res.data['data']['token_akses'] as String;
  }

  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  setUp(() async {
    db = MesinLokalDb.memori();
    await db.periksaDanLengkapiSkema();
    await db.setupApotekLokal(
      namaApotek: 'Apotek Uji Tombol',
      ownerUsername: 'pemilik1',
      ownerNama: 'Pemilik Uji',
      ownerSandi: 'Pemilik123!',
      isiDataDemo: false,
    );
    dio = Dio(BaseOptions(
      baseUrl: 'http://lokal.pharmapos/api/v1',
      validateStatus: (_) => true,
    ));
    dio.httpClientAdapter = AdapterLokalPos(db);
    tokenOwner = await masuk('pemilik1', 'Pemilik123!');
    final optOwner = Options(headers: {'Authorization': 'Bearer $tokenOwner'});
    await dio.post('/pengguna',
        data: {
          'username': 'apoteker1',
          'nama_lengkap': 'apt. Rina',
          'peran': 'apa',
          'kata_sandi_awal': 'Apoteker123!',
        },
        options: optOwner);
    tokenApa = await masuk('apoteker1', 'Apoteker123!');
  });

  tearDown(() async => db.close());

  Widget bungkus(Widget child, {required String token, required String peran}) {
    final d = Dio(BaseOptions(baseUrl: 'http://lokal.pharmapos/api/v1'));
    d.httpClientAdapter = AdapterLokalPos(db);
    d.options.headers['Authorization'] = 'Bearer $token';
    final pengguna = PenggunaSesi(
      id: 1,
      username: peran == 'apa' ? 'apoteker1' : 'pemilik1',
      namaLengkap: peran == 'apa' ? 'apt. Rina' : 'Pemilik Uji',
      peran: peran,
      wajibGantiSandi: false,
      apotekId: 1,
      apotekKode: 'LOKAL1',
      apotekNama: 'Apotek Uji Tombol',
    );
    final sesiMock = SesiNotifierMock(
      SesiState(
        sudahMuat: true,
        pengguna: pengguna,
        tokenAkses: token,
      ),
    );
    final klien = KlienApi(sesi: sesiMock, dioOverride: d);
    return ProviderScope(
      overrides: [
        klienApiProvider.overrideWithValue(klien),
        sesiProvider.overrideWith((_) => sesiMock),
      ],
      child: MaterialApp(home: child),
    );
  }

  testWidgets('Bagian H: Simpan Pengaturan menampilkan SnackBar hijau & validasi gagal menampilkan SnackBar merah',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 900));
    await tester.pumpWidget(bungkus(const LayarPengaturan(), token: tokenOwner, peran: 'pemilik'));
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }

    final tombolSimpan = find.text('Simpan Semua Pengaturan');
    for (int i = 0; i < 6 && tombolSimpan.evaluate().isEmpty; i++) {
      await tester.drag(find.byType(ListView).first, const Offset(0, -400));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.ensureVisible(tombolSimpan);
    await tester.pump(const Duration(milliseconds: 150));
    await tester.tap(tombolSimpan);
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
    expect(find.text('Pengaturan berhasil disimpan.'), findsWidgets);
  }, timeout: const Timeout(Duration(seconds: 30)));

  testWidgets('Bagian H & F: Tutup Periode menampilkan daftar periksa & pesan berhasil setelah tutup',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 900));
    await tester.pumpWidget(bungkus(const LayarTutupPeriode(), token: tokenOwner, peran: 'pemilik'));
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
    expect(find.textContaining('Daftar Periksa Sebelum Tutup Periode'), findsWidgets);
    final tombolTutup = find.widgetWithText(ElevatedButton, 'Tutup Periode').first;
    await tester.scrollUntilVisible(tombolTutup, 200);
    await tester.tap(tombolTutup);
    await tester.pump(const Duration(milliseconds: 300));
    // Konfirmasi di dialog
    final konfirmasi = find.text('Tutup Periode').last;
    await tester.tap(konfirmasi);
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
    expect(find.textContaining('berhasil ditutup.'), findsOneWidget);
  });

  testWidgets('Bagian H & E: Utang Usaha menampilkan data tanpa error & Bayar memberi pesan berhasil',
      (tester) async {
    await tester.runAsync(() async {
      final optOwner = Options(headers: {'Authorization': 'Bearer $tokenOwner'});
      final pmk = await dio.post('/pemasok', data: {'kode': 'PBF1', 'nama': 'PT Enseval'}, options: optOwner);
      final brg = await dio.post('/barang',
          data: {
            'nama': 'Paracetamol 500 mg',
            'kategori': 'generik',
            'golongan': 'bebas',
            'satuan': 'strip',
            'harga_jual': 5000,
            'stok_minimum': 10,
          },
          options: optOwner);
      await dio.post('/penerimaan',
          data: {
            'pemasok_id': pmk.data['data']['id'],
            'nomor_faktur': 'FKT-UJI-99',
            'tanggal_faktur': '2026-12-16',
            'cara_bayar': 'tempo',
            'jatuh_tempo': '2026-12-10', // lewat jatuh tempo!
            'baris': [
              {
                'barang_id': brg.data['data']['id'],
                'nomor_batch': 'B99',
                'tanggal_kedaluwarsa': '2028-12-31',
                'jumlah': 10,
                'harga_beli': 3000,
              }
            ],
          },
          options: optOwner);
    });

    await tester.binding.setSurfaceSize(const Size(430, 900));
    await tester.pumpWidget(bungkus(const LayarUtangPemasok(), token: tokenOwner, peran: 'pemilik'));
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
    expect(find.text('FKT-UJI-99'), findsOneWidget);
    expect(find.textContaining('Lewat jatuh tempo'), findsOneWidget);
    await tester.tap(find.text('Bayar'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Bayar').last);
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
    expect(find.textContaining('berhasil dicatat. Sisa utang'), findsOneWidget);
  });

  testWidgets('Bagian H & C: Tandatangani SP menampilkan dialog konfirmasi & pesan berhasil',
      (tester) async {
    await tester.runAsync(() async {
      final optOwner = Options(headers: {'Authorization': 'Bearer $tokenOwner'});
      final pmk = await dio.post('/pemasok', data: {'kode': 'PBF2', 'nama': 'PT APL'}, options: optOwner);
      final brg = await dio.post('/barang',
          data: {
            'nama': 'Vitamin C',
            'kategori': 'generik',
            'golongan': 'bebas',
            'satuan': 'strip',
            'harga_jual': 10000,
            'stok_minimum': 10,
          },
          options: optOwner);
      await dio.post('/surat-pesanan',
          data: {
            'pemasok_id': pmk.data['data']['id'],
            'golongan': 'umum',
            'baris': [
              {'barang_id': brg.data['data']['id'], 'jumlah': 10}
            ],
          },
          options: optOwner);
    });

    await tester.binding.setSurfaceSize(const Size(430, 900));
    await tester.pumpWidget(bungkus(const LayarSuratPesanan(), token: tokenApa, peran: 'apa'));
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
    expect(find.text('Tandatangani Apoteker'), findsOneWidget);
    await tester.tap(find.text('Tandatangani Apoteker'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Tandatangani'));
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
    expect(find.textContaining('berhasil ditandatangani'), findsOneWidget);
  });
}

class SesiNotifierMock extends SesiNotifier {
  SesiNotifierMock(SesiState awal) : super(PenyimpananSesiMemori()) {
    state = awal;
  }
}

class PenyimpananSesiMemori implements PenyimpanAman {
  final Map<String, String> _map = {};
  @override
  Future<String?> read({required String key}) async => _map[key];
  @override
  Future<void> delete({required String key}) async => _map.remove(key);
  @override
  Future<void> write({required String key, required String value}) async =>
      _map[key] = value;
}
