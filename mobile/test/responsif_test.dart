import 'dart:convert';
import 'dart:typed_data';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_localizations/flutter_localizations.dart' as fl;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart' as mui;
import 'package:material_ui/material_ui.dart';
import 'package:pharmapos_mobile/app/tema.dart';
import 'package:pharmapos_mobile/fitur/ai/tampilan/layar_ai_insight.dart';
import 'package:pharmapos_mobile/fitur/ai/tampilan/layar_cek_interaksi_ai.dart';
import 'package:pharmapos_mobile/fitur/auth/tampilan/layar_auth.dart';
import 'package:pharmapos_mobile/fitur/auth/tampilan/layar_mulai_mode.dart';
import 'package:pharmapos_mobile/fitur/auth/tampilan/layar_splash.dart';
import 'package:pharmapos_mobile/fitur/keuangan/tampilan/layar_keuangan.dart';
import 'package:pharmapos_mobile/fitur/laporan/tampilan/layar_laporan.dart';
import 'package:pharmapos_mobile/fitur/near_expired/tampilan/layar_near_expired.dart';
import 'package:pharmapos_mobile/fitur/notifikasi/tampilan/layar_notifikasi.dart';
import 'package:pharmapos_mobile/fitur/opname/tampilan/layar_opname.dart';
import 'package:pharmapos_mobile/fitur/penerimaan/tampilan/layar_penerimaan.dart';
import 'package:pharmapos_mobile/fitur/pengajuan/tampilan/layar_pengajuan.dart';
import 'package:pharmapos_mobile/fitur/pengaturan/tampilan/layar_pengaturan.dart';
import 'package:pharmapos_mobile/fitur/pengguna/tampilan/layar_pengguna.dart';
import 'package:pharmapos_mobile/fitur/penjualan/tampilan/layar_penjualan.dart';
import 'package:pharmapos_mobile/inti/drift_db.dart';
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

