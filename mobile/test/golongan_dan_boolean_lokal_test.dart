import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show Variable, driftRuntimeOptions;
import 'package:flutter_localizations/flutter_localizations.dart' as fl;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart' as mui;
import 'package:material_ui/material_ui.dart';
import 'package:pharmapos_mobile/app/tema.dart';
import 'package:pharmapos_mobile/data/lokal/adapter_lokal_pos.dart';
import 'package:pharmapos_mobile/data/lokal/mesin_lokal_db.dart';
import 'package:pharmapos_mobile/fitur/pengguna/tampilan/layar_pengguna.dart';
import 'package:pharmapos_mobile/fitur/penjualan/data/penjualan_repositori.dart';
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

void main() {
  late MesinLokalDb db;
  late BasisDataLokal dbCache;
  late AdapterLokalPos adapter;
  late Dio dioOwner;
  late Dio dioKasir;
  late PenggunaSesi penggunaOwner;
  late PenggunaSesi penggunaKasir;
  late String tokenOwner;
  late String tokenKasir;

  setUpAll(() async {
    await initializeDateFormatting('id_ID');
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  setUp(() async {
    db = MesinLokalDb.memori();
    dbCache = BasisDataLokal.memori();
    final apotekId = await db.setupApotekLokal(
      namaApotek: 'Apotek Uji Golongan',
      ownerUsername: 'owner1',
      ownerNama: 'Pemilik Uji',
      ownerSandi: 'Owner12345',
      isiDataDemo: false,
    );
    await db.pastikanAkunDemoTersedia(apotekId);

    // Tambah 1 obat bebas (Paracetamol) & 1 obat keras (Amoxicillin)
    final idPct = await db.customInsert(
      '''INSERT INTO barang (uuid, apotek_id, kode, barcode, nama, kategori, golongan, satuan, harga_jual, stok_minimum, aktif)
         VALUES ('b-pct', ?, 'PCT500', '8990001', 'Paracetamol 500mg', 'generik', 'bebas', 'strip', 6000, 10, 1)''',
      variables: [Variable.withInt(apotekId)],
    );
    await db.customInsert(
      '''INSERT INTO batch_barang (uuid, apotek_id, barang_id, nomor_batch, tanggal_kedaluwarsa, harga_beli, stok)
         VALUES ('bt-pct', ?, ?, 'B-PCT1', '2028-12-31', 4000, 50)''',
      variables: [Variable.withInt(apotekId), Variable.withInt(idPct)],
    );

    final idAmx = await db.customInsert(
      '''INSERT INTO barang (uuid, apotek_id, kode, barcode, nama, kategori, golongan, satuan, harga_jual, stok_minimum, aktif)
         VALUES ('b-amx', ?, 'AMX500', '8990002', 'Amoxicillin 500mg', 'generik', 'keras', 'strip', 12000, 10, 1)''',
      variables: [Variable.withInt(apotekId)],
    );
    await db.customInsert(
      '''INSERT INTO batch_barang (uuid, apotek_id, barang_id, nomor_batch, tanggal_kedaluwarsa, harga_beli, stok)
         VALUES ('bt-amx', ?, ?, 'B-AMX1', '2028-12-31', 8000, 50)''',
      variables: [Variable.withInt(apotekId), Variable.withInt(idAmx)],
    );

    adapter = AdapterLokalPos(db);

    Future<({PenggunaSesi pengguna, String token, Dio dio})> login(
      String u,
      String p,
    ) async {
      final d = Dio(BaseOptions(baseUrl: 'http://lokal/api/v1'))
        ..httpClientAdapter = adapter;
      final res = await d.post('/auth/masuk', data: {'username': u, 'kata_sandi': p});
      final data = res.data['data'] as Map<String, dynamic>;
      final pj = data['pengguna'] as Map<String, dynamic>;
      final ap = pj['apotek'] as Map<String, dynamic>;
      final tok = data['token_akses'] as String;
      final dAuth = Dio(BaseOptions(
        baseUrl: 'http://lokal/api/v1',
        headers: {'Authorization': 'Bearer $tok'},
      ))
        ..httpClientAdapter = adapter;
      return (
        pengguna: PenggunaSesi(
          id: (pj['id'] as num).toInt(),
          username: pj['username'] as String,
          namaLengkap: pj['nama_lengkap'] as String,
          peran: pj['peran'] as String,
          wajibGantiSandi: false,
          apotekId: (ap['id'] as num).toInt(),
          apotekKode: ap['kode'] as String,
          apotekNama: ap['nama'] as String,
        ),
        token: tok,
        dio: dAuth,
      );
    }

    final ow = await login('owner1', 'Owner12345');
    penggunaOwner = ow.pengguna;
    tokenOwner = ow.token;
    dioOwner = ow.dio;

    final ks = await login('kasir1', 'Demo12345');
    penggunaKasir = ks.pengguna;
    tokenKasir = ks.token;
    dioKasir = ks.dio;
  });

  tearDown(() async {
    await dbCache.close();
    await db.close();
  });

  test('Mode Lokal GET /barang mengembalikan aktif sebagai bool asli & golongan akurat', () async {
    final res = await dioKasir.get('/barang');
    expect(res.statusCode, 200);
    final list = (res.data['data'] as List).cast<Map<String, dynamic>>();
    expect(list.length, 2);

    final amx = list.firstWhere((b) => b['kode'] == 'AMX500');
    expect(amx['aktif'], isA<bool>());
    expect(amx['aktif'], isTrue);
    expect(amx['golongan'], 'keras');

    final pct = list.firstWhere((b) => b['kode'] == 'PCT500');
    expect(pct['aktif'], isA<bool>());
    expect(pct['golongan'], 'bebas');
  });

  test('Cache barang simpan -> baca mempertahankan golongan & kategori asli', () async {
    final res = await dioKasir.get('/barang');
    final list = (res.data['data'] as List).cast<Map<String, dynamic>>();
    await dbCache.simpanCacheBarang(list);

    final cached = await dbCache.cariCacheBarang('Amoxicillin');
    expect(cached.length, 1);
    final item = ItemBarangPos.dariCache(cached.first);
    expect(item.golongan, 'keras');
    expect(item.kategori, 'generik');
    expect(item.nama, 'Amoxicillin 500mg');
  });

  testWidgets(
    'Kasir menampilkan Amoxicillin sebagai Obat Keras, dialog muncul saat klik tanpa resep, Bayar nonaktif sampai resep diisi',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final sesi = SesiNotifier(_PenyimpanMemori());
      await tester.runAsync(() => sesi.simpanMasuk(
            tokenAkses: tokenKasir,
            tokenSegar: 'segar',
            pengguna: penggunaKasir,
          ));
      final klien = KlienApi(sesi: sesi, dioOverride: dioKasir);
      final mode = ModeAplikasiNotifier(_PenyimpanMemori({'mode_aplikasi': 'lokal'}));
      await tester.runAsync(() => mode.muatAwal());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sesiProvider.overrideWith((_) => sesi),
            klienApiProvider.overrideWithValue(klien),
            basisDataLokalProvider.overrideWithValue(dbCache),
            modeAplikasiProvider.overrideWith((_) => mode),
          ],
          child: MediaQuery(
            data: const MediaQueryData(size: Size(412, 892), disableAnimations: true),
            child: MaterialApp(
              theme: bangunTemaPos(),
              localizationsDelegates: const [
                mui.GlobalMaterialLocalizations.delegate,
                fl.GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
                mui.DefaultMaterialLocalizations.delegate,
              ],
              home: const LayarPenjualan(),
            ),
          ),
        ),
      );
      for (int i = 0; i < 6; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 100));
      }

      // Verifikasi label golongan tampil akurat (Amoxicillin = Obat Keras, Paracetamol = Obat Bebas)
      expect(find.text('Amoxicillin 500mg'), findsOneWidget);
      expect(find.text('Paracetamol 500mg'), findsOneWidget);
      expect(find.text('Obat Keras'), findsAtLeastNWidgets(2)); // Chip filter + badge item
      expect(find.text('Obat Bebas'), findsAtLeastNWidgets(2)); // Chip filter + badge item

      // Ketuk Amoxicillin (obat keras) tanpa resep -> dialog wajib resep langsung muncul
      await tester.tap(find.text('Amoxicillin 500mg'));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Obat keras wajib dengan resep dokter'), findsOneWidget);
      expect(find.text('Pilih Resep Terverifikasi'), findsOneWidget);
      expect(find.text('Isi Data Resep'), findsOneWidget);
      expect(find.text('Batal'), findsOneWidget);

      // Pilih "Isi Data Resep" -> obat masuk keranjang & form resep terbuka
      await tester.tap(find.text('Isi Data Resep'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Data Resep Dokter'), findsOneWidget);

      // Tutup/hapus form resep dulu -> cek tombol Bayar di keranjang nonaktif
      await tester.tap(find.text('Hapus'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Lihat Keranjang'));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Lengkapi Data Resep untuk Bayar'), findsOneWidget);
      expect(find.textContaining('Keranjang berisi obat wajib resep'), findsOneWidget);

      // Unmount bersih
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
    },
  );

  testWidgets(
    'LayarPengguna Mode Lokal menampilkan jumlah akun Aktif yang benar (4 akun aktif, tidak 0 dan tidak crash)',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final sesi = SesiNotifier(_PenyimpanMemori());
      await tester.runAsync(() => sesi.simpanMasuk(
            tokenAkses: tokenOwner,
            tokenSegar: 'segar',
            pengguna: penggunaOwner,
          ));
      final klien = KlienApi(sesi: sesi, dioOverride: dioOwner);
      final mode = ModeAplikasiNotifier(_PenyimpanMemori({'mode_aplikasi': 'lokal'}));
      await tester.runAsync(() => mode.muatAwal());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sesiProvider.overrideWith((_) => sesi),
            klienApiProvider.overrideWithValue(klien),
            basisDataLokalProvider.overrideWithValue(dbCache),
            modeAplikasiProvider.overrideWith((_) => mode),
          ],
          child: MediaQuery(
            data: const MediaQueryData(size: Size(412, 892), disableAnimations: true),
            child: MaterialApp(
              theme: bangunTemaPos(),
              localizationsDelegates: const [
                mui.GlobalMaterialLocalizations.delegate,
                fl.GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
                mui.DefaultMaterialLocalizations.delegate,
              ],
              home: const LayarPengguna(),
            ),
          ),
        ),
      );
      for (int i = 0; i < 6; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 100));
      }

      // 4 akun aktif: owner1, apoteker1, gudang1, kasir1
      expect(find.text('Aktif'), findsAtLeastNWidgets(1));
      expect(find.text('4'), findsAtLeastNWidgets(1));
      expect(find.text('Pemilik Uji (owner1)'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
    },
  );
}
