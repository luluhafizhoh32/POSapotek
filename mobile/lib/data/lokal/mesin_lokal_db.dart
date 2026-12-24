import 'dart:convert';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../logika/kartu_stok_logika.dart';
import '../logika/sandi_lokal.dart';
import 'generator_demo_lokal.dart';
import 'mesin_lokal_exec_web.dart'
    if (dart.library.io) 'mesin_lokal_exec_native.dart' as exec_impl;

/// Database SQLite lokal penuh untuk Mode Lokal (Offline Tanpa Server).
/// Mencerminkan tabel inti PostgreSQL 0001–0015 beserta CHECK constraints,
/// dengan migrasi berversi (onUpgrade) + pemeriksaan skema otomatis via PRAGMA table_info.
class MesinLokalDb extends GeneratedDatabase {
  MesinLokalDb(super.executor);

  factory MesinLokalDb.bukaBerkas() =>
      MesinLokalDb(exec_impl.buatExecutorBerkas());
  factory MesinLokalDb.memori() => MesinLokalDb(exec_impl.buatExecutorMemori());

  /// Versi skema lokal:
  /// - v1: skema dasar (apotek, barang, penjualan, penerimaan, opname, jurnal)
  /// - v2: QRIS & rekening bank di pengaturan_apotek + rebuild lampiran CHECK ('qris')
  /// - v3: pajak PKP/PPh Final, pemasok.status_pkp, 5 akun pajak COA, format resep terstruktur
  /// - v4: riwayat tarif_pajak dinamis + snapshot tarif pada penjualan & penerimaan
  /// - v5: buku besar mutasi_stok append-only, backfill migrasi_saldo, wajib_pindai_batch & perlu_cek_opname
  /// - v6: alur resep masuk (menunggu_verifikasi), lampiran resep/nota_beban, SP-Penerimaan, cara bayar faktur, pengeluaran_lain
  static const int versiSkemaSaatIni = 6;

  /// Catatan hasil migrasi/pemeriksaan skema terakhir untuk diagnostik & log.
  final List<String> logMigrasi = [];

  @override
  int get schemaVersion => versiSkemaSaatIni;

