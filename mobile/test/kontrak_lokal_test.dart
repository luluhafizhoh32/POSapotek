import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pharmapos_mobile/data/logika/akuntansi_logika.dart';
import 'package:pharmapos_mobile/data/lokal/adapter_lokal_pos.dart';
import 'package:pharmapos_mobile/data/lokal/mesin_lokal_db.dart';

void _cekTipe(Object? nilai, Object spesifikasi, String jalur) {
  if (spesifikasi is String) {
    final nullable = spesifikasi.endsWith('?');
    final dasar = nullable ? spesifikasi.substring(0, spesifikasi.length - 1) : spesifikasi;
    if (nilai == null) {
      if (!nullable) {
        fail('$jalur tidak boleh null (wajib bertipe $dasar)');
      }
      return;
    }
    switch (dasar) {
      case 'string':
        expect(nilai, isA<String>(), reason: '$jalur harus bertipe String');
        break;
      case 'number':
        expect(nilai, isA<num>(), reason: '$jalur harus bertipe num');
        break;
      case 'boolean':
        // Ketat: angka 0/1 TIDAK boleh lolos sebagai boolean!
        expect(nilai, isA<bool>(), reason: '$jalur harus bertipe bool (bukan ${nilai.runtimeType})');
        break;
      case 'array':
        expect(nilai, isA<List>(), reason: '$jalur harus bertipe List');
        break;
      case 'object':
        expect(nilai, isA<Map>(), reason: '$jalur harus bertipe Map');
        break;
    }
    return;
  }
  final spec = spesifikasi as Map<String, dynamic>;
  if (spec['tipe'] == 'object') {
    expect(nilai, isA<Map>(), reason: '$jalur harus berupa Map');
    final map = nilai as Map;
    final fields = spec['field'] as Map<String, dynamic>;
    for (final entry in fields.entries) {
      expect(map.containsKey(entry.key), isTrue,
          reason: '$jalur.${entry.key} tidak ditemukan');
      _cekTipe(map[entry.key], entry.value, '$jalur.${entry.key}');
    }
  } else if (spec['tipe'] == 'array') {
    expect(nilai, isA<List>(), reason: '$jalur harus berupa List');
    final list = nilai as List;
    final elemenSpec = spec['elemen'] as Map<String, dynamic>;
    for (int i = 0; i < list.length; i++) {
      expect(list[i], isA<Map>(), reason: '$jalur[$i] harus berupa Map');
      final el = list[i] as Map;
      for (final entry in elemenSpec.entries) {
        expect(el.containsKey(entry.key), isTrue,
            reason: '$jalur[$i].${entry.key} tidak ditemukan');
        _cekTipe(el[entry.key], entry.value, '$jalur[$i].${entry.key}');
      }
    }
  }
}

