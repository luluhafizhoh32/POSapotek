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
import 'package:pharmapos_mobile/app/router.dart';
import 'package:pharmapos_mobile/app/tema.dart';
import 'package:pharmapos_mobile/inti/drift_db.dart';
import 'package:pharmapos_mobile/inti/klien_api.dart';
import 'package:pharmapos_mobile/inti/mode_aplikasi.dart';
import 'package:pharmapos_mobile/inti/sesi.dart';

class _PenyimpanMemoriMap implements PenyimpanAman {
  final Map<String, String> data;
  _PenyimpanMemoriMap([Map<String, String>? awal]) : data = Map.of(awal ?? {});

  @override
  Future<String?> read({required String key}) async => data[key];

  @override
  Future<void> write({required String key, required String value}) async {
    data[key] = value;
  }

  @override
  Future<void> delete({required String key}) async {
    data.remove(key);
  }
}

class _AdapterSesiMock implements HttpClientAdapter {
  final int statusAuthSaya;
  final bool offline;
  final Map<String, dynamic>? profilJson;

  _AdapterSesiMock({
    this.statusAuthSaya = 200,
    this.offline = false,
    this.profilJson,
  });

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (offline) {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
        message: 'Tidak ada koneksi internet',
      );
    }

    if (options.path.endsWith('/auth/saya')) {
      if (statusAuthSaya != 200) {
        return ResponseBody.fromString(
          jsonEncode({
            'galat': {'kode': 'TOKEN_TIDAK_VALID', 'pesan': 'Sesi berakhir.'}
          }),
          statusAuthSaya,
          headers: {
            Headers.contentTypeHeader: ['application/json']
          },
        );
      }
      return ResponseBody.fromString(
        jsonEncode({'data': profilJson}),
        200,
        headers: {
          Headers.contentTypeHeader: ['application/json']
        },
      );
    }

    if (options.path.endsWith('/auth/segarkan')) {
      return ResponseBody.fromString(
        jsonEncode({
          'galat': {'kode': 'TOKEN_TIDAK_VALID', 'pesan': 'Token segar ditolak.'}
        }),
        401,
        headers: {
          Headers.contentTypeHeader: ['application/json']
        },
      );
    }

    return ResponseBody.fromString(
      jsonEncode({
        'data': <dynamic>[],
        'meta': {'total': 0},
      }),
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json']
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Map<String, dynamic> _contohKasirJson() => {
      'id': 5,
      'username': 'kasir1',
      'nama_lengkap': 'Kasir Demo',
      'peran': 'kasir',
      'wajib_ganti_sandi': false,
      'apotek': {
        'id': 1,
        'kode': 'DEMO1',
        'nama': 'Apotek Demo KADIN Bengkalis',
      },
    };

Widget _bungkusApp({
  required BasisDataLokal db,
  required SesiNotifier sesi,
  required Dio dio,
}) {
  final modeNotifier = ModeAplikasiNotifier(
    _PenyimpanMemoriMap({'mode_aplikasi': 'server'}),
  );
  return ProviderScope(
    overrides: [
      basisDataLokalProvider.overrideWithValue(db),
      modeAplikasiProvider.overrideWith((_) => modeNotifier),
      sesiProvider.overrideWith((_) => sesi),
      klienApiProvider.overrideWithValue(KlienApi(sesi: sesi, dioOverride: dio)),
    ],
    child: Consumer(
      builder: (ctx, ref, _) {
        final router = ref.watch(routerProvider);
        return MediaQuery(
          data: const MediaQueryData(
            size: Size(400, 820),
            disableAnimations: true,
          ),
          child: MaterialApp.router(
            theme: bangunTemaPos(),
            localizationsDelegates: const [
              mui.GlobalMaterialLocalizations.delegate,
              fl.GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
              mui.DefaultMaterialLocalizations.delegate,
            ],
            routerConfig: router,
          ),
        );
      },
    ),
  );
}

Future<void> _tungguTransisi(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  testWidgets('1. Tanpa token -> berakhir di halaman Masuk tanpa tombol pilih peran',
      (tester) async {
    final db = BasisDataLokal.memori();
    final penyimpan = _PenyimpanMemoriMap();
    final sesi = SesiNotifier(penyimpan);
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost/api/v1'))
      ..httpClientAdapter = _AdapterSesiMock();

    await tester.pumpWidget(_bungkusApp(db: db, sesi: sesi, dio: dio));
    await _tungguTransisi(tester);

    expect(find.text('Masuk'), findsWidgets);
    expect(find.text('Gunakan akun yang terdaftar di apotek Anda'),
        findsOneWidget);
    // Pastikan pilihan peran cepat sudah dihapus demi keamanan
    expect(find.text('Masuk cepat sebagai:'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
    await db.close();
  });

  testWidgets('2. Token valid -> langsung ke tab peran tanpa melewati Masuk',
      (tester) async {
    final db = BasisDataLokal.memori();
    final profil = _contohKasirJson();
    final penyimpan = _PenyimpanMemoriMap({
      'token_akses': 'akses_valid',
      'token_segar': 'segar_valid',
      'pengguna_json': jsonEncode(profil),
    });
    final sesi = SesiNotifier(penyimpan);
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost/api/v1'))
      ..httpClientAdapter =
          _AdapterSesiMock(statusAuthSaya: 200, profilJson: profil);

    await tester.pumpWidget(_bungkusApp(db: db, sesi: sesi, dio: dio));
    await _tungguTransisi(tester);

    expect(find.text('Penjualan'), findsWidgets);
    expect(find.text('Ditahan'), findsWidgets);
    expect(find.text('Gunakan akun yang terdaftar di apotek Anda'),
        findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
    await db.close();
  });

  testWidgets('3. Token ditolak server (401) -> hapus token dan ke halaman Masuk',
      (tester) async {
    final db = BasisDataLokal.memori();
    final profil = _contohKasirJson();
    final penyimpan = _PenyimpanMemoriMap({
      'token_akses': 'akses_lama',
      'token_segar': 'segar_dicabut',
      'pengguna_json': jsonEncode(profil),
    });
    final sesi = SesiNotifier(penyimpan);
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost/api/v1'))
      ..httpClientAdapter = _AdapterSesiMock(statusAuthSaya: 401);

    await tester.pumpWidget(_bungkusApp(db: db, sesi: sesi, dio: dio));
    await _tungguTransisi(tester);

    expect(find.text('Gunakan akun yang terdaftar di apotek Anda'),
        findsOneWidget);
    expect(penyimpan.data['token_akses'], isNull);
    expect(penyimpan.data['token_segar'], isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
    await db.close();
  });

  testWidgets('4. Offline dengan sesi tersimpan -> tetap masuk & tampil banner Mode offline',
      (tester) async {
    final db = BasisDataLokal.memori();
    final profil = _contohKasirJson();
    final penyimpan = _PenyimpanMemoriMap({
      'token_akses': 'akses_valid',
      'token_segar': 'segar_valid',
      'pengguna_json': jsonEncode(profil),
    });
    final sesi = SesiNotifier(penyimpan);
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost/api/v1'))
      ..httpClientAdapter = _AdapterSesiMock(offline: true);

    await tester.pumpWidget(_bungkusApp(db: db, sesi: sesi, dio: dio));
    await _tungguTransisi(tester);

    expect(find.textContaining('Mode offline'), findsOneWidget);
    expect(find.text('Penjualan'), findsWidgets);
    expect(penyimpan.data['token_akses'], 'akses_valid');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
    await db.close();
  });

  testWidgets('5. Logout menghapus token dan mengarahkan kembali ke halaman Masuk',
      (tester) async {
    final db = BasisDataLokal.memori();
    final profil = _contohKasirJson();
    final penyimpan = _PenyimpanMemoriMap({
      'token_akses': 'akses_valid',
      'token_segar': 'segar_valid',
      'pengguna_json': jsonEncode(profil),
    });
    final sesi = SesiNotifier(penyimpan);
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost/api/v1'))
      ..httpClientAdapter =
          _AdapterSesiMock(statusAuthSaya: 200, profilJson: profil);

    await tester.pumpWidget(_bungkusApp(db: db, sesi: sesi, dio: dio));
    await _tungguTransisi(tester);

    // Hapus sesi (logout)
    await sesi.hapusSesi();
    await _tungguTransisi(tester);

    expect(find.text('Gunakan akun yang terdaftar di apotek Anda'),
        findsOneWidget);
    expect(penyimpan.data['token_akses'], isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
    await db.close();
  });
}