  @override
  Iterable<TableInfo<Table, dynamic>> get allTables => const [];

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await _buatSemuaTabel();
          await _catatLogMigrasi('Skema lokal v$versiSkemaSaatIni dibuat baru.');
        },
        onUpgrade: (m, from, to) async {
          await _catatLogMigrasi('Memulai migrasi database lokal v$from -> v$to...');
          // Pastikan semua tabel & kolom baru tersedia terlebih dahulu sebelum migrasi data
          await periksaDanLengkapiSkema();
          if (from < 2) {
            await _migrasiV2QrisRekening();
          }
          if (from < 3) {
            await _migrasiV3PajakPemasok();
          }
          if (from < 4) {
            await _migrasiV4TarifPajak();
          }
          if (from < 5) {
            await _migrasiV5MutasiStok();
          }
          await _catatLogMigrasi('Migrasi database lokal v$from -> v$to selesai.');
        },
        beforeOpen: (details) async {
          await periksaDanLengkapiSkema();
        },
      );

  Future<void> _catatLogMigrasi(String pesan) async {
    logMigrasi.add(pesan);
    debugPrint('[PharmaPOS DB] $pesan');
  }

  /// Definisi DDL kanonik seluruh tabel (sumber kebenaran tunggal untuk CREATE TABLE & PRAGMA self-check).
  static const List<String> _ddlKanonik = <String>[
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
        nomor_sipa TEXT,
        wajib_pindai_batch INTEGER NOT NULL DEFAULT 0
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
        lokasi_rak TEXT,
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
        stok INTEGER NOT NULL CHECK (stok >= 0),
        perlu_cek_opname INTEGER NOT NULL DEFAULT 0
      )''',
      '''CREATE TABLE IF NOT EXISTS lampiran (
        id TEXT PRIMARY KEY,
        apotek_id INTEGER NOT NULL,
        jenis TEXT NOT NULL CHECK (jenis IN ('faktur','bukti_pengurangan','qris','resep','nota_beban')),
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
        dpp_nilai_lain INTEGER NOT NULL DEFAULT 0,
        ppn_nominal INTEGER NOT NULL DEFAULT 0,
        status_pkp_saat_transaksi INTEGER NOT NULL DEFAULT 0,
        tarif_ppn_persen REAL NOT NULL DEFAULT 12,
        dpp_pembilang INTEGER NOT NULL DEFAULT 11,
        dpp_penyebut INTEGER NOT NULL DEFAULT 12,
        dasar_hukum_ppn TEXT DEFAULT 'PMK 131/2024',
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
        harga_beli_satuan INTEGER NOT NULL,
        bukan_fefo INTEGER NOT NULL DEFAULT 0,
        alasan_bukan_fefo TEXT
      )''',
      '''CREATE TABLE IF NOT EXISTS resep_terverifikasi (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        uuid TEXT NOT NULL UNIQUE,
        apotek_id INTEGER NOT NULL,
        nomor_resep TEXT NOT NULL,
        nama_dokter TEXT,
        sip_dokter TEXT,
        tanggal_resep TEXT,
        nama_pasien TEXT NOT NULL,
        telepon_pasien TEXT,
        usia_pasien INTEGER CHECK (usia_pasien IS NULL OR (usia_pasien BETWEEN 0 AND 120)),
        satuan_usia TEXT NOT NULL DEFAULT 'tahun' CHECK (satuan_usia IN ('tahun','bulan')),
        daftar_obat_json TEXT NOT NULL DEFAULT '[]',
        peringatan_ai_json TEXT NOT NULL DEFAULT '[]',
        catatan_klinis TEXT,
        catatan_kasir TEXT,
        lampiran_id TEXT,
        status TEXT NOT NULL CHECK (status IN ('menunggu_verifikasi','siap_ditebus','ditebus','ditolak','batal')),
        alasan_penolakan TEXT,
        dikirim_oleh INTEGER,
        dikirim_pada TEXT,
        diverifikasi_oleh INTEGER,
        diverifikasi_pada TEXT,
        ditebus_pada TEXT,
        penjualan_id INTEGER,
        jumlah_ditebus_json TEXT NOT NULL DEFAULT '{}'
      )''',
      '''CREATE TABLE IF NOT EXISTS penerimaan (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        uuid TEXT NOT NULL UNIQUE,
        apotek_id INTEGER NOT NULL,
        nomor TEXT NOT NULL UNIQUE,
        kunci_idempoten TEXT NOT NULL UNIQUE,
        pemasok_id INTEGER NOT NULL,
        surat_pesanan_id INTEGER,
        nomor_faktur TEXT NOT NULL,
        tanggal_faktur TEXT NOT NULL,
        cara_bayar TEXT NOT NULL DEFAULT 'tempo',
        jatuh_tempo TEXT,
        referensi_pembayaran TEXT,
        waktu TEXT NOT NULL,
        total INTEGER NOT NULL CHECK (total >= 0),
        ppn_masukan INTEGER NOT NULL DEFAULT 0,
        tarif_ppn_persen REAL NOT NULL DEFAULT 12,
        dpp_pembilang INTEGER NOT NULL DEFAULT 11,
        dpp_penyebut INTEGER NOT NULL DEFAULT 12,
        dasar_hukum_ppn TEXT,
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
        tanggal_faktur TEXT,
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
        golongan TEXT NOT NULL DEFAULT 'umum',
        catatan TEXT,
        status TEXT NOT NULL DEFAULT 'menunggu_ttd',
        daftar_item_json TEXT NOT NULL,
        dibuat_oleh INTEGER,
        ditandatangani_oleh INTEGER,
        ditandatangani_pada TEXT,
        dibagikan_pada TEXT,
        dibuat_pada TEXT NOT NULL
      )''',
      '''CREATE TABLE IF NOT EXISTS pengeluaran_lain (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        apotek_id INTEGER NOT NULL,
        tanggal TEXT NOT NULL,
        kategori_akun_kode TEXT NOT NULL,
        jumlah INTEGER NOT NULL CHECK (jumlah > 0),
        akun_bayar_kode TEXT NOT NULL,
        keterangan TEXT NOT NULL,
        lampiran_id TEXT,
        jurnal_id INTEGER,
        dibuat_oleh INTEGER NOT NULL,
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
      '''CREATE TABLE IF NOT EXISTS tarif_pajak (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        apotek_id INTEGER NOT NULL,
        jenis TEXT NOT NULL CHECK (jenis IN ('ppn','pph_final')),
        tarif_persen REAL NOT NULL CHECK (tarif_persen >= 0),
        dpp_pembilang INTEGER NOT NULL DEFAULT 1,
        dpp_penyebut INTEGER NOT NULL DEFAULT 1,
        batas_bebas_tahunan_op INTEGER NOT NULL DEFAULT 500000000,
        batas_omzet_umkm INTEGER NOT NULL DEFAULT 4800000000,
        berlaku_mulai TEXT NOT NULL,
        dasar_hukum TEXT NOT NULL,
        catatan TEXT,
        dibuat_oleh INTEGER,
        dibuat_pada TEXT NOT NULL,
        UNIQUE(apotek_id, jenis, berlaku_mulai)
      )''',
      '''CREATE TABLE IF NOT EXISTS _izin_hapus_mutasi (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        aktif INTEGER NOT NULL DEFAULT 0
      )''',
      '''CREATE TABLE IF NOT EXISTS mutasi_stok (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        apotek_id INTEGER NOT NULL,
        batch_id INTEGER NOT NULL REFERENCES batch_barang(id),
        barang_id INTEGER NOT NULL REFERENCES barang(id),
        jenis TEXT NOT NULL CHECK (jenis IN (
          'saldo_awal','penerimaan','penjualan','opname_kurang',
          'opname_lebih','pengurangan','retur_pbf','migrasi_saldo'
        )),
        jumlah INTEGER NOT NULL CHECK (jumlah <> 0),
        waktu TEXT NOT NULL,
        sumber_tipe TEXT,
        sumber_id INTEGER,
        nomor_dokumen TEXT,
        keterangan TEXT,
        pengguna_id INTEGER,
        sisa_batch_setelah INTEGER NOT NULL CHECK (sisa_batch_setelah >= 0),
        bukan_fefo INTEGER NOT NULL DEFAULT 0,
        alasan_bukan_fefo TEXT
      )''',
    ];

  Future<void> _buatSemuaTabel() async {
    for (final sql in _ddlKanonik) {
      await customStatement(sql);
    }
    await _pastikanTriggerMutasiStok();
    await migrasikanFormatResepLama();
    await pastikanAkunPajakTersedia();
    await pastikanTarifPajakBawaanTersedia();
  }

  Future<void> _migrasiV2QrisRekening() async {
    await _bangunUlangLampiranJikaPerlu();
    await _bangunUlangResepJikaPerlu();
  }

  Future<void> _migrasiV3PajakPemasok() async {
    await migrasikanFormatResepLama();
    await pastikanAkunPajakTersedia();
  }

  Future<void> _migrasiV4TarifPajak() async {
    await pastikanTarifPajakBawaanTersedia();
  }

  Future<void> _migrasiV5MutasiStok() async {
    await _pastikanTriggerMutasiStok();
    await backfillMutasiStokLamaJikaPerlu();
  }

  /// Pasang trigger append-only dan indeks pada tabel `mutasi_stok`.
  /// Flag `_izin_hapus_mutasi` (id=1, aktif=1) HANYA digunakan oleh
  /// `bersihkanDataOperasional` dan `pulihkanPaketCadangan`.
  Future<void> _pastikanTriggerMutasiStok() async {
    await customStatement(
      'INSERT OR IGNORE INTO _izin_hapus_mutasi (id, aktif) VALUES (1, 0)',
    );
    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS trg_mutasi_stok_hanya_sisip_update
      BEFORE UPDATE ON mutasi_stok
      BEGIN
        SELECT RAISE(ABORT, 'mutasi_stok hanya boleh ditambah');
      END
    ''');
    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS trg_mutasi_stok_hanya_sisip_delete
      BEFORE DELETE ON mutasi_stok
      WHEN COALESCE((SELECT aktif FROM _izin_hapus_mutasi WHERE id = 1), 0) = 0
      BEGIN
        SELECT RAISE(ABORT, 'mutasi_stok hanya boleh ditambah');
      END
    ''');
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_mutasi_stok_barang_waktu ON mutasi_stok (apotek_id, barang_id, waktu, id)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_mutasi_stok_batch_waktu ON mutasi_stok (apotek_id, batch_id, waktu, id)',
    );
  }

  /// Backfill untuk database lama yang belum punya baris `mutasi_stok`:
  /// setiap batch berstok > 0 yang belum punya mutasi mendapat 1 baris `migrasi_saldo`.
  Future<int> backfillMutasiStokLamaJikaPerlu({DateTime? waktu}) async {
    final rows = await customSelect('''
      SELECT bb.id, bb.apotek_id, bb.barang_id, bb.stok
      FROM batch_barang bb
      WHERE bb.stok > 0
        AND NOT EXISTS (SELECT 1 FROM mutasi_stok ms WHERE ms.batch_id = bb.id)
      ORDER BY bb.id ASC
    ''').get();
    if (rows.isEmpty) return 0;

    final waktuIso = (waktu ?? DateTime.now()).toIso8601String();
    for (final r in rows) {
      final batchId = r.read<int>('id');
      final apotekId = r.read<int>('apotek_id');
      final barangId = r.read<int>('barang_id');
      final stok = r.read<int>('stok');
      await customInsert(
        '''INSERT INTO mutasi_stok
           (apotek_id, batch_id, barang_id, jenis, jumlah, waktu, sumber_tipe, sumber_id,
            nomor_dokumen, keterangan, pengguna_id, sisa_batch_setelah, bukan_fefo, alasan_bukan_fefo)
           VALUES (?, ?, ?, 'migrasi_saldo', ?, ?, 'migrasi', ?, 'MIGRASI-V5',
                   'Saldo awal saat kartu stok diaktifkan', NULL, ?, 0, NULL)''',
        variables: [
          Variable.withInt(apotekId),
          Variable.withInt(batchId),
          Variable.withInt(barangId),
          Variable.withInt(stok),
          Variable.withString(waktuIso),
          Variable.withInt(batchId),
          Variable.withInt(stok),
        ],
      );
    }
    await _catatLogMigrasi(
        'Backfill migrasi_saldo dibuat untuk ${rows.length} batch lama.');
    return rows.length;
  }

  /// Satu-satunya fungsi yang diizinkan mengubah `batch_barang.stok` di Mode Lokal.
  /// Memperbarui stok batch dan menyisipkan baris `mutasi_stok` secara atomik
  /// di dalam transaksi pemanggil.
  Future<int> ubahStokBatch({
    required int apotekId,
    required int batchId,
    required int delta,
    required String jenis,
    required String waktuIso,
    String? sumberTipe,
    int? sumberId,
    String? nomorDokumen,
    String? keterangan,
    int? penggunaId,
    bool bukanFefo = false,
    String? alasanBukanFefo,
  }) async {
    if (delta == 0) {
      throw ArgumentError('Delta mutasi stok tidak boleh 0.');
    }
    final rows = await customSelect(
      'SELECT barang_id, stok FROM batch_barang WHERE id = ? AND apotek_id = ?',
      variables: [Variable.withInt(batchId), Variable.withInt(apotekId)],
    ).get();
    if (rows.isEmpty) {
      throw StateError('Batch #$batchId tidak ditemukan untuk mutasi stok.');
    }
    final barangId = rows.first.read<int>('barang_id');
    final stokLama = rows.first.read<int>('stok');
    final sisaBaru = stokLama + delta;
    if (sisaBaru < 0) {
      throw StateError(
        'Stok batch #$batchId tidak mencukupi (stok=$stokLama, delta=$delta).',
      );
    }

    await customStatement(
      'UPDATE batch_barang SET stok = ? WHERE id = ? AND apotek_id = ?',
      [sisaBaru, batchId, apotekId],
    );
    await customInsert(
      '''INSERT INTO mutasi_stok
         (apotek_id, batch_id, barang_id, jenis, jumlah, waktu, sumber_tipe, sumber_id,
          nomor_dokumen, keterangan, pengguna_id, sisa_batch_setelah, bukan_fefo, alasan_bukan_fefo)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)''',
      variables: [
        Variable.withInt(apotekId),
        Variable.withInt(batchId),
        Variable.withInt(barangId),
        Variable.withString(jenis),
        Variable.withInt(delta),
        Variable.withString(waktuIso),
        sumberTipe == null
            ? const Variable<String>(null)
            : Variable.withString(sumberTipe),
        sumberId == null
            ? const Variable<int>(null)
            : Variable.withInt(sumberId),
        nomorDokumen == null
            ? const Variable<String>(null)
            : Variable.withString(nomorDokumen),
        keterangan == null
            ? const Variable<String>(null)
            : Variable.withString(keterangan),
        penggunaId == null
            ? const Variable<int>(null)
            : Variable.withInt(penggunaId),
        Variable.withInt(sisaBaru),
        Variable.withInt(bukanFefo ? 1 : 0),
        alasanBukanFefo == null
            ? const Variable<String>(null)
            : Variable.withString(alasanBukanFefo),
      ],
    );
    return sisaBaru;
  }

  /// Membuat batch baru beserta baris `mutasi_stok` awalnya secara atomik.
  Future<int> buatBatchDenganMutasi({
    required int apotekId,
    required int barangId,
    required String nomorBatch,
    required String tanggalKedaluwarsa,
    required int hargaBeli,
    required int stokAwal,
    required String jenis,
    required String waktuIso,
    String? sumberTipe,
    int? sumberId,
    String? nomorDokumen,
    String? keterangan,
    int? penggunaId,
  }) async {
    const uuid = Uuid();
    final batchId = await customInsert(
      '''INSERT INTO batch_barang
         (uuid, apotek_id, barang_id, nomor_batch, tanggal_kedaluwarsa, harga_beli, stok)
         VALUES (?, ?, ?, ?, ?, ?, ?)''',
      variables: [
        Variable.withString(uuid.v4()),
        Variable.withInt(apotekId),
        Variable.withInt(barangId),
        Variable.withString(nomorBatch.trim().toUpperCase()),
        Variable.withString(tanggalKedaluwarsa.substring(0, 10)),
        Variable.withInt(hargaBeli),
        Variable.withInt(stokAwal),
      ],
    );
    if (stokAwal > 0) {
      await customInsert(
        '''INSERT INTO mutasi_stok
           (apotek_id, batch_id, barang_id, jenis, jumlah, waktu, sumber_tipe, sumber_id,
            nomor_dokumen, keterangan, pengguna_id, sisa_batch_setelah, bukan_fefo, alasan_bukan_fefo)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0, NULL)''',
        variables: [
          Variable.withInt(apotekId),
          Variable.withInt(batchId),
          Variable.withInt(barangId),
          Variable.withString(jenis),
          Variable.withInt(stokAwal),
          Variable.withString(waktuIso),
          sumberTipe == null
              ? const Variable<String>(null)
              : Variable.withString(sumberTipe),
          sumberId == null
              ? const Variable<int>(null)
              : Variable.withInt(sumberId),
          nomorDokumen == null
              ? const Variable<String>(null)
              : Variable.withString(nomorDokumen),
          keterangan == null
              ? const Variable<String>(null)
              : Variable.withString(keterangan),
          penggunaId == null
              ? const Variable<int>(null)
              : Variable.withInt(penggunaId),
          Variable.withInt(stokAwal),
        ],
      );
    }
    return batchId;
  }

  /// Memeriksa integritas seluruh batch terhadap tabel `mutasi_stok` pada apotek ini.
  Future<List<KetidakcocokanStok>> periksaIntegritasStokApotek(int apotekId) async {
    final batchRows = await customSelect(
      '''SELECT bb.id, bb.barang_id, bb.nomor_batch, bb.stok, b.nama AS nama_barang
         FROM batch_barang bb
         JOIN barang b ON b.id = bb.barang_id
         WHERE bb.apotek_id = ?
         ORDER BY bb.id ASC''',
      variables: [Variable.withInt(apotekId)],
    ).get();

    final mutasiRows = await customSelect(
      '''SELECT id, batch_id, jumlah, waktu, sisa_batch_setelah
         FROM mutasi_stok
         WHERE apotek_id = ?
         ORDER BY waktu ASC, id ASC''',
      variables: [Variable.withInt(apotekId)],
    ).get();

    return periksaIntegritasStok(
      batches: batchRows
          .map((r) => BatchIntegritasInput(
                batchId: r.read<int>('id'),
                barangId: r.read<int>('barang_id'),
                nomorBatch: r.read<String>('nomor_batch'),
                namaBarang: r.read<String>('nama_barang'),
                stok: r.read<int>('stok'),
              ))
          .toList(),
      mutasi: mutasiRows
          .map((r) => MutasiIntegritasInput(
                id: r.read<int>('id'),
                batchId: r.read<int>('batch_id'),
                jumlah: r.read<int>('jumlah'),
                waktu: r.read<String>('waktu'),
                sisaBatchSetelah: r.readNullable<int>('sisa_batch_setelah'),
              ))
          .toList(),
    );
  }

  static String? _ekstrakNamaTabel(String ddl) {
    final m = RegExp(
      r'CREATE\s+TABLE\s+(?:IF\s+NOT\s+EXISTS\s+)?([a-zA-Z_][a-zA-Z0-9_]*)',
      caseSensitive: false,
    ).firstMatch(ddl);
    return m?.group(1);
  }

  static List<({String nama, String definisiAlter})> _ekstrakKolomDariDdl(String ddl) {
    final start = ddl.indexOf('(');
    final end = ddl.lastIndexOf(')');
    if (start < 0 || end <= start) return const [];
    final isi = ddl.substring(start + 1, end);

    final bagian = <String>[];
    int kedalaman = 0;
    bool dalamKutip = false;
    int awal = 0;
    for (int i = 0; i < isi.length; i++) {
      final ch = isi[i];
      if (ch == "'") {
        dalamKutip = !dalamKutip;
      } else if (!dalamKutip) {
        if (ch == '(') {
          kedalaman++;
        } else if (ch == ')') {
          kedalaman--;
        } else if (ch == ',' && kedalaman == 0) {
          bagian.add(isi.substring(awal, i).trim());
          awal = i + 1;
        }
      }
    }
    final sisa = isi.substring(awal).trim();
    if (sisa.isNotEmpty) bagian.add(sisa);

    final hasil = <({String nama, String definisiAlter})>[];
    for (final b in bagian) {
      final upper = b.toUpperCase();
      if (upper.startsWith('PRIMARY KEY') ||
          upper.startsWith('UNIQUE') ||
          upper.startsWith('CHECK') ||
          upper.startsWith('FOREIGN KEY') ||
          upper.startsWith('CONSTRAINT')) {
        continue;
      }
      final m = RegExp(r'^([a-zA-Z_][a-zA-Z0-9_]*)\s+(.+)$', dotAll: true).firstMatch(b);
      if (m == null) continue;
      final nama = m.group(1)!;
      var def = m.group(2)!.trim();
      def = def.replaceAll(RegExp(r'\bPRIMARY\s+KEY(?:\s+AUTOINCREMENT)?', caseSensitive: false), '');
      def = def.replaceAll(RegExp(r'\bUNIQUE\b', caseSensitive: false), '');
      def = def.trim();
      if (RegExp(r'\bNOT\s+NULL\b', caseSensitive: false).hasMatch(def) &&
          !RegExp(r'\bDEFAULT\b', caseSensitive: false).hasMatch(def)) {
        if (def.toUpperCase().startsWith('INTEGER') || def.toUpperCase().startsWith('REAL')) {
          def = '$def DEFAULT 0';
        } else {
          def = "$def DEFAULT ''";
        }
      }
      hasil.add((nama: nama, definisiAlter: def));
    }
    return hasil;
  }

  /// Bangun ulang tabel `lampiran` di dalam transaksi jika CHECK constraint lama belum mengizinkan 'qris', 'resep', dan 'nota_beban'.
  Future<void> _bangunUlangLampiranJikaPerlu() async {
    final rows = await customSelect(
      "SELECT sql FROM sqlite_master WHERE type = 'table' AND name = 'lampiran'",
    ).get();
    if (rows.isEmpty) return;
    final sqlLama = rows.first.readNullable<String>('sql') ?? '';
    if (sqlLama.contains("'qris'") &&
        sqlLama.contains("'resep'") &&
        sqlLama.contains("'nota_beban'")) {
      return;
    }

    await transaction(() async {
      await customStatement('DROP TABLE IF EXISTS lampiran_migrasi_baru');
      await customStatement('''CREATE TABLE lampiran_migrasi_baru (
        id TEXT PRIMARY KEY,
        apotek_id INTEGER NOT NULL,
        jenis TEXT NOT NULL CHECK (jenis IN ('faktur','bukti_pengurangan','qris','resep','nota_beban')),
        nama_berkas TEXT NOT NULL,
        tipe_mime TEXT NOT NULL,
        data_base64 TEXT NOT NULL,
        dibuat_pada TEXT NOT NULL
      )''');
      await customStatement('''INSERT INTO lampiran_migrasi_baru
        (id, apotek_id, jenis, nama_berkas, tipe_mime, data_base64, dibuat_pada)
        SELECT id, apotek_id, jenis, nama_berkas, tipe_mime, data_base64, dibuat_pada
        FROM lampiran''');
      await customStatement('DROP TABLE lampiran');
      await customStatement('ALTER TABLE lampiran_migrasi_baru RENAME TO lampiran');
    });
    await _catatLogMigrasi("Tabel 'lampiran' dibangun ulang agar mendukung jenis 'qris', 'resep', dan 'nota_beban'.");
  }

  /// Bangun ulang tabel `resep_terverifikasi` jika CHECK constraint lama belum mendukung 'menunggu_verifikasi'.
  Future<void> _bangunUlangResepJikaPerlu() async {
    final rows = await customSelect(
      "SELECT sql FROM sqlite_master WHERE type = 'table' AND name = 'resep_terverifikasi'",
    ).get();
    if (rows.isEmpty) return;
    final sqlLama = rows.first.readNullable<String>('sql') ?? '';
    if (sqlLama.contains("'menunggu_verifikasi'")) return;

    await transaction(() async {
      await customStatement('DROP TABLE IF EXISTS resep_migrasi_baru');
      await customStatement('''CREATE TABLE resep_migrasi_baru (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        uuid TEXT NOT NULL UNIQUE,
        apotek_id INTEGER NOT NULL,
        nomor_resep TEXT NOT NULL,
        nama_dokter TEXT,
        sip_dokter TEXT,
        tanggal_resep TEXT,
        nama_pasien TEXT NOT NULL,
        telepon_pasien TEXT,
        usia_pasien INTEGER CHECK (usia_pasien IS NULL OR (usia_pasien BETWEEN 0 AND 120)),
        satuan_usia TEXT NOT NULL DEFAULT 'tahun' CHECK (satuan_usia IN ('tahun','bulan')),
        daftar_obat_json TEXT NOT NULL DEFAULT '[]',
        peringatan_ai_json TEXT NOT NULL DEFAULT '[]',
        catatan_klinis TEXT,
        catatan_kasir TEXT,
        lampiran_id TEXT,
        status TEXT NOT NULL CHECK (status IN ('menunggu_verifikasi','siap_ditebus','ditebus','ditolak','batal')),
        alasan_penolakan TEXT,
        dikirim_oleh INTEGER,
        dikirim_pada TEXT,
        diverifikasi_oleh INTEGER,
        diverifikasi_pada TEXT,
        ditebus_pada TEXT,
        penjualan_id INTEGER,
        jumlah_ditebus_json TEXT NOT NULL DEFAULT '{}'
      )''');
      await customStatement('''INSERT INTO resep_migrasi_baru
        (id, uuid, apotek_id, nomor_resep, nama_dokter, nama_pasien, usia_pasien, satuan_usia,
         daftar_obat_json, peringatan_ai_json, catatan_klinis, status, alasan_penolakan,
         diverifikasi_oleh, diverifikasi_pada, ditebus_pada, penjualan_id)
        SELECT id, uuid, apotek_id, nomor_resep, nama_dokter, nama_pasien, usia_pasien, satuan_usia,
               daftar_obat_json, peringatan_ai_json, catatan_klinis, status, alasan_penolakan,
               diverifikasi_oleh, diverifikasi_pada, ditebus_pada, penjualan_id
        FROM resep_terverifikasi''');
      await customStatement('DROP TABLE resep_terverifikasi');
      await customStatement('ALTER TABLE resep_migrasi_baru RENAME TO resep_terverifikasi');
    });
    await _catatLogMigrasi("Tabel 'resep_terverifikasi' dibangun ulang untuk mendukung alur resep masuk (menunggu_verifikasi).");
  }

  /// Buat kode barang otomatis unik per apotek (BRG-0001, BRG-0002, ...) aman dari bentrok.
  Future<String> buatKodeBarangOtomatis(int apotekId) async {
    final kunci = 'BRG-$apotekId';
    final existing = await customSelect(
      'SELECT kode FROM barang WHERE apotek_id = ?',
      variables: [Variable.withInt(apotekId)],
    ).get();
    int maksKode = 0;
    final pola = RegExp(r'^BRG-(\d+)$', caseSensitive: false);
    for (final r in existing) {
      final m = pola.firstMatch(r.read<String>('kode').trim());
      if (m != null) {
        final n = int.tryParse(m.group(1)!) ?? 0;
        if (n > maksKode) maksKode = n;
      }
    }
    final cur = await customSelect(
      'SELECT nilai FROM urutan_nomor WHERE kunci = ?',
      variables: [Variable.withString(kunci)],
    ).get();
    final nilaiUrutan = cur.isEmpty ? 0 : cur.first.read<int>('nilai');
    final berikut = (nilaiUrutan > maksKode ? nilaiUrutan : maksKode) + 1;
    await customStatement(
      'INSERT OR REPLACE INTO urutan_nomor (kunci, nilai) VALUES (?, ?)',
      [kunci, berikut],
    );
    return 'BRG-${berikut.toString().padLeft(4, '0')}';
  }

  /// Pemeriksaan otomatis skema setiap aplikasi dibuka:
  /// 1. Pastikan seluruh tabel di `_ddlKanonik` ada.
  /// 2. Bangun ulang tabel `lampiran` bila CHECK constraint lama belum mengizinkan 'qris'.
  /// 3. Bandingkan `PRAGMA table_info` tiap tabel terhadap DDL kanonik; kolom yang hilang ditambah otomatis.
  /// 4. Migrasikan resep lama, akun pajak COA, dan tarif pajak bawaan.
  Future<void> periksaDanLengkapiSkema() async {
    for (final sql in _ddlKanonik) {
      await customStatement(sql);
    }

    await _bangunUlangLampiranJikaPerlu();
    await _bangunUlangResepJikaPerlu();

    for (final sql in _ddlKanonik) {
      final namaTabel = _ekstrakNamaTabel(sql);
      if (namaTabel == null) continue;
      final kolomDiharapkan = _ekstrakKolomDariDdl(sql);
      final infoRows = await customSelect('PRAGMA table_info($namaTabel)').get();
      final kolomAda = infoRows.map((r) => r.read<String>('name').toLowerCase()).toSet();

      for (final kol in kolomDiharapkan) {
        if (!kolomAda.contains(kol.nama.toLowerCase())) {
          final alterSql = 'ALTER TABLE $namaTabel ADD COLUMN ${kol.nama} ${kol.definisiAlter}';
          await customStatement(alterSql);
          await _catatLogMigrasi('Menambahkan kolom $namaTabel.${kol.nama}');
        }
      }
    }

    await _pastikanTriggerMutasiStok();
    await backfillMutasiStokLamaJikaPerlu();
    await migrasikanFormatResepLama();
    await pastikanAkunPajakTersedia();
    await pastikanTarifPajakBawaanTersedia();
  }

  /// Pastikan setiap apotek memiliki tarif pajak bawaan di tabel `tarif_pajak`.
  Future<void> pastikanTarifPajakBawaanTersedia() async {
    final apoteks = await customSelect('SELECT id FROM apotek').get();
    final nowIso = DateTime.now().toIso8601String();
    for (final a in apoteks) {
      final aId = a.read<int>('id');
      final cekPpn = await customSelect(
        "SELECT COUNT(*) AS c FROM tarif_pajak WHERE apotek_id = ? AND jenis = 'ppn'",
        variables: [Variable.withInt(aId)],
      ).get();
      if (cekPpn.first.read<int>('c') == 0) {
        await customStatement(
          '''INSERT OR IGNORE INTO tarif_pajak
             (apotek_id, jenis, tarif_persen, dpp_pembilang, dpp_penyebut, batas_bebas_tahunan_op, batas_omzet_umkm, berlaku_mulai, dasar_hukum, catatan, dibuat_pada)
             VALUES (?, 'ppn', 12, 11, 12, 0, 4800000000, '2025-01-01', 'PMK 131/2024', 'Tarif PPN 12% dengan DPP Nilai Lain 11/12 (efektif 11%)', ?)''',
          [aId, nowIso],
        );
      }
      final cekPph = await customSelect(
        "SELECT COUNT(*) AS c FROM tarif_pajak WHERE apotek_id = ? AND jenis = 'pph_final'",
        variables: [Variable.withInt(aId)],
      ).get();
      if (cekPph.first.read<int>('c') == 0) {
        await customStatement(
          '''INSERT OR IGNORE INTO tarif_pajak
             (apotek_id, jenis, tarif_persen, dpp_pembilang, dpp_penyebut, batas_bebas_tahunan_op, batas_omzet_umkm, berlaku_mulai, dasar_hukum, catatan, dibuat_pada)
             VALUES (?, 'pph_final', 0.5, 1, 1, 500000000, 4800000000, '2026-01-01', 'PP 20/2026', 'PPh Final UMKM 0,5% (OP bebas s.d. Rp 500 jt/tahun)', ?)''',
          [aId, nowIso],
        );
      }
    }
  }

  /// Pastikan 5 akun pajak standar (PPN Masukan, Utang PPN Keluaran, Utang PPN,
  /// Utang PPh Final, Beban PPh Final UMKM) dan akun Selisih Pembulatan selalu ada pada database lama maupun baru.
  Future<void> pastikanAkunPajakTersedia() async {
    try {
      final apoteks = await customSelect('SELECT id FROM apotek').get();
      const akunPajak = [
        ('5140', 'Selisih Pembulatan', 'beban', 'debit'),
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
    } catch (e, st) {
      debugPrint('[PharmaPOS DB] Gagal memastikan akun pajak: $e\n$st');
      rethrow;
    }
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
    } catch (e) {
      // Migrasi format JSON resep lama bersifat best-effort agar tidak memblokir startup
      debugPrint('[PharmaPOS DB] Gagal normalisasi format resep lama: $e');
    }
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
        ('5140', 'Selisih Pembulatan', 'beban', 'debit'),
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
    await pastikanTarifPajakBawaanTersedia();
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
      await customStatement('UPDATE _izin_hapus_mutasi SET aktif = 1 WHERE id = 1');
      try {
        const tabelHapus = [
          'mutasi_stok',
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
      } finally {
        await customStatement('UPDATE _izin_hapus_mutasi SET aktif = 0 WHERE id = 1');
      }
    });
  }

  static const List<String> _semuaTabelEkspor = [
    'apotek',
    'pengaturan_apotek',
    'pengguna',
    'pemasok',
    'barang',
    'batch_barang',
    'mutasi_stok',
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
      await customStatement('UPDATE _izin_hapus_mutasi SET aktif = 1 WHERE id = 1');
      try {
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
      } finally {
        await customStatement('UPDATE _izin_hapus_mutasi SET aktif = 0 WHERE id = 1');
      }
    });
    if (versi < 5) {
      await backfillMutasiStokLamaJikaPerlu();
    }
    return ringkasan;
  }
}

final mesinLokalDbProvider = Provider<MesinLokalDb>((ref) {
  final db = MesinLokalDb.bukaBerkas();
  ref.onDispose(() => db.close());
  return db;
});
