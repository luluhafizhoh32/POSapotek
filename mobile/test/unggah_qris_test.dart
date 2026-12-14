import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pharmapos_mobile/data/lokal/adapter_lokal_pos.dart';
import 'package:pharmapos_mobile/data/lokal/mesin_lokal_db.dart';

/// Header JPEG valid minimal (magic bytes FF D8 FF E0 ... FF D9).
final _jpgValid = Uint8List.fromList([
  0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46, 0x00, 0x01,
  0x01, 0x00, 0x00, 0x01, 0x00, 0x01, 0x00, 0x00, 0xFF, 0xD9,
]);

void main() {
  late MesinLokalDb db;
  late Dio dio;
  late String tokenOwner;
  late String tokenKasir;

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = MesinLokalDb(NativeDatabase.memory());
    final apotekId = await db.setupApotekLokal(
      namaApotek: 'Apotek Uji QRIS',
      ownerUsername: 'owner1',
      ownerNama: 'Pemilik Uji',
      ownerSandi: 'Owner12345',
      isiDataDemo: false,
    );
    await db.pastikanAkunDemoTersedia(apotekId);
    dio = Dio(BaseOptions(baseUrl: 'http://lokal.pharmapos/api/v1'));
    dio.httpClientAdapter = AdapterLokalPos(db);

    final loginOwner = await dio.post(
      '/auth/masuk',
      data: {'username': 'owner1', 'kata_sandi': 'Owner12345'},
    );
    tokenOwner = loginOwner.data['data']['token_akses'] as String;

    final loginKasir = await dio.post(
      '/auth/masuk',
      data: {'username': 'kasir1', 'kata_sandi': 'Demo12345'},
    );
    tokenKasir = loginKasir.data['data']['token_akses'] as String;
  });

  tearDown(() async {
    await db.close();
  });

  test('Unggah QRIS PNG valid, simpan ke pengaturan, lalu dibaca ulang oleh Kasir', () async {
    final asetFile = File('test/aset/qris_contoh.png');
    expect(asetFile.existsSync(), isTrue, reason: 'Aset test/aset/qris_contoh.png harus ada');
    final pngBytes = await asetFile.readAsBytes();

    final form = FormData.fromMap({
      'jenis': 'qris',
      'berkas': MultipartFile.fromBytes(pngBytes, filename: 'qris_contoh.png'),
    });
    final resUpload = await dio.post(
      '/lampiran',
      data: form,
      options: Options(headers: {'Authorization': 'Bearer $tokenOwner'}),
    );
    expect(resUpload.statusCode, 201);
    final lampiranId = resUpload.data['data']['id'] as String;
    expect(resUpload.data['data']['tipe_mime'], 'image/png');

    // Simpan ID QRIS ke pengaturan
    final resSimpan = await dio.put(
      '/pengaturan',
      data: {'qris_lampiran_id': lampiranId},
      options: Options(headers: {'Authorization': 'Bearer $tokenOwner'}),
    );
    expect(resSimpan.statusCode, 200);
    expect(resSimpan.data['data']['qris_lampiran_id'], lampiranId);

    // Kasir membaca pengaturan dan mengunduh gambar QRIS
    final resPengKasir = await dio.get(
      '/pengaturan',
      options: Options(headers: {'Authorization': 'Bearer $tokenKasir'}),
    );
    expect(resPengKasir.data['data']['qris_lampiran_id'], lampiranId);

    final resImg = await dio.get<List<int>>(
      '/lampiran/$lampiranId',
      options: Options(
        headers: {'Authorization': 'Bearer $tokenKasir'},
        responseType: ResponseType.bytes,
      ),
    );
    expect(resImg.statusCode, 200);
    expect(resImg.data, equals(pngBytes));
  });

  test('Unggah QRIS JPG valid diterima dengan tipe_mime image/jpeg', () async {
    final form = FormData.fromMap({
      'jenis': 'qris',
      'berkas': MultipartFile.fromBytes(_jpgValid, filename: 'qris_toko.jpg'),
    });
    final res = await dio.post(
      '/lampiran',
      data: form,
      options: Options(headers: {'Authorization': 'Bearer $tokenOwner'}),
    );
    expect(res.statusCode, 201);
    expect(res.data['data']['tipe_mime'], 'image/jpeg');
  });

  test('Unggah berkas bukan gambar ditolak dengan 400 FORMAT_TIDAK_DIDUKUNG', () async {
    final teksBytes = utf8.encode('Ini bukan file gambar sama sekali');
    final form = FormData.fromMap({
      'jenis': 'qris',
      'berkas': MultipartFile.fromBytes(teksBytes, filename: 'palsu.png'),
    });
    await expectLater(
      dio.post(
        '/lampiran',
        data: form,
        options: Options(headers: {'Authorization': 'Bearer $tokenOwner'}),
      ),
      throwsA(
        isA<DioException>().having(
          (e) => e.response?.statusCode,
          'statusCode',
          400,
        ).having(
          (e) => e.response?.data['galat']['kode'],
          'kode',
          'FORMAT_TIDAK_DIDUKUNG',
        ),
      ),
    );
  });

  test('Unggah gambar > 5 MB ditolak dengan 413 BERKAS_TERLALU_BESAR', () async {
    // 5 MB + 128 byte dengan header PNG
    final besar = Uint8List(5 * 1024 * 1024 + 128);
    besar.setRange(0, 8, [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
    final form = FormData.fromMap({
      'jenis': 'qris',
      'berkas': MultipartFile.fromBytes(besar, filename: 'raksasa.png'),
    });
    await expectLater(
      dio.post(
        '/lampiran',
        data: form,
        options: Options(headers: {'Authorization': 'Bearer $tokenOwner'}),
      ),
      throwsA(
        isA<DioException>().having(
          (e) => e.response?.statusCode,
          'statusCode',
          413,
        ).having(
          (e) => e.response?.data['galat']['kode'],
          'kode',
          'BERKAS_TERLALU_BESAR',
        ),
      ),
    );
  });

  test('Hapus QRIS dengan qris_lampiran_id: null mengosongkan QRIS di pengaturan', () async {
    final asetBytes = await File('test/aset/qris_contoh.png').readAsBytes();
    final resUpload = await dio.post(
      '/lampiran',
      data: FormData.fromMap({
        'jenis': 'qris',
        'berkas': MultipartFile.fromBytes(asetBytes, filename: 'qris.png'),
      }),
      options: Options(headers: {'Authorization': 'Bearer $tokenOwner'}),
    );
    final id = resUpload.data['data']['id'] as String;

    await dio.put(
      '/pengaturan',
      data: {'qris_lampiran_id': id},
      options: Options(headers: {'Authorization': 'Bearer $tokenOwner'}),
    );

    // Hapus QRIS
    final resHapus = await dio.put(
      '/pengaturan',
      data: {'qris_lampiran_id': null},
      options: Options(headers: {'Authorization': 'Bearer $tokenOwner'}),
    );
    expect(resHapus.statusCode, 200);
    expect(resHapus.data['data']['qris_lampiran_id'], isNull);

    final resCek = await dio.get(
      '/pengaturan',
      options: Options(headers: {'Authorization': 'Bearer $tokenKasir'}),
    );
    expect(resCek.data['data']['qris_lampiran_id'], isNull);
  });
}
