import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pharmapos_mobile/data/lokal/adapter_lokal_pos.dart';
import 'package:pharmapos_mobile/data/lokal/mesin_lokal_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'KF-116: Mode lokal menolak Pemilik, Kasir, dan Gudang menyetujui resep (403); hanya Apoteker diizinkan',
    () async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      final db = MesinLokalDb.memori();
      addTearDown(db.close);

      final apotekId = await db.setupApotekLokal(
        namaApotek: 'Apotek Uji KF-116',
        ownerUsername: 'pemilik1',
        ownerNama: 'Pemilik Apotek',
        ownerSandi: 'Demo12345',
        isiDataDemo: false,
      );
      await db.pastikanAkunDemoTersedia(apotekId);

      final adapter = AdapterLokalPos(db);
      final dio = Dio(
        BaseOptions(
          baseUrl: 'http://lokal/api/v1',
          validateStatus: (_) => true,
        ),
      )..httpClientAdapter = adapter;

      Future<String> masuk(String username) async {
        final res = await dio.post('/auth/masuk', data: {
          'username': username,
          'kata_sandi': 'Demo12345',
        });
        expect(res.statusCode, 200, reason: 'Login $username harus berhasil');
        return (res.data as Map<String, dynamic>)['data']['token_akses'] as String;
      }

      final payloadResep = {
        'nama_dokter': 'dr. Andi Wijaya',
        'sip_dokter': '503/SIP/2026/116',
        'tanggal_resep': '2026-12-24',
        'nama_pasien': 'Budi Santoso',
        'daftar_obat': [
          {'nama': 'Amoxicillin 500 mg', 'dosis': '3x1', 'jumlah': '2 strip'},
        ],
        'peringatan_ai': [],
      };

      // DIBERIKAN pengguna berperan pemilik pada mode lokal
      // KETIKA ia menyetujui resep
      // MAKA permintaan ditolak dengan kode 403
      final tokPemilik = await masuk('pemilik1');
      final resPemilik = await dio.post(
        '/resep-terverifikasi',
        data: payloadResep,
        options: Options(headers: {'Authorization': 'Bearer $tokPemilik'}),
      );
      expect(resPemilik.statusCode, 403,
          reason: 'Pemilik tidak boleh menyetujui resep (PRD Bab 4 / AB-03)');
      expect(resPemilik.data['galat']?['kode'], 'TIDAK_DIIZINKAN');

      // Kasir dan Gudang juga wajib ditolak 403
      for (final user in const ['kasir1', 'gudang1']) {
        final tok = await masuk(user);
        final res = await dio.post(
          '/resep-terverifikasi',
          data: payloadResep,
          options: Options(headers: {'Authorization': 'Bearer $tok'}),
        );
        expect(res.statusCode, 403, reason: '$user tidak boleh menyetujui resep');
      }

      // Apoteker (apa) tetap diizinkan menyetujui resep
      final tokApa = await masuk('apoteker1');
      final resApa = await dio.post(
        '/resep-terverifikasi',
        data: payloadResep,
        options: Options(headers: {'Authorization': 'Bearer $tokApa'}),
      );
      expect(resApa.statusCode, anyOf(200, 201),
          reason: 'Apoteker (apa) harus diizinkan menyetujui resep');
      final resepId = (resApa.data['data']['id'] as num).toInt();

      // 4e-1: Apoteker dan Pemilik mengirim ke /resep-terverifikasi/terima -> 403
      final payloadTerima = {
        'nama_pasien': 'Pasien Uji',
        'lampiran_id': '00000000-0000-0000-0000-000000000001',
      };
      final resTerimaApa = await dio.post(
        '/resep-terverifikasi/terima',
        data: payloadTerima,
        options: Options(headers: {'Authorization': 'Bearer $tokApa'}),
      );
      expect(resTerimaApa.statusCode, 403,
          reason: 'Apoteker tidak boleh mengirim resep masuk (hanya Kasir)');

      final resTerimaPemilik = await dio.post(
        '/resep-terverifikasi/terima',
        data: payloadTerima,
        options: Options(headers: {'Authorization': 'Bearer $tokPemilik'}),
      );
      expect(resTerimaPemilik.statusCode, 403,
          reason: 'Pemilik tidak boleh mengirim resep masuk (hanya Kasir)');

      // 4e-2: POST /resep-terverifikasi/{id}/tebus menjawab 404 dan status resep tetap siap_ditebus
      final resTebus = await dio.post(
        '/resep-terverifikasi/$resepId/tebus',
        data: {'penjualan_id': 1},
        options: Options(headers: {'Authorization': 'Bearer $tokApa'}),
      );
      expect(resTebus.statusCode, 404,
          reason: 'Rute /tebus tidak boleh ada; penebusan hanya lewat penjualan sah');

      final daftarResep = await dio.get(
        '/resep-terverifikasi',
        options: Options(headers: {'Authorization': 'Bearer $tokApa'}),
      );
      final resepTersimpan = (daftarResep.data['data'] as List)
          .cast<Map<String, dynamic>>()
          .firstWhere((r) => (r['id'] as num).toInt() == resepId);
      expect(resepTersimpan['status'], 'siap_ditebus');

      // Keputusan tim #2: Pemilik ditolak 403 sebelum tercatat sebagai APJ ber-SIPA,
      // lalu diterima setelah nama_apj sama dengan namanya dan nomor_sipa terisi.
      final resPemilikSebelum = await dio.post(
        '/resep-terverifikasi',
        data: payloadResep,
        options: Options(headers: {'Authorization': 'Bearer $tokPemilik'}),
      );
      expect(resPemilikSebelum.statusCode, 403);

      final putApj = await dio.put(
        '/pengaturan',
        data: {
          'nama_apj': 'Pemilik Apotek',
          'nomor_sipa': '19900101/SIPA-14.03/2026/001',
        },
        options: Options(headers: {'Authorization': 'Bearer $tokPemilik'}),
      );
      expect(putApj.statusCode, 200);

      final resPemilikApj = await dio.post(
        '/resep-terverifikasi',
        data: payloadResep,
        options: Options(headers: {'Authorization': 'Bearer $tokPemilik'}),
      );
      expect(resPemilikApj.statusCode, 201,
          reason: 'Pemilik yang tercatat sebagai APJ ber-SIPA boleh menyetujui resep');
    },
  );
}
