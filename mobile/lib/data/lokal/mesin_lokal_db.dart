import 'dart:convert';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../logika/sandi_lokal.dart';
import 'mesin_lokal_exec_web.dart'
    if (dart.library.io) 'mesin_lokal_exec_native.dart' as exec_impl;

/// Database SQLite lokal penuh untuk Mode Lokal (Offline Tanpa Server).
/// Mencerminkan tabel inti PostgreSQL 0001–0011 beserta CHECK constraints.
class MesinLokalDb extends GeneratedDatabase {
  MesinLokalDb(super.executor);

  factory MesinLokalDb.bukaBerkas() =>
      MesinLokalDb(exec_impl.buatExecutorBerkas());
  factory MesinLokalDb.memori() => MesinLokalDb(exec_impl.buatExecutorMemori());

  static const int versiSkemaSaatIni = 1;

  @override
  int get schemaVersion => versiSkemaSaatIni;

  @override
  Iterable<TableInfo<Table, dynamic>> get allTables => const [];

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await _buatSemuaTabel();
        },
        onUpgrade: (m, from, to) async {
          await _buatSemuaTabel();
        },
      );

  Future<void> _buatSemuaTabel() async {
    const ddl = <String>[
      '''CREATE TABLE IF NOT EXISTS apotek (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        uuid TEXT NOT NULL UNIQUE,
        kode TEXT NOT NULL UNIQUE,
        nama TEXT NOT NULL,
        alamat TEXT,
        telepon TEXT,
        aktif INTEGER NOT NULL DEFAULT 1,
        dibuat_pada TEXT NOT NULL
      )''',
      '''CREATE TABLE IF NOT EXISTS pengaturan_apotek (
        apotek_id INTEGER PRIMARY KEY,
        batas_near_expired_hari INTEGER NOT NULL DEFAULT 90 CHECK (batas_near_expired_hari BETWEEN 1 AND 365),
        laporan_bulanan_tanggal INTEGER NOT NULL DEFAULT 3 CHECK (laporan_bulanan_tanggal BETWEEN 1 AND 28),
        kepala_struk TEXT NOT NULL DEFAULT 'Apotek PharmaPOS',
        kaki_struk TEXT NOT NULL DEFAULT 'Terima kasih, semoga lekas sembuh',
        qris_lampiran_id TEXT,
        bank_nama TEXT,
        bank_nomor_rekening TEXT,
        bank_atas_nama TEXT
      )''',
      '''CREATE TABLE IF NOT EXISTS pengguna (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        uuid TEXT NOT NULL UNIQUE,
        apotek_id INTEGER NOT NULL,
        username TEXT NOT NULL UNIQUE,
        nama_lengkap TEXT NOT NULL,
        kata_sandi_hash TEXT NOT NULL,
        peran TEXT NOT NULL CHECK (peran IN ('pemilik','apa','staf_gudang','kasir')),
        aktif INTEGER NOT NULL DEFAULT 1,
        wajib_ganti_sandi INTEGER NOT NULL DEFAULT 0,
        dibuat_pada TEXT NOT NULL
      )''',
      '''CREATE TABLE IF NOT EXISTS pemasok (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        uuid TEXT NOT NULL UNIQUE,
        apotek_id INTEGER NOT NULL,
        kode TEXT NOT NULL UNIQUE,
        nama TEXT NOT NULL,
        nama_kontak TEXT,
        telepon TEXT,
        alamat TEXT,
        aktif INTEGER NOT NULL DEFAULT 1
      )''',
      '''CREATE TABLE IF NOT EXISTS barang (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        uuid TEXT NOT NULL UNIQUE,
        apotek_id INTEGER NOT NULL,
        kode TEXT NOT NULL UNIQUE,
        barcode TEXT UNIQUE,
        nama TEXT NOT NULL,
        kategori TEXT NOT NULL DEFAULT 'generik',
        golongan TEXT NOT NULL DEFAULT 'bebas',
        satuan TEXT NOT NULL DEFAULT 'strip',
        harga_jual INTEGER NOT NULL CHECK (harga_jual >= 0),
        stok_minimum INTEGER NOT NULL DEFAULT 10 CHECK (stok_minimum >= 0),
        pemasok_utama_id INTEGER,
        aktif INTEGER NOT NULL DEFAULT 1
      )''',
      '''CREATE TABLE IF NOT EXISTS batch_barang (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        uuid TEXT NOT NULL UNIQUE,
        apotek_id INTEGER NOT NULL,
        barang_id INTEGER NOT NULL,
        nomor_batch TEXT NOT NULL,
        tanggal_kedaluwarsa TEXT NOT NULL,
        harga_beli INTEGER NOT NULL CHECK (harga_beli >= 0),
        stok INTEGER NOT NULL CHECK (stok >= 0)
      )''',
      '''CREATE TABLE IF NOT EXISTS lampiran (
        id TEXT PRIMARY KEY,
        apotek_id INTEGER NOT NULL,
        jenis TEXT NOT NULL CHECK (jenis IN ('faktur','bukti_pengurangan','qris')),
        nama_berkas TEXT NOT NULL,
        tipe_mime TEXT NOT NULL,
        data_base64 TEXT NOT NULL,
        dibuat_pada TEXT NOT NULL
      )''',
      '''CREATE TABLE IF NOT EXISTS penjualan (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        uuid TEXT NOT NULL UNIQUE,
        apotek_id INTEGER NOT NULL,
        nomor TEXT NOT NULL UNIQUE,
        kunci_idempoten TEXT NOT NULL UNIQUE,
        waktu TEXT NOT NULL,
        kasir_id INTEGER NOT NULL,
        cara_bayar TEXT NOT NULL,
        total INTEGER NOT NULL CHECK (total >= 0),
        total_hpp INTEGER NOT NULL CHECK (total_hpp >= 0),
        uang_diterima INTEGER,
        kembalian INTEGER,
        referensi_pembayaran TEXT,
        bank_edc TEXT
      )''',
      '''CREATE TABLE IF NOT EXISTS baris_penjualan (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        apotek_id INTEGER NOT NULL,
        penjualan_id INTEGER NOT NULL,
        barang_id INTEGER NOT NULL,
        jumlah INTEGER NOT NULL CHECK (jumlah > 0),
        harga_satuan INTEGER NOT NULL,
        subtotal INTEGER NOT NULL
      )''',
      '''CREATE TABLE IF NOT EXISTS pengambilan_batch (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        apotek_id INTEGER NOT NULL,
        baris_penjualan_id INTEGER NOT NULL,
        batch_id INTEGER NOT NULL,
        jumlah INTEGER NOT NULL CHECK (jumlah > 0),
        harga_beli_satuan INTEGER NOT NULL
      )''',
      '''CREATE TABLE IF NOT EXISTS resep_terverifikasi (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        uuid TEXT NOT NULL UNIQUE,
        apotek_id INTEGER NOT NULL,
        nomor_resep TEXT NOT NULL,
        nama_dokter TEXT NOT NULL,
        nama_pasien TEXT NOT NULL,
        usia_pasien INTEGER CHECK (usia_pasien IS NULL OR (usia_pasien BETWEEN 0 AND 120)),
        satuan_usia TEXT NOT NULL DEFAULT 'tahun' CHECK (satuan_usia IN ('tahun','bulan')),
        daftar_obat_json TEXT NOT NULL,
        peringatan_ai_json TEXT NOT NULL DEFAULT '[]',
        catatan_klinis TEXT,
        status TEXT NOT NULL CHECK (status IN ('siap_ditebus','ditebus','ditolak','batal')),
        alasan_penolakan TEXT,
        diverifikasi_oleh INTEGER NOT NULL,
        diverifikasi_pada TEXT NOT NULL,
        ditebus_pada TEXT,
        penjualan_id INTEGER
      )''',
      '''CREATE TABLE IF NOT EXISTS penerimaan (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        uuid TEXT NOT NULL UNIQUE,
        apotek_id INTEGER NOT NULL,
        nomor TEXT NOT NULL UNIQUE,
        kunci_idempoten TEXT NOT NULL UNIQUE,
        pemasok_id INTEGER NOT NULL,
        nomor_faktur TEXT NOT NULL,
        tanggal_faktur TEXT NOT NULL,
        waktu TEXT NOT NULL,
        total INTEGER NOT NULL CHECK (total >= 0),
        lampiran_id TEXT,
        dibuat_oleh INTEGER NOT NULL
      )''',
      '''CREATE TABLE IF NOT EXISTS baris_penerimaan (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        apotek_id INTEGER NOT NULL,
        penerimaan_id INTEGER NOT NULL,
        barang_id INTEGER NOT NULL,
        batch_id INTEGER NOT NULL,
        nomor_batch TEXT NOT NULL,
        tanggal_kedaluwarsa TEXT NOT NULL,
        jumlah INTEGER NOT NULL CHECK (jumlah > 0),
        harga_beli INTEGER NOT NULL,
        subtotal INTEGER NOT NULL
      )''',
      '''CREATE TABLE IF NOT EXISTS opname (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        uuid TEXT NOT NULL UNIQUE,
        apotek_id INTEGER NOT NULL,
        nomor TEXT NOT NULL UNIQUE,
        kunci_idempoten TEXT NOT NULL UNIQUE,
        waktu TEXT NOT NULL,
        catatan TEXT,
        dibuat_oleh INTEGER NOT NULL
      )''',
      '''CREATE TABLE IF NOT EXISTS baris_opname (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        apotek_id INTEGER NOT NULL,
        opname_id INTEGER NOT NULL,
        batch_id INTEGER NOT NULL,
        stok_sistem INTEGER NOT NULL,
        stok_fisik INTEGER NOT NULL CHECK (stok_fisik >= 0),
        selisih INTEGER NOT NULL,
        nilai_selisih INTEGER NOT NULL,
        keterangan TEXT
      )''',
      '''CREATE TABLE IF NOT EXISTS pengajuan_pengurangan (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        uuid TEXT NOT NULL UNIQUE,
        apotek_id INTEGER NOT NULL,
        nomor TEXT NOT NULL UNIQUE,
        alasan TEXT NOT NULL,
        pemasok_id INTEGER,
        lampiran_id TEXT,
        status TEXT NOT NULL CHECK (status IN ('menunggu','disetujui','ditolak','dikembalikan')),
        catatan_keputusan TEXT,
        dibuat_oleh INTEGER NOT NULL,
        dibuat_pada TEXT NOT NULL,
        diputuskan_oleh INTEGER,
        diputuskan_pada TEXT
      )''',
      '''CREATE TABLE IF NOT EXISTS baris_pengajuan (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        apotek_id INTEGER NOT NULL,
        pengajuan_id INTEGER NOT NULL,
        batch_id INTEGER NOT NULL,
        jumlah_diajukan INTEGER NOT NULL CHECK (jumlah_diajukan > 0),
        harga_beli_satuan INTEGER NOT NULL,
        keterangan TEXT
      )''',
      '''CREATE TABLE IF NOT EXISTS akun (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        apotek_id INTEGER NOT NULL,
        kode TEXT NOT NULL UNIQUE,
        nama TEXT NOT NULL,
        tipe TEXT NOT NULL,
        saldo_normal TEXT NOT NULL
      )''',
      '''CREATE TABLE IF NOT EXISTS jurnal (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        uuid TEXT NOT NULL UNIQUE,
        apotek_id INTEGER NOT NULL,
        nomor TEXT NOT NULL UNIQUE,
        tanggal TEXT NOT NULL,
        periode TEXT NOT NULL,
        jenis TEXT NOT NULL,
        keterangan TEXT NOT NULL,
        dibuat_oleh INTEGER
      )''',
      '''CREATE TABLE IF NOT EXISTS baris_jurnal (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        apotek_id INTEGER NOT NULL,
        jurnal_id INTEGER NOT NULL,
        akun_kode TEXT NOT NULL,
        debit INTEGER NOT NULL DEFAULT 0 CHECK (debit >= 0),
        kredit INTEGER NOT NULL DEFAULT 0 CHECK (kredit >= 0)
      )''',
      '''CREATE TABLE IF NOT EXISTS periode_akuntansi (
        periode TEXT PRIMARY KEY,
        apotek_id INTEGER NOT NULL,
        status TEXT NOT NULL DEFAULT 'terbuka',
        ditutup_pada TEXT
      )''',
      '''CREATE TABLE IF NOT EXISTS utang_pemasok (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        apotek_id INTEGER NOT NULL,
        pemasok_id INTEGER NOT NULL,
        penerimaan_id INTEGER NOT NULL,
        nomor_faktur TEXT NOT NULL,
        total INTEGER NOT NULL,
        terbayar INTEGER NOT NULL DEFAULT 0,
        status TEXT NOT NULL DEFAULT 'belum_lunas',
        jatuh_tempo TEXT
      )''',
      '''CREATE TABLE IF NOT EXISTS surat_pesanan (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        apotek_id INTEGER NOT NULL,
        nomor TEXT NOT NULL UNIQUE,
        pemasok_id INTEGER NOT NULL,
        status TEXT NOT NULL DEFAULT 'menunggu_ttd',
        daftar_item_json TEXT NOT NULL,
        dibuat_pada TEXT NOT NULL
      )''',
      '''CREATE TABLE IF NOT EXISTS notifikasi (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        apotek_id INTEGER NOT NULL,
        jenis TEXT NOT NULL,
        judul TEXT NOT NULL,
        isi TEXT NOT NULL,
        dibaca INTEGER NOT NULL DEFAULT 0,
        dibuat_pada TEXT NOT NULL
      )''',
      '''CREATE TABLE IF NOT EXISTS jejak_audit (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        apotek_id INTEGER NOT NULL,
        pengguna_id INTEGER,
        aksi TEXT NOT NULL,
        entitas TEXT NOT NULL,
        entitas_id TEXT,
        hasil TEXT NOT NULL,
        detail_json TEXT,
        waktu TEXT NOT NULL
      )''',
      '''CREATE TABLE IF NOT EXISTS urutan_nomor (
        kunci TEXT PRIMARY KEY,
        nilai INTEGER NOT NULL DEFAULT 0
      )''',
    ];
    for (final sql in ddl) {
      await customStatement(sql);
    }
  }

  /// Apakah apotek lokal sudah pernah diinisialisasi.
  Future<bool> sudahAdaApotek() async {
    final rows = await customSelect('SELECT COUNT(*) AS c FROM apotek').get();
    return (rows.first.read<int>('c')) > 0;
  }

  Future<String> buatNomorUrut(String prefix) async {
    final now = DateTime.now();
    final ym = '${now.year}${now.month.toString().padLeft(2, '0')}';
    final kunci = '$prefix-$ym';
    final rows = await customSelect(
      'SELECT nilai FROM urutan_nomor WHERE kunci = ?',
      variables: [Variable.withString(kunci)],
    ).get();
    final next = rows.isEmpty ? 1 : rows.first.read<int>('nilai') + 1;
    await customStatement(
      'INSERT OR REPLACE INTO urutan_nomor (kunci, nilai) VALUES (?, ?)',
      [kunci, next],
    );
    return '$prefix-$ym-${next.toString().padLeft(5, '0')}';
  }

  Future<void> catatAuditLokal({
    required int apotekId,
    int? penggunaId,
    required String aksi,
    required String entitas,
    String? entitasId,
    String hasil = 'berhasil',
    Map<String, dynamic>? detail,
  }) async {
    await customInsert(
      '''INSERT INTO jejak_audit (apotek_id, pengguna_id, aksi, entitas, entitas_id, hasil, detail_json, waktu)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?)''',
      variables: [
        Variable.withInt(apotekId),
        penggunaId == null
            ? const Variable<int>(null)
            : Variable.withInt(penggunaId),
        Variable.withString(aksi),
        Variable.withString(entitas),
        entitasId == null
            ? const Variable<String>(null)
            : Variable.withString(entitasId),
        Variable.withString(hasil),
        detail == null
            ? const Variable<String>(null)
            : Variable.withString(jsonEncode(detail)),
        Variable.withString(DateTime.now().toIso8601String()),
      ],
    );
  }

  /// Setup pertama kali Mode Lokal: buat apotek, bagan akun, akun Owner, dan opsional data demo.
  Future<int> setupApotekLokal({
    required String namaApotek,
    String? alamat,
    String? telepon,
    required String ownerUsername,
    required String ownerNama,
    required String ownerSandi,
    bool isiDataDemo = false,
  }) async {
    const uuid = Uuid();
    final nowIso = DateTime.now().toIso8601String();
    final apotekId = await transaction(() async {
      final aId = await customInsert(
        '''INSERT INTO apotek (uuid, kode, nama, alamat, telepon, aktif, dibuat_pada)
           VALUES (?, ?, ?, ?, ?, 1, ?)''',
        variables: [
          Variable.withString(uuid.v4()),
          Variable.withString('LOKAL1'),
          Variable.withString(namaApotek.trim()),
          alamat == null || alamat.trim().isEmpty
              ? const Variable<String>(null)
              : Variable.withString(alamat.trim()),
          telepon == null || telepon.trim().isEmpty
              ? const Variable<String>(null)
              : Variable.withString(telepon.trim()),
          Variable.withString(nowIso),
        ],
      );

      final kepalaStruk = (alamat != null && alamat.trim().isNotEmpty)
          ? '${namaApotek.trim()}\n${alamat.trim()}'
          : namaApotek.trim();
      await customInsert(
        '''INSERT INTO pengaturan_apotek
           (apotek_id, batas_near_expired_hari, laporan_bulanan_tanggal, kepala_struk, kaki_struk, bank_nama, bank_nomor_rekening, bank_atas_nama)
           VALUES (?, 90, 3, ?, 'Terima kasih, semoga lekas sembuh', 'BRI', '1042008912', ?)''',
        variables: [
          Variable.withInt(aId),
          Variable.withString(kepalaStruk),
          Variable.withString(namaApotek.trim()),
        ],
      );

      // Bagan akun standar (sesuai shared/konstanta.json)
      const akunStandar = [
        ('1110', 'Kas', 'aset', 'debit'),
        ('1120', 'Bank & QRIS', 'aset', 'debit'),
        ('1140', 'Persediaan Obat', 'aset', 'debit'),
        ('1141', 'Cadangan Penurunan Persediaan', 'aset', 'kredit'),
        ('1210', 'Peralatan Apotek', 'aset', 'debit'),
        ('1211', 'Akumulasi Penyusutan Peralatan', 'aset', 'kredit'),
        ('2110', 'Utang Usaha (PBF)', 'liabilitas', 'kredit'),
        ('2120', 'Utang Beban', 'liabilitas', 'kredit'),
        ('3110', 'Modal Pemilik', 'ekuitas', 'kredit'),
        ('3120', 'Prive Pemilik', 'ekuitas', 'debit'),
        ('3200', 'Laba Ditahan', 'ekuitas', 'kredit'),
        ('4110', 'Penjualan Obat', 'pendapatan', 'kredit'),
        ('5110', 'Harga Pokok Penjualan (HPP)', 'beban', 'debit'),
        ('5120', 'Kerugian Pengurangan Stok', 'beban', 'debit'),
        ('5130', 'Beban Penyusutan', 'beban', 'debit'),
        ('5210', 'Beban Gaji & Operasional', 'beban', 'debit'),
        ('5220', 'Beban Listrik, Air & Sewa', 'beban', 'debit'),
        ('5240', 'Beban Lain-lain', 'beban', 'debit'),
      ];
      for (final ak in akunStandar) {
        await customInsert(
          'INSERT OR IGNORE INTO akun (apotek_id, kode, nama, tipe, saldo_normal) VALUES (?, ?, ?, ?, ?)',
          variables: [
            Variable.withInt(aId),
            Variable.withString(ak.$1),
            Variable.withString(ak.$2),
            Variable.withString(ak.$3),
            Variable.withString(ak.$4),
          ],
        );
      }

      // Akun Owner
      await customInsert(
        '''INSERT INTO pengguna (uuid, apotek_id, username, nama_lengkap, kata_sandi_hash, peran, aktif, wajib_ganti_sandi, dibuat_pada)
           VALUES (?, ?, ?, ?, ?, 'pemilik', 1, 0, ?)''',
        variables: [
          Variable.withString(uuid.v4()),
          Variable.withInt(aId),
          Variable.withString(ownerUsername.trim().toLowerCase()),
          Variable.withString(ownerNama.trim()),
          Variable.withString(SandiLokal.hashKataSandi(ownerSandi)),
          Variable.withString(nowIso),
        ],
      );

      if (isiDataDemo) {
        await _isiSeedDemoLokal(aId, nowIso);
      }
      return aId;
    });
    return apotekId;
  }

  Future<void> _isiSeedDemoLokal(int apotekId, String nowIso) async {
    const uuid = Uuid();
    final hashDemo = SandiLokal.hashKataSandi('Demo12345');

    for (final u in const [
      ('apoteker1', 'Apoteker Demo', 'apa'),
      ('gudang1', 'Staf Gudang Demo', 'staf_gudang'),
      ('kasir1', 'Kasir Demo', 'kasir'),
    ]) {
      await customInsert(
        '''INSERT OR IGNORE INTO pengguna (uuid, apotek_id, username, nama_lengkap, kata_sandi_hash, peran, aktif, wajib_ganti_sandi, dibuat_pada)
           VALUES (?, ?, ?, ?, ?, ?, 1, 0, ?)''',
        variables: [
          Variable.withString(uuid.v4()),
          Variable.withInt(apotekId),
          Variable.withString(u.$1),
          Variable.withString(u.$2),
          Variable.withString(hashDemo),
          Variable.withString(u.$3),
          Variable.withString(nowIso),
        ],
      );
    }

    final pbf1 = await customInsert(
      '''INSERT INTO pemasok (uuid, apotek_id, kode, nama, nama_kontak, telepon, alamat)
         VALUES (?, ?, 'PBF01', 'PT Bina San Prima', 'Budi', '081211112222', 'Pekanbaru')''',
      variables: [Variable.withString(uuid.v4()), Variable.withInt(apotekId)],
    );
    final pbf2 = await customInsert(
      '''INSERT INTO pemasok (uuid, apotek_id, kode, nama, nama_kontak, telepon, alamat)
         VALUES (?, ?, 'PBF02', 'PT Enseval Putera Megatrading', 'Siti', '081233334444', 'Pekanbaru')''',
      variables: [Variable.withString(uuid.v4()), Variable.withInt(apotekId)],
    );

    String tglPlus(int hari) {
      final d = DateTime.now().add(Duration(days: hari));
      return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    }

    final obatDemo = [
      ('PCT500', '899000100001', 'Paracetamol 500 mg', 'generik', 'bebas', 'strip', 10000, 20, pbf1, [(6200, 25, 45), (6500, 80, 365)]),
      ('AMX500', '899000100002', 'Amoxicillin 500 mg', 'generik', 'keras', 'strip', 15000, 15, pbf1, [(9800, 20, 60), (10000, 70, 420)]),
      ('OBH100', '899000100003', 'OBH Combi 100 ml', 'paten', 'bebas_terbatas', 'botol', 22000, 10, pbf2, [(15000, 12, 25), (15500, 40, 300)]),
      ('ANT01', '899000100004', 'Antasida Doen', 'generik', 'bebas', 'strip', 6000, 20, pbf1, [(3500, 120, 400)]),
      ('CTM04', '899000100005', 'CTM 4 mg', 'generik', 'bebas_terbatas', 'strip', 4000, 25, pbf1, [(2000, 150, 500)]),
      ('OMZ20', '899000100006', 'Omeprazole 20 mg', 'generik', 'keras', 'strip', 18000, 10, pbf2, [(12000, 60, 380)]),
      ('VITC500', '899000100007', 'Vitamin C 500 mg', 'paten', 'bebas', 'botol', 35000, 10, pbf2, [(25000, 40, 540)]),
      ('PAN500', '899000100008', 'Panadol Extra', 'paten', 'bebas', 'strip', 14000, 15, pbf2, [(10500, 90, 410)]),
      ('PSE30', '899000100009', 'Rhinos SR', 'paten', 'prekursor', 'strip', 45000, 5, pbf2, [(33000, 30, 390)]),
      ('CEF500', '899000100010', 'Cefadroxil 500 mg', 'generik', 'keras', 'strip', 24000, 10, pbf1, [(17000, 50, 310)]),
      ('AML05', '899000100016', 'Amlodipine 5 mg', 'generik', 'keras', 'strip', 12000, 15, pbf1, [(7500, 30, 75), (7800, 80, 520)]),
      ('SIM20', '899000100018', 'Simvastatin 20 mg', 'generik', 'keras', 'strip', 16000, 10, pbf2, [(10500, 55, 400)]),
      ('MET500', '899000100019', 'Metformin 500 mg', 'generik', 'keras', 'strip', 9500, 15, pbf1, [(6000, 85, 510)]),
      ('CTZ10', '899000100024', 'Cetirizine 10 mg', 'generik', 'keras', 'strip', 10000, 15, pbf1, [(6000, 80, 480)]),
      ('HDC01', '899000100028', 'Hydrocortisone 2,5% Salep 5 g', 'generik', 'keras', 'tube', 13000, 8, pbf1, [(8500, 6, 55)]),
    ];

    int totalPersediaan = 0;
    for (final o in obatDemo) {
      final brgId = await customInsert(
        '''INSERT INTO barang (uuid, apotek_id, kode, barcode, nama, kategori, golongan, satuan, harga_jual, stok_minimum, pemasok_utama_id)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)''',
        variables: [
          Variable.withString(uuid.v4()),
          Variable.withInt(apotekId),
          Variable.withString(o.$1),
          Variable.withString(o.$2),
          Variable.withString(o.$3),
          Variable.withString(o.$4),
          Variable.withString(o.$5),
          Variable.withString(o.$6),
          Variable.withInt(o.$7),
          Variable.withInt(o.$8),
          Variable.withInt(o.$9),
        ],
      );
      int idx = 1;
      for (final bt in o.$10) {
        await customInsert(
          '''INSERT INTO batch_barang (uuid, apotek_id, barang_id, nomor_batch, tanggal_kedaluwarsa, harga_beli, stok)
             VALUES (?, ?, ?, ?, ?, ?, ?)''',
          variables: [
            Variable.withString(uuid.v4()),
            Variable.withInt(apotekId),
            Variable.withInt(brgId),
            Variable.withString('${o.$1}-0$idx'),
            Variable.withString(tglPlus(bt.$3)),
            Variable.withInt(bt.$1),
            Variable.withInt(bt.$2),
          ],
        );
        totalPersediaan += bt.$1 * bt.$2;
        idx++;
      }
    }

    // Jurnal saldo awal otomatis
    final tgl = nowIso.substring(0, 10);
    final periode = tgl.substring(0, 7);
    final noJu = await buatNomorUrut('JU');
    final jId = await customInsert(
      '''INSERT INTO jurnal (uuid, apotek_id, nomor, tanggal, periode, jenis, keterangan)
         VALUES (?, ?, ?, ?, ?, 'saldo_awal', 'Saldo awal demo lokal')''',
      variables: [
        Variable.withString(uuid.v4()),
        Variable.withInt(apotekId),
        Variable.withString(noJu),
        Variable.withString(tgl),
        Variable.withString(periode),
      ],
    );
    const kasAwal = 10000000;
    await customInsert(
      'INSERT INTO baris_jurnal (apotek_id, jurnal_id, akun_kode, debit, kredit) VALUES (?, ?, ?, ?, 0)',
      variables: [Variable.withInt(apotekId), Variable.withInt(jId), Variable.withString('1110'), Variable.withInt(kasAwal)],
    );
    await customInsert(
      'INSERT INTO baris_jurnal (apotek_id, jurnal_id, akun_kode, debit, kredit) VALUES (?, ?, ?, ?, 0)',
      variables: [Variable.withInt(apotekId), Variable.withInt(jId), Variable.withString('1140'), Variable.withInt(totalPersediaan)],
    );
    await customInsert(
      'INSERT INTO baris_jurnal (apotek_id, jurnal_id, akun_kode, debit, kredit) VALUES (?, ?, ?, 0, ?)',
      variables: [Variable.withInt(apotekId), Variable.withInt(jId), Variable.withString('3110'), Variable.withInt(kasAwal + totalPersediaan)],
    );
  }

  static const List<String> _semuaTabelEkspor = [
    'apotek',
    'pengaturan_apotek',
    'pengguna',
    'pemasok',
    'barang',
    'batch_barang',
    'lampiran',
    'penjualan',
    'baris_penjualan',
    'pengambilan_batch',
    'resep_terverifikasi',
    'penerimaan',
    'baris_penerimaan',
    'opname',
    'baris_opname',
    'pengajuan_pengurangan',
    'baris_pengajuan',
    'akun',
    'jurnal',
    'baris_jurnal',
    'periode_akuntansi',
    'utang_pemasok',
    'surat_pesanan',
    'notifikasi',
    'jejak_audit',
    'urutan_nomor',
  ];

  /// Ekspor seluruh data lokal menjadi JSON paket cadangan `.pharmapos` (dengan versi skema & checksum SHA-256).
  Future<String> eksporPaketCadangan() async {
    final tabel = <String, List<Map<String, dynamic>>>{};
    for (final nama in _semuaTabelEkspor) {
      final rows = await customSelect('SELECT * FROM $nama').get();
      tabel[nama] = rows.map((r) => Map<String, dynamic>.from(r.data)).toList();
    }
    final isi = {
      'format': 'pharmapos_backup',
      'versi_skema': versiSkemaSaatIni,
      'dibuat_pada': DateTime.now().toIso8601String(),
      'tabel': tabel,
    };
    final isiJson = jsonEncode(isi);
    final checksum = SandiLokal.sha256Hex(utf8.encode(isiJson));
    return jsonEncode({
      'checksum_sha256': checksum,
      'paket': isi,
    });
  }

  /// Pulihkan seluruh data lokal dari JSON cadangan `.pharmapos`.
  /// Menolak jika versi skema cadangan > versi aplikasi saat ini.
  Future<Map<String, int>> pulihkanPaketCadangan(String rawJson) async {
    final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
    final paket = decoded['paket'] as Map<String, dynamic>?;
    final checksum = decoded['checksum_sha256'] as String?;
    if (paket == null || paket['format'] != 'pharmapos_backup') {
      throw const FormatException('Berkas cadangan tidak valid.');
    }
    if (checksum != null &&
        checksum != SandiLokal.sha256Hex(utf8.encode(jsonEncode(paket)))) {
      throw const FormatException(
          'Checksum berkas cadangan tidak cocok (berkas rusak).');
    }
    final versi = (paket['versi_skema'] as num?)?.toInt() ?? 1;
    if (versi > versiSkemaSaatIni) {
      throw const FormatException(
          'Perbarui aplikasi terlebih dahulu untuk memulihkan cadangan ini.');
    }

    final tabel = (paket['tabel'] as Map<String, dynamic>);
    final ringkasan = <String, int>{};

    await transaction(() async {
      for (final nama in _semuaTabelEkspor.reversed) {
        await customStatement('DELETE FROM $nama');
      }
      for (final nama in _semuaTabelEkspor) {
        final rows = (tabel[nama] as List?) ?? const [];
        ringkasan[nama] = rows.length;
        for (final raw in rows) {
          final m = Map<String, dynamic>.from(raw as Map);
          if (m.isEmpty) continue;
          final kolom = m.keys.toList();
          final placeholders = List.filled(kolom.length, '?').join(', ');
          final nilai = kolom.map((k) => m[k]).toList();
          await customStatement(
            'INSERT OR REPLACE INTO $nama (${kolom.join(', ')}) VALUES ($placeholders)',
            nilai,
          );
        }
      }
    });
    return ringkasan;
  }
}

final mesinLokalDbProvider = Provider<MesinLokalDb>((ref) {
  final db = MesinLokalDb.bukaBerkas();
  ref.onDispose(() => db.close());
  return db;
});
