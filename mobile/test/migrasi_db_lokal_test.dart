import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pharmapos_mobile/data/logika/sandi_lokal.dart';
import 'package:pharmapos_mobile/data/lokal/adapter_lokal_pos.dart';
import 'package:pharmapos_mobile/data/lokal/mesin_lokal_db.dart';
// ignore: depend_on_referenced_packages
import 'package:sqlite3/sqlite3.dart' as sq;

/// PNG 1x1 piksel valid (magic bytes 89 50 4E 47) untuk uji unggah QRIS.
final _png1x1Valid = Uint8List.fromList([
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

void main() {
  test(
    'Migrasi DB v1 (pra-QRIS, pra-pajak, lampiran CHECK lama, resep string) -> v4 utuh & QRIS + pajak + transaksi sukses',
    () async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      final tmpDir = await Directory.systemTemp.createTemp('pharmapos_mig_');
      final dbFile = File('${tmpDir.path}/apotek_lama.sqlite');
      addTearDown(() async {
        if (tmpDir.existsSync()) {
          await tmpDir.delete(recursive: true);
        }
      });

      // 1. Buat database SQLite versi lama (user_version = 1) secara manual:
      //    - pengaturan_apotek TANPA qris_lampiran_id, bank_*, status_pkp, npwp, dll
      //    - lampiran dengan CHECK lama HANYA ('faktur','bukti_pengurangan') — TANPA 'qris'!
      //    - pemasok TANPA status_pkp
      //    - penjualan TANPA resep_*, dpp_nilai_lain, ppn_nominal
      //    - resep_terverifikasi berisi daftar_obat string polos
      final rawDb = sq.sqlite3.open(dbFile.path);
      rawDb.execute('PRAGMA user_version = 1;');
      rawDb.execute('''
        CREATE TABLE apotek (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          uuid TEXT NOT NULL UNIQUE,
          kode TEXT NOT NULL UNIQUE,
          nama TEXT NOT NULL,
          alamat TEXT,
          telepon TEXT,
          aktif INTEGER NOT NULL DEFAULT 1,
          dibuat_pada TEXT NOT NULL
        );
        CREATE TABLE pengaturan_apotek (
          apotek_id INTEGER PRIMARY KEY,
          batas_near_expired_hari INTEGER NOT NULL DEFAULT 90,
          laporan_bulanan_tanggal INTEGER NOT NULL DEFAULT 3,
          kepala_struk TEXT NOT NULL DEFAULT 'Apotek Lama',
          kaki_struk TEXT NOT NULL DEFAULT 'Terima kasih'
        );
        CREATE TABLE pengguna (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          uuid TEXT NOT NULL UNIQUE,
          apotek_id INTEGER NOT NULL,
          username TEXT NOT NULL UNIQUE,
          nama_lengkap TEXT NOT NULL,
          kata_sandi_hash TEXT NOT NULL,
          peran TEXT NOT NULL,
          aktif INTEGER NOT NULL DEFAULT 1,
          wajib_ganti_sandi INTEGER NOT NULL DEFAULT 0,
          dibuat_pada TEXT NOT NULL
        );
        CREATE TABLE lampiran (
          id TEXT PRIMARY KEY,
          apotek_id INTEGER NOT NULL,
          jenis TEXT NOT NULL CHECK (jenis IN ('faktur','bukti_pengurangan')),
          nama_berkas TEXT NOT NULL,
          tipe_mime TEXT NOT NULL,
          data_base64 TEXT NOT NULL,
          dibuat_pada TEXT NOT NULL
        );
        CREATE TABLE pemasok (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          uuid TEXT NOT NULL UNIQUE,
          apotek_id INTEGER NOT NULL,
          kode TEXT NOT NULL UNIQUE,
          nama TEXT NOT NULL,
          nama_kontak TEXT,
          telepon TEXT,
          alamat TEXT,
          aktif INTEGER NOT NULL DEFAULT 1
        );
        CREATE TABLE barang (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          uuid TEXT NOT NULL UNIQUE,
          apotek_id INTEGER NOT NULL,
          kode TEXT NOT NULL UNIQUE,
          barcode TEXT UNIQUE,
          nama TEXT NOT NULL,
          kategori TEXT NOT NULL DEFAULT 'generik',
          golongan TEXT NOT NULL DEFAULT 'bebas',
          satuan TEXT NOT NULL DEFAULT 'strip',
          harga_jual INTEGER NOT NULL,
          stok_minimum INTEGER NOT NULL DEFAULT 10,
          pemasok_utama_id INTEGER,
          aktif INTEGER NOT NULL DEFAULT 1
        );
        CREATE TABLE batch_barang (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          uuid TEXT NOT NULL UNIQUE,
          apotek_id INTEGER NOT NULL,
          barang_id INTEGER NOT NULL,
          nomor_batch TEXT NOT NULL,
          tanggal_kedaluwarsa TEXT NOT NULL,
          harga_beli INTEGER NOT NULL,
          stok INTEGER NOT NULL
        );
        CREATE TABLE penjualan (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          uuid TEXT NOT NULL UNIQUE,
          apotek_id INTEGER NOT NULL,
          nomor TEXT NOT NULL UNIQUE,
          kunci_idempoten TEXT NOT NULL UNIQUE,
          waktu TEXT NOT NULL,
          kasir_id INTEGER NOT NULL,
          cara_bayar TEXT NOT NULL,
          total INTEGER NOT NULL,
          total_hpp INTEGER NOT NULL,
          uang_diterima INTEGER,
          kembalian INTEGER,
          referensi_pembayaran TEXT,
          bank_edc TEXT
        );
        CREATE TABLE resep_terverifikasi (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          uuid TEXT NOT NULL UNIQUE,
          apotek_id INTEGER NOT NULL,
          nomor_resep TEXT NOT NULL,
          nama_dokter TEXT NOT NULL,
          nama_pasien TEXT NOT NULL,
          usia_pasien INTEGER,
          satuan_usia TEXT NOT NULL DEFAULT 'tahun',
          daftar_obat_json TEXT NOT NULL,
          peringatan_ai_json TEXT NOT NULL DEFAULT '[]',
          catatan_klinis TEXT,
          status TEXT NOT NULL,
          alasan_penolakan TEXT,
          diverifikasi_oleh INTEGER NOT NULL,
          diverifikasi_pada TEXT NOT NULL,
          ditebus_pada TEXT,
          penjualan_id INTEGER
        );
        CREATE TABLE akun (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          apotek_id INTEGER NOT NULL,
          kode TEXT NOT NULL UNIQUE,
          nama TEXT NOT NULL,
          tipe TEXT NOT NULL,
          saldo_normal TEXT NOT NULL
        );
      ''');

      final hash = SandiLokal.hashKataSandi('Owner1234!');
      rawDb.execute(
        "INSERT INTO apotek (id, uuid, kode, nama, aktif, dibuat_pada) VALUES (1, 'a-1', 'LAMA1', 'Apotek Versi Lama', 1, '2025-01-01T08:00:00')",
      );
      rawDb.execute(
        "INSERT INTO pengaturan_apotek (apotek_id, kepala_struk, kaki_struk) VALUES (1, 'Apotek Lama', 'Semoga Sehat')",
      );
      rawDb.execute(
        "INSERT INTO pengguna (id, uuid, apotek_id, username, nama_lengkap, kata_sandi_hash, peran, aktif, wajib_ganti_sandi, dibuat_pada) VALUES (1, 'u-1', 1, 'owner', 'Pemilik Lama', ?, 'pemilik', 1, 0, '2025-01-01T08:00:00')",
        [hash],
      );
      rawDb.execute(
        "INSERT INTO lampiran (id, apotek_id, jenis, nama_berkas, tipe_mime, data_base64, dibuat_pada) VALUES ('faktur-lama-1', 1, 'faktur', 'faktur1.jpg', 'image/jpeg', ?, '2025-01-02T09:00:00')",
        [base64Encode(_png1x1Valid)],
      );
      rawDb.execute(
        "INSERT INTO resep_terverifikasi (id, uuid, apotek_id, nomor_resep, nama_dokter, nama_pasien, daftar_obat_json, peringatan_ai_json, status, diverifikasi_oleh, diverifikasi_pada) VALUES (1, 'r-1', 1, 'RSP-LAMA-1', 'dr. Lama', 'Tn. Lama', ?, ?, 'siap_ditebus', 1, '2025-01-03T10:00:00')",
        [jsonEncode(['Paracetamol 500mg']), jsonEncode(['Peringatan lama'])],
      );
      rawDb.execute(
        "INSERT INTO barang (id, uuid, apotek_id, kode, nama, golongan, satuan, harga_jual, stok_minimum, aktif) VALUES (1, 'b-1', 1, 'PCT-1', 'Paracetamol Lama', 'bebas', 'strip', 10000, 5, 1)",
      );
      rawDb.execute(
        "INSERT INTO batch_barang (id, uuid, apotek_id, barang_id, nomor_batch, tanggal_kedaluwarsa, harga_beli, stok) VALUES (1, 'bt-1', 1, 1, 'B-LAMA', '2029-12-31', 6000, 20)",
      );
      for (final ak in const [
        ('1110', 'Kas', 'aset', 'debit'),
        ('1120', 'Bank & QRIS', 'aset', 'debit'),
        ('1140', 'Persediaan Obat', 'aset', 'debit'),
        ('4110', 'Penjualan Obat', 'pendapatan', 'kredit'),
        ('5110', 'HPP', 'beban', 'debit'),
      ]) {
        rawDb.execute(
          "INSERT INTO akun (apotek_id, kode, nama, tipe, saldo_normal) VALUES (1, ?, ?, ?, ?)",
          [ak.$1, ak.$2, ak.$3, ak.$4],
        );
      }
      rawDb.close();

      // 2. Buka file DB lama menggunakan MesinLokalDb versi terbaru (v4)
      final db = MesinLokalDb(NativeDatabase(dbFile));
      addTearDown(db.close);

      final adapter = AdapterLokalPos(db);
      final dio = Dio(BaseOptions(baseUrl: 'http://lokal/api/v1', validateStatus: (_) => true))
        ..httpClientAdapter = adapter;

      // Login sebagai owner lama -> memicu migrasi onUpgrade v1->v4 + beforeOpen PRAGMA check
      final login = await dio.post('/auth/masuk', data: {
        'username': 'owner',
        'kata_sandi': 'Owner1234!',
      });
      expect(login.statusCode, 200, reason: 'Login gagal: ${login.data}');
      final token = (login.data['data'] as Map)['token_akses'] as String;
      dio.options.headers['Authorization'] = 'Bearer $token';

      // Pastikan data lampiran lama tetap utuh
      final lampLama = await db
          .customSelect("SELECT id, jenis FROM lampiran WHERE id = 'faktur-lama-1'")
          .get();
      expect(lampLama.length, 1);
      expect(lampLama.first.read<String>('jenis'), 'faktur');

      // Pastikan resep lama sudah dimigrasi menjadi objek Map
      final resepRes = await dio.get('/resep-terverifikasi');
      expect(resepRes.statusCode, 200);
      final resepPertama = (resepRes.data['data'] as List).first as Map<String, dynamic>;
      expect((resepPertama['daftar_obat'] as List).first, isA<Map>());

      // Pastikan unggah lampiran jenis = 'qris' BERHASIL (tabel lampiran sudah dibangun ulang!)
      final upQris = await dio.post(
        '/lampiran',
        data: FormData.fromMap({
          'jenis': 'qris',
          'berkas': MultipartFile.fromBytes(_png1x1Valid, filename: 'qris_apotek.png'),
        }),
      );
      expect(upQris.statusCode, 201, reason: 'Unggah QRIS gagal: ${upQris.data}');
      final qrisId = (upQris.data['data'] as Map)['id'] as String;

      // Pastikan simpan pengaturan QRIS + Pajak PKP + NPWP 16 digit BERHASIL
      final putSet = await dio.put('/pengaturan', data: {
        'qris_lampiran_id': qrisId,
        'bank_nama': 'BRI',
        'bank_nomor_rekening': '1042008912',
        'status_pkp': true,
        'npwp': '9999000012340000',
        'nama_pkp': 'PT Apotek Versi Lama',
      });
      expect(putSet.statusCode, 200, reason: 'Simpan pengaturan gagal: ${putSet.data}');
      final getSet = (await dio.get('/pengaturan')).data['data'] as Map<String, dynamic>;
      expect(getSet['qris_lampiran_id'], qrisId);
      expect(getSet['status_pkp'], isTrue);
      expect(getSet['npwp'], '9999000012340000');

      // Pastikan transaksi penjualan PKP berjalan normal di DB hasil migrasi
      final pj = await dio.post('/penjualan', data: {
        'cara_bayar': 'tunai',
        'uang_diterima': 20000,
        'baris': [
          {'barang_id': 1, 'jumlah': 1},
        ],
      });
      expect(pj.statusCode, 201, reason: 'Penjualan di DB migrasi gagal: ${pj.data}');
      expect((pj.data['data'] as Map)['ppn_nominal'], greaterThan(0));

      // Pastikan log migrasi mencatat kolom baru & rebuild tabel lampiran
      expect(db.logMigrasi.any((l) => l.contains('lampiran')), isTrue);
      expect(db.logMigrasi.any((l) => l.contains('qris_lampiran_id')), isTrue);
    },
  );
}