/// Adapter palsu instan (tanpa SQLite/jaringan) berisi data realistis + angka besar.
class _AdapterFakeResponsif implements HttpClientAdapter {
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
    if (p.contains('/barang')) {
      return _ok({
        'data': [
          {
            'id': 1,
            'kode': 'AMX500',
            'nama': 'Amoxicillin Trihydrate Kaplet 500 mg (Strip 10)',
            'kategori': 'generik',
            'golongan': 'keras',
            'satuan': 'strip',
            'harga_jual': 15000,
            'stok_minimum': 15,
            'stok_total': 90,
            'aktif': true,
          },
          {
            'id': 2,
            'kode': 'PCT500',
            'nama': 'Paracetamol 500 mg Forte Tablet',
            'kategori': 'generik',
            'golongan': 'bebas',
            'satuan': 'strip',
            'harga_jual': 10000,
            'stok_minimum': 20,
            'stok_total': 105,
            'aktif': true,
          },
        ],
      });
    }
    if (p.contains('/pemasok')) {
      return _ok({
        'data': [
          {
            'id': 1,
            'kode': 'PBF01',
            'nama': 'PT Bina San Prima Distribusi Farmasi Riau',
            'telepon': '081211112222',
            'alamat': 'Pekanbaru',
          },
        ],
      });
    }
    if (p.contains('/penjualan')) {
      return _ok({
        'data': [
          {
            'id': 1,
            'nomor': 'PJ-20261210-0001',
            'waktu': '2026-12-10T09:15:00+07:00',
            'cara_bayar': 'tunai',
            'total': 999999999,
            'uang_diterima': 999999999,
            'kembalian': 0,
            'kasir': {'id': 4, 'nama_lengkap': 'Kasir Demo'},
            'jumlah_item': 3,
            'ringkasan_obat': 'Amoxicillin 500 mg, Paracetamol +1 lainnya',
          },
        ],
      });
    }
    if (p.contains('/ringkasan')) {
      return _ok({
        'data': {
          'penjualan_hari_ini': 999999999,
          'jumlah_transaksi_hari_ini': 42,
          'margin_hari_ini': 185000000,
          'nilai_persediaan': 450000000,
          'near_expired_jumlah': 4,
          'defekta_jumlah': 3,
          'pengajuan_menunggu': 2,
        },
      });
    }
    if (p.contains('/laporan-keuangan/laba-rugi')) {
      return _ok({
        'data': {
          'periode': '2026-12',
          'pendapatan': 999999999,
          'hpp': 650000000,
          'laba_kotor': 349999999,
          'beban_operasional': 49999999,
          'laba_bersih': 300000000,
        },
      });
    }
    if (p.contains('/laporan-keuangan/neraca-saldo')) {
      return _ok({
        'data': {
          'periode': '2026-12',
          'total_debit': 999999999,
          'total_kredit': 999999999,
          'baris': [
            {'kode': '1110', 'nama': 'Kas', 'debit': 500000000, 'kredit': 0},
            {
              'kode': '1140',
              'nama': 'Persediaan Obat',
              'debit': 499999999,
              'kredit': 0
            },
            {
              'kode': '3110',
              'nama': 'Modal Pemilik',
              'debit': 0,
              'kredit': 999999999
            },
          ],
        },
      });
    }
    if (p.contains('/pengaturan')) {
      return _ok({
        'data': {
          'apotek': {
            'id': 1,
            'kode': 'LOKAL1',
            'nama': 'Apotek Responsif KADIN Bengkalis',
          },
          'batas_near_expired_hari': 90,
          'laporan_bulanan_tanggal': 3,
          'kepala_struk': 'Apotek KADIN Bengkalis',
          'kaki_struk': 'Terima kasih, semoga lekas sembuh',
          'bank_nama': 'Bank Riau Kepri',
          'bank_nomor_rekening': '1042008912',
          'bank_atas_nama': 'Apotek KADIN Bengkalis',
        },
      });
    }
    if (p.contains('/pengguna')) {
      return _ok({
        'data': [
          {
            'id': 1,
            'username': 'owner',
            'nama_lengkap': 'Budi Santoso Pemilik Apotek',
            'peran': 'pemilik',
            'aktif': true,
            'wajib_ganti_sandi': false,
          },
        ],
      });
    }
    if (p.contains('/near-expired')) {
      return _ok({
        'data': [
          {
            'batch_id': 1,
            'barang_nama': 'OBH Combi Batuk Berdahak 100 ml',
            'nomor_batch': 'B-2026-01',
            'tanggal_kedaluwarsa': '2027-01-05',
            'sisa_hari': 26,
            'stok': 12,
            'nilai': 180000,
          },
        ],
      });
    }
    if (p.contains('/opname/daftar-batch')) {
      return _ok({
        'data': [
          {
            'batch_id': 1,
            'nomor_batch': 'B-2026-01',
            'tanggal_kedaluwarsa': '2027-06-30',
            'stok_sistem': 25,
            'barang': {
              'id': 1,
              'kode': 'PCT500',
              'nama': 'Paracetamol 500 mg',
              'satuan': 'strip',
            },
          },
        ],
      });
    }
    if (p.contains('/pengajuan-pengurangan')) {
      return _ok({
        'data': [
          {
            'id': 1,
            'nomor': 'PGJ-20261210-001',
            'alasan': 'rusak',
            'status': 'menunggu',
            'dibuat_oleh_nama': 'Staf Gudang Demo',
            'jumlah_baris': 1,
            'nilai_total': 150000,
          },
        ],
      });
    }
    if (p.contains('/ai/insight')) {
      return _ok({
        'data': {
          'ringkasan': 'Penjualan stabil dengan 4 batch mendekati kedaluwarsa.',
          'rekomendasi': ['Prioritaskan penjualan OBH Combi batch B-2026-01.'],
          'prediksi_restok': [],
        },
      });
    }
    return _ok({'data': <dynamic>[], 'meta': {'total': 0}});
  }

  @override
  void close({bool force = false}) {}
}

