import 'dart:convert';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../logika/sandi_lokal.dart';
import 'generator_demo_lokal.dart';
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
        bank_atas_nama TEXT,
        status_pkp INTEGER NOT NULL DEFAULT 0,
        npwp TEXT,
        nama_pkp TEXT,
        harga_termasuk_ppn INTEGER NOT NULL DEFAULT 1,
        tarif_ppn_persen INTEGER NOT NULL DEFAULT 12,
        dpp_pembilang INTEGER NOT NULL DEFAULT 11,
        dpp_penyebut INTEGER NOT NULL DEFAULT 12,
        tanggal_berlaku_ppn TEXT DEFAULT '2025-01-01',
        pph_final_aktif INTEGER NOT NULL DEFAULT 1,
        bentuk_usaha TEXT NOT NULL DEFAULT 'pt_perorangan',
        nama_apj TEXT,
        nomor_sipa TEXT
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
        status_pkp INTEGER NOT NULL DEFAULT 1,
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
        bank_edc TEXT,
        resep_nomor TEXT,
        resep_pasien TEXT,
        resep_dokter TEXT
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
      '''CREATE TABLE IF NOT EXISTS aset_tetap (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        apotek_id INTEGER NOT NULL,
        kode TEXT NOT NULL,
        nama TEXT NOT NULL,
        nilai_perolehan INTEGER NOT NULL,
        umur_manfaat_bulan INTEGER NOT NULL DEFAULT 60,
        akumulasi_penyusutan INTEGER NOT NULL DEFAULT 0,
        tanggal_perolehan TEXT NOT NULL
      )''',
      '''CREATE TABLE IF NOT EXISTS anggaran (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        apotek_id INTEGER NOT NULL,
        periode TEXT NOT NULL,
        akun_kode TEXT NOT NULL,
        nominal_anggaran INTEGER NOT NULL
      )''',
    ];
    for (final sql in ddl) {
      await customStatement(sql);
    }
    for (final alter in const [
      'ALTER TABLE penjualan ADD COLUMN resep_nomor TEXT',
      'ALTER TABLE penjualan ADD COLUMN resep_pasien TEXT',
      'ALTER TABLE penjualan ADD COLUMN resep_dokter TEXT',
      'ALTER TABLE penjualan ADD COLUMN dpp_nilai_lain INTEGER NOT NULL DEFAULT 0',
      'ALTER TABLE penjualan ADD COLUMN ppn_nominal INTEGER NOT NULL DEFAULT 0',
      'ALTER TABLE penjualan ADD COLUMN status_pkp_saat_transaksi INTEGER NOT NULL DEFAULT 0',
      'ALTER TABLE penerimaan ADD COLUMN ppn_masukan INTEGER NOT NULL DEFAULT 0',
      'ALTER TABLE pemasok ADD COLUMN status_pkp INTEGER NOT NULL DEFAULT 1',
      'ALTER TABLE pengaturan_apotek ADD COLUMN status_pkp INTEGER NOT NULL DEFAULT 0',
      'ALTER TABLE pengaturan_apotek ADD COLUMN npwp TEXT',
      'ALTER TABLE pengaturan_apotek ADD COLUMN nama_pkp TEXT',
      'ALTER TABLE pengaturan_apotek ADD COLUMN harga_termasuk_ppn INTEGER NOT NULL DEFAULT 1',
      'ALTER TABLE pengaturan_apotek ADD COLUMN tarif_ppn_persen INTEGER NOT NULL DEFAULT 12',
      'ALTER TABLE pengaturan_apotek ADD COLUMN dpp_pembilang INTEGER NOT NULL DEFAULT 11',
      'ALTER TABLE pengaturan_apotek ADD COLUMN dpp_penyebut INTEGER NOT NULL DEFAULT 12',
      "ALTER TABLE pengaturan_apotek ADD COLUMN tanggal_berlaku_ppn TEXT DEFAULT '2025-01-01'",
      'ALTER TABLE pengaturan_apotek ADD COLUMN pph_final_aktif INTEGER NOT NULL DEFAULT 1',
      "ALTER TABLE pengaturan_apotek ADD COLUMN bentuk_usaha TEXT NOT NULL DEFAULT 'pt_perorangan'",
      'ALTER TABLE pengaturan_apotek ADD COLUMN nama_apj TEXT',
      'ALTER TABLE pengaturan_apotek ADD COLUMN nomor_sipa TEXT',
    ]) {
      try {
        await customStatement(alter);
      } catch (_) {}
    }
    await migrasikanFormatResepLama();
    await pastikanAkunPajakTersedia();
  }

  /// Pastikan 5 akun pajak standar (PPN Masukan, Utang PPN Keluaran, Utang PPN,
  /// Utang PPh Final, Beban PPh Final UMKM) selalu ada pada database lama maupun baru.
  Future<void> pastikanAkunPajakTersedia() async {
    try {
      final apoteks = await customSelect('SELECT id FROM apotek').get();
      const akunPajak = [
        ('1150', 'PPN Masukan', 'aset', 'debit'),
        ('2130', 'Utang PPN Keluaran', 'liabilitas', 'kredit'),
        ('2131', 'Utang PPN', 'liabilitas', 'kredit'),
        ('2140', 'Utang PPh Final', 'liabilitas', 'kredit'),
        ('5310', 'Beban PPh Final UMKM', 'beban', 'debit'),
      ];
      for (final a in apoteks) {
        final aId = a.read<int>('id');
        for (final ak in akunPajak) {
          await customStatement(
            '''INSERT OR IGNORE INTO akun (apotek_id, kode, nama, tipe, saldo_normal)
               VALUES (?, ?, ?, ?, ?)''',
            [aId, ak.$1, ak.$2, ak.$3, ak.$4],
          );
        }
      }
    } catch (_) {}
  }

  /// Migrasi data resep lama yang elemen daftar_obat/peringatan_ai masih berupa teks polos
  /// menjadi objek terstruktur sesuai format backend.
  Future<void> migrasikanFormatResepLama() async {
    try {
      final rows = await customSelect(
        'SELECT id, daftar_obat_json, peringatan_ai_json FROM resep_terverifikasi',
      ).get();
      for (final r in rows) {
        final id = r.read<int>('id');
        bool berubah = false;
        final obatRaw = jsonDecode(r.read<String>('daftar_obat_json'));
        final obatBaru = <Map<String, dynamic>>[];
        if (obatRaw is List) {
          for (final item in obatRaw) {
            if (item is Map) {
              obatBaru.add(Map<String, dynamic>.from(item));
            } else {
              berubah = true;
              obatBaru.add({
                'nama': item?.toString() ?? '-',
                'dosis': 'Sesuai anjuran dokter',
                'jumlah': '1',
              });
            }
          }
        }
        final perRaw = jsonDecode(r.read<String>('peringatan_ai_json'));
        final perBaru = <Map<String, dynamic>>[];
        if (perRaw is List) {
          for (final p in perRaw) {
            if (p is Map) {
              perBaru.add(Map<String, dynamic>.from(p));
            } else {
              berubah = true;
              perBaru.add({
                'judul': p?.toString() ?? 'Peringatan Interaksi',
                'tingkat': 'sedang',
              });
            }
          }
        }
        if (berubah) {
          await customStatement(
            'UPDATE resep_terverifikasi SET daftar_obat_json = ?, peringatan_ai_json = ? WHERE id = ?',
            [jsonEncode(obatBaru), jsonEncode(perBaru), id],
          );
        }
      }
    } catch (_) {}
  }

  /// Apakah apotek lokal sudah pernah diinisialisasi.
  Future<bool> sudahAdaApotek() async {
    final rows = await customSelect('SELECT COUNT(*) AS c FROM apotek').get();
    return (rows.first.read<int>('c')) > 0;
  }

  /// Mengembalikan daftar akun demo yang aktif pada Mode Lokal.
  /// Mengembalikan list kosong jika apotek tidak berisi data demo (mis. setelah "Hapus Data Contoh").
  Future<List<({String label, String username, String peran})>>
      ambilAkunDemoTersedia() async {
    final demoStaff = await customSelect(
      "SELECT username, peran FROM pengguna WHERE aktif = 1 AND username IN ('apoteker1', 'gudang1', 'kasir1')",
    ).get();
    if (demoStaff.isEmpty) return const [];

    final semua = await customSelect(
      'SELECT username, peran FROM pengguna WHERE aktif = 1 ORDER BY id ASC',
    ).get();
    final hasil = <({String label, String username, String peran})>[];
    String? ownerUser;
    for (final r in semua) {
      if (r.read<String>('peran') == 'pemilik') {
        ownerUser = r.read<String>('username');
        break;
      }
    }
    if (ownerUser != null && ownerUser == 'pemilik1') {
      hasil.add((label: 'Owner', username: ownerUser, peran: 'pemilik'));
    }
    for (final (label, uname, peran) in const [
      ('Apoteker', 'apoteker1', 'apa'),
      ('Gudang', 'gudang1', 'staf_gudang'),
      ('Kasir', 'kasir1', 'kasir'),
    ]) {
      if (demoStaff.any((r) => r.read<String>('username') == uname)) {
        hasil.add((label: label, username: uname, peran: peran));
      }
    }
    return hasil;
  }

  Future<String> buatNomorUrut(String prefix, {DateTime? waktu}) async {
    final now = waktu ?? DateTime.now();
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
    DateTime? waktu,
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
        Variable.withString((waktu ?? DateTime.now()).toIso8601String()),
      ],
    );
  }

  /// Setup pertama kali Mode Lokal: buat apotek, bagan akun, akun Owner, dan opsional data demo 90 hari.
  Future<int> setupApotekLokal({
    required String namaApotek,
    String? alamat,
    String? telepon,
    required String ownerUsername,
    required String ownerNama,
    required String ownerSandi,
    bool isiDataDemo = false,
    void Function(String pesan, double progres)? onProgres,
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
        ('1150', 'PPN Masukan', 'aset', 'debit'),
        ('1210', 'Peralatan Apotek', 'aset', 'debit'),
        ('1211', 'Akumulasi Penyusutan Peralatan', 'aset', 'kredit'),
        ('2110', 'Utang Usaha (PBF)', 'liabilitas', 'kredit'),
        ('2120', 'Utang Beban', 'liabilitas', 'kredit'),
        ('2130', 'Utang PPN Keluaran', 'liabilitas', 'kredit'),
        ('2131', 'Utang PPN', 'liabilitas', 'kredit'),
        ('2140', 'Utang PPh Final', 'liabilitas', 'kredit'),
        ('3110', 'Modal Pemilik', 'ekuitas', 'kredit'),
        ('3120', 'Prive Pemilik', 'ekuitas', 'debit'),
        ('3200', 'Laba Ditahan', 'ekuitas', 'kredit'),
        ('4110', 'Penjualan Obat', 'pendapatan', 'kredit'),
        ('5110', 'Harga Pokok Penjualan (HPP)', 'beban', 'debit'),
        ('5120', 'Kerugian Pengurangan Stok', 'beban', 'debit'),
        ('5130', 'Beban Penyusutan', 'beban', 'debit'),
        ('5210', 'Beban Gaji & Tunjangan', 'beban', 'debit'),
        ('5220', 'Beban Sewa Tempat', 'beban', 'debit'),
        ('5230', 'Beban Listrik, Air & Internet', 'beban', 'debit'),
        ('5240', 'Beban Perlengkapan & ATK', 'beban', 'debit'),
        ('5250', 'Beban Administrasi Bank & MDR', 'beban', 'debit'),
        ('5290', 'Beban Operasional Lain-lain', 'beban', 'debit'),
        ('5310', 'Beban PPh Final UMKM', 'beban', 'debit'),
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

      return aId;
    });
    if (isiDataDemo) {
      await GeneratorDemoLokal(this).jalankan(
        apotekId: apotekId,
        onProgres: onProgres,
      );
    }
    return apotekId;
  }

  /// Pastikan 3 akun demo (apoteker1, gudang1, kasir1) ada untuk apotek ini.
  Future<void> pastikanAkunDemoTersedia(int apotekId) async {
    const uuid = Uuid();
    final nowIso = DateTime.now().toIso8601String();
    final hashDemo = SandiLokal.hashKataSandi('Demo12345');

    for (final u in const [
      ('apoteker1', 'Apoteker Demo', 'apa'),
      ('gudang1', 'Staf Gudang Demo', 'staf_gudang'),
      ('kasir1', 'Kasir Demo', 'kasir'),
    ]) {
      final ada = await customSelect(
        'SELECT id FROM pengguna WHERE apotek_id = ? AND username = ?',
        variables: [Variable.withInt(apotekId), Variable.withString(u.$1)],
      ).get();
      if (ada.isEmpty) {
        await customInsert(
          '''INSERT INTO pengguna (uuid, apotek_id, username, nama_lengkap, kata_sandi_hash, peran, aktif, wajib_ganti_sandi, dibuat_pada)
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
    }
  }

  /// Bersihkan seluruh data operasional & akun demo, sisakan akun pemilik dan bagan akun.
  Future<void> bersihkanDataOperasional(int apotekId) async {
    await transaction(() async {
      const tabelHapus = [
        'baris_pengajuan',
        'pengajuan_pengurangan',
        'baris_opname',
        'opname',
        'baris_penerimaan',
        'penerimaan',
        'pengambilan_batch',
        'baris_penjualan',
        'penjualan',
        'baris_jurnal',
        'jurnal',
        'periode_akuntansi',
        'utang_pemasok',
        'surat_pesanan',
        'resep_terverifikasi',
        'batch_barang',
        'barang',
        'pemasok',
        'notifikasi',
        'aset_tetap',
        'anggaran',
      ];
      for (final t in tabelHapus) {
        await customStatement('DELETE FROM $t WHERE apotek_id = ?', [apotekId]);
      }
      await customStatement(
        "DELETE FROM pengguna WHERE apotek_id = ? AND peran <> 'pemilik'",
        [apotekId],
      );
      await customStatement('DELETE FROM urutan_nomor');
    });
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