Map<String, dynamic> _muatKontrak() {
  for (final p in const [
    'assets/shared/kontrak_respons.json',
    '../shared/kontrak_respons.json',
  ]) {
    final f = File(p);
    if (f.existsSync()) {
      return jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
    }
  }
  throw StateError('File kontrak_respons.json tidak ditemukan.');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Logika murni hitungNeracaSaldoKumulatif: neto satu sisi & kecualikan saldo 0', () {
    final hasil = hitungNeracaSaldoKumulatif(
      daftarAkun: const [
        (kode: '1110', nama: 'Kas'),
        (kode: '1140', nama: 'Persediaan Obat'),
        (kode: '2110', nama: 'Utang Usaha'),
        (kode: '3110', nama: 'Modal Pemilik'),
      ],
      agregatKumulatif: const {
        '1110': (debit: 5000000, kredit: 1000000, adaSaldoAwal: true),
        '1140': (debit: 2000000, kredit: 2000000, adaSaldoAwal: false),
        '2110': (debit: 0, kredit: 1000000, adaSaldoAwal: false),
        '3110': (debit: 0, kredit: 3000000, adaSaldoAwal: true),
      },
    );

    expect(hasil.seimbang, isTrue);
    expect(hasil.totalDebit, 4000000);
    expect(hasil.totalKredit, 4000000);
    expect(hasil.baris.length, 3);
    expect(hasil.baris.any((b) => b.akunKode == '1140'), isFalse);
  });

  test('A4: Suntikan jam masa lalu mencatat seluruh kolom waktu di tanggal simulasi', () async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = MesinLokalDb.memori();
    addTearDown(db.close);
    final aId = await db.setupApotekLokal(
      namaApotek: 'Apotek Jam Uji',
      ownerUsername: 'owner',
      ownerNama: 'Pemilik',
      ownerSandi: 'Owner1234!',
      isiDataDemo: false,
    );
    await db.pastikanAkunDemoTersedia(aId);

    final tglLampau = DateTime(2025, 3, 15, 10, 30);
    final adapter = AdapterLokalPos(db, jam: () => tglLampau);
    final dio = Dio(BaseOptions(baseUrl: 'http://lokal/api/v1', validateStatus: (_) => true))
      ..httpClientAdapter = adapter;

    final loginApa = await dio.post('/auth/masuk', data: {'username': 'apoteker1', 'kata_sandi': 'Demo12345'});
    final tokenApa = (loginApa.data['data'] as Map)['token_akses'] as String;
    final loginOwner = await dio.post('/auth/masuk', data: {'username': 'owner', 'kata_sandi': 'Owner1234!'});
    final tokenOwner = (loginOwner.data['data'] as Map)['token_akses'] as String;

    // Buat barang + stok awal
    dio.options.headers['Authorization'] = 'Bearer $tokenOwner';
    final brg = await dio.post('/barang', data: {
      'kode': 'JAM-01',
      'nama': 'Obat Uji Jam',
      'kategori': 'generik',
      'golongan': 'bebas',
      'satuan': 'strip',
      'harga_beli_referensi': 3000,
      'harga_jual': 5000,
      'stok_minimum': 5,
      'stok_awal': {
        'nomor_batch': 'B-JAM1',
        'tanggal_kedaluwarsa': '2027-03-15',
        'jumlah': 20,
        'harga_beli': 3000,
      },
    });
    final brgId = (brg.data['data'] as Map)['id'] as int;
    final batchId = (await db.customSelect('SELECT id FROM batch_barang WHERE barang_id = ?',
            variables: [Variable.withInt(brgId)]).get())
        .first
        .read<int>('id');

    final tokenKasir = ((await dio.post('/auth/masuk', data: {
      'username': 'kasir1',
      'kata_sandi': 'Demo12345',
    })).data['data'] as Map)['token_akses'] as String;

    // Resep + tebus lewat penjualan sah kasir1 + pengajuan + putuskan + tutup periode
    dio.options.headers['Authorization'] = 'Bearer $tokenApa';
    final rsp = await dio.post('/resep-terverifikasi', data: {
      'nama_dokter': 'dr. Uji',
      'nama_pasien': 'Tn. Uji',
      'daftar_obat': [
        {'barang_id': brgId, 'nama': 'Obat Uji Jam', 'dosis': '3x1', 'jumlah': '1'},
      ],
    });
    final rspId = (rsp.data['data'] as Map)['id'] as int;

    dio.options.headers['Authorization'] = 'Bearer $tokenKasir';
    final pjResep = await dio.post('/penjualan', data: {
      'cara_bayar': 'tunai',
      'uang_diterima': 10000,
      'baris': [
        {'barang_id': brgId, 'jumlah': 1},
      ],
      'resep_terverifikasi_id': rspId,
    });
    expect(pjResep.statusCode, 201);

    dio.options.headers['Authorization'] = 'Bearer $tokenApa';
    final pgj = await dio.post('/pengajuan-pengurangan', data: {
      'alasan': 'rusak',
      'baris': [{'batch_id': batchId, 'jumlah': 1, 'keterangan': 'Rusak'}],
    });
    final pgjId = (pgj.data['data'] as Map)['id'] as int;
    await dio.post('/pengajuan-pengurangan/$pgjId/putuskan', data: {
      'keputusan': 'setuju',
      'alasan': 'Disahkan pada tanggal simulasi',
    });

    dio.options.headers['Authorization'] = 'Bearer $tokenOwner';
    await dio.post('/periode/2025-02/tutup');

    final rRow = (await db.customSelect('SELECT diverifikasi_pada, ditebus_pada FROM resep_terverifikasi WHERE id = ?',
            variables: [Variable.withInt(rspId)]).get())
        .first;
    expect(rRow.read<String>('diverifikasi_pada').startsWith('2025-03-15'), isTrue);
    expect(rRow.read<String>('ditebus_pada').startsWith('2025-03-15'), isTrue);

    final pRow = (await db.customSelect('SELECT dibuat_pada, diputuskan_pada FROM pengajuan_pengurangan WHERE id = ?',
            variables: [Variable.withInt(pgjId)]).get())
        .first;
    expect(pRow.read<String>('dibuat_pada').startsWith('2025-03-15'), isTrue);
    expect(pRow.read<String>('diputuskan_pada').startsWith('2025-03-15'), isTrue);

    final perRow = (await db.customSelect("SELECT ditutup_pada FROM periode_akuntansi WHERE periode = '2025-02'").get()).first;
    expect(perRow.read<String>('ditutup_pada').startsWith('2025-03-15'), isTrue);
  });

  group('Kontrak Respons & Konsistensi Mode Lokal', () {
    late MesinLokalDb db;
    late Dio dio;
    late String tokenOwner;

    setUpAll(() async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = MesinLokalDb.memori();
      await db.setupApotekLokal(
        namaApotek: 'Apotek Kontrak Test',
        alamat: 'Jl. Sehat No. 1',
        ownerUsername: 'owner',
        ownerNama: 'Pemilik Uji',
        ownerSandi: 'Owner1234!',
        isiDataDemo: true,
      );
      dio = Dio(BaseOptions(baseUrl: 'http://lokal/api/v1', validateStatus: (_) => true));
      dio.httpClientAdapter = AdapterLokalPos(db);
      final res = await dio.post('/auth/masuk', data: {
        'username': 'owner',
        'kata_sandi': 'Owner1234!',
      });
      tokenOwner = (res.data['data'] as Map)['token_akses'] as String;
      dio.options.headers['Authorization'] = 'Bearer $tokenOwner';
    });

    tearDownAll(() async {
      await db.close();
    });

    test('A3: Endpoint GET tak dikenal wajib mengembalikan 404 (tanpa fallback kosong)', () async {
      final res = await dio.get('/endpoint-tidak-ada-uji');
      expect(res.statusCode, equals(404));
      expect(res.data.toString(), contains('Endpoint lokal belum tersedia'));
    });

    test('A1, A2, A6: Validasi seluruh respons terhadap shared/kontrak_respons.json', () async {
      final kontrak = _muatKontrak()['endpoints'] as Map<String, dynamic>;
      final now = DateTime.now();
      final periode = '${now.year}-${now.month.toString().padLeft(2, '0')}';

      final petaUrl = <String, String>{
        'GET /ringkasan': '/ringkasan',
        'GET /ai/insight': '/ai/insight',
        'GET /laporan-keuangan/neraca-saldo': '/laporan-keuangan/neraca-saldo?periode=$periode',
        'GET /laporan-keuangan/laba-rugi': '/laporan-keuangan/laba-rugi?periode=$periode',
        'GET /laporan/defekta': '/laporan/defekta',
        'GET /laporan/omzet': '/laporan/omzet?periode=$periode',
        'GET /laporan/margin-kategori': '/laporan/margin-kategori?periode=$periode',
        'GET /laporan/fast-slow': '/laporan/fast-slow?periode=$periode',
        'GET /laporan/golongan-khusus': '/laporan/golongan-khusus?periode=$periode&format=json',
        'GET /anggaran': '/anggaran?periode=$periode',
        'GET /aset-tetap': '/aset-tetap',
        'GET /laporan-pajak': '/laporan-pajak?periode=$periode',
        'GET /tarif-pajak': '/tarif-pajak',
        'GET /barang': '/barang',
        'GET /pemasok': '/pemasok',
        'GET /pengguna': '/pengguna',
        'GET /notifikasi': '/notifikasi',
        'GET /pengaturan': '/pengaturan',
        'GET /resep-terverifikasi': '/resep-terverifikasi',
        'GET /penjualan': '/penjualan',
        'GET /penerimaan': '/penerimaan',
        'GET /opname': '/opname',
        'GET /pengajuan-pengurangan': '/pengajuan-pengurangan',
        'GET /surat-pesanan': '/surat-pesanan',
        'GET /utang-pemasok': '/utang-pemasok',
        'GET /batch/fefo': '/batch/fefo',
        'GET /near-expired': '/near-expired',
        'GET /periode': '/periode',
        'GET /pantau/apotek': '/pantau/apotek',
        'GET /laporan-bulanan': '/laporan-bulanan',
        'GET /jejak-audit': '/jejak-audit',
        'GET /stok/integritas': '/stok/integritas',
        'GET /kartu-stok': '/kartu-stok?barang_id=1',
        'GET /laporan/kepatuhan-fefo': '/laporan/kepatuhan-fefo',
      };

      for (final entry in petaUrl.entries) {
        final res = await dio.get(entry.value);
        expect(res.statusCode, equals(200), reason: '${entry.key} gagal (${res.statusCode})');
        final data = (res.data as Map<String, dynamic>)['data'];
        _cekTipe(data, kontrak[entry.key]!, entry.key);
      }

      // Validasi POST /penjualan/pratinjau-fefo
      final resPrev = await dio.post('/penjualan/pratinjau-fefo', data: {
        'baris': [
          {'barang_id': 1, 'jumlah': 1}
        ],
      });
      expect(resPrev.statusCode, equals(200));
      _cekTipe(
        (resPrev.data as Map<String, dynamic>)['data'],
        kontrak['POST /penjualan/pratinjau-fefo']!,
        'POST /penjualan/pratinjau-fefo',
      );

      // Cek khusus A1 & A2: forecast berisi 6 barang & distribusi_pembayaran punya label + persen
      final ins = (await dio.get('/ai/insight')).data['data'] as Map<String, dynamic>;
      final forecast = (ins['forecast'] as List).cast<Map<String, dynamic>>();
      expect(forecast.length, equals(6));
      final dist = (ins['distribusi_pembayaran'] as List).cast<Map<String, dynamic>>();
      expect(dist.length, equals(5));
      expect(dist.any((d) => d['label'] == 'Tunai' && (d['persen'] as num) > 0), isTrue);
    });

    test('Neraca Saldo kumulatif lintas bulan tetap seimbang & terbawa ke bulan berikutnya', () async {
      final now = DateTime.now();
      final bulanDepan = DateTime(now.year, now.month + 1, 1);
      final periodeDepan =
          '${bulanDepan.year}-${bulanDepan.month.toString().padLeft(2, '0')}';

      final res = await dio.get(
        '/laporan-keuangan/neraca-saldo',
        queryParameters: {'periode': periodeDepan},
      );
      final data = res.data['data'] as Map<String, dynamic>;
      expect(data['seimbang'], isTrue);
      expect((data['baris'] as List).isNotEmpty, isTrue);
      expect(data['total_debit'], greaterThan(0));
      expect(data['total_debit'], equals(data['total_kredit']));
    });

    test('Defekta kartu ringkasan == daftar /laporan/defekta & Laba Rugi == Kartu Owner', () async {
      final ringkasan = (await dio.get('/ringkasan')).data['data'] as Map<String, dynamic>;
      final defekta = (await dio.get('/laporan/defekta')).data['data'] as List;
      expect(ringkasan['defekta_barang'], equals(defekta.length));

      final now = DateTime.now();
      final periode = '${now.year}-${now.month.toString().padLeft(2, '0')}';
      final lr = (await dio.get('/laporan-keuangan/laba-rugi', queryParameters: {'periode': periode}))
          .data['data'] as Map<String, dynamic>;
      final insight = (await dio.get('/ai/insight')).data['data'] as Map<String, dynamic>;
      expect((insight['ringkasan'] as Map)['laba_bulan_ini'], equals(lr['laba_bersih']));
    });

    test('Validasi lokal: resep string ditolak 400, obat keras tanpa resep ditolak RESEP_BELUM_DIVERIFIKASI', () async {
      final tokApa = ((await dio.post('/auth/masuk', data: {
        'username': 'apoteker1',
        'kata_sandi': 'Demo12345',
      })).data['data'] as Map)['token_akses'] as String;
      final tokKasir = ((await dio.post('/auth/masuk', data: {
        'username': 'kasir1',
        'kata_sandi': 'Demo12345',
      })).data['data'] as Map)['token_akses'] as String;

      // 1. daftar_obat berupa string biasa harus ditolak 400 VALIDASI_GAGAL (dikirim oleh Apoteker)
      final badResep = await dio.post(
        '/resep-terverifikasi',
        data: {
          'nama_dokter': 'dr. Uji',
          'nama_pasien': 'Tn. Uji',
          'daftar_obat': ['Parasetamol 500mg'],
        },
        options: Options(headers: {'Authorization': 'Bearer $tokApa'}),
      );
      expect(badResep.statusCode, equals(400));
      expect(((badResep.data as Map)['galat'] as Map)['kode'], equals('VALIDASI_GAGAL'));

      // 2. Buat obat golongan keras + stok
      final brgKeras = await dio.post('/barang', data: {
        'kode': 'KRS-VAL-01',
        'nama': 'Amoksisilin Uji Validasi',
        'kategori': 'generik',
        'golongan': 'keras',
        'satuan': 'strip',
        'harga_beli_referensi': 5000,
        'harga_jual': 9000,
        'stok_minimum': 2,
        'stok_awal': {
          'nomor_batch': 'BKRS-01',
          'tanggal_kedaluwarsa': '2028-12-31',
          'jumlah': 10,
          'harga_beli': 5000,
        },
      });
      expect(brgKeras.statusCode, equals(201));
      final brgKerasId = (brgKeras.data['data'] as Map)['id'] as int;

      // 3. daftar_obat objek valid diterima 201 (diverifikasi Apoteker)
      final okResep = await dio.post(
        '/resep-terverifikasi',
        data: {
          'nama_dokter': 'dr. Dewi',
          'nama_pasien': 'Ibu Ani',
          'daftar_obat': [
            {'barang_id': brgKerasId, 'nama': 'Amoksisilin Uji Validasi', 'dosis': '3x1', 'jumlah': '1 strip'},
          ],
          'peringatan_ai': [
            {'judul': 'Aman', 'tingkat': 'rendah', 'mekanisme': '-', 'saran': 'Minum sesudah makan'},
          ],
        },
        options: Options(headers: {'Authorization': 'Bearer $tokApa'}),
      );
      expect(okResep.statusCode, equals(201));
      final okResepData = okResep.data['data'] as Map<String, dynamic>;
      final okResepId = (okResepData['id'] as num).toInt();
      final okNomorResep = okResepData['nomor_resep'] as String;

      // 4. Penjualan obat keras tanpa resep ditolak 422 RESEP_BELUM_DIVERIFIKASI (KF-125)
      final noResep = await dio.post(
        '/penjualan',
        data: {
          'cara_bayar': 'tunai',
          'uang_diterima': 10000,
          'baris': [
            {'barang_id': brgKerasId, 'jumlah': 1},
          ],
        },
        options: Options(headers: {'Authorization': 'Bearer $tokKasir'}),
      );
      expect(noResep.statusCode, equals(422));
      expect(((noResep.data as Map)['galat'] as Map)['kode'], equals('RESEP_BELUM_DIVERIFIKASI'));

      // 5. Penjualan obat keras DENGAN resep_terverifikasi_id berhasil 201 & detail memuat resep
      final withResep = await dio.post(
        '/penjualan',
        data: {
          'cara_bayar': 'tunai',
          'uang_diterima': 10000,
          'baris': [
            {'barang_id': brgKerasId, 'jumlah': 1},
          ],
          'resep_terverifikasi_id': okResepId,
        },
        options: Options(headers: {'Authorization': 'Bearer $tokKasir'}),
      );
      expect(withResep.statusCode, equals(201));
      final pId = (withResep.data['data'] as Map)['id'] as int;
      final det = await dio.get('/penjualan/$pId');
      expect(det.statusCode, equals(200));
      final detData = det.data['data'] as Map<String, dynamic>;
      expect((detData['resep'] as Map)['nomor_resep'], equals(okNomorResep));
      expect((detData['resep'] as Map)['nama_dokter'], equals('dr. Dewi'));
    });
    test('Validator kontrak menolak angka 1 untuk field boolean & tidak ada cast "as bool" keras di layar fitur', () {
      expect(
        () => _cekTipe({'aktif': 1}, {'tipe': 'object', 'field': {'aktif': 'boolean'}}, 'test'),
        throwsA(isA<TestFailure>()),
      );

      final dirFitur = Directory('lib/fitur');
      final pelanggaran = <String>[];
      for (final f in dirFitur.listSync(recursive: true).whereType<File>()) {
        if (!f.path.endsWith('.dart')) continue;
        final lines = f.readAsLinesSync();
        for (int i = 0; i < lines.length; i++) {
          if (RegExp(r'\bas bool\b').hasMatch(lines[i])) {
            pelanggaran.add('${f.path}:${i + 1}: ${lines[i].trim()}');
          }
        }
      }
      expect(
        pelanggaran,
        isEmpty,
        reason: 'Gunakan bacaBool(...) daripada cast keras "as bool":\n${pelanggaran.join('\n')}',
      );
    });
  });
}