SesiNotifier _buatSesiFake(String peran) {
  final nama = switch (peran) {
    'kasir' => 'Kasir Demo',
    'staf_gudang' => 'Staf Gudang Demo',
    'apa' => 'Apoteker Demo',
    _ => 'Budi Santoso',
  };
  final sesi = SesiNotifier(_PenyimpanMemori({
    'token_akses': 'token_fake',
    'token_segar': 'segar_fake',
    'pengguna_json': jsonEncode({
      'id': 1,
      'username': peran,
      'nama_lengkap': nama,
      'peran': peran,
      'wajib_ganti_sandi': false,
      'apotek': {
        'id': 1,
        'kode': 'LOKAL1',
        'nama': 'Apotek Responsif KADIN Bengkalis',
      },
    }),
  }));
  return sesi;
}

const _semuaUkuran = [
  Size(320, 568),
  Size(360, 640),
  Size(393, 852),
  Size(412, 915),
  Size(1280, 800),
];

const _semuaSkala = [1.0, 1.3];

late BasisDataLokal _dbAntreanShared;

Future<void> _ujiLayarTanpaOverflow(
  WidgetTester tester, {
  required String nama,
  required Widget Function() bangunLayar,
  required String peran,
  List<Size> ukuranList = _semuaUkuran,
  List<double> skalaList = _semuaSkala,
  bool ujiKeyboard = false,
}) async {
  final galatTerjadi = <String>[];
  final oldHandler = FlutterError.onError;
  FlutterError.onError = (details) {
    final msg = details.exceptionAsString();
    if (msg.contains('overflowed') || msg.contains('RenderFlex')) {
      final full = details.toString();
      galatTerjadi.add(full.length > 600 ? full.substring(0, 600) : full);
    }
  };

  try {
    final sesi = _buatSesiFake(peran);
    await sesi.muatAwal();
    final modeNotifier = ModeAplikasiNotifier(
      _PenyimpanMemori({'mode_aplikasi': 'lokal'}),
    );
    await modeNotifier.muatAwal();
    final dio = Dio(BaseOptions(baseUrl: 'http://fake/api/v1'))
      ..httpClientAdapter = _AdapterFakeResponsif();

    for (final ukuran in ukuranList) {
      for (final skala in skalaList) {
        final insetsList = ujiKeyboard && ukuran.width <= 420
            ? const [EdgeInsets.zero, EdgeInsets.only(bottom: 300)]
            : const [EdgeInsets.zero];

        for (final insets in insetsList) {
          galatTerjadi.clear();
          tester.view.physicalSize = ukuran;
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                basisDataLokalProvider.overrideWithValue(_dbAntreanShared),
                modeAplikasiProvider.overrideWith((_) => modeNotifier),
                sesiProvider.overrideWith((_) => sesi),
                klienApiProvider
                    .overrideWithValue(KlienApi(sesi: sesi, dioOverride: dio)),
              ],
              child: MediaQuery(
                data: MediaQueryData(
                  size: ukuran,
                  textScaler: TextScaler.linear(skala),
                  viewInsets: insets,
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
                  home: bangunLayar(),
                ),
              ),
            ),
          );

          await tester.pump(const Duration(milliseconds: 500));
          await tester.pump(const Duration(milliseconds: 500));

          expect(
            galatTerjadi,
            isEmpty,
            reason:
                'Overflow pada $nama @ ${ukuran.width.toInt()}x${ukuran.height.toInt()} skala=$skala keyboard=${insets.bottom > 0}:\n${galatTerjadi.join("\n")}',
          );
        }
      }
    }
  } finally {
    FlutterError.onError = oldHandler;
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
    _dbAntreanShared = BasisDataLokal.memori();
  });

  tearDownAll(() async {
    await _dbAntreanShared.close();
  });

  testWidgets(
    'Responsif Kasir (Penjualan & Riwayat)',
    (tester) async {
      await _ujiLayarTanpaOverflow(
        tester,
        nama: 'LayarPenjualan',
        bangunLayar: () => const LayarPenjualan(),
        peran: 'kasir',
        ujiKeyboard: true,
      );
      await _ujiLayarTanpaOverflow(
        tester,
        nama: 'LayarRiwayatPenjualan',
        bangunLayar: () => const LayarRiwayatPenjualan(),
        peran: 'kasir',
      );
    },
    timeout: const Timeout(Duration(seconds: 30)),
  );

  testWidgets(
    'Responsif Auth, Mulai Mode & Splash',
    (tester) async {
      await _ujiLayarTanpaOverflow(
        tester,
        nama: 'LayarMulaiMode',
        bangunLayar: () => const LayarMulaiMode(),
        peran: 'pemilik',
      );
      await _ujiLayarTanpaOverflow(
        tester,
        nama: 'LayarMasuk',
        bangunLayar: () => const LayarMasuk(),
        peran: 'pemilik',
        ujiKeyboard: true,
      );
      await _ujiLayarTanpaOverflow(
        tester,
        nama: 'LayarSplash',
        bangunLayar: () => const LayarSplash(navigasiOtomatis: false),
        peran: 'pemilik',
      );
    },
    timeout: const Timeout(Duration(seconds: 30)),
  );

  testWidgets(
    'Responsif Gudang (Penerimaan, Opname, Pengajuan)',
    (tester) async {
      await _ujiLayarTanpaOverflow(
        tester,
        nama: 'LayarPenerimaan',
        bangunLayar: () => const LayarPenerimaan(),
        peran: 'staf_gudang',
        ujiKeyboard: true,
      );
      await _ujiLayarTanpaOverflow(
        tester,
        nama: 'LayarOpname',
        bangunLayar: () => const LayarOpname(),
        peran: 'staf_gudang',
      );
      await _ujiLayarTanpaOverflow(
        tester,
        nama: 'LayarDaftarPengajuan',
        bangunLayar: () => const LayarDaftarPengajuan(),
        peran: 'staf_gudang',
      );
    },
    timeout: const Timeout(Duration(seconds: 30)),
  );

  testWidgets(
    'Responsif Apoteker (Cek AI & Near-Expired)',
    (tester) async {
      await _ujiLayarTanpaOverflow(
        tester,
        nama: 'LayarCekInteraksiAi',
        bangunLayar: () => const LayarCekInteraksiAi(),
        peran: 'apa',
        ujiKeyboard: true,
      );
      await _ujiLayarTanpaOverflow(
        tester,
        nama: 'LayarNearExpired',
        bangunLayar: () => const LayarNearExpired(),
        peran: 'apa',
      );
    },
    timeout: const Timeout(Duration(seconds: 30)),
  );

  testWidgets(
    'Responsif Owner (Beranda, Laporan, Keuangan, AI Insight, Pengaturan, Pengguna, Akun)',
    (tester) async {
      await _ujiLayarTanpaOverflow(
        tester,
        nama: 'LayarBerandaPemilik',
        bangunLayar: () => const LayarBerandaPemilik(),
        peran: 'pemilik',
      );
      await _ujiLayarTanpaOverflow(
        tester,
        nama: 'LayarLaporanOperasional',
        bangunLayar: () => const LayarLaporanOperasional(),
        peran: 'pemilik',
      );
      await _ujiLayarTanpaOverflow(
        tester,
        nama: 'LayarKeuangan',
        bangunLayar: () => const LayarKeuangan(),
        peran: 'pemilik',
      );
      await _ujiLayarTanpaOverflow(
        tester,
        nama: 'LayarAiInsight',
        bangunLayar: () => const LayarAiInsight(),
        peran: 'pemilik',
      );
      await _ujiLayarTanpaOverflow(
        tester,
        nama: 'LayarPengaturan',
        bangunLayar: () => const LayarPengaturan(),
        peran: 'pemilik',
        ujiKeyboard: true,
      );
      await _ujiLayarTanpaOverflow(
        tester,
        nama: 'LayarPengguna',
        bangunLayar: () => const LayarPengguna(),
        peran: 'pemilik',
      );
      await _ujiLayarTanpaOverflow(
        tester,
        nama: 'LayarAkun',
        bangunLayar: () => const LayarAkun(),
        peran: 'pemilik',
      );
    },
    timeout: const Timeout(Duration(seconds: 30)),
  );
}
