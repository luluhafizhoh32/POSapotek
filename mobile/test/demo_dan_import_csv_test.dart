import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:pharmapos_mobile/data/logika/import_barang_csv.dart';
import 'package:pharmapos_mobile/data/lokal/adapter_lokal_pos.dart';
import 'package:pharmapos_mobile/data/lokal/generator_demo_lokal.dart';
import 'package:pharmapos_mobile/data/lokal/mesin_lokal_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('Generator Demo 90 hari lulus seluruh validasi otomatis & semua laporan berisi', () async {
    final db = MesinLokalDb.memori();
    addTearDown(db.close);

    final aId = await db.setupApotekLokal(
      namaApotek: 'Apotek Demo 90 Hari',
      alamat: 'Jl. Sehat No. 90',
      ownerUsername: 'owner',
      ownerNama: 'Pemilik Demo',
      ownerSandi: 'Owner1234!',
      isiDataDemo: false,
    );

    final progresLog = <double>[];
    final acuanTetap = DateTime(2026, 12, 13, 18, 0);
    final hasil = await GeneratorDemoLokal(db).jalankan(
      apotekId: aId,
      tanggalAcuan: acuanTetap,
      onProgres: (_, p) => progresLog.add(p),
    );

    // Cetak laporan kualitas data demo lengkap untuk dokumentasi
    // ignore: avoid_print
    print(hasil.laporanKualitasTeks());

    expect(progresLog.isNotEmpty, isTrue);
    expect(progresLog.last, equals(1.0));
    expect(hasil.jumlahBarang, equals(42));
    expect(hasil.jumlahTransaksi, greaterThan(4000));
    expect(hasil.jumlahResep, greaterThan(400));
    expect(hasil.jumlahResepDitolak, equals(2));
    expect(hasil.jumlahPasienKronis, equals(12));
    expect(hasil.jumlahForecast, equals(6));
    expect(hasil.omzetHarianRata, inInclusiveRange(1800000, 3200000));
    expect(hasil.rataNilaiTransaksi, inInclusiveRange(35000, 55000));
    expect(hasil.jumlahDefekta, greaterThan(0));
    expect(hasil.jumlahNearExpired, greaterThan(0));
    expect(hasil.komposisiBayar.keys, containsAll(['Tunai', 'QRIS', 'Debit', 'Transfer']));
    // 3 bulan penuh (Sep, Okt, Nov) wajib untung positif 3-12%
    for (final b in hasil.tabelLabaRugi.where((x) => x.bulanPenuh)) {
      expect(b.labaBersih, greaterThan(0), reason: 'Bulan ${b.periode} harus untung');
      expect(b.persenLabaBersih, inInclusiveRange(3.0, 12.0));
    }
    expect(hasil.durasiMs, lessThan(60000));

    // Verifikasi seluruh laporan operasional & keuangan terisi
    final dio = Dio(BaseOptions(baseUrl: 'http://lokal/api/v1'))
      ..httpClientAdapter = AdapterLokalPos(db);
    final login = await dio.post('/auth/masuk', data: {
      'username': 'owner',
      'kata_sandi': 'Owner1234!',
    });
    final token = (login.data['data'] as Map)['token_akses'] as String;
    dio.options.headers['Authorization'] = 'Bearer $token';

    final now = DateTime.now();
    final periode = '${now.year}-${now.month.toString().padLeft(2, '0')}';

    final omzet = (await dio.get('/laporan/omzet', queryParameters: {'periode': periode})).data['data'] as Map;
    expect((omzet['baris'] as List).isNotEmpty, isTrue);

    final margin = (await dio.get('/laporan/margin-kategori', queryParameters: {'periode': periode})).data['data'] as List;
    expect(margin.length, equals(2));

    final fastSlow = (await dio.get('/laporan/fast-slow', queryParameters: {'periode': periode})).data['data'] as Map;
    expect((fastSlow['fast'] as List).isNotEmpty, isTrue);

    final golKhusus = (await dio.get('/laporan/golongan-khusus', queryParameters: {'periode': periode})).data['data'] as Map;
    expect((golKhusus['baris'] as List).isNotEmpty, isTrue);

    // Hapus Data Contoh -> semua data demo hilang, akun pemilik tetap ada, data baru tetap aman
    final hapusRes = await dio.post('/pengaturan/hapus-data-contoh', data: {'konfirmasi': 'HAPUS'});
    expect(hapusRes.statusCode, equals(200));

    final barangSetelahHapus = (await dio.get('/barang')).data['data'] as List;
    expect(barangSetelahHapus, isEmpty);

    // Tambah barang asli setelah hapus data contoh
    final buatAsli = await dio.post('/barang', data: {
      'kode': 'ASLI-01',
      'nama': 'Obat Apotek Asli',
      'kategori': 'generik',
      'golongan': 'bebas',
      'satuan': 'strip',
      'harga_beli_referensi': 4000,
      'harga_jual': 6000,
      'stok_minimum': 10,
    });
    expect(buatAsli.statusCode, equals(201));
    final daftarAsli = (await dio.get('/barang')).data['data'] as List;
    expect(daftarAsli.length, equals(1));
  }, timeout: const Timeout(Duration(seconds: 90)));

  test('Import Barang CSV: pisahkan baris valid & tidak valid, impor hanya yang valid + jurnal saldo awal', () async {
    const csv = '''nama,kode,barcode,kategori,golongan,satuan,harga_jual,harga_beli,stok_minimum,nomor_batch,tanggal_kedaluwarsa,jumlah_stok
Paracetamol 500 mg,PCT-CSV1,8991001001111,generik,bebas,strip,5000,3200,15,BCSV01,2028-06-30,40
Obat Harga Rugi,RUGI-01,,generik,bebas,strip,3000,5000,10,BCSV02,2028-06-30,20
Obat ED Salah,ED-01,,generik,bebas,strip,8000,5000,10,BCSV03,30-06-2028,10
Vitamin C 500 mg,VITC-CSV2,8991001002222,generik,bebas,strip,8500,5500,10,BCSV04,2028-08-31,25
''';

    final hasil = parseDanValidasiCsvBarang(csv);
    expect(hasil.length, equals(4));
    expect(hasil.where((b) => b.valid).length, equals(2));
    expect(hasil.where((b) => !b.valid).length, equals(2));

    // Impor baris valid ke DB lokal
    final db = MesinLokalDb.memori();
    addTearDown(db.close);
    await db.setupApotekLokal(
      namaApotek: 'Apotek Import CSV',
      ownerUsername: 'owner',
      ownerNama: 'Pemilik CSV',
      ownerSandi: 'Owner1234!',
      isiDataDemo: false,
    );
    final dio = Dio(BaseOptions(baseUrl: 'http://lokal/api/v1'))
      ..httpClientAdapter = AdapterLokalPos(db);
    final login = await dio.post('/auth/masuk', data: {
      'username': 'owner',
      'kata_sandi': 'Owner1234!',
    });
    dio.options.headers['Authorization'] =
        'Bearer ${(login.data['data'] as Map)['token_akses']}';

    for (final b in hasil.where((x) => x.valid)) {
      final res = await dio.post('/barang', data: b.kePayloadBarang());
      expect(res.statusCode, equals(201));
    }

    final barangList = (await dio.get('/barang')).data['data'] as List;
    expect(barangList.length, equals(2));

    // Neraca saldo memiliki jurnal saldo awal persediaan & seimbang
    final now = DateTime.now();
    final periode = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    final ns = (await dio.get('/laporan-keuangan/neraca-saldo', queryParameters: {'periode': periode}))
        .data['data'] as Map<String, dynamic>;
    expect(ns['seimbang'], isTrue);
    expect(ns['total_debit'], equals(40 * 3200 + 25 * 5500));
    expect(ns['total_kredit'], equals(40 * 3200 + 25 * 5500));
  });
}
