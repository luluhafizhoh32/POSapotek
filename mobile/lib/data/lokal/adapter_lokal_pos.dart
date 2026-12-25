import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import '../../inti/konversi.dart';
import '../logika/akuntansi_logika.dart';
import '../logika/fefo_logika.dart';
import '../logika/interaksi_logika.dart';
import '../logika/kartu_stok_logika.dart';
import '../logika/pajak_logika.dart';
import '../logika/resep_logika.dart';
import '../logika/sandi_lokal.dart';
import '../logika/validasi_request_lokal.dart';
import 'generator_demo_lokal.dart';
import 'mesin_lokal_db.dart';

/// Adapter Dio untuk Mode Lokal (Offline Tanpa Server).
/// Menjalankan seluruh endpoint REST `/api/v1/*` langsung di atas SQLite Drift
/// dengan aturan bisnis, RBAC peran, dan format JSON yang identik dengan backend.
class AdapterLokalPos implements HttpClientAdapter {
  final MesinLokalDb db;
  final DateTime Function() _sekarang;
  static const _uuid = Uuid();

  AdapterLokalPos(this.db, {DateTime Function()? jam})
      : _sekarang = jam ?? DateTime.now;

  /// Daftar kolom boolean per tabel SQLite (disimpan 0/1 di SQLite, wajib dikirim true/false di JSON).
  static const Map<String, Set<String>> _kolomBoolPerTabel = {
    'apotek': {'aktif'},
    'pengaturan_apotek': {
      'status_pkp',
      'harga_termasuk_ppn',
      'pph_final_aktif',
      'wajib_pindai_batch',
    },
    'pengguna': {'aktif', 'wajib_ganti_sandi'},
    'pemasok': {'aktif', 'status_pkp'},
    'barang': {'aktif', 'wajib_resep'},
    'batch_barang': {'perlu_cek_opname'},
    'pengambilan_batch': {'bukan_fefo'},
    'mutasi_stok': {'bukan_fefo'},
    'penjualan': {'status_pkp_saat_transaksi'},
    'notifikasi': {'dibaca'},
    'aset_tetap': {'aktif'},
  };

  /// Daftar kolom teks JSON per tabel SQLite yang wajib dikirim sebagai objek/list.
  static const Map<String, Map<String, String>> _kolomJsonPerTabel = {
    'resep_terverifikasi': {
      'daftar_obat_json': 'daftar_obat',
      'peringatan_ai_json': 'peringatan_ai',
      'jumlah_ditebus_json': 'jumlah_ditebus',
    },
    'jejak_audit': {
      'detail_json': 'detail',
    },
    'surat_pesanan': {
      'baris_json': 'baris',
    },
  };

  /// Normalisasi satu baris mentah dari SQLite agar semua kolom boolean menjadi `bool` asli
  /// dan kolom JSON menjadi objek/list ter-decode (tidak pernah bocor sebagai 0/1 atau string mentah).
  static Map<String, dynamic> normalisasiBaris(
    String tabel,
    Map<String, dynamic> mentah,
  ) {
    final hasil = Map<String, dynamic>.from(mentah);
    final kolomBool = _kolomBoolPerTabel[tabel];
    if (kolomBool != null) {
      for (final k in kolomBool) {
        if (hasil.containsKey(k) && hasil[k] != null) {
          hasil[k] = bacaBool(hasil[k]);
        }
      }
    }
    final kolomJson = _kolomJsonPerTabel[tabel];
    if (kolomJson != null) {
      for (final entry in kolomJson.entries) {
        final raw = hasil[entry.key];
        if (raw is String && raw.isNotEmpty) {
          try {
            hasil[entry.value] = jsonDecode(raw);
          } catch (_) {
            // Biarkan apa adanya jika bukan JSON valid
          }
        }
      }
    }
    return hasil;
  }

  @override
  void close({bool force = false}) {}

  String _hariIni() {
    final now = _sekarang();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  ResponseBody _json(Object body, [int status = 200]) => ResponseBody.fromString(
        jsonEncode(body),
        status,
        headers: {
          Headers.contentTypeHeader: ['application/json']
        },
      );

  ResponseBody _galat(int status, String kode, String pesan,
          [Map<String, dynamic>? detail]) =>
      _json({
        'galat': {
          'kode': kode,
          'pesan': pesan,
          if (detail != null) 'detail': detail,
        }
      }, status);

  Future<Map<String, dynamic>?> _penggunaDariAuth(RequestOptions opt) async {
    final auth = opt.headers['Authorization']?.toString() ?? '';
    if (!auth.startsWith('Bearer lokal.')) return null;
    final parts = auth.substring('Bearer '.length).split('.');
    if (parts.length < 2) return null;
    final uid = int.tryParse(parts[1]);
    if (uid == null) return null;
    final rows = await db.customSelect(
      '''SELECT u.id, u.username, u.nama_lengkap, u.peran, u.wajib_ganti_sandi, u.aktif,
                a.id AS apotek_id, a.kode AS apotek_kode, a.nama AS apotek_nama
         FROM pengguna u
         JOIN apotek a ON a.id = u.apotek_id
         WHERE u.id = ?''',
      variables: [Variable.withInt(uid)],
    ).get();
    if (rows.isEmpty) return null;
    final r = rows.first;
    if (r.read<int>('aktif') != 1) return null;
    return {
      'id': r.read<int>('id'),
      'username': r.read<String>('username'),
      'nama_lengkap': r.read<String>('nama_lengkap'),
      'peran': r.read<String>('peran'),
      'wajib_ganti_sandi': r.read<int>('wajib_ganti_sandi') == 1,
      'apotek': {
        'id': r.read<int>('apotek_id'),
        'kode': r.read<String>('apotek_kode'),
        'nama': r.read<String>('apotek_nama'),
      },
    };
  }

  Map<String, dynamic> _bodyMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    if (data is String && data.isNotEmpty) {
      return Map<String, dynamic>.from(jsonDecode(data) as Map);
    }
    return {};
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    try {
      final uri = options.uri;
      final path = uri.path.replaceFirst(RegExp(r'^/api/v1'), '');
      final method = options.method.toUpperCase();
      final query = <String, dynamic>{
        ...uri.queryParameters,
        ...options.queryParameters,
      };

      // 1. AUTH (tanpa token untuk masuk)
      if (method == 'POST' && path == '/auth/masuk') {
        return await _handleMasuk(_bodyMap(options.data));
      }
      if (method == 'POST' && path == '/auth/segarkan') {
        return _galat(401, 'TOKEN_TIDAK_VALID', 'Silakan masuk ulang.');
      }

      // Semua endpoint lain wajib autentikasi
      final user = await _penggunaDariAuth(options);
      if (user == null) {
        return _galat(401, 'TOKEN_TIDAK_VALID', 'Sesi tidak valid.');
      }
      final apotekId = (user['apotek'] as Map)['id'] as int;
      final userId = user['id'] as int;
      final peran = user['peran'] as String;

      if (method == 'GET' && path == '/auth/saya') {
        return _json({'data': user});
      }
      if (method == 'POST' && path == '/auth/keluar') {
        return _json({'data': true}, 204);
      }
      if (method == 'POST' && path == '/auth/ganti-sandi') {
        return await _handleGantiSandi(userId, _bodyMap(options.data));
      }

      // 2. BARANG & PEMASOK & FEFO
      if (method == 'GET' && path == '/barang') {
        return await _handleDaftarBarang(apotekId, query['q']?.toString(), query['barcode']?.toString());
      }
      if (method == 'POST' && path == '/barang') {
        if (peran != 'staf_gudang' && peran != 'pemilik') {
          return _galat(403, 'TIDAK_DIIZINKAN', 'Tidak memiliki izin menambah barang.');
        }
        return await _handleBuatBarang(apotekId, userId, _bodyMap(options.data));
      }
      final mBrgEdit = RegExp(r'^/barang/(\d+)$').firstMatch(path);
      if (method == 'PUT' && mBrgEdit != null) {
        if (peran != 'staf_gudang' && peran != 'pemilik') {
          return _galat(403, 'TIDAK_DIIZINKAN', 'Tidak memiliki izin mengubah barang.');
        }
        return await _handleUbahBarang(
            apotekId, userId, int.parse(mBrgEdit.group(1)!), _bodyMap(options.data));
      }
      final mBatch = RegExp(r'^/barang/(\d+)/batch$').firstMatch(path);
      if (method == 'GET' && mBatch != null) {
        return await _handleDaftarBatch(apotekId, int.parse(mBatch.group(1)!));
      }
      if (method == 'GET' && path == '/batch/fefo') {
        return await _handleBatchFefo(apotekId);
      }
      if (method == 'GET' && path == '/stok/integritas') {
        if (peran != 'pemilik' && peran != 'staf_gudang' && peran != 'apa') {
          return _galat(403, 'TIDAK_DIIZINKAN', 'Tidak memiliki izin memeriksa integritas stok.');
        }
        return await _handleIntegritasStok(apotekId);
      }
      if (method == 'GET' && path == '/kartu-stok') {
        if (peran != 'pemilik' && peran != 'staf_gudang' && peran != 'apa') {
          return _galat(403, 'TIDAK_DIIZINKAN', 'Tidak memiliki izin melihat kartu stok.');
        }
        return await _handleKartuStok(apotekId, query);
      }
      if (method == 'GET' && path == '/near-expired') {
        return await _handleNearExpired(apotekId);
      }
      if (method == 'GET' && (path == '/defekta' || path == '/laporan/defekta')) {
        return await _handleDefekta(apotekId);
      }
      if (method == 'GET' && path == '/laporan/omzet') {
        return await _handleLaporanOmzet(apotekId, query['periode']?.toString());
      }
      if (method == 'GET' && path == '/laporan/margin-kategori') {
        return await _handleLaporanMarginKategori(apotekId, query['periode']?.toString());
      }
      if (method == 'GET' && path == '/laporan/fast-slow') {
        return await _handleLaporanFastSlow(apotekId, query['periode']?.toString());
      }
      if (method == 'GET' && path == '/laporan/golongan-khusus') {
        return await _handleLaporanGolonganKhusus(
          apotekId,
          query['periode']?.toString() ?? _hariIni().substring(0, 7),
          query['format']?.toString() ?? 'json',
        );
      }
      if (method == 'GET' && path == '/laporan/kepatuhan-fefo') {
        if (peran != 'pemilik' && peran != 'apa') {
          return _galat(403, 'TIDAK_DIIZINKAN', 'Hanya Owner atau Apoteker yang dapat melihat laporan Kepatuhan FEFO.');
        }
        return await _handleLaporanKepatuhanFefo(apotekId, query);
      }
      if (method == 'GET' && path == '/pemasok') {
        final rows = await db.customSelect(
          'SELECT * FROM pemasok WHERE apotek_id = ? AND aktif = 1 ORDER BY nama ASC',
          variables: [Variable.withInt(apotekId)],
        ).get();
        return _json({
          'data': rows
              .map((r) => normalisasiBaris('pemasok', {
                    ...r.data,
                    'status_pkp': (r.readNullable<int>('status_pkp') ?? 1) == 1,
                  }))
              .toList()
        });
      }
      if (method == 'POST' && path == '/pemasok') {
        if (peran != 'staf_gudang' && peran != 'pemilik') {
          return _galat(403, 'TIDAK_DIIZINKAN', 'Tidak memiliki izin.');
        }
        return await _handleBuatPemasok(apotekId, _bodyMap(options.data));
      }

      // 3. PENJUALAN (FEFO)
      if (method == 'POST' && path == '/penjualan/pratinjau') {
        return await _handlePratinjauPenjualan(apotekId, _bodyMap(options.data));
      }
      if (method == 'POST' && path == '/penjualan/pratinjau-fefo') {
        return await _handlePratinjauFefo(apotekId, _bodyMap(options.data));
      }
      if (method == 'POST' && path == '/penjualan') {
        final kunci = options.headers['Idempotency-Key']?.toString() ?? _uuid.v4();
        return await _handleSimpanPenjualan(apotekId, userId, kunci, _bodyMap(options.data));
      }
      if (method == 'GET' && path == '/penjualan') {
        return await _handleDaftarPenjualan(apotekId, query);
      }
      final mPjDet = RegExp(r'^/penjualan/(\d+)$').firstMatch(path);
      if (method == 'GET' && mPjDet != null) {
        return await _handleDetailPenjualan(apotekId, int.parse(mPjDet.group(1)!));
      }
      final mPjStruk = RegExp(r'^/penjualan/(\d+)/struk$').firstMatch(path);
      if (method == 'GET' && mPjStruk != null) {
        return await _handleStrukPenjualan(apotekId, int.parse(mPjStruk.group(1)!));
      }

      // 4. PENERIMAAN PO
      if (method == 'GET' && path == '/penerimaan/cek-faktur') {
        final pid = int.tryParse('${query['pemasok_id']}') ?? 0;
        final nf = (query['nomor_faktur']?.toString() ?? '').trim().toUpperCase();
        final rows = await db.customSelect(
          'SELECT id FROM penerimaan WHERE apotek_id = ? AND pemasok_id = ? AND UPPER(nomor_faktur) = ?',
          variables: [Variable.withInt(apotekId), Variable.withInt(pid), Variable.withString(nf)],
        ).get();
        return _json({'data': {'ada': rows.isNotEmpty}});
      }
      if (method == 'POST' && path == '/penerimaan') {
        if (peran != 'staf_gudang' && peran != 'pemilik') {
          return _galat(403, 'TIDAK_DIIZINKAN', 'Hanya staf gudang atau pemilik.');
        }
        final kunci = options.headers['X-Idempotency-Key']?.toString() ??
            options.headers['Idempotency-Key']?.toString() ??
            _uuid.v4();
        return await _handleSimpanPenerimaan(apotekId, userId, kunci, _bodyMap(options.data));
      }
      if (method == 'GET' && path == '/penerimaan') {
        return await _handleDaftarPenerimaan(apotekId);
      }
      final mPenDet = RegExp(r'^/penerimaan/(\d+)$').firstMatch(path);
      if (method == 'GET' && mPenDet != null) {
        return await _handleDetailPenerimaan(apotekId, int.parse(mPenDet.group(1)!));
      }

      // 5. OPNAME & PENGAJUAN PENGURANGAN
      if (method == 'GET' && path == '/opname/daftar-batch') {
        final denganStok = query['dengan_stok']?.toString() == 'true';
        return await _handleDaftarBatchOpname(apotekId, denganStok);
      }
      if (method == 'POST' && path == '/opname/tinjau') {
        return await _handleTinjauOpname(apotekId, _bodyMap(options.data));
      }
      if (method == 'POST' && path == '/opname') {
        final kunci = options.headers['Idempotency-Key']?.toString() ?? _uuid.v4();
        return await _handleSimpanOpname(apotekId, userId, kunci, _bodyMap(options.data));
      }
      if (method == 'GET' && path == '/opname') {
        final rows = await db.customSelect(
          '''SELECT o.id, o.nomor, o.waktu, u.nama_lengkap AS dibuat_oleh_nama,
                    (SELECT COUNT(*) FROM baris_opname bo WHERE bo.opname_id = o.id AND bo.selisih <> 0) AS jumlah_selisih
             FROM opname o
             LEFT JOIN pengguna u ON u.id = o.dibuat_oleh
             WHERE o.apotek_id = ?
             ORDER BY o.waktu DESC LIMIT 30''',
          variables: [Variable.withInt(apotekId)],
        ).get();
        return _json({'data': rows.map((r) => normalisasiBaris('opname', r.data)).toList()});
      }
      if (method == 'GET' && path == '/pengajuan-pengurangan') {
        return await _handleDaftarPengajuan(apotekId);
      }
      if (method == 'POST' && path == '/pengajuan-pengurangan') {
        return await _handleBuatPengajuan(apotekId, userId, _bodyMap(options.data));
      }
      final mPgjDet = RegExp(r'^/pengajuan-pengurangan/(\d+)$').firstMatch(path);
      if (method == 'GET' && mPgjDet != null) {
        return await _handleDetailPengajuan(apotekId, int.parse(mPgjDet.group(1)!));
      }
      final mPgjPut = RegExp(r'^/pengajuan-pengurangan/(\d+)/putuskan$').firstMatch(path);
      if (method == 'POST' && mPgjPut != null) {
        if (peran != 'apa') {
          return _galat(403, 'TIDAK_DIIZINKAN', 'Hanya Apoteker yang dapat mengesahkan pengurangan.');
        }
        return await _handlePutuskanPengajuan(
            apotekId, userId, int.parse(mPgjPut.group(1)!), _bodyMap(options.data));
      }

      // 6. RESEP & AI
      if (method == 'POST' && path == '/ai/cek-interaksi') {
        final body = _bodyMap(options.data);
        final obat = ((body['daftar_obat'] as List?) ?? const []).cast<String>();
        final aturan = await muatAturanInteraksiBersama();
        return _json({'data': evaluasiInteraksiObat(daftarObat: obat, aturan: aturan)});
      }
      if (method == 'GET' && path == '/ai/insight') {
        return await _handleAiInsight(apotekId);
      }
      if (method == 'POST' && path == '/ai/tanya') {
        return await _handleAiTanya(apotekId, _bodyMap(options.data));
      }
      if (method == 'GET' && path == '/resep-terverifikasi') {
        return await _handleDaftarResep(apotekId, query['status']?.toString());
      }
      if (method == 'POST' && path == '/resep-terverifikasi/terima') {
        if (peran != 'kasir') {
          return _galat(403, 'TIDAK_DIIZINKAN', 'Hanya Kasir yang dapat mengirim resep masuk.');
        }
        return await _handleTerimaResep(apotekId, userId, _bodyMap(options.data));
      }
      if (method == 'POST' && path == '/resep-terverifikasi') {
        if (!await _bolehMemutusResep(apotekId, userId, peran)) {
          return _galat(403, 'TIDAK_DIIZINKAN', 'Hanya Apoteker yang dapat memverifikasi resep.');
        }
        return await _handleSimpanResep(apotekId, userId, _bodyMap(options.data), ditolak: false);
      }
      if (method == 'POST' && path == '/resep-terverifikasi/tolak') {
        if (!await _bolehMemutusResep(apotekId, userId, peran)) {
          return _galat(403, 'TIDAK_DIIZINKAN', 'Hanya Apoteker yang dapat menolak resep.');
        }
        return await _handleSimpanResep(apotekId, userId, _bodyMap(options.data), ditolak: true);
      }

      // 7. OWNER: RINGKASAN, KEUANGAN, PENGATURAN, PENGGUNA, AUDIT, LAMPIRAN
      if (method == 'GET' && path == '/ringkasan') {
        return await _handleRingkasan(apotekId);
      }
      if (method == 'GET' && path == '/laporan-keuangan/neraca-saldo') {
        return await _handleNeracaSaldo(apotekId, query['periode']?.toString() ?? _hariIni().substring(0, 7));
      }
      if (method == 'GET' && path == '/laporan-keuangan/laba-rugi') {
        return await _handleLabaRugi(apotekId, query['periode']?.toString() ?? _hariIni().substring(0, 7));
      }
      if (method == 'GET' && path == '/laporan-keuangan/buku-besar-akun') {
        return await _handleBukuBesarAkun(
          apotekId,
          query['akun_kode']?.toString() ?? '1110',
          query['periode']?.toString(),
        );
      }
      if (method == 'GET' && path == '/laporan-pajak') {
        return await _handleLaporanPajak(
          apotekId,
          query['periode']?.toString() ?? _hariIni().substring(0, 7),
        );
      }
      if (method == 'POST' && path == '/laporan-pajak/kompensasi') {
        if (peran != 'pemilik') return _galat(403, 'TIDAK_DIIZINKAN', 'Hanya pemilik.');
        final periode = (_bodyMap(options.data)['periode'] ?? _hariIni().substring(0, 7)).toString();
        return await _handleKompensasiPpn(apotekId, userId, periode);
      }
      if (method == 'POST' && path == '/laporan-pajak/pph-final') {
        if (peran != 'pemilik') return _galat(403, 'TIDAK_DIIZINKAN', 'Hanya pemilik.');
        final periode = (_bodyMap(options.data)['periode'] ?? _hariIni().substring(0, 7)).toString();
        return await _handleJurnalPphFinal(apotekId, userId, periode);
      }
      if (method == 'GET' && path == '/tarif-pajak') {
        return await _handleDaftarTarifPajak(apotekId);
      }
      if (method == 'POST' && path == '/tarif-pajak') {
        if (peran != 'pemilik') return _galat(403, 'TIDAK_DIIZINKAN', 'Hanya pemilik yang dapat mengatur tarif pajak.');
        return await _handleTambahTarifPajak(apotekId, userId, _bodyMap(options.data));
      }
      if (method == 'POST' && path == '/tarif-pajak/kembalikan-bawaan') {
        if (peran != 'pemilik') return _galat(403, 'TIDAK_DIIZINKAN', 'Hanya pemilik yang dapat mengatur tarif pajak.');
        return await _handleKembalikanTarifBawaan(apotekId, userId);
      }
      final mTarif = RegExp(r'^/tarif-pajak/(\d+)$').firstMatch(path);
      if (method == 'PUT' && mTarif != null) {
        if (peran != 'pemilik') return _galat(403, 'TIDAK_DIIZINKAN', 'Hanya pemilik yang dapat mengatur tarif pajak.');
        return await _handleUbahTarifPajak(apotekId, userId, int.parse(mTarif.group(1)!), _bodyMap(options.data));
      }
      if (method == 'DELETE' && mTarif != null) {
        if (peran != 'pemilik') return _galat(403, 'TIDAK_DIIZINKAN', 'Hanya pemilik yang dapat mengatur tarif pajak.');
        return await _handleHapusTarifPajak(apotekId, userId, int.parse(mTarif.group(1)!));
      }
      if (method == 'POST' && path == '/jurnal-manual') {
        if (peran != 'pemilik') return _galat(403, 'TIDAK_DIIZINKAN', 'Hanya pemilik.');
        return await _handleJurnalManual(apotekId, userId, _bodyMap(options.data));
      }
      if (method == 'POST' && path == '/tutup-periode') {
        if (peran != 'pemilik') return _galat(403, 'TIDAK_DIIZINKAN', 'Hanya pemilik.');
        final periode = (_bodyMap(options.data)['periode'] ?? _hariIni().substring(0, 7)).toString();
        await db.customStatement(
          "INSERT OR REPLACE INTO periode_akuntansi (periode, apotek_id, status, ditutup_pada) VALUES (?, ?, 'ditutup', ?)",
          [periode, apotekId, _sekarang().toIso8601String()],
        );
        return _json({'data': {'periode': periode, 'status': 'ditutup'}});
      }
      if (method == 'GET' && path == '/pengaturan') {
        return await _handleAmbilPengaturan(apotekId);
      }
      if (method == 'PUT' && path == '/pengaturan') {
        if (peran != 'pemilik') return _galat(403, 'TIDAK_DIIZINKAN', 'Hanya pemilik.');
        return await _handleUbahPengaturan(apotekId, userId, _bodyMap(options.data));
      }
      if (method == 'POST' && path == '/pengaturan/hapus-data-contoh') {
        if (peran != 'pemilik') return _galat(403, 'TIDAK_DIIZINKAN', 'Hanya pemilik.');
        return await _handleHapusDataContoh(apotekId, userId, _bodyMap(options.data));
      }
      if (method == 'POST' && path == '/pengaturan/isi-ulang-data-demo') {
        if (peran != 'pemilik') return _galat(403, 'TIDAK_DIIZINKAN', 'Hanya pemilik.');
        await db.bersihkanDataOperasional(apotekId);
        final hasil = await GeneratorDemoLokal(db).jalankan(apotekId: apotekId);
        return _json({'data': {'status': 'berhasil', 'ringkasan': hasil.toJson()}});
      }
      if (method == 'GET' && path == '/pengguna') {
        if (peran != 'pemilik') return _galat(403, 'TIDAK_DIIZINKAN', 'Hanya pemilik.');
        final rows = await db.customSelect(
          'SELECT id, username, nama_lengkap, peran, aktif, wajib_ganti_sandi FROM pengguna WHERE apotek_id = ? ORDER BY id ASC',
          variables: [Variable.withInt(apotekId)],
        ).get();
        return _json({
          'data': rows
              .map((r) => {
                    'id': r.read<int>('id'),
                    'username': r.read<String>('username'),
                    'nama_lengkap': r.read<String>('nama_lengkap'),
                    'peran': r.read<String>('peran'),
                    'aktif': r.read<int>('aktif') == 1,
                    'wajib_ganti_sandi': r.read<int>('wajib_ganti_sandi') == 1,
                  })
              .toList()
        });
      }
      if (method == 'POST' && path == '/pengguna') {
        if (peran != 'pemilik') return _galat(403, 'TIDAK_DIIZINKAN', 'Hanya pemilik.');
        return await _handleBuatPengguna(apotekId, _bodyMap(options.data));
      }
      final mPenggunaAksi = RegExp(r'^/pengguna/(\d+)/(aktifkan|nonaktifkan|reset-sandi)$').firstMatch(path);
      if (method == 'POST' && mPenggunaAksi != null) {
        if (peran != 'pemilik') return _galat(403, 'TIDAK_DIIZINKAN', 'Hanya pemilik.');
        final targetId = int.parse(mPenggunaAksi.group(1)!);
        final aksi = mPenggunaAksi.group(2)!;
        if (aksi == 'aktifkan' || aksi == 'nonaktifkan') {
          await db.customStatement(
            'UPDATE pengguna SET aktif = ? WHERE id = ? AND apotek_id = ?',
            [aksi == 'aktifkan' ? 1 : 0, targetId, apotekId],
          );
        } else {
          final b = _bodyMap(options.data);
          final sandiBaru = (b['kata_sandi_baru']?.toString() ?? '').trim();
          if (sandiBaru.length < 6) {
            return _galat(400, 'VALIDASI_GAGAL', 'Kata sandi minimal 6 karakter.');
          }
          await db.customStatement(
            'UPDATE pengguna SET kata_sandi_hash = ? WHERE id = ? AND apotek_id = ?',
            [SandiLokal.hashKataSandi(sandiBaru), targetId, apotekId],
          );
        }
        return _json({'data': {'status': 'berhasil'}});
      }
      if (method == 'GET' && path == '/notifikasi') {
        final belum = query['belum_dibaca']?.toString() == 'true';
        final rows = await db.customSelect(
          belum
              ? 'SELECT * FROM notifikasi WHERE apotek_id = ? AND dibaca = 0 ORDER BY dibuat_pada DESC LIMIT 30'
              : 'SELECT * FROM notifikasi WHERE apotek_id = ? ORDER BY dibuat_pada DESC LIMIT 30',
          variables: [Variable.withInt(apotekId)],
        ).get();
        return _json({
          'data': rows
              .map((r) => normalisasiBaris('notifikasi', {
                    ...r.data,
                    'pesan': r.read<String>('isi'),
                  }))
              .toList(),
          'meta': {'total': rows.length}
        });
      }
      if (method == 'POST' && path == '/notifikasi/dibaca-semua') {
        await db.customStatement('UPDATE notifikasi SET dibaca = 1 WHERE apotek_id = ?', [apotekId]);
        return _json({'data': {'status': 'berhasil'}});
      }
      final mNotif = RegExp(r'^/notifikasi/(\d+)(?:/dibaca)?$').firstMatch(path);
      if ((method == 'PUT' || method == 'POST') && mNotif != null) {
        await db.customStatement(
          'UPDATE notifikasi SET dibaca = 1 WHERE id = ? AND apotek_id = ?',
          [int.parse(mNotif.group(1)!), apotekId],
        );
        return _json({'data': {'status': 'berhasil'}});
      }
      if (method == 'GET' && (path == '/audit' || path == '/jejak-audit')) {
        final rows = await db.customSelect(
          '''SELECT ja.*, u.nama_lengkap AS pengguna_nama, u.peran AS pengguna_peran
             FROM jejak_audit ja
             LEFT JOIN pengguna u ON u.id = ja.pengguna_id
             WHERE ja.apotek_id = ?
             ORDER BY ja.waktu DESC LIMIT 100''',
          variables: [Variable.withInt(apotekId)],
        ).get();
        return _json({
          'data': rows.map((r) {
            final base = normalisasiBaris('jejak_audit', r.data);
            final nama = r.readNullable<String>('pengguna_nama');
            final prn = r.readNullable<String>('pengguna_peran');
            if (nama != null) {
              base['pengguna'] = {'nama_lengkap': nama, 'peran': prn};
            }
            return base;
          }).toList()
        });
      }
      if (method == 'GET' && path == '/periode') {
        return await _handleDaftarPeriode(apotekId);
      }
      final mPerTutup = RegExp(r'^/periode/([^/]+)/tutup$').firstMatch(path);
      if (method == 'POST' && mPerTutup != null) {
        if (peran != 'pemilik') return _galat(403, 'TIDAK_DIIZINKAN', 'Hanya pemilik.');
        final p = mPerTutup.group(1)!;
        final bulanIni = _hariIni().substring(0, 7);
        if (p.compareTo(bulanIni) >= 0) {
          return _galat(
            422,
            'PERIODE_BELUM_BERAKHIR',
            'Bulan yang sedang berjalan belum bisa ditutup.',
          );
        }
        await db.customStatement(
          "INSERT OR REPLACE INTO periode_akuntansi (periode, apotek_id, status, ditutup_pada) VALUES (?, ?, 'ditutup', ?)",
          [p, apotekId, _sekarang().toIso8601String()],
        );
        await db.catatAuditLokal(
          apotekId: apotekId,
          penggunaId: userId,
          aksi: 'periode.tutup',
          entitas: 'periode_akuntansi',
          entitasId: p,
          detail: {'periode': p},
        );
        return _json({'data': {'periode': p, 'status': 'ditutup'}});
      }
      if (method == 'POST' && path == '/saldo-awal') {
        if (peran != 'pemilik') return _galat(403, 'TIDAK_DIIZINKAN', 'Hanya pemilik.');
        return await _handleSaldoAwal(apotekId, userId, _bodyMap(options.data));
      }
      if (method == 'GET' && path == '/surat-pesanan') {
        final rows = await db.customSelect(
          '''SELECT sp.*, pm.nama AS pemasok_nama, u.nama_lengkap AS pembuat_nama
             FROM surat_pesanan sp
             LEFT JOIN pemasok pm ON pm.id = sp.pemasok_id
             LEFT JOIN pengguna u ON u.id = sp.dibuat_oleh
             WHERE sp.apotek_id = ? ORDER BY sp.id DESC''',
          variables: [Variable.withInt(apotekId)],
        ).get();
        return _json({
          'data': rows.map((r) {
            List<dynamic> baris = const [];
            try {
              final decoded = jsonDecode(r.read<String>('daftar_item_json'));
              if (decoded is List) baris = decoded;
            } catch (_) {}
            return {
              'id': r.read<int>('id'),
              'nomor': r.read<String>('nomor'),
              'pemasok_id': r.read<int>('pemasok_id'),
              'pemasok_nama': r.readNullable<String>('pemasok_nama') ?? '-',
              'pembuat_nama': r.readNullable<String>('pembuat_nama') ?? '-',
              'golongan': r.readNullable<String>('golongan') ?? 'umum',
              'status': r.read<String>('status'),
              'catatan': r.readNullable<String>('catatan'),
              'jumlah_item': baris.length,
              'baris': baris,
              'ditandatangani_pada': r.readNullable<String>('ditandatangani_pada'),
              'dibagikan_pada': r.readNullable<String>('dibagikan_pada'),
              'dibuat_pada': r.read<String>('dibuat_pada'),
            };
          }).toList()
        });
      }
      if (method == 'POST' && path == '/surat-pesanan') {
        return await _handleBuatSuratPesanan(apotekId, userId, _bodyMap(options.data));
      }
      final mSpTtd = RegExp(r'^/surat-pesanan/(\d+)/(tandatangani|bagikan)$').firstMatch(path);
      if (method == 'POST' && mSpTtd != null) {
        final spId = int.parse(mSpTtd.group(1)!);
        final aksi = mSpTtd.group(2)!;
        final nowIso = _sekarang().toIso8601String();
        final spRows = await db.customSelect(
          'SELECT nomor, dibuat_oleh FROM surat_pesanan WHERE id = ? AND apotek_id = ?',
          variables: [Variable.withInt(spId), Variable.withInt(apotekId)],
        ).get();
        if (spRows.isEmpty) return _galat(404, 'TIDAK_DITEMUKAN', 'Surat Pesanan tidak ditemukan.');
        final nomorSp = spRows.first.read<String>('nomor');
        if (aksi == 'tandatangani') {
          if (peran != 'apa') {
            return _galat(403, 'DILARANG', 'Hanya Apoteker yang dapat menandatangani Surat Pesanan.');
          }
          await db.customStatement(
            "UPDATE surat_pesanan SET status = 'ditandatangani', ditandatangani_oleh = ?, ditandatangani_pada = ? WHERE id = ? AND apotek_id = ?",
            [userId, nowIso, spId, apotekId],
          );
          await db.catatAuditLokal(
            apotekId: apotekId,
            penggunaId: userId,
            aksi: 'surat_pesanan.tandatangani',
            entitas: 'surat_pesanan',
            entitasId: '$spId',
            detail: {'nomor': nomorSp},
          );
          return _json({'data': {'id': spId, 'nomor': nomorSp, 'status': 'ditandatangani'}});
        } else {
          await db.customStatement(
            "UPDATE surat_pesanan SET status = 'dikirim', dibagikan_pada = ? WHERE id = ? AND apotek_id = ?",
            [nowIso, spId, apotekId],
          );
          await db.catatAuditLokal(
            apotekId: apotekId,
            penggunaId: userId,
            aksi: 'surat_pesanan.bagikan',
            entitas: 'surat_pesanan',
            entitasId: '$spId',
            detail: {'nomor': nomorSp},
          );
          return _json({'data': {'id': spId, 'nomor': nomorSp, 'status': 'dikirim'}});
        }
      }
      if (method == 'GET' && path == '/utang-pemasok') {
        final rows = await db.customSelect(
          '''SELECT u.*, pm.nama AS pemasok_nama
             FROM utang_pemasok u
             LEFT JOIN pemasok pm ON pm.id = u.pemasok_id
             WHERE u.apotek_id = ?
             ORDER BY COALESCE(u.jatuh_tempo, '9999-12-31') ASC, u.id DESC''',
          variables: [Variable.withInt(apotekId)],
        ).get();
        int totalSisa = 0;
        final daftar = rows.map((r) {
          final total = r.read<int>('total');
          final terbayar = r.read<int>('terbayar');
          final sisa = (total - terbayar).clamp(0, total);
          totalSisa += sisa;
          return {
            'id': r.read<int>('id'),
            'nomor_faktur': r.read<String>('nomor_faktur'),
            'tanggal_faktur': r.readNullable<String>('tanggal_faktur'),
            'jatuh_tempo': r.readNullable<String>('jatuh_tempo'),
            'total': total,
            'terbayar': terbayar,
            'sisa': sisa,
            'status': r.read<String>('status'),
            'pemasok_nama': r.readNullable<String>('pemasok_nama') ?? '-',
          };
        }).toList();
        return _json({
          'data': {
            'total_sisa_utang': totalSisa,
            'daftar': daftar,
          }
        });
      }
      final mUtangBayar = RegExp(r'^/utang-pemasok/(\d+)/bayar$').firstMatch(path);
      if (method == 'POST' && mUtangBayar != null) {
        return await _handleBayarUtang(
            apotekId, userId, int.parse(mUtangBayar.group(1)!), _bodyMap(options.data));
      }
      if (method == 'GET' && path == '/pengeluaran-lain') {
        if (peran != 'pemilik') return _galat(403, 'TIDAK_DIIZINKAN', 'Hanya pemilik.');
        return await _handleDaftarPengeluaranLain(apotekId);
      }
      if (method == 'POST' && path == '/pengeluaran-lain') {
        if (peran != 'pemilik') return _galat(403, 'TIDAK_DIIZINKAN', 'Hanya pemilik.');
        return await _handleCatatPengeluaranLain(apotekId, userId, _bodyMap(options.data));
      }
      if (method == 'GET' && path == '/aset-tetap') {
        return await _handleDaftarAsetTetap(apotekId);
      }
      if (method == 'POST' && path == '/aset-tetap') {
        return await _handleBuatAsetTetap(apotekId, _bodyMap(options.data));
      }
      if (method == 'POST' &&
          (path == '/aset-tetap/susutkan' ||
              RegExp(r'^/aset-tetap/\d+/susutkan$').hasMatch(path))) {
        return await _handleSusutkanAset(apotekId, userId, _bodyMap(options.data));
      }
      if (method == 'GET' && path == '/anggaran') {
        return await _handleDaftarAnggaran(
          apotekId,
          query['periode']?.toString() ?? _hariIni().substring(0, 7),
        );
      }
      if (method == 'POST' && path == '/anggaran') {
        return await _handleSimpanAnggaran(apotekId, _bodyMap(options.data));
      }
      if (method == 'POST' && path == '/pembayaran-nontunai') {
        final b = _bodyMap(options.data);
        final id = _uuid.v4();
        return _json({
          'data': {
            'id': id,
            'cara': b['cara'] ?? 'qris',
            'jumlah': b['jumlah'] ?? 0,
            'status': 'dibayar',
            'referensi': 'LOKAL-${id.substring(0, 8).toUpperCase()}',
          }
        }, 201);
      }
      final mNonTunai = RegExp(r'^/pembayaran-nontunai/([^/]+)(?:/simulasi-bayar)?$').firstMatch(path);
      if ((method == 'GET' || method == 'POST') && mNonTunai != null) {
        final id = mNonTunai.group(1)!;
        return _json({
          'data': {
            'id': id,
            'status': 'dibayar',
            'referensi': 'LOKAL-${id.length >= 8 ? id.substring(0, 8).toUpperCase() : id.toUpperCase()}',
          }
        });
      }
      if (method == 'GET' && path == '/pantau/apotek') {
        final rows = await db.customSelect(
          'SELECT id, kode, nama FROM apotek WHERE id = ? ORDER BY nama ASC',
          variables: [Variable.withInt(apotekId)],
        ).get();
        return _json({
          'data': rows
              .map((r) => {
                    'id': r.read<int>('id'),
                    'kode': r.read<String>('kode'),
                    'nama': r.read<String>('nama'),
                    'sendiri': true,
                  })
              .toList(),
        });
      }
      if (method == 'GET' && path == '/laporan-bulanan') {
        final tutupRows = await db.customSelect(
          "SELECT periode, ditutup_pada FROM periode_akuntansi WHERE apotek_id = ? AND status = 'ditutup' ORDER BY periode DESC",
          variables: [Variable.withInt(apotekId)],
        ).get();
        final peta = <String, Map<String, dynamic>>{};
        for (final r in tutupRows) {
          final p = r.read<String>('periode');
          peta[p] = {
            'periode': p,
            'status': 'terbit',
            'diterbitkan_pada': r.read<String>('ditutup_pada'),
          };
        }
        final jualRows = await db.customSelect(
          '''SELECT DISTINCT substr(waktu, 1, 7) AS periode
             FROM penjualan
             WHERE apotek_id = ?
             ORDER BY periode DESC''',
          variables: [Variable.withInt(apotekId)],
        ).get();
        for (final r in jualRows) {
          final p = r.readNullable<String>('periode');
          if (p != null && p.length == 7 && !peta.containsKey(p)) {
            peta[p] = {
              'periode': p,
              'status': 'draf',
              'diterbitkan_pada': null,
            };
          }
        }
        final daftar = peta.values.toList()
          ..sort((a, b) => (b['periode'] as String).compareTo(a['periode'] as String));
        return _json({'data': daftar});
      }
      if (method == 'POST' && path == '/lampiran') {
        return await _handleUnggahLampiran(apotekId, options, requestStream);
      }
      final mLamp = RegExp(r'^/lampiran/([^/]+)$').firstMatch(path);
      if (method == 'GET' && mLamp != null) {
        final rows = await db.customSelect(
          'SELECT tipe_mime, data_base64 FROM lampiran WHERE id = ? AND apotek_id = ?',
          variables: [Variable.withString(mLamp.group(1)!), Variable.withInt(apotekId)],
        ).get();
        if (rows.isEmpty) return _galat(404, 'TIDAK_DITEMUKAN', 'Lampiran tidak ditemukan.');
        final bytes = base64Decode(rows.first.read<String>('data_base64'));
        return ResponseBody.fromBytes(bytes, 200, headers: {
          Headers.contentTypeHeader: [rows.first.read<String>('tipe_mime')]
        });
      }

      return _galat(404, 'TIDAK_DITEMUKAN', 'Endpoint lokal belum tersedia: $method $path');
    } on _GalatAlokasiBerubah catch (e) {
      return _json({
        'galat': {
          'kode': 'ALOKASI_BERUBAH',
          'pesan': 'Stok batch berubah. Ambil sesuai instruksi terbaru.',
          'detail': e.pratinjauBaru,
        },
      }, 409);
    } on GalatValidasiLokal catch (e) {
      final status = (e.kode == 'BATCH_KEDALUWARSA' ||
              e.kode == 'STOK_TIDAK_CUKUP' ||
              e.kode == 'RESEP_BELUM_DIVERIFIKASI')
          ? 422
          : 400;
      return _galat(status, e.kode, e.pesan);
    } catch (e) {
      return _galat(400, 'VALIDASI_GAGAL', e.toString());
    }
  }

  Future<ResponseBody> _handleMasuk(Map<String, dynamic> body) async {
    final username = (body['username']?.toString() ?? '').trim().toLowerCase();
    final sandi = body['kata_sandi']?.toString() ?? '';
    final rows = await db.customSelect(
      '''SELECT u.*, a.kode AS apotek_kode, a.nama AS apotek_nama
         FROM pengguna u JOIN apotek a ON a.id = u.apotek_id
         WHERE LOWER(u.username) = ?''',
      variables: [Variable.withString(username)],
    ).get();
    if (rows.isEmpty) {
      return _galat(401, 'KREDENSIAL_SALAH', 'Username atau kata sandi salah.');
    }
    final r = rows.first;
    if (r.read<int>('aktif') != 1) {
      return _galat(403, 'AKUN_NONAKTIF', 'Akun ini telah dinonaktifkan.');
    }
    if (!SandiLokal.verifikasiKataSandi(sandi, r.read<String>('kata_sandi_hash'))) {
      return _galat(401, 'KREDENSIAL_SALAH', 'Username atau kata sandi salah.');
    }
    final uid = r.read<int>('id');
    final apotekId = r.read<int>('apotek_id');
    await db.catatAuditLokal(
        apotekId: apotekId, penggunaId: uid, aksi: 'auth.masuk', entitas: 'pengguna', entitasId: '$uid');

    return _json({
      'data': {
        'token_akses': 'lokal.$uid.${_uuid.v4()}',
        'token_segar': 'segar.$uid.${_uuid.v4()}',
        'pengguna': {
          'id': uid,
          'username': r.read<String>('username'),
          'nama_lengkap': r.read<String>('nama_lengkap'),
          'peran': r.read<String>('peran'),
          'wajib_ganti_sandi': r.read<int>('wajib_ganti_sandi') == 1,
          'apotek': {
            'id': apotekId,
            'kode': r.read<String>('apotek_kode'),
            'nama': r.read<String>('apotek_nama'),
          },
        },
      }
    });
  }

  Future<ResponseBody> _handleGantiSandi(int userId, Map<String, dynamic> body) async {
    final lama = body['kata_sandi_lama']?.toString() ?? '';
    final baru = body['kata_sandi_baru']?.toString() ?? '';
    final rows = await db.customSelect('SELECT kata_sandi_hash FROM pengguna WHERE id = ?',
        variables: [Variable.withInt(userId)]).get();
    if (rows.isEmpty ||
        !SandiLokal.verifikasiKataSandi(lama, rows.first.read<String>('kata_sandi_hash'))) {
      return _galat(400, 'SANDI_LAMA_SALAH', 'Kata sandi lama tidak sesuai.');
    }
    await db.customStatement(
      'UPDATE pengguna SET kata_sandi_hash = ?, wajib_ganti_sandi = 0 WHERE id = ?',
      [SandiLokal.hashKataSandi(baru), userId],
    );
    return _json({'data': true}, 204);
  }

  Future<ResponseBody> _handleDaftarBarang(int apotekId, String? q, String? barcode) async {
    final rows = await db.customSelect(
      '''SELECT b.*,
                COALESCE((SELECT SUM(bb.stok) FROM batch_barang bb WHERE bb.barang_id = b.id), 0) AS stok_total
         FROM barang b
         WHERE b.apotek_id = ? AND b.aktif = 1
         ORDER BY b.nama ASC''',
      variables: [Variable.withInt(apotekId)],
    ).get();
    var list = rows.map((r) => normalisasiBaris('barang', r.data)).toList();
    if (barcode != null && barcode.isNotEmpty) {
      list = list.where((b) => '${b['barcode'] ?? ''}' == barcode).toList();
    } else if (q != null && q.trim().isNotEmpty) {
      final t = q.trim().toLowerCase();
      list = list
          .where((b) =>
              '${b['nama']}'.toLowerCase().contains(t) ||
              '${b['kode']}'.toLowerCase().contains(t) ||
              '${b['barcode'] ?? ''}'.toLowerCase().contains(t))
          .toList();
    }
    return _json({'data': list});
  }

  Future<ResponseBody> _handleBuatBarang(int apotekId, int userId, Map<String, dynamic> body) async {
    final kodeInput = (body['kode']?.toString() ?? '').trim().toUpperCase();
    final barcode = body['barcode']?.toString().trim();
    if (kodeInput.isNotEmpty) {
      final cekKode = await db.customSelect(
        'SELECT id FROM barang WHERE apotek_id = ? AND UPPER(kode) = ?',
        variables: [Variable.withInt(apotekId), Variable.withString(kodeInput)],
      ).get();
      if (cekKode.isNotEmpty) {
        return _galat(409, 'DUPLIKAT', 'Kode barang $kodeInput sudah terdaftar.');
      }
    }
    if (barcode != null && barcode.isNotEmpty) {
      final cekBc = await db.customSelect(
        'SELECT id FROM barang WHERE apotek_id = ? AND barcode = ?',
        variables: [Variable.withInt(apotekId), Variable.withString(barcode)],
      ).get();
      if (cekBc.isNotEmpty) {
        return _galat(409, 'DUPLIKAT', 'Barcode $barcode sudah dipakai barang lain.');
      }
    }

    final stokAwal = body['stok_awal'] is Map
        ? Map<String, dynamic>.from(body['stok_awal'] as Map)
        : null;
    int stokTotal = 0;
    late String kode;

    final id = await db.transaction(() async {
      kode = kodeInput.isNotEmpty
          ? kodeInput
          : await db.buatKodeBarangOtomatis(apotekId);
      final brgId = await db.customInsert(
        '''INSERT INTO barang (uuid, apotek_id, kode, barcode, nama, kategori, golongan, satuan, harga_jual, stok_minimum)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)''',
        variables: [
          Variable.withString(_uuid.v4()),
          Variable.withInt(apotekId),
          Variable.withString(kode),
          barcode == null || barcode.isEmpty
              ? const Variable<String>(null)
              : Variable.withString(barcode),
          Variable.withString('${body['nama']}'.trim()),
          Variable.withString('${body['kategori'] ?? 'generik'}'),
          Variable.withString('${body['golongan'] ?? 'bebas'}'),
          Variable.withString('${body['satuan'] ?? 'strip'}'),
          Variable.withInt((body['harga_jual'] as num).toInt()),
          Variable.withInt((body['stok_minimum'] as num?)?.toInt() ?? 10),
        ],
      );

      if (stokAwal != null) {
        final jml = (stokAwal['jumlah'] as num).toInt();
        final beli = (stokAwal['harga_beli'] as num).toInt();
        final batch = '${stokAwal['nomor_batch']}'.trim().toUpperCase();
        final ed = '${stokAwal['tanggal_kedaluwarsa']}'.substring(0, 10);
        await db.buatBatchDenganMutasi(
          apotekId: apotekId,
          barangId: brgId,
          nomorBatch: batch,
          tanggalKedaluwarsa: ed,
          hargaBeli: beli,
          stokAwal: jml,
          jenis: 'saldo_awal',
          waktuIso: _sekarang().toIso8601String(),
          sumberTipe: 'barang',
          sumberId: brgId,
          nomorDokumen: kode,
          keterangan: 'Stok awal barang ${body['nama']} ($batch)',
          penggunaId: userId,
        );
        stokTotal = jml;
        final nilai = jml * beli;
        if (nilai > 0) {
          await _catatJurnalOtomatis(
            apotekId: apotekId,
            userId: userId,
            jenis: 'saldo_awal',
            keterangan: 'Stok awal barang ${body['nama']} ($batch)',
            baris: [
              BarisJurnalMurni(akunKode: '1140', debit: nilai, kredit: 0),
              BarisJurnalMurni(akunKode: '3110', debit: 0, kredit: nilai),
            ],
          );
        }
      }
      return brgId;
    });

    return _json({
      'data': {
        'id': id,
        ...body,
        'kode': kode,
        'stok_total': stokTotal,
      }
    }, 201);
  }

  Future<ResponseBody> _handleUbahBarang(
      int apotekId, int userId, int id, Map<String, dynamic> body) async {
    final ada = await db.customSelect(
      'SELECT * FROM barang WHERE id = ? AND apotek_id = ?',
      variables: [Variable.withInt(id), Variable.withInt(apotekId)],
    ).get();
    if (ada.isEmpty) {
      return _galat(404, 'TIDAK_DITEMUKAN', 'Barang tidak ditemukan.');
    }
    final lama = ada.first;
    final aktifBaru = body['aktif'] == null
        ? lama.read<int>('aktif')
        : (body['aktif'] == true ? 1 : 0);
    await db.customStatement(
      '''UPDATE barang
         SET nama = ?, barcode = ?, kategori = ?, golongan = ?, satuan = ?,
             harga_jual = ?, stok_minimum = ?, aktif = ?
         WHERE id = ? AND apotek_id = ?''',
      [
        body['nama'] != null ? '${body['nama']}'.trim() : lama.read<String>('nama'),
        body.containsKey('barcode') ? body['barcode'] : lama.readNullable<String>('barcode'),
        body['kategori'] ?? lama.read<String>('kategori'),
        body['golongan'] ?? lama.read<String>('golongan'),
        body['satuan'] ?? lama.read<String>('satuan'),
        body['harga_jual'] != null ? (body['harga_jual'] as num).toInt() : lama.read<int>('harga_jual'),
        body['stok_minimum'] != null ? (body['stok_minimum'] as num).toInt() : lama.read<int>('stok_minimum'),
        aktifBaru,
        id,
        apotekId,
      ],
    );
    await db.catatAuditLokal(
      apotekId: apotekId,
      penggunaId: userId,
      aksi: aktifBaru == 0 ? 'barang.nonaktifkan' : 'barang.ubah',
      entitas: 'barang',
      entitasId: '$id',
    );
    return _json({'data': {'id': id, ...body, 'aktif': aktifBaru == 1}});
  }

  Future<ResponseBody> _handleDaftarBatch(int apotekId, int barangId) async {
    final rows = await db.customSelect(
      'SELECT * FROM batch_barang WHERE apotek_id = ? AND barang_id = ? AND stok > 0 ORDER BY tanggal_kedaluwarsa ASC, id ASC',
      variables: [Variable.withInt(apotekId), Variable.withInt(barangId)],
    ).get();
    return _json({'data': rows.map((r) => normalisasiBaris('batch_barang', r.data)).toList()});
  }

  Future<ResponseBody> _handleBatchFefo(int apotekId) async {
    final skrg = _sekarang();
    final hariIni = DateTime(skrg.year, skrg.month, skrg.day);
    final rows = await db.customSelect(
      '''SELECT bb.id AS batch_id, bb.barang_id, b.kode, b.nama, b.satuan, b.golongan, b.lokasi_rak,
                bb.nomor_batch, bb.tanggal_kedaluwarsa, bb.stok, bb.harga_beli, bb.perlu_cek_opname
         FROM batch_barang bb
         JOIN barang b ON b.id = bb.barang_id
         WHERE bb.apotek_id = ? AND bb.stok > 0 AND b.aktif = 1
         ORDER BY bb.tanggal_kedaluwarsa ASC, b.nama ASC, bb.id ASC''',
      variables: [Variable.withInt(apotekId)],
    ).get();
    final urutan = <int, int>{};
    final items = rows.map((r) {
      final brgId = r.read<int>('barang_id');
      final u = (urutan[brgId] ?? 0) + 1;
      urutan[brgId] = u;
      final ed = DateTime.tryParse(r.read<String>('tanggal_kedaluwarsa')) ?? hariIni;
      final sisa = ed.difference(hariIni).inDays;
      final stok = r.read<int>('stok');
      final beli = r.read<int>('harga_beli');
      return {
        'batch_id': r.read<int>('batch_id'),
        'urutan_fefo': u,
        'barang': {
          'id': brgId,
          'kode': r.read<String>('kode'),
          'nama': r.read<String>('nama'),
          'satuan': r.read<String>('satuan'),
          'golongan': r.read<String>('golongan'),
          'lokasi_rak': r.readNullable<String>('lokasi_rak'),
        },
        'perlu_cek_opname': bacaBool(r.data['perlu_cek_opname']),
        'nomor_batch': r.read<String>('nomor_batch'),
        'tanggal_kedaluwarsa': r.read<String>('tanggal_kedaluwarsa'),
        'sisa_hari': sisa,
        'stok': stok,
        'harga_beli': beli,
        'nilai': stok * beli,
        'mendekati_kedaluwarsa': sisa <= 90,
      };
    }).toList();
    return _json({'data': {'tanggal': _hariIni(), 'batas_hari': 90, 'total_batch': items.length, 'items': items}});
  }

  Future<ResponseBody> _handleNearExpired(int apotekId) async {
    final res = await _handleBatchFefo(apotekId);
    final decoded = jsonDecode(await utf8.decoder.bind(res.stream).join()) as Map<String, dynamic>;
    final items = ((decoded['data'] as Map)['items'] as List).cast<Map<String, dynamic>>();
    final lewat = items.where((e) => (e['sisa_hari'] as int) <= 0).toList();
    final dekat = items.where((e) => (e['sisa_hari'] as int) > 0 && (e['sisa_hari'] as int) <= 90).toList();
    return _json({
      'data': {
        'batas_hari': 90,
        'tanggal': _hariIni(),
        'mendekati': dekat,
        'sudah_kedaluwarsa': lewat,
        'ringkasan': {
          'jumlah_batch_mendekati': dekat.length,
          'jumlah_batch_kedaluwarsa': lewat.length,
          'nilai_berisiko': [...lewat, ...dekat].fold<int>(0, (s, e) => s + (e['nilai'] as int)),
        },
      }
    });
  }

  Future<int> _ambilBatasNearExpired(int apotekId) async {
    final rows = await db.customSelect(
      'SELECT batas_near_expired_hari FROM pengaturan_apotek WHERE apotek_id = ?',
      variables: [Variable.withInt(apotekId)],
    ).get();
    if (rows.isEmpty) return 90;
    return rows.first.read<int>('batas_near_expired_hari');
  }

  Future<int> _hitungNearExpiredCount(int apotekId) async {
    final batasHari = await _ambilBatasNearExpired(apotekId);
    final batasTgl = _sekarang()
        .add(Duration(days: batasHari))
        .toIso8601String()
        .substring(0, 10);
    final r = (await db.customSelect(
      '''SELECT COUNT(*) AS c
         FROM batch_barang bb
         JOIN barang b ON b.id = bb.barang_id
         WHERE bb.apotek_id = ? AND b.aktif = 1 AND bb.stok > 0
           AND bb.tanggal_kedaluwarsa <= ?''',
      variables: [Variable.withInt(apotekId), Variable.withString(batasTgl)],
    ).get()).first;
    return r.read<int>('c');
  }

  Future<List<Map<String, dynamic>>> _ambilDaftarDefekta(int apotekId) async {
    final hari = _hariIni();
    final rows = await db.customSelect(
      '''SELECT b.id AS barang_id, b.kode, b.nama, b.satuan, b.stok_minimum,
                b.pemasok_utama_id, pm.nama AS pemasok_nama,
                COALESCE((SELECT SUM(bb.stok) FROM batch_barang bb
                          WHERE bb.barang_id = b.id AND bb.tanggal_kedaluwarsa > ?), 0) AS stok_total
         FROM barang b
         LEFT JOIN pemasok pm ON pm.id = b.pemasok_utama_id
         WHERE b.apotek_id = ? AND b.aktif = 1''',
      variables: [Variable.withString(hari), Variable.withInt(apotekId)],
    ).get();

    final hasil = <Map<String, dynamic>>[];
    for (final r in rows) {
      final stok = r.read<int>('stok_total');
      final minStok = r.read<int>('stok_minimum');
      if (stok <= minStok) {
        final kurang = minStok > stok ? (minStok - stok) : 0;
        final pid = r.readNullable<int>('pemasok_utama_id');
        final pNama = r.readNullable<String>('pemasok_nama');
        hasil.add({
          'id': r.read<int>('barang_id'),
          'barang_id': r.read<int>('barang_id'),
          'kode': r.read<String>('kode'),
          'nama': r.read<String>('nama'),
          'satuan': r.read<String>('satuan'),
          'stok_total': stok,
          'stok_minimum': minStok,
          'jumlah_kurang': kurang,
          'status': stok == 0 ? 'habis' : 'menipis',
          'pemasok_utama': pid != null && pNama != null ? {'id': pid, 'nama': pNama} : null,
        });
      }
    }
    hasil.sort((a, b) {
      final aHabis = a['stok_total'] == 0 ? 0 : 1;
      final bHabis = b['stok_total'] == 0 ? 0 : 1;
      if (aHabis != bHabis) return aHabis.compareTo(bHabis);
      final kDiff = (b['jumlah_kurang'] as int).compareTo(a['jumlah_kurang'] as int);
      if (kDiff != 0) return kDiff;
      return (a['nama'] as String).compareTo(b['nama'] as String);
    });
    return hasil;
  }

  Future<ResponseBody> _handleDefekta(int apotekId) async {
    final defekta = await _ambilDaftarDefekta(apotekId);
    return _json({'data': defekta});
  }

  Future<ResponseBody> _handleBuatPemasok(int apotekId, Map<String, dynamic> body) async {
    final statusPkp = body['status_pkp'] == null ? 1 : (body['status_pkp'] == true || body['status_pkp'] == 1 ? 1 : 0);
    final id = await db.customInsert(
      'INSERT INTO pemasok (uuid, apotek_id, kode, nama, telepon, alamat, status_pkp) VALUES (?, ?, ?, ?, ?, ?, ?)',
      variables: [
        Variable.withString(_uuid.v4()),
        Variable.withInt(apotekId),
        Variable.withString('${body['kode']}'.trim().toUpperCase()),
        Variable.withString('${body['nama']}'.trim()),
        body['telepon'] == null ? const Variable<String>(null) : Variable.withString('${body['telepon']}'),
        body['alamat'] == null ? const Variable<String>(null) : Variable.withString('${body['alamat']}'),
        Variable.withInt(statusPkp),
      ],
    );
    return _json({'data': {'id': id, ...body, 'status_pkp': statusPkp == 1}}, 201);
  }

  Future<ResponseBody> _handleDaftarPenjualan(
      int apotekId, Map<String, dynamic> query) async {
    final halaman = int.tryParse('${query['halaman'] ?? 1}') ?? 1;
    final perHalaman = (int.tryParse('${query['per_halaman'] ?? 20}') ?? 20).clamp(1, 100);
    final offset = (halaman - 1) * perHalaman;
    final dari = query['dari']?.toString().trim();
    final sampai = query['sampai']?.toString().trim();
    final caraBayar = query['cara_bayar']?.toString().trim();
    final q = query['q']?.toString().trim().toLowerCase();

    final rows = await db.customSelect(
      '''SELECT p.*, u.nama_lengkap AS kasir_nama
         FROM penjualan p
         LEFT JOIN pengguna u ON u.id = p.kasir_id
         WHERE p.apotek_id = ?
         ORDER BY p.waktu DESC''',
      variables: [Variable.withInt(apotekId)],
    ).get();

    final semua = <Map<String, dynamic>>[];
    for (final r in rows) {
      final pjId = r.read<int>('id');
      final waktu = r.read<String>('waktu');
      final tgl = waktu.length >= 10 ? waktu.substring(0, 10) : waktu;
      if (dari != null && dari.isNotEmpty && tgl.compareTo(dari) < 0) continue;
      if (sampai != null && sampai.isNotEmpty && tgl.compareTo(sampai) > 0) continue;
      if (caraBayar != null &&
          caraBayar.isNotEmpty &&
          caraBayar != 'semua' &&
          r.read<String>('cara_bayar') != caraBayar) {
        continue;
      }

      final barisRows = await db.customSelect(
        '''SELECT b.nama, bp.jumlah
           FROM baris_penjualan bp
           JOIN barang b ON b.id = bp.barang_id
           WHERE bp.penjualan_id = ?
           ORDER BY bp.id ASC''',
        variables: [Variable.withInt(pjId)],
      ).get();
      final namaObat = barisRows.map((x) => x.read<String>('nama')).toList();
      final ringkasanObat = namaObat.isEmpty
          ? ''
          : namaObat.length <= 2
              ? namaObat.join(', ')
              : '${namaObat.take(2).join(', ')} +${namaObat.length - 2} lainnya';

      final nomor = r.read<String>('nomor');
      if (q != null && q.isNotEmpty) {
        final cocokNomor = nomor.toLowerCase().contains(q);
        final cocokObat = namaObat.any((n) => n.toLowerCase().contains(q));
        if (!cocokNomor && !cocokObat) continue;
      }

      semua.add(normalisasiBaris('penjualan', {
        ...r.data,
        'kasir': {'id': r.read<int>('kasir_id'), 'nama_lengkap': r.readNullable<String>('kasir_nama') ?? 'Kasir'},
        'jumlah_item': barisRows.length,
        'ringkasan_obat': ringkasanObat,
        'ada_resep': r.readNullable<String>('resep_nomor') != null &&
            r.readNullable<String>('resep_nomor')!.isNotEmpty,
      }));
    }

    final total = semua.length;
    final halamanItems = semua.skip(offset).take(perHalaman).toList();
    return _json({
      'data': halamanItems,
      'meta': {'total': total, 'halaman': halaman, 'per_halaman': perHalaman},
    });
  }

  Future<ResponseBody> _handleDetailPenjualan(int apotekId, int id) async {
    final pRows = await db.customSelect(
      '''SELECT p.*, u.nama_lengkap AS kasir_nama
         FROM penjualan p
         LEFT JOIN pengguna u ON u.id = p.kasir_id
         WHERE p.id = ? AND p.apotek_id = ?''',
      variables: [Variable.withInt(id), Variable.withInt(apotekId)],
    ).get();
    if (pRows.isEmpty) {
      return _galat(404, 'TIDAK_DITEMUKAN', 'Transaksi penjualan tidak ditemukan.');
    }
    final p = pRows.first;
    final bRows = await db.customSelect(
      '''SELECT bp.*, b.kode, b.nama, b.satuan
         FROM baris_penjualan bp
         JOIN barang b ON b.id = bp.barang_id
         WHERE bp.penjualan_id = ?
         ORDER BY bp.id ASC''',
      variables: [Variable.withInt(id)],
    ).get();

    final baris = <Map<String, dynamic>>[];
    for (final b in bRows) {
      final bpId = b.read<int>('id');
      final pgRows = await db.customSelect(
        '''SELECT pb.batch_id, bb.nomor_batch, bb.tanggal_kedaluwarsa, pb.jumlah
           FROM pengambilan_batch pb
           JOIN batch_barang bb ON bb.id = pb.batch_id
           WHERE pb.baris_penjualan_id = ?
           ORDER BY pb.id ASC''',
        variables: [Variable.withInt(bpId)],
      ).get();
      baris.add({
        'barang_id': b.read<int>('barang_id'),
        'kode': b.read<String>('kode'),
        'nama': b.read<String>('nama'),
        'satuan': b.read<String>('satuan'),
        'jumlah': b.read<int>('jumlah'),
        'harga_satuan': b.read<int>('harga_satuan'),
        'subtotal': b.read<int>('subtotal'),
        'pengambilan': pgRows
            .map((g) => {
                  'batch_id': g.read<int>('batch_id'),
                  'nomor_batch': g.read<String>('nomor_batch'),
                  'tanggal_kedaluwarsa': g.read<String>('tanggal_kedaluwarsa'),
                  'jumlah': g.read<int>('jumlah'),
                })
            .toList(),
      });
    }

    return _json({
      'data': {
        'id': p.read<int>('id'),
        'nomor': p.read<String>('nomor'),
        'waktu': p.read<String>('waktu'),
        'kasir': {
          'id': p.read<int>('kasir_id'),
          'nama_lengkap': p.readNullable<String>('kasir_nama') ?? 'Kasir',
        },
        'cara_bayar': p.read<String>('cara_bayar'),
        'total': p.read<int>('total'),
        'dpp_nilai_lain': p.read<int>('dpp_nilai_lain'),
        'ppn_nominal': p.read<int>('ppn_nominal'),
        'subtotal_harga_jual': p.read<int>('total') - p.read<int>('ppn_nominal'),
        'status_pkp_saat_transaksi': p.read<int>('status_pkp_saat_transaksi') == 1,
        'uang_diterima': p.readNullable<int>('uang_diterima'),
        'kembalian': p.readNullable<int>('kembalian'),
        'referensi_pembayaran': p.readNullable<String>('referensi_pembayaran'),
        'bank_edc': p.readNullable<String>('bank_edc'),
        'resep_nomor': p.readNullable<String>('resep_nomor'),
        'resep_pasien': p.readNullable<String>('resep_pasien'),
        'resep_dokter': p.readNullable<String>('resep_dokter'),
        if (p.readNullable<String>('resep_nomor') != null &&
            p.readNullable<String>('resep_nomor')!.isNotEmpty)
          'resep': {
            'nomor_resep': p.readNullable<String>('resep_nomor'),
            'nama_pasien': p.readNullable<String>('resep_pasien'),
            'nama_dokter': p.readNullable<String>('resep_dokter'),
          },
        'baris': baris,
      }
    });
  }

  Future<ResponseBody> _handleStrukPenjualan(int apotekId, int id) async {
    final detRes = await _handleDetailPenjualan(apotekId, id);
    if (detRes.statusCode != 200) return detRes;
    final detBytes = await detRes.stream.fold<List<int>>([], (a, b) => a..addAll(b));
    final det = (jsonDecode(utf8.decode(detBytes)) as Map<String, dynamic>)['data']
        as Map<String, dynamic>;
    final setRows = await db.customSelect(
      '''SELECT a.nama, a.alamat, a.telepon, p.kepala_struk, p.kaki_struk,
                p.status_pkp, p.npwp, p.nama_pkp, p.harga_termasuk_ppn,
                p.tarif_ppn_persen, p.dpp_pembilang, p.dpp_penyebut,
                p.nama_apj, p.nomor_sipa
         FROM apotek a
         LEFT JOIN pengaturan_apotek p ON p.apotek_id = a.id
         WHERE a.id = ?''',
      variables: [Variable.withInt(apotekId)],
    ).get();
    final snapRows = await db.customSelect(
      'SELECT tarif_ppn_persen, dpp_pembilang, dpp_penyebut, dasar_hukum_ppn FROM penjualan WHERE id = ? AND apotek_id = ?',
      variables: [Variable.withInt(id), Variable.withInt(apotekId)],
    ).get();
    final snap = snapRows.isNotEmpty ? snapRows.first : null;
    final s = setRows.isNotEmpty ? setRows.first : null;
    final statusPkp = det['status_pkp_saat_transaksi'] == true ||
        (s != null && s.read<int>('status_pkp') == 1 && (det['ppn_nominal'] as num? ?? 0) > 0);
    return _json({
      'data': {
        'apotek': {
          'nama': s?.read<String>('nama') ?? 'Apotek PharmaPOS',
          'alamat': s?.readNullable<String>('alamat') ?? '',
          'telepon': s?.readNullable<String>('telepon') ?? '',
          'kepala_struk': s?.readNullable<String>('kepala_struk') ?? '',
          'kaki_struk': s?.readNullable<String>('kaki_struk') ?? 'Terima kasih',
          'status_pkp': statusPkp,
          if (statusPkp) 'npwp': s?.readNullable<String>('npwp') ?? '',
          if (statusPkp) 'nama_pkp': s?.readNullable<String>('nama_pkp') ?? '',
          'harga_termasuk_ppn': (s?.read<int>('harga_termasuk_ppn') ?? 1) == 1,
          'tarif_ppn_persen': snap?.readNullable<double>('tarif_ppn_persen') ??
              (s?.readNullable<int>('tarif_ppn_persen')?.toDouble() ?? tarifPpnAcuanBawaan),
          'dpp_pembilang': snap?.readNullable<int>('dpp_pembilang') ??
              (s?.readNullable<int>('dpp_pembilang') ?? dppPembilangAcuanBawaan),
          'dpp_penyebut': snap?.readNullable<int>('dpp_penyebut') ??
              (s?.readNullable<int>('dpp_penyebut') ?? dppPenyebutAcuanBawaan),
          'dasar_hukum_ppn': snap?.readNullable<String>('dasar_hukum_ppn') ?? '',
          'nama_apj': s?.readNullable<String>('nama_apj') ?? '',
          'nomor_sipa': s?.readNullable<String>('nomor_sipa') ?? '',
        },
        ...det,
      }
    });
  }

  Future<ResponseBody> _handlePratinjauPenjualan(int apotekId, Map<String, dynamic> body) async {
    final baris = ((body['baris'] as List?) ?? const []).cast<Map<String, dynamic>>();
    final hariIni = _hariIni();
    final hasil = <Map<String, dynamic>>[];
    int total = 0;
    bool dapat = true;

    for (final item in baris) {
      final brgId = (item['barang_id'] as num).toInt();
      final qty = (item['jumlah'] as num).toInt();
      final bRows = await db.customSelect('SELECT * FROM barang WHERE id = ? AND apotek_id = ?',
          variables: [Variable.withInt(brgId), Variable.withInt(apotekId)]).get();
      if (bRows.isEmpty) continue;
      final brg = bRows.first;
      final btRows = await db.customSelect(
        'SELECT * FROM batch_barang WHERE barang_id = ? AND apotek_id = ?',
        variables: [Variable.withInt(brgId), Variable.withInt(apotekId)],
      ).get();
      final alokasi = alokasiStokFefo(
        semuaBatchBarang: btRows
            .map((r) => BatchStokFefo(
                  id: r.read<int>('id'),
                  barangId: brgId,
                  nomorBatch: r.read<String>('nomor_batch'),
                  tanggalKedaluwarsa: r.read<String>('tanggal_kedaluwarsa'),
                  hargaBeli: r.read<int>('harga_beli'),
                  stok: r.read<int>('stok'),
                ))
            .toList(),
        jumlahDiminta: qty,
        hariIniIso: hariIni,
      );
      if (!alokasi.ok) dapat = false;
      final harga = brg.read<int>('harga_jual');
      final sub = harga * qty;
      total += sub;
      hasil.add({
        'barang_id': brgId,
        'kode': brg.read<String>('kode'),
        'nama': brg.read<String>('nama'),
        'satuan': brg.read<String>('satuan'),
        'jumlah': qty,
        'harga_satuan': harga,
        'subtotal': sub,
        'status': alokasi.status,
        'stok_tersedia': alokasi.stokTersedia,
      });
    }
    return _json({'data': {'baris': hasil, 'total': total, 'dapat_disimpan': dapat}});
  }

  Future<ResponseBody> _handleSimpanPenjualan(
    int apotekId,
    int kasirId,
    String kunci,
    Map<String, dynamic> bodyMentah,
  ) async {
    final body = validasiPayloadPenjualan(bodyMentah);
    final baris = (body['baris'] as List).cast<Map<String, dynamic>>();
    final caraBayar = body['cara_bayar'] as String;
    final uangDiterima = body['uang_diterima'] as int?;
    final resepVerifId = (body['resep_terverifikasi_id'] as num?)?.toInt();
    final hariIni = _hariIni();
    final nowIso = _sekarang().toIso8601String();

    final pajak = await _ambilPengaturanPajak(apotekId);
    final hasil = await db.transaction(() async {
      int subtotalItems = 0;
      final versiDiminta = body['versi_alokasi']?.toString();
      int totalHpp = 0;
      bool butuhResep = false;
      final barangWajibResep = <int>{};
      final rencana = <({
        int brgId,
        String namaBrg,
        int qty,
        int harga,
        int sub,
        List<({PengambilanBatchFefo pg, bool bukanFefo, String? alasan, int? batchDilewatiId})> ambil,
      })>[];
      final fragmenVersi = <String>[];
      bool adaOverride = false;

      for (final item in baris) {
        final brgId = (item['barang_id'] as num).toInt();
        final qty = (item['jumlah'] as num).toInt();
        final batchDipilihId = (item['batch_dipilih_id'] as num?)?.toInt();
        final alasanOverride = item['alasan_bukan_fefo']?.toString().trim();

        final brgRows = await db.customSelect(
          'SELECT nama, harga_jual, golongan FROM barang WHERE id = ? AND apotek_id = ?',
          variables: [Variable.withInt(brgId), Variable.withInt(apotekId)],
        ).get();
        if (brgRows.isEmpty) {
          throw const GalatValidasiLokal('Barang tidak ditemukan.');
        }
        final brg = brgRows.first;
        final namaBrg = brg.read<String>('nama');
        final gol = brg.read<String>('golongan');
        if (gol == 'keras' ||
            gol == 'prekursor' ||
            gol == 'psikotropika' ||
            gol == 'narkotika') {
          butuhResep = true;
          barangWajibResep.add(brgId);
        }
        final btRows = await db.customSelect(
          'SELECT * FROM batch_barang WHERE barang_id = ? AND apotek_id = ?',
          variables: [Variable.withInt(brgId), Variable.withInt(apotekId)],
        ).get();
        final semuaBatch = btRows
            .map((r) => BatchStokFefo(
                  id: r.read<int>('id'),
                  barangId: brgId,
                  nomorBatch: r.read<String>('nomor_batch'),
                  tanggalKedaluwarsa: r.read<String>('tanggal_kedaluwarsa'),
                  hargaBeli: r.read<int>('harga_beli'),
                  stok: r.read<int>('stok'),
                ))
            .toList();
        final alokasi = alokasiStokFefo(
          semuaBatchBarang: semuaBatch,
          jumlahDiminta: qty,
          hariIniIso: hariIni,
        );
        // KF-104: stok layak jual tidak mencukupi -> 422 STOK_TIDAK_CUKUP
        if (!alokasi.ok) {
          throw GalatValidasiLokal(
            'Stok tidak mencukupi untuk $namaBrg.',
            kode: 'STOK_TIDAK_CUKUP',
          );
        }

        final daftarAmbil = <({
          PengambilanBatchFefo pg,
          bool bukanFefo,
          String? alasan,
          int? batchDilewatiId,
        })>[];

        if (batchDipilihId != null &&
            (alokasi.pengambilan.isEmpty ||
                alokasi.pengambilan.first.batchId != batchDipilihId)) {
          adaOverride = true;
          final cocok = semuaBatch.where((b) => b.id == batchDipilihId).toList();
          if (cocok.isEmpty) {
            throw const GalatValidasiLokal(
              'Batch yang dipilih tidak cocok dengan obat ini.',
              kode: 'BATCH_OBAT_LAIN',
            );
          }
          final btPilih = cocok.first;
          if (btPilih.tanggalKedaluwarsa.compareTo(hariIni) <= 0) {
            throw const GalatValidasiLokal(
              'Batch yang dipilih sudah kedaluwarsa dan tidak dapat dijual.',
              kode: 'BATCH_KEDALUWARSA',
            );
          }
          if (btPilih.stok < qty) {
            throw const GalatValidasiLokal(
              'Stok pada batch yang dipilih tidak mencukupi.',
              kode: 'STOK_TIDAK_CUKUP',
            );
          }
          if (alasanOverride == null || alasanOverride.isEmpty) {
            throw const GalatValidasiLokal(
              'Penyimpangan FEFO wajib menyertakan alasan.',
              kode: 'ALASAN_OVERRIDE_WAJIB',
            );
          }
          final dilewatiId =
              alokasi.pengambilan.isNotEmpty ? alokasi.pengambilan.first.batchId : null;
          daftarAmbil.add((
            pg: PengambilanBatchFefo(
              batchId: btPilih.id,
              nomorBatch: btPilih.nomorBatch,
              tanggalKedaluwarsa: btPilih.tanggalKedaluwarsa,
              jumlah: qty,
              hargaBeli: btPilih.hargaBeli,
            ),
            bukanFefo: true,
            alasan: alasanOverride,
            batchDilewatiId: dilewatiId,
          ));
          totalHpp += qty * btPilih.hargaBeli;
        } else {
          for (final p in alokasi.pengambilan) {
            daftarAmbil.add((
              pg: p,
              bukanFefo: false,
              alasan: null,
              batchDilewatiId: null,
            ));
          }
          totalHpp += alokasi.totalHpp;
        }

        final bagian = daftarAmbil.map((e) => '${e.pg.batchId}=${e.pg.jumlah}').join('+');
        fragmenVersi.add('$brgId:$bagian');

        final harga = brg.read<int>('harga_jual');
        final sub = harga * qty;
        subtotalItems += sub;
        rencana.add((
          brgId: brgId,
          namaBrg: namaBrg,
          qty: qty,
          harga: harga,
          sub: sub,
          ambil: daftarAmbil,
        ));
      }

      Map<String, String>? resep;
      ({Map<String, int> ditebus, bool selesai})? penebusan;
      if (butuhResep || resepVerifId != null) {
        if (resepVerifId == null) {
          throw const GalatValidasiLokal(
            'Obat keras hanya bisa dijual dari resep yang sudah diverifikasi Apoteker.',
            kode: 'RESEP_BELUM_DIVERIFIKASI',
          );
        }
        final rRows = await db.customSelect(
          '''SELECT id, nomor_resep, nama_dokter, nama_pasien, daftar_obat_json, jumlah_ditebus_json, status
             FROM resep_terverifikasi
             WHERE id = ? AND apotek_id = ?''',
          variables: [Variable.withInt(resepVerifId), Variable.withInt(apotekId)],
        ).get();
        if (rRows.isEmpty) {
          throw const GalatValidasiLokal(
            'Obat keras hanya bisa dijual dari resep yang sudah diverifikasi Apoteker.',
            kode: 'RESEP_BELUM_DIVERIFIKASI',
          );
        }
        final rRow = rRows.first;
        if (rRow.read<String>('status') != 'siap_ditebus') {
          throw const GalatValidasiLokal(
            'Obat keras hanya bisa dijual dari resep yang sudah diverifikasi Apoteker.',
            kode: 'RESEP_BELUM_DIVERIFIKASI',
          );
        }
        penebusan = tebusResep(
          daftar: (jsonDecode(rRow.read<String>('daftar_obat_json')) as List)
              .whereType<Map>()
              .toList(),
          ditebus: _bacaJumlahDitebus(rRow.read<String>('jumlah_ditebus_json')),
          dijual: [
            for (final r in rencana)
              BarangDijualResep(
                barangId: r.brgId,
                namaBarang: r.namaBrg,
                jumlah: r.qty,
                wajibResep: barangWajibResep.contains(r.brgId),
              ),
          ],
        );
        if (penebusan == null) {
          throw const GalatValidasiLokal(
            'Obat keras hanya bisa dijual dari resep yang sudah diverifikasi Apoteker.',
            kode: 'RESEP_BELUM_DIVERIFIKASI',
          );
        }
        resep = {
          'nomor_resep': rRow.read<String>('nomor_resep'),
          'nama_pasien': rRow.read<String>('nama_pasien'),
          'nama_dokter': rRow.readNullable<String>('nama_dokter') ?? '-',
        };
      }

      final versiSekarang = 'fefo-${fragmenVersi.join('|')}';
      if (versiDiminta != null &&
          versiDiminta.isNotEmpty &&
          !adaOverride &&
          versiDiminta != versiSekarang) {
        final pratinjauBaru = await _hitungPratinjauFefoMap(apotekId, baris);
        throw _GalatAlokasiBerubah(pratinjauBaru);
      }

      final tarifPpnAktif = await _ambilTarifAktif(apotekId, 'ppn', hariIni);
      final rincianPpn = hitungPpn(
        nominal: subtotalItems,
        statusPkp: pajak.statusPkp,
        hargaTermasukPpn: pajak.hargaTermasukPpn,
        tarifPpnPersen: tarifPpnAktif.tarifPersen,
        dppPembilang: tarifPpnAktif.dppPembilang ?? 1,
        dppPenyebut: tarifPpnAktif.dppPenyebut ?? 1,
      );
      final total = rincianPpn.totalDibayar;
      final kembalian = caraBayar == 'tunai' ? ((uangDiterima ?? total) - total) : null;
      if (caraBayar == 'tunai' && (kembalian ?? -1) < 0) {
        throw StateError('Uang diterima kurang dari total belanja.');
      }

      final nomor = await db.buatNomorUrut('PJ', waktu: _sekarang());
      final penId = await db.customInsert(
        '''INSERT INTO penjualan
           (uuid, apotek_id, nomor, kunci_idempoten, waktu, kasir_id, cara_bayar, total, total_hpp, dpp_nilai_lain, ppn_nominal, status_pkp_saat_transaksi, tarif_ppn_persen, dpp_pembilang, dpp_penyebut, dasar_hukum_ppn, uang_diterima, kembalian, referensi_pembayaran, bank_edc, resep_nomor, resep_pasien, resep_dokter)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)''',
        variables: [
          Variable.withString(_uuid.v4()),
          Variable.withInt(apotekId),
          Variable.withString(nomor),
          Variable.withString(kunci),
          Variable.withString(nowIso),
          Variable.withInt(kasirId),
          Variable.withString(caraBayar),
          Variable.withInt(total),
          Variable.withInt(totalHpp),
          Variable.withInt(rincianPpn.dppNilaiLain),
          Variable.withInt(rincianPpn.ppn),
          Variable.withInt(pajak.statusPkp ? 1 : 0),
          Variable.withReal(rincianPpn.tarifPpnPersen),
          Variable.withInt(rincianPpn.dppPembilang),
          Variable.withInt(rincianPpn.dppPenyebut),
          Variable.withString(tarifPpnAktif.dasarHukum),
          uangDiterima == null ? const Variable<int>(null) : Variable.withInt(uangDiterima),
          kembalian == null ? const Variable<int>(null) : Variable.withInt(kembalian),
          body['referensi_pembayaran'] == null
              ? const Variable<String>(null)
              : Variable.withString('${body['referensi_pembayaran']}'),
          body['bank_edc'] == null
              ? const Variable<String>(null)
              : Variable.withString('${body['bank_edc']}'),
          resep == null
              ? const Variable<String>(null)
              : Variable.withString('${resep['nomor_resep']}'),
          resep == null
              ? const Variable<String>(null)
              : Variable.withString('${resep['nama_pasien']}'),
          resep == null
              ? const Variable<String>(null)
              : Variable.withString('${resep['nama_dokter']}'),
        ],
      );

      if (resepVerifId != null && penebusan != null) {
        await db.customStatement(
          '''UPDATE resep_terverifikasi
             SET jumlah_ditebus_json = ?, status = ?, ditebus_pada = ?, penjualan_id = ?
             WHERE id = ? AND apotek_id = ?''',
          [
            jsonEncode(penebusan.ditebus),
            penebusan.selesai ? 'ditebus' : 'siap_ditebus',
            penebusan.selesai ? nowIso : null,
            penId,
            resepVerifId,
            apotekId,
          ],
        );
      }

      for (final r in rencana) {
        final bpId = await db.customInsert(
          'INSERT INTO baris_penjualan (apotek_id, penjualan_id, barang_id, jumlah, harga_satuan, subtotal) VALUES (?, ?, ?, ?, ?, ?)',
          variables: [
            Variable.withInt(apotekId),
            Variable.withInt(penId),
            Variable.withInt(r.brgId),
            Variable.withInt(r.qty),
            Variable.withInt(r.harga),
            Variable.withInt(r.sub),
          ],
        );
        for (final entry in r.ambil) {
          final pg = entry.pg;
          await db.customInsert(
            '''INSERT INTO pengambilan_batch
               (apotek_id, baris_penjualan_id, batch_id, jumlah, harga_beli_satuan, bukan_fefo, alasan_bukan_fefo)
               VALUES (?, ?, ?, ?, ?, ?, ?)''',
            variables: [
              Variable.withInt(apotekId),
              Variable.withInt(bpId),
              Variable.withInt(pg.batchId),
              Variable.withInt(pg.jumlah),
              Variable.withInt(pg.hargaBeli),
              Variable.withInt(entry.bukanFefo ? 1 : 0),
              entry.alasan == null
                  ? const Variable<String>(null)
                  : Variable.withString(entry.alasan!),
            ],
          );
          await db.ubahStokBatch(
            apotekId: apotekId,
            batchId: pg.batchId,
            delta: -pg.jumlah,
            jenis: 'penjualan',
            waktuIso: _sekarang().toIso8601String(),
            sumberTipe: 'penjualan',
            sumberId: penId,
            nomorDokumen: nomor,
            keterangan: entry.bukanFefo
                ? 'Penjualan $nomor [Bukan FEFO: ${entry.alasan}]'
                : 'Penjualan $nomor',
            penggunaId: kasirId,
            bukanFefo: entry.bukanFefo,
            alasanBukanFefo: entry.alasan,
          );
          if (entry.bukanFefo) {
            await db.catatAuditLokal(
              apotekId: apotekId,
              penggunaId: kasirId,
              aksi: 'penjualan.override_fefo',
              entitas: 'penjualan',
              entitasId: '$penId',
              detail: {
                'nomor': nomor,
                'barang': r.namaBrg,
                'batch_dipakai': pg.nomorBatch,
                'alasan': entry.alasan,
              },
              waktu: _sekarang(),
            );
            // Notifikasi untuk Apoteker
            await db.customInsert(
              '''INSERT INTO notifikasi (apotek_id, jenis, judul, isi, dibaca, dibuat_pada)
                 VALUES (?, 'override_fefo', 'Penyimpangan FEFO di Kasir', ?, 0, ?)''',
              variables: [
                Variable.withInt(apotekId),
                Variable.withString(
                  'Penjualan $nomor (${r.namaBrg}) memakai batch ${pg.nomorBatch} (bukan FEFO). Alasan: ${entry.alasan}',
                ),
                Variable.withString(nowIso),
              ],
            );
            // Jika alasan "tidak ditemukan di rak", tandai batch FEFO yang dilewati untuk dicek opname
            if (entry.batchDilewatiId != null &&
                (entry.alasan ?? '').toLowerCase().contains('tidak ditemukan')) {
              await db.customStatement(
                'UPDATE batch_barang SET perlu_cek_opname = 1 WHERE id = ? AND apotek_id = ?',
                [entry.batchDilewatiId!, apotekId],
              );
            }
          }
        }
      }

      // Jurnal otomatis penjualan (memisahkan PPN Keluaran jika PKP)
      await _catatJurnalOtomatis(
        apotekId: apotekId,
        userId: kasirId,
        jenis: 'penjualan',
        keterangan: 'Penjualan $nomor',
        baris: buatBarisJurnalPenjualan(
          caraBayar: caraBayar,
          total: total,
          totalHpp: totalHpp,
          ppnKeluaran: rincianPpn.ppn,
        ),
      );
      await db.catatAuditLokal(
          apotekId: apotekId, penggunaId: kasirId, aksi: 'penjualan.simpan', entitas: 'penjualan', entitasId: '$penId');

      return {
        'id': penId,
        'nomor': nomor,
        'waktu': nowIso,
        'cara_bayar': caraBayar,
        'total': total,
        'subtotal_harga_jual': rincianPpn.subtotalHargaJual,
        'dpp_nilai_lain': rincianPpn.dppNilaiLain,
        'ppn_nominal': rincianPpn.ppn,
        'status_pkp': pajak.statusPkp,
        'total_hpp': totalHpp,
        'uang_diterima': uangDiterima,
        'kembalian': kembalian,
      };
    });

    return _json({'data': hasil}, 201);
  }

  Future<void> _catatJurnalOtomatis({
    required int apotekId,
    required int userId,
    required String jenis,
    required String keterangan,
    required List<BarisJurnalMurni> baris,
  }) async {
    final tgl = _hariIni();
    final periode = tgl.substring(0, 7);
    final noJu = await db.buatNomorUrut('JU', waktu: _sekarang());
    final jId = await db.customInsert(
      'INSERT INTO jurnal (uuid, apotek_id, nomor, tanggal, periode, jenis, keterangan, dibuat_oleh) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
      variables: [
        Variable.withString(_uuid.v4()),
        Variable.withInt(apotekId),
        Variable.withString(noJu),
        Variable.withString(tgl),
        Variable.withString(periode),
        Variable.withString(jenis),
        Variable.withString(keterangan),
        Variable.withInt(userId),
      ],
    );
    for (final b in baris) {
      await db.customInsert(
        'INSERT INTO baris_jurnal (apotek_id, jurnal_id, akun_kode, debit, kredit) VALUES (?, ?, ?, ?, ?)',
        variables: [
          Variable.withInt(apotekId),
          Variable.withInt(jId),
          Variable.withString(b.akunKode),
          Variable.withInt(b.debit),
          Variable.withInt(b.kredit),
        ],
      );
    }
  }

  Future<ResponseBody> _handleSimpanPenerimaan(
    int apotekId,
    int userId,
    String kunci,
    Map<String, dynamic> body,
  ) async {
    final pemasokId = (body['pemasok_id'] as num).toInt();
    final suratPesananId = (body['surat_pesanan_id'] as num?)?.toInt();
    final nomorFaktur = '${body['nomor_faktur']}'.trim().toUpperCase();
    final tglFaktur = '${body['tanggal_faktur']}';
    final caraBayarRaw = (body['cara_bayar']?.toString() ?? 'tempo').trim().toLowerCase();
    final caraBayar = (caraBayarRaw == 'tunai' || caraBayarRaw == 'transfer') ? caraBayarRaw : 'tempo';
    final jatuhTempoDefault = _sekarang().add(const Duration(days: 30)).toIso8601String().substring(0, 10);
    final jatuhTempo = caraBayar == 'tempo'
        ? ((body['jatuh_tempo']?.toString().trim().isNotEmpty ?? false)
            ? body['jatuh_tempo'].toString().trim().substring(0, 10)
            : jatuhTempoDefault)
        : null;
    final refBayar = body['referensi_pembayaran']?.toString().trim();
    final baris = ((body['baris'] as List?) ?? const []).cast<Map<String, dynamic>>();
    final nowIso = _sekarang().toIso8601String();

    final pajak = await _ambilPengaturanPajak(apotekId);
    final tarifPpnAktif = await _ambilTarifAktif(apotekId, 'ppn', _hariIni());
    final pmkRows = await db.customSelect(
      'SELECT status_pkp FROM pemasok WHERE id = ? AND apotek_id = ?',
      variables: [Variable.withInt(pemasokId), Variable.withInt(apotekId)],
    ).get();
    final pemasokPkp = pmkRows.isEmpty ? true : (pmkRows.first.readNullable<int>('status_pkp') ?? 1) == 1;
    final dppPemb = tarifPpnAktif.dppPembilang ?? 1;
    final dppPeny = tarifPpnAktif.dppPenyebut ?? 1;
    final tarifEfektif = (tarifPpnAktif.tarifPersen / 100.0) * (dppPemb / dppPeny);

    final hasil = await db.transaction(() async {
      int subtotalSebelumPpn = 0;
      for (final b in baris) {
        subtotalSebelumPpn += (b['jumlah'] as num).toInt() * (b['harga_beli'] as num).toInt();
      }
      final rincianBeli = hitungPpnPembelian(
        subtotalSebelumPpn: subtotalSebelumPpn,
        apotekPkp: pajak.statusPkp,
        pemasokPkp: pemasokPkp,
        tarifPpnPersen: tarifPpnAktif.tarifPersen,
        dppPembilang: dppPemb,
        dppPenyebut: dppPeny,
      );
      final ppnMasukan = rincianBeli.ppnMasukanDikreditkan;
      final total = rincianBeli.totalFaktur;
      final nomor = await db.buatNomorUrut('PO', waktu: _sekarang());
      final pId = await db.customInsert(
        '''INSERT INTO penerimaan (uuid, apotek_id, nomor, kunci_idempoten, pemasok_id, surat_pesanan_id, nomor_faktur, tanggal_faktur, cara_bayar, jatuh_tempo, referensi_pembayaran, waktu, total, ppn_masukan, tarif_ppn_persen, dpp_pembilang, dpp_penyebut, dasar_hukum_ppn, lampiran_id, dibuat_oleh)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)''',
        variables: [
          Variable.withString(_uuid.v4()),
          Variable.withInt(apotekId),
          Variable.withString(nomor),
          Variable.withString(kunci),
          Variable.withInt(pemasokId),
          suratPesananId == null ? const Variable<int>(null) : Variable.withInt(suratPesananId),
          Variable.withString(nomorFaktur),
          Variable.withString(tglFaktur),
          Variable.withString(caraBayar),
          jatuhTempo == null ? const Variable<String>(null) : Variable.withString(jatuhTempo),
          (refBayar == null || refBayar.isEmpty) ? const Variable<String>(null) : Variable.withString(refBayar),
          Variable.withString(nowIso),
          Variable.withInt(total),
          Variable.withInt(ppnMasukan),
          Variable.withReal(tarifPpnAktif.tarifPersen),
          Variable.withInt(dppPemb),
          Variable.withInt(dppPeny),
          Variable.withString(tarifPpnAktif.dasarHukum),
          body['lampiran_id'] == null ? const Variable<String>(null) : Variable.withString('${body['lampiran_id']}'),
          Variable.withInt(userId),
        ],
      );
      int nilaiBatch = 0;
      final saranPenataan = <Map<String, dynamic>>[];
      for (final b in baris) {
        final brgId = (b['barang_id'] as num).toInt();
        final jml = (b['jumlah'] as num).toInt();
        final beliSebelumPpn = (b['harga_beli'] as num).toInt();
        final noBatch = '${b['nomor_batch']}'.trim().toUpperCase();
        final edBaru = '${b['tanggal_kedaluwarsa']}'.substring(0, 10);
        // Jika apotek Non-PKP membeli dari pemasok PKP, PPN dikapitalisasi ke harga perolehan batch (dasar HPP FEFO)
        final beliBatch = rincianBeli.dikapitalisasiKePersediaan
            ? (beliSebelumPpn * (1.0 + tarifEfektif)).round()
            : beliSebelumPpn;
        nilaiBatch += jml * beliBatch;

        // Ambil batch aktif lama SEBELUM insert untuk menyusun saran penataan rak FEFO
        final brgInfo = (await db.customSelect(
          'SELECT nama, lokasi_rak FROM barang WHERE id = ? AND apotek_id = ?',
          variables: [Variable.withInt(brgId), Variable.withInt(apotekId)],
        ).get())
            .firstOrNull;
        final namaBrg = brgInfo?.read<String>('nama') ?? 'Barang #$brgId';
        final rak = brgInfo?.readNullable<String>('lokasi_rak');
        final existingRows = await db.customSelect(
          '''SELECT nomor_batch, tanggal_kedaluwarsa FROM batch_barang
             WHERE barang_id = ? AND apotek_id = ? AND stok > 0 AND tanggal_kedaluwarsa > ?
             ORDER BY tanggal_kedaluwarsa ASC, id ASC LIMIT 1''',
          variables: [
            Variable.withInt(brgId),
            Variable.withInt(apotekId),
            Variable.withString(_hariIni()),
          ],
        ).get();

        final batchId = await db.buatBatchDenganMutasi(
          apotekId: apotekId,
          barangId: brgId,
          nomorBatch: noBatch,
          tanggalKedaluwarsa: edBaru,
          hargaBeli: beliBatch,
          stokAwal: jml,
          jenis: 'penerimaan',
          waktuIso: nowIso,
          sumberTipe: 'penerimaan',
          sumberId: pId,
          nomorDokumen: nomor,
          keterangan: 'Penerimaan $nomor (Faktur $nomorFaktur)',
          penggunaId: userId,
        );
        await db.customInsert(
          '''INSERT INTO baris_penerimaan (apotek_id, penerimaan_id, barang_id, batch_id, nomor_batch, tanggal_kedaluwarsa, jumlah, harga_beli, subtotal)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)''',
          variables: [
            Variable.withInt(apotekId),
            Variable.withInt(pId),
            Variable.withInt(brgId),
            Variable.withInt(batchId),
            Variable.withString(noBatch),
            Variable.withString(edBaru),
            Variable.withInt(jml),
            Variable.withInt(beliSebelumPpn),
            Variable.withInt(jml * beliSebelumPpn),
          ],
        );

        final teksRak = (rak != null && rak.isNotEmpty) ? ' di Rak $rak' : '';
        if (existingRows.isEmpty) {
          saranPenataan.add({
            'barang_id': brgId,
            'nama_barang': namaBrg,
            'nomor_batch': noBatch,
            'tanggal_kedaluwarsa': edBaru,
            'lokasi_rak': rak,
            'posisi': 'depan',
            'saran': 'Batch baru $noBatch (ED $edBaru) → letakkan di depan$teksRak (belum ada stok lain).',
          });
        } else {
          final lamaBatch = existingRows.first.read<String>('nomor_batch');
          final lamaEd = existingRows.first.read<String>('tanggal_kedaluwarsa');
          if (edBaru.compareTo(lamaEd) < 0) {
            saranPenataan.add({
              'barang_id': brgId,
              'nama_barang': namaBrg,
              'nomor_batch': noBatch,
              'tanggal_kedaluwarsa': edBaru,
              'lokasi_rak': rak,
              'posisi': 'depan',
              'saran': 'Batch baru $noBatch (ED $edBaru) → letakkan DI DEPAN Batch $lamaBatch (ED $lamaEd)$teksRak. Batch ini harus keluar lebih dulu.',
            });
          } else {
            saranPenataan.add({
              'barang_id': brgId,
              'nama_barang': namaBrg,
              'nomor_batch': noBatch,
              'tanggal_kedaluwarsa': edBaru,
              'lokasi_rak': rak,
              'posisi': 'belakang',
              'saran': 'Batch baru $noBatch (ED $edBaru) → letakkan di belakang Batch $lamaBatch (ED $lamaEd)$teksRak.',
            });
          }
        }
      }
      if (caraBayar == 'tempo') {
        await db.customInsert(
          'INSERT INTO utang_pemasok (apotek_id, pemasok_id, penerimaan_id, nomor_faktur, tanggal_faktur, jatuh_tempo, total) VALUES (?, ?, ?, ?, ?, ?, ?)',
          variables: [
            Variable.withInt(apotekId),
            Variable.withInt(pemasokId),
            Variable.withInt(pId),
            Variable.withString(nomorFaktur),
            Variable.withString(tglFaktur),
            Variable.withString(jatuhTempo ?? jatuhTempoDefault),
            Variable.withInt(total),
          ],
        );
      }
      if (suratPesananId != null) {
        final spRows = await db.customSelect(
          'SELECT daftar_item_json FROM surat_pesanan WHERE id = ? AND apotek_id = ?',
          variables: [Variable.withInt(suratPesananId), Variable.withInt(apotekId)],
        ).get();
        if (spRows.isNotEmpty) {
          final diterimaPerBrg = <int, int>{};
          for (final b in baris) {
            final bid = (b['barang_id'] as num).toInt();
            diterimaPerBrg[bid] = (diterimaPerBrg[bid] ?? 0) + (b['jumlah'] as num).toInt();
          }
          final itemList = (jsonDecode(spRows.first.read<String>('daftar_item_json')) as List)
              .whereType<Map>()
              .map((m) => Map<String, dynamic>.from(m))
              .toList();
          bool semuaSelesai = itemList.isNotEmpty;
          for (final it in itemList) {
            final bid = (it['barang_id'] as num?)?.toInt();
            final jmlPesan = (it['jumlah'] as num?)?.toInt() ?? 0;
            final jmlTerima = ((it['jumlah_diterima'] as num?)?.toInt() ?? 0) +
                (bid != null ? (diterimaPerBrg[bid] ?? 0) : 0);
            it['jumlah_diterima'] = jmlTerima;
            if (jmlTerima < jmlPesan) semuaSelesai = false;
          }
          final statusSp = semuaSelesai ? 'selesai' : 'diterima_sebagian';
          await db.customStatement(
            'UPDATE surat_pesanan SET daftar_item_json = ?, status = ? WHERE id = ? AND apotek_id = ?',
            [jsonEncode(itemList), statusSp, suratPesananId, apotekId],
          );
        }
      }
      await _catatJurnalOtomatis(
        apotekId: apotekId,
        userId: userId,
        jenis: 'penerimaan',
        keterangan: 'Penerimaan $nomor ($nomorFaktur · ${caraBayar.toUpperCase()})',
        baris: buatBarisJurnalPenerimaan(
          total: total,
          ppnMasukan: ppnMasukan,
          caraBayar: caraBayar,
          nilaiBatch: nilaiBatch,
        ),
      );
      await db.catatAuditLokal(
        apotekId: apotekId,
        penggunaId: userId,
        aksi: 'penerimaan.simpan',
        entitas: 'penerimaan',
        entitasId: '$pId',
        detail: {
          'nomor': nomor,
          'nomor_faktur': nomorFaktur,
          'cara_bayar': caraBayar,
          if (suratPesananId != null) 'surat_pesanan_id': suratPesananId,
        },
      );
      return {
        'id': pId,
        'nomor': nomor,
        'cara_bayar': caraBayar,
        'jatuh_tempo': jatuhTempo,
        'referensi_pembayaran': refBayar,
        'surat_pesanan_id': suratPesananId,
        'subtotal_sebelum_ppn': subtotalSebelumPpn,
        'saran_penataan': saranPenataan,
        'ppn_faktur': rincianBeli.ppnFaktur,
        'ppn_masukan': ppnMasukan,
        'ppn_dikapitalisasi': rincianBeli.ppnDikapitalisasi,
        'total': total,
        'pemasok_status_pkp': pemasokPkp,
        'apotek_status_pkp': pajak.statusPkp,
      };
    });
    return _json({'data': hasil}, 201);
  }

  Future<ResponseBody> _handleDaftarPenerimaan(int apotekId) async {
    final rows = await db.customSelect(
      '''SELECT p.*, pm.nama AS pemasok_nama
         FROM penerimaan p JOIN pemasok pm ON pm.id = p.pemasok_id
         WHERE p.apotek_id = ? ORDER BY p.waktu DESC LIMIT 30''',
      variables: [Variable.withInt(apotekId)],
    ).get();
    return _json({
      'data': rows
          .map((r) => {
                'id': r.read<int>('id'),
                'nomor': r.read<String>('nomor'),
                'nomor_faktur': r.read<String>('nomor_faktur'),
                'tanggal_faktur': r.read<String>('tanggal_faktur'),
                'total': r.read<int>('total'),
                'pemasok': {'id': r.read<int>('pemasok_id'), 'nama': r.read<String>('pemasok_nama')},
              })
          .toList()
    });
  }

  Future<ResponseBody> _handleDetailPenerimaan(int apotekId, int id) async {
    final pRows = await db.customSelect(
      '''SELECT p.*, pm.nama AS pemasok_nama, pm.status_pkp AS pemasok_status_pkp
         FROM penerimaan p
         JOIN pemasok pm ON pm.id = p.pemasok_id WHERE p.id = ? AND p.apotek_id = ?''',
      variables: [Variable.withInt(id), Variable.withInt(apotekId)],
    ).get();
    if (pRows.isEmpty) return _galat(404, 'TIDAK_DITEMUKAN', 'Penerimaan tidak ditemukan.');
    final p = pRows.first;
    final bRows = await db.customSelect(
      '''SELECT bp.*, b.nama AS barang_nama, b.satuan FROM baris_penerimaan bp
         JOIN barang b ON b.id = bp.barang_id WHERE bp.penerimaan_id = ?''',
      variables: [Variable.withInt(id)],
    ).get();
    final subtotalSebelumPpn =
        bRows.fold<int>(0, (acc, r) => acc + r.read<int>('subtotal'));
    final total = p.read<int>('total');
    final ppnMasukan = p.readNullable<int>('ppn_masukan') ?? 0;
    final ppnFaktur = (total - subtotalSebelumPpn).clamp(0, total);
    final ppnDikapitalisasi = (ppnFaktur - ppnMasukan).clamp(0, ppnFaktur);
    return _json({
      'data': {
        'id': p.read<int>('id'),
        'nomor': p.read<String>('nomor'),
        'nomor_faktur': p.read<String>('nomor_faktur'),
        'tanggal_faktur': p.read<String>('tanggal_faktur'),
        'subtotal_sebelum_ppn': subtotalSebelumPpn,
        'ppn_faktur': ppnFaktur,
        'ppn_masukan': ppnMasukan,
        'ppn_dikapitalisasi': ppnDikapitalisasi,
        'total': total,
        'lampiran_id': p.readNullable<String>('lampiran_id'),
        'pemasok': {
          'id': p.read<int>('pemasok_id'),
          'nama': p.read<String>('pemasok_nama'),
          'status_pkp': (p.readNullable<int>('pemasok_status_pkp') ?? 1) == 1,
        },
        'baris': bRows
            .map((r) => {
                  'nomor_batch': r.read<String>('nomor_batch'),
                  'tanggal_kedaluwarsa': r.read<String>('tanggal_kedaluwarsa'),
                  'jumlah': r.read<int>('jumlah'),
                  'harga_beli': r.read<int>('harga_beli'),
                  'subtotal': r.read<int>('subtotal'),
                  'barang': {'nama': r.read<String>('barang_nama'), 'satuan': r.read<String>('satuan')},
                })
            .toList(),
      }
    });
  }

  Future<ResponseBody> _handleDaftarBatchOpname(int apotekId, bool denganStok) async {
    final rows = await db.customSelect(
      '''SELECT bb.id AS batch_id, bb.nomor_batch, bb.tanggal_kedaluwarsa, bb.stok, bb.perlu_cek_opname,
                b.id AS barang_id, b.kode, b.nama, b.satuan, b.lokasi_rak
         FROM batch_barang bb JOIN barang b ON b.id = bb.barang_id
         WHERE bb.apotek_id = ? AND bb.stok > 0
         ORDER BY b.nama ASC, bb.tanggal_kedaluwarsa ASC, bb.id ASC''',
      variables: [Variable.withInt(apotekId)],
    ).get();
    return _json({
      'data': rows
          .map((r) => {
                'batch_id': r.read<int>('batch_id'),
                'nomor_batch': r.read<String>('nomor_batch'),
                'tanggal_kedaluwarsa': r.read<String>('tanggal_kedaluwarsa'),
                'perlu_cek_opname': bacaBool(r.data['perlu_cek_opname']),
                if (denganStok) 'stok_sistem': r.read<int>('stok'),
                'barang': {
                  'id': r.read<int>('barang_id'),
                  'kode': r.read<String>('kode'),
                  'nama': r.read<String>('nama'),
                  'satuan': r.read<String>('satuan'),
                  'lokasi_rak': r.readNullable<String>('lokasi_rak'),
                },
              })
          .toList()
    });
  }

  Future<ResponseBody> _handleTinjauOpname(int apotekId, Map<String, dynamic> body) async {
    final baris = ((body['baris'] as List?) ?? const []).cast<Map<String, dynamic>>();
    final hasil = <Map<String, dynamic>>[];
    for (final item in baris) {
      final bid = (item['batch_id'] as num).toInt();
      final fisik = (item['stok_fisik'] as num).toInt();
      final rows = await db.customSelect(
        '''SELECT bb.stok, bb.harga_beli, bb.nomor_batch, b.id AS barang_id, b.nama, b.satuan
           FROM batch_barang bb JOIN barang b ON b.id = bb.barang_id WHERE bb.id = ? AND bb.apotek_id = ?''',
        variables: [Variable.withInt(bid), Variable.withInt(apotekId)],
      ).get();
      if (rows.isEmpty) continue;
      final r = rows.first;
      final sis = r.read<int>('stok');
      final sel = fisik - sis;
      hasil.add({
        'batch_id': bid,
        'nomor_batch': r.read<String>('nomor_batch'),
        'stok_sistem': sis,
        'stok_fisik': fisik,
        'selisih': sel,
        'nilai_selisih': sel * r.read<int>('harga_beli'),
        'barang': {'id': r.read<int>('barang_id'), 'nama': r.read<String>('nama'), 'satuan': r.read<String>('satuan')},
      });
    }
    return _json({'data': {'baris': hasil}});
  }

  Future<ResponseBody> _handleSimpanOpname(
      int apotekId, int userId, String kunci, Map<String, dynamic> body) async {
    final baris = ((body['baris'] as List?) ?? const []).cast<Map<String, dynamic>>();
    final nowIso = _sekarang().toIso8601String();
    final hasil = await db.transaction(() async {
      final nomor = await db.buatNomorUrut('OP', waktu: _sekarang());
      final opId = await db.customInsert(
        'INSERT INTO opname (uuid, apotek_id, nomor, kunci_idempoten, waktu, dibuat_oleh) VALUES (?, ?, ?, ?, ?, ?)',
        variables: [
          Variable.withString(_uuid.v4()),
          Variable.withInt(apotekId),
          Variable.withString(nomor),
          Variable.withString(kunci),
          Variable.withString(nowIso),
          Variable.withInt(userId),
        ],
      );
      final kurang = <({int batchId, int jumlah, int hargaBeli, String? ket})>[];
      int nilaiLebih = 0;

      for (final item in baris) {
        final bid = (item['batch_id'] as num).toInt();
        final fisik = (item['stok_fisik'] as num).toInt();
        final ket = item['keterangan']?.toString();
        final r = (await db.customSelect('SELECT stok, harga_beli FROM batch_barang WHERE id = ?',
                variables: [Variable.withInt(bid)]).get())
            .first;
        final sis = r.read<int>('stok');
        final beli = r.read<int>('harga_beli');
        final sel = fisik - sis;
        await db.customInsert(
          '''INSERT INTO baris_opname (apotek_id, opname_id, batch_id, stok_sistem, stok_fisik, selisih, nilai_selisih, keterangan)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?)''',
          variables: [
            Variable.withInt(apotekId),
            Variable.withInt(opId),
            Variable.withInt(bid),
            Variable.withInt(sis),
            Variable.withInt(fisik),
            Variable.withInt(sel),
            Variable.withInt(sel * beli),
            ket == null ? const Variable<String>(null) : Variable.withString(ket),
          ],
        );
        if (sel > 0) {
          await db.ubahStokBatch(
            apotekId: apotekId,
            batchId: bid,
            delta: sel,
            jenis: 'opname_lebih',
            waktuIso: _sekarang().toIso8601String(),
            sumberTipe: 'opname',
            sumberId: opId,
            nomorDokumen: nomor,
            keterangan: (ket != null && ket.trim().isNotEmpty)
                ? 'Selisih lebih opname $nomor: ${ket.trim()}'
                : 'Selisih lebih opname $nomor',
            penggunaId: userId,
          );
          nilaiLebih += sel * beli;
        } else if (sel < 0) {
          kurang.add((batchId: bid, jumlah: sel.abs(), hargaBeli: beli, ket: ket));
        }
      }

      if (nilaiLebih > 0) {
        await _catatJurnalOtomatis(
          apotekId: apotekId,
          userId: userId,
          jenis: 'penyesuaian',
          keterangan: 'Selisih lebih opname $nomor',
          baris: buatBarisJurnalSelisihLebih(totalNilai: nilaiLebih),
        );
      }

      Map<String, dynamic>? pengajuan;
      if (kurang.isNotEmpty) {
        final noPgj = await db.buatNomorUrut('PGJ');
        final pgjId = await db.customInsert(
          '''INSERT INTO pengajuan_pengurangan (uuid, apotek_id, nomor, alasan, status, dibuat_oleh, dibuat_pada)
             VALUES (?, ?, ?, 'selisih_opname', 'menunggu', ?, ?)''',
          variables: [
            Variable.withString(_uuid.v4()),
            Variable.withInt(apotekId),
            Variable.withString(noPgj),
            Variable.withInt(userId),
            Variable.withString(nowIso),
          ],
        );
        for (final k in kurang) {
          await db.customInsert(
            'INSERT INTO baris_pengajuan (apotek_id, pengajuan_id, batch_id, jumlah_diajukan, harga_beli_satuan, keterangan) VALUES (?, ?, ?, ?, ?, ?)',
            variables: [
              Variable.withInt(apotekId),
              Variable.withInt(pgjId),
              Variable.withInt(k.batchId),
              Variable.withInt(k.jumlah),
              Variable.withInt(k.hargaBeli),
              k.ket == null ? const Variable<String>(null) : Variable.withString(k.ket!),
            ],
          );
        }
        pengajuan = {'id': pgjId, 'nomor': noPgj, 'status': 'menunggu'};
      }
      return {'id': opId, 'nomor': nomor, 'pengajuan_pengurangan': pengajuan};
    });
    return _json({'data': hasil}, 201);
  }

  Future<ResponseBody> _handleDaftarPengajuan(int apotekId) async {
    final rows = await db.customSelect(
      '''SELECT p.*, u.nama_lengkap AS dibuat_oleh_nama,
                (SELECT COUNT(*) FROM baris_pengajuan bp WHERE bp.pengajuan_id = p.id) AS jumlah_baris,
                COALESCE((SELECT SUM(bp.jumlah_diajukan * bp.harga_beli_satuan) FROM baris_pengajuan bp WHERE bp.pengajuan_id = p.id), 0) AS nilai_total
         FROM pengajuan_pengurangan p
         LEFT JOIN pengguna u ON u.id = p.dibuat_oleh
         WHERE p.apotek_id = ?
         ORDER BY p.dibuat_pada DESC''',
      variables: [Variable.withInt(apotekId)],
    ).get();
    return _json({'data': rows.map((r) => normalisasiBaris('pengajuan_pengurangan', r.data)).toList()});
  }

  Future<ResponseBody> _handleBuatPengajuan(int apotekId, int userId, Map<String, dynamic> body) async {
    final baris = ((body['baris'] as List?) ?? const []).cast<Map<String, dynamic>>();
    final noPgj = await db.buatNomorUrut('PGJ', waktu: _sekarang());
    final pgjId = await db.transaction(() async {
      final id = await db.customInsert(
        '''INSERT INTO pengajuan_pengurangan (uuid, apotek_id, nomor, alasan, pemasok_id, lampiran_id, status, dibuat_oleh, dibuat_pada)
           VALUES (?, ?, ?, ?, ?, ?, 'menunggu', ?, ?)''',
        variables: [
          Variable.withString(_uuid.v4()),
          Variable.withInt(apotekId),
          Variable.withString(noPgj),
          Variable.withString('${body['alasan'] ?? 'lainnya'}'),
          body['pemasok_id'] == null ? const Variable<int>(null) : Variable.withInt((body['pemasok_id'] as num).toInt()),
          body['lampiran_id'] == null ? const Variable<String>(null) : Variable.withString('${body['lampiran_id']}'),
          Variable.withInt(userId),
          Variable.withString(_sekarang().toIso8601String()),
        ],
      );
      for (final b in baris) {
        final bid = (b['batch_id'] as num).toInt();
        final bt = (await db.customSelect('SELECT harga_beli FROM batch_barang WHERE id = ?',
                variables: [Variable.withInt(bid)]).get())
            .first;
        await db.customInsert(
          'INSERT INTO baris_pengajuan (apotek_id, pengajuan_id, batch_id, jumlah_diajukan, harga_beli_satuan, keterangan) VALUES (?, ?, ?, ?, ?, ?)',
          variables: [
            Variable.withInt(apotekId),
            Variable.withInt(id),
            Variable.withInt(bid),
            Variable.withInt((b['jumlah'] as num).toInt()),
            Variable.withInt(bt.read<int>('harga_beli')),
            b['keterangan'] == null ? const Variable<String>(null) : Variable.withString('${b['keterangan']}'),
          ],
        );
      }
      return id;
    });
    return _json({'data': {'id': pgjId, 'nomor': noPgj, 'status': 'menunggu'}}, 201);
  }

  Future<ResponseBody> _handleDetailPengajuan(int apotekId, int id) async {
    final pRows = await db.customSelect(
      'SELECT * FROM pengajuan_pengurangan WHERE id = ? AND apotek_id = ?',
      variables: [Variable.withInt(id), Variable.withInt(apotekId)],
    ).get();
    if (pRows.isEmpty) return _galat(404, 'TIDAK_DITEMUKAN', 'Pengajuan tidak ditemukan.');
    final bRows = await db.customSelect(
      '''SELECT bp.*, bb.nomor_batch, bb.stok AS stok_saat_ini, b.nama AS barang_nama
         FROM baris_pengajuan bp
         JOIN batch_barang bb ON bb.id = bp.batch_id
         JOIN barang b ON b.id = bb.barang_id
         WHERE bp.pengajuan_id = ?''',
      variables: [Variable.withInt(id)],
    ).get();
    return _json({
      'data': normalisasiBaris('pengajuan_pengurangan', {
        ...pRows.first.data,
        'baris': bRows
            .map((r) => {
                  'batch_id': r.read<int>('batch_id'),
                  'nomor_batch': r.read<String>('nomor_batch'),
                  'jumlah_diajukan': r.read<int>('jumlah_diajukan'),
                  'stok_saat_ini': r.read<int>('stok_saat_ini'),
                  'harga_beli_satuan': r.read<int>('harga_beli_satuan'),
                  'keterangan': r.readNullable<String>('keterangan'),
                  'barang': {'nama': r.read<String>('barang_nama')},
                })
            .toList(),
      }),
    });
  }

  Future<ResponseBody> _handlePutuskanPengajuan(
      int apotekId, int apaId, int id, Map<String, dynamic> body) async {
    final keputusan = '${body['keputusan']}';
    final alasan = body['alasan']?.toString();
    final statusBaru = keputusan == 'setuju'
        ? 'disetujui'
        : keputusan == 'kembalikan'
            ? 'dikembalikan'
            : 'ditolak';

    await db.transaction(() async {
      await db.customStatement(
        'UPDATE pengajuan_pengurangan SET status = ?, catatan_keputusan = ?, diputuskan_oleh = ?, diputuskan_pada = ? WHERE id = ? AND apotek_id = ?',
        [statusBaru, alasan, apaId, _sekarang().toIso8601String(), id, apotekId],
      );
      if (keputusan == 'setuju') {
        final pgjRow = (await db.customSelect(
          'SELECT nomor, alasan FROM pengajuan_pengurangan WHERE id = ? AND apotek_id = ?',
          variables: [Variable.withInt(id), Variable.withInt(apotekId)],
        ).get())
            .firstOrNull;
        final nomorPgj = pgjRow?.read<String>('nomor') ?? 'PGJ-$id';
        final alasanPgj = pgjRow?.read<String>('alasan') ?? 'pengurangan';
        final jenisMutasi = alasanPgj == 'selisih_opname'
            ? 'opname_kurang'
            : alasanPgj == 'retur_pbf'
                ? 'retur_pbf'
                : 'pengurangan';

        final bRows = await db.customSelect(
          'SELECT batch_id, jumlah_diajukan, harga_beli_satuan FROM baris_pengajuan WHERE pengajuan_id = ?',
          variables: [Variable.withInt(id)],
        ).get();
        int totalNilai = 0;
        for (final r in bRows) {
          final jml = r.read<int>('jumlah_diajukan');
          final bid = r.read<int>('batch_id');
          if (jml > 0) {
            await db.ubahStokBatch(
              apotekId: apotekId,
              batchId: bid,
              delta: -jml,
              jenis: jenisMutasi,
              waktuIso: _sekarang().toIso8601String(),
              sumberTipe: 'pengajuan',
              sumberId: id,
              nomorDokumen: nomorPgj,
              keterangan: 'Pengesahan $nomorPgj ($alasanPgj)',
              penggunaId: apaId,
            );
          }
          totalNilai += jml * r.read<int>('harga_beli_satuan');
        }
        if (totalNilai > 0) {
          await _catatJurnalOtomatis(
            apotekId: apotekId,
            userId: apaId,
            jenis: 'pengurangan',
            keterangan: 'Pengesahan pengurangan #$id',
            baris: buatBarisJurnalPengurangan(totalNilai: totalNilai),
          );
        }
      }
      await db.catatAuditLokal(
          apotekId: apotekId, penggunaId: apaId, aksi: 'pengajuan.$keputusan', entitas: 'pengajuan_pengurangan', entitasId: '$id');
    });
    return _json({'data': {'id': id, 'status': statusBaru}});
  }

  /// AB-03: resep diputuskan apoteker. Pemilik hanya boleh bila ia sendiri tercatat sebagai
  /// apoteker penanggung jawab pada pengaturan apotek (nama sama dan nomor SIPA terisi).
  Future<bool> _bolehMemutusResep(int apotekId, int userId, String? peran) async {
    if (peran == 'apa') return true;
    if (peran != 'pemilik') return false;
    final r = await db.customSelect(
      '''SELECT u.nama_lengkap, p.nama_apj, p.nomor_sipa
         FROM pengguna u JOIN pengaturan_apotek p ON p.apotek_id = u.apotek_id
         WHERE u.id = ? AND u.apotek_id = ?''',
      variables: [Variable.withInt(userId), Variable.withInt(apotekId)],
    ).get();
    if (r.isEmpty) return false;
    final nama = r.first.read<String>('nama_lengkap').trim().toLowerCase();
    final namaApj = (r.first.readNullable<String>('nama_apj') ?? '').trim().toLowerCase();
    final sipa = (r.first.readNullable<String>('nomor_sipa') ?? '').trim();
    return namaApj.isNotEmpty && namaApj == nama && sipa.isNotEmpty;
  }

  Map<String, int> _bacaJumlahDitebus(String teks) => {
        for (final e in (jsonDecode(teks) as Map).entries) '${e.key}': (e.value as num).toInt(),
      };

  List<Map<String, dynamic>> _daftarObatDenganSisa(String daftarJson, String ditebusJson) {
    final daftar = (jsonDecode(daftarJson) as List).whereType<Map>().toList();
    final sisa = sisaPadaResep(daftar, _bacaJumlahDitebus(ditebusJson));
    return [
      for (var i = 0; i < daftar.length; i++)
        {...Map<String, dynamic>.from(daftar[i]), 'sisa': sisa[i]},
    ];
  }

  /// Notifikasi yang gagal tidak membatalkan resepnya, tetapi dicatat di jejak audit.
  Future<void> _kirimNotifikasiResep({
    required int apotekId,
    required int resepId,
    required String jenis,
    required String judul,
    required String isi,
    required String waktuIso,
  }) async {
    try {
      await db.customInsert(
        'INSERT INTO notifikasi (apotek_id, jenis, judul, isi, dibaca, dibuat_pada) VALUES (?, ?, ?, ?, 0, ?)',
        variables: [
          Variable.withInt(apotekId),
          Variable.withString(jenis),
          Variable.withString(judul),
          Variable.withString(isi),
          Variable.withString(waktuIso),
        ],
      );
    } catch (e) {
      await db.catatAuditLokal(
        apotekId: apotekId,
        aksi: 'notifikasi.kirim',
        entitas: 'resep_terverifikasi',
        entitasId: '$resepId',
        hasil: 'gagal',
        detail: {'jenis': jenis, 'sebab': '$e'},
      );
    }
  }

  Future<ResponseBody> _handleDaftarResep(int apotekId, String? status) async {
    final rows = await db.customSelect(
      status == null
          ? '''SELECT r.*, u.nama_lengkap AS nama_apoteker
               FROM resep_terverifikasi r
               LEFT JOIN pengguna u ON u.id = r.diverifikasi_oleh
               WHERE r.apotek_id = ?
               ORDER BY COALESCE(r.diverifikasi_pada, r.dikirim_pada) DESC, r.id DESC'''
          : '''SELECT r.*, u.nama_lengkap AS nama_apoteker
               FROM resep_terverifikasi r
               LEFT JOIN pengguna u ON u.id = r.diverifikasi_oleh
               WHERE r.apotek_id = ? AND r.status = ?
               ORDER BY COALESCE(r.diverifikasi_pada, r.dikirim_pada) DESC, r.id DESC''',
      variables: [
        Variable.withInt(apotekId),
        if (status != null) Variable.withString(status),
      ],
    ).get();
    return _json({
      'data': rows
          .map((r) => {
                'id': r.read<int>('id'),
                'nomor_resep': r.read<String>('nomor_resep'),
                'nama_dokter': r.readNullable<String>('nama_dokter') ?? '',
                'sip_dokter': r.readNullable<String>('sip_dokter'),
                'tanggal_resep': r.readNullable<String>('tanggal_resep'),
                'nama_pasien': r.read<String>('nama_pasien'),
                'telepon_pasien': r.readNullable<String>('telepon_pasien'),
                'lampiran_id': r.readNullable<String>('lampiran_id'),
                'catatan_kasir': r.readNullable<String>('catatan_kasir'),
                'usia_pasien': r.readNullable<int>('usia_pasien'),
                'satuan_usia': r.read<String>('satuan_usia'),
                'daftar_obat': _daftarObatDenganSisa(
                  r.read<String>('daftar_obat_json'),
                  r.read<String>('jumlah_ditebus_json'),
                ),
                'peringatan_ai': jsonDecode(r.read<String>('peringatan_ai_json')),
                'catatan_klinis': r.readNullable<String>('catatan_klinis'),
                'status': r.read<String>('status'),
                'alasan_penolakan': r.readNullable<String>('alasan_penolakan'),
                'nama_apoteker': r.readNullable<String>('nama_apoteker'),
                'dikirim_pada': r.readNullable<String>('dikirim_pada'),
                'diverifikasi_pada': r.readNullable<String>('diverifikasi_pada'),
                'penjualan_id': r.readNullable<int>('penjualan_id'),
                'ditebus_pada': r.readNullable<String>('ditebus_pada'),
              })
          .toList()
    });
  }

  Future<ResponseBody> _handleTerimaResep(
    int apotekId,
    int userId,
    Map<String, dynamic> body,
  ) async {
    final namaPasien = (body['nama_pasien']?.toString() ?? '').trim();
    final telepon = body['telepon_pasien']?.toString().trim();
    final lampiranId = (body['lampiran_id']?.toString() ?? '').trim();
    final catatan = body['catatan_kasir']?.toString().trim();
    if (namaPasien.length < 2) {
      throw const GalatValidasiLokal('Nama pasien wajib diisi (minimal 2 karakter).');
    }
    if (lampiranId.isEmpty) {
      throw const GalatValidasiLokal('Foto resep wajib diunggah.', kode: 'LAMPIRAN_WAJIB');
    }
    final noResep = await db.buatNomorUrut('RSP', waktu: _sekarang());
    final nowIso = _sekarang().toIso8601String();
    final id = await db.customInsert(
      '''INSERT INTO resep_terverifikasi
         (uuid, apotek_id, nomor_resep, nama_dokter, nama_pasien, telepon_pasien, lampiran_id, catatan_kasir,
          daftar_obat_json, peringatan_ai_json, status, dikirim_oleh, dikirim_pada)
         VALUES (?, ?, ?, NULL, ?, ?, ?, ?, '[]', '[]', 'menunggu_verifikasi', ?, ?)''',
      variables: [
        Variable.withString(_uuid.v4()),
        Variable.withInt(apotekId),
        Variable.withString(noResep),
        Variable.withString(namaPasien),
        (telepon == null || telepon.isEmpty) ? const Variable<String>(null) : Variable.withString(telepon),
        Variable.withString(lampiranId),
        (catatan == null || catatan.isEmpty) ? const Variable<String>(null) : Variable.withString(catatan),
        Variable.withInt(userId),
        Variable.withString(nowIso),
      ],
    );
    await _kirimNotifikasiResep(
      apotekId: apotekId,
      resepId: id,
      jenis: 'resep_masuk',
      judul: 'Resep masuk baru ($noResep)',
      isi: 'Pasien $namaPasien menunggu pengkajian dan verifikasi Apoteker.',
      waktuIso: nowIso,
    );
    await db.catatAuditLokal(
      apotekId: apotekId,
      penggunaId: userId,
      aksi: 'resep.terima',
      entitas: 'resep_terverifikasi',
      entitasId: '$id',
      detail: {'nomor_resep': noResep, 'nama_pasien': namaPasien},
    );
    return _json({
      'data': {
        'id': id,
        'nomor_resep': noResep,
        'nama_pasien': namaPasien,
        'telepon_pasien': (telepon == null || telepon.isEmpty) ? null : telepon,
        'lampiran_id': lampiranId,
        'catatan_kasir': (catatan == null || catatan.isEmpty) ? null : catatan,
        'status': 'menunggu_verifikasi',
        'dikirim_pada': nowIso,
      }
    }, 201);
  }

  Future<ResponseBody> _handleSimpanResep(
      int apotekId, int userId, Map<String, dynamic> bodyMentah,
      {required bool ditolak}) async {
    final body = validasiPayloadResep(bodyMentah, ditolak: ditolak);
    final resepMasukId = body['resep_masuk_id'] as int?;
    final nowIso = _sekarang().toIso8601String();
    final statusBaru = ditolak ? 'ditolak' : 'siap_ditebus';
    int id;
    String noResep;

    if (resepMasukId != null) {
      final cek = await db.customSelect(
        "SELECT id, nomor_resep FROM resep_terverifikasi WHERE id = ? AND apotek_id = ? AND status = 'menunggu_verifikasi'",
        variables: [Variable.withInt(resepMasukId), Variable.withInt(apotekId)],
      ).get();
      if (cek.isEmpty) {
        return _galat(409, 'STATUS_TIDAK_VALID', 'Resep masuk tidak ditemukan atau sudah diproses.');
      }
      id = resepMasukId;
      noResep = cek.first.read<String>('nomor_resep');
      await db.customStatement(
        '''UPDATE resep_terverifikasi
           SET nama_dokter = ?, sip_dokter = ?, tanggal_resep = ?, nama_pasien = ?,
               usia_pasien = ?, satuan_usia = ?, daftar_obat_json = ?, peringatan_ai_json = ?,
               catatan_klinis = ?, status = ?, alasan_penolakan = ?,
               diverifikasi_oleh = ?, diverifikasi_pada = ?
           WHERE id = ? AND apotek_id = ?''',
        [
          '${body['nama_dokter']}',
          body['sip_dokter'],
          body['tanggal_resep'] ?? _hariIni(),
          '${body['nama_pasien']}',
          body['usia_pasien'],
          '${body['satuan_usia'] ?? 'tahun'}',
          jsonEncode(body['daftar_obat']),
          jsonEncode(body['peringatan_ai']),
          body['catatan_klinis'],
          statusBaru,
          body['alasan_penolakan'],
          userId,
          nowIso,
          id,
          apotekId,
        ],
      );
    } else {
      noResep = await db.buatNomorUrut('RSP', waktu: _sekarang());
      id = await db.customInsert(
        '''INSERT INTO resep_terverifikasi
           (uuid, apotek_id, nomor_resep, nama_dokter, sip_dokter, tanggal_resep, nama_pasien, usia_pasien, satuan_usia, daftar_obat_json, peringatan_ai_json, catatan_klinis, status, alasan_penolakan, diverifikasi_oleh, diverifikasi_pada)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)''',
        variables: [
          Variable.withString(_uuid.v4()),
          Variable.withInt(apotekId),
          Variable.withString(noResep),
          Variable.withString('${body['nama_dokter']}'),
          body['sip_dokter'] == null ? const Variable<String>(null) : Variable.withString('${body['sip_dokter']}'),
          Variable.withString('${body['tanggal_resep'] ?? _hariIni()}'),
          Variable.withString('${body['nama_pasien']}'),
          body['usia_pasien'] == null ? const Variable<int>(null) : Variable.withInt((body['usia_pasien'] as num).toInt()),
          Variable.withString('${body['satuan_usia'] ?? 'tahun'}'),
          Variable.withString(jsonEncode(body['daftar_obat'])),
          Variable.withString(jsonEncode(body['peringatan_ai'])),
          body['catatan_klinis'] == null ? const Variable<String>(null) : Variable.withString('${body['catatan_klinis']}'),
          Variable.withString(statusBaru),
          body['alasan_penolakan'] == null ? const Variable<String>(null) : Variable.withString('${body['alasan_penolakan']}'),
          Variable.withInt(userId),
          Variable.withString(nowIso),
        ],
      );
    }

    await _kirimNotifikasiResep(
      apotekId: apotekId,
      resepId: id,
      jenis: ditolak ? 'resep_ditolak' : 'resep_siap',
      judul: ditolak ? 'Resep ditolak Apoteker ($noResep)' : 'Resep siap ditebus ($noResep)',
      isi: ditolak
          ? 'Resep pasien ${body['nama_pasien']} ditolak: ${body['alasan_penolakan']}'
          : 'Resep atas nama ${body['nama_pasien']} sudah diverifikasi Apoteker dan siap ditebus di Kasir.',
      waktuIso: nowIso,
    );
    await db.catatAuditLokal(
      apotekId: apotekId,
      penggunaId: userId,
      aksi: ditolak ? 'resep.tolak' : 'resep.verifikasi',
      entitas: 'resep_terverifikasi',
      entitasId: '$id',
      detail: {
        'nomor_resep': noResep,
        'nama_pasien': body['nama_pasien'],
        if (ditolak) 'alasan_penolakan': body['alasan_penolakan'],
      },
    );
    return _json({'data': {'id': id, 'nomor_resep': noResep, 'status': statusBaru}}, 201);
  }

  Future<ResponseBody> _handleDaftarPeriode(int apotekId) async {
    final now = _sekarang();
    final bulanIni = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    final statusRows = await db.customSelect(
      'SELECT periode, status, ditutup_pada FROM periode_akuntansi WHERE apotek_id = ?',
      variables: [Variable.withInt(apotekId)],
    ).get();
    final petaStatus = <String, ({String status, String? ditutupPada})>{
      for (final r in statusRows)
        r.read<String>('periode'): (
          status: r.read<String>('status'),
          ditutupPada: r.readNullable<String>('ditutup_pada'),
        ),
    };

    final periodeSet = <String>{bulanIni, ...petaStatus.keys};
    // Sertakan 2 bulan sebelumnya agar pemilik selalu bisa menutup bulan lalu
    for (int i = 1; i <= 2; i++) {
      final dt = DateTime(now.year, now.month - i, 1);
      periodeSet.add('${dt.year}-${dt.month.toString().padLeft(2, '0')}');
    }
    final jRows = await db.customSelect(
      'SELECT DISTINCT periode FROM jurnal WHERE apotek_id = ?',
      variables: [Variable.withInt(apotekId)],
    ).get();
    for (final r in jRows) {
      final p = r.readNullable<String>('periode');
      if (p != null && p.length == 7) periodeSet.add(p);
    }

    final pgjMenunggu = (await db.customSelect(
      "SELECT COUNT(*) AS c FROM pengajuan_pengurangan WHERE apotek_id = ? AND status = 'menunggu'",
      variables: [Variable.withInt(apotekId)],
    ).get())
        .first
        .read<int>('c');

    final daftarPeriode = periodeSet.toList()..sort((a, b) => b.compareTo(a));
    final hasil = <Map<String, dynamic>>[];

    // Notifikasi pengingat otomatis jika bulan lalu belum ditutup (mulai tgl 1)
    final dtLalu = DateTime(now.year, now.month - 1, 1);
    final bulanLalu = '${dtLalu.year}-${dtLalu.month.toString().padLeft(2, '0')}';
    if ((petaStatus[bulanLalu]?.status ?? 'terbuka') != 'ditutup') {
      final cekNotif = await db.customSelect(
        "SELECT id FROM notifikasi WHERE apotek_id = ? AND jenis = 'pengingat_tutup_periode' AND judul LIKE ?",
        variables: [Variable.withInt(apotekId), Variable.withString('%$bulanLalu%')],
      ).get();
      if (cekNotif.isEmpty) {
        await db.customInsert(
          'INSERT INTO notifikasi (apotek_id, jenis, judul, isi, dibaca, dibuat_pada) VALUES (?, ?, ?, ?, 0, ?)',
          variables: [
            Variable.withInt(apotekId),
            Variable.withString('pengingat_tutup_periode'),
            Variable.withString('Pengingat Tutup Periode $bulanLalu'),
            Variable.withString(
              'Periode $bulanLalu belum ditutup. Periksa opname, pengajuan, pajak, dan penyusutan lalu lakukan Tutup Periode.',
            ),
            Variable.withString(now.toIso8601String()),
          ],
        );
      }
    }

    for (final p in daftarPeriode) {
      final info = petaStatus[p];
      final status = info?.status ?? 'terbuka';
      final opCount = (await db.customSelect(
        'SELECT COUNT(*) AS c FROM opname WHERE apotek_id = ? AND substr(waktu, 1, 7) = ?',
        variables: [Variable.withInt(apotekId), Variable.withString(p)],
      ).get())
          .first
          .read<int>('c');
      final pajakCount = (await db.customSelect(
        "SELECT COUNT(*) AS c FROM jurnal WHERE apotek_id = ? AND periode = ? AND (jenis IN ('pph_final','kompensasi_ppn') OR LOWER(keterangan) LIKE '%pajak%' OR LOWER(keterangan) LIKE '%ppn%' OR LOWER(keterangan) LIKE '%pph%')",
        variables: [Variable.withInt(apotekId), Variable.withString(p)],
      ).get())
          .first
          .read<int>('c');
      final susutCount = (await db.customSelect(
        "SELECT COUNT(*) AS c FROM jurnal WHERE apotek_id = ? AND periode = ? AND (jenis = 'penyusutan' OR LOWER(keterangan) LIKE '%penyusutan%')",
        variables: [Variable.withInt(apotekId), Variable.withString(p)],
      ).get())
          .first
          .read<int>('c');

      hasil.add({
        'periode': p,
        'status': status,
        'ditutup_pada': info?.ditutupPada,
        'adalah_bulan_berjalan': p.compareTo(bulanIni) >= 0,
        'checklist': {
          'opname_selesai': opCount > 0,
          'pengajuan_menunggu': pgjMenunggu,
          'jurnal_pajak_ada': pajakCount > 0,
          'penyusutan_ada': susutCount > 0,
        },
      });
    }
    return _json({'data': hasil});
  }

  Future<ResponseBody> _handleRingkasan(int apotekId) async {
    final hari = _hariIni();
    final pjHari = (await db.customSelect(
      "SELECT COALESCE(SUM(total), 0) AS omzet, COUNT(*) AS trx FROM penjualan WHERE apotek_id = ? AND substr(waktu, 1, 10) = ?",
      variables: [Variable.withInt(apotekId), Variable.withString(hari)],
    ).get()).first;
    final pgj = (await db.customSelect(
      "SELECT COUNT(*) AS c FROM pengajuan_pengurangan WHERE apotek_id = ? AND status = 'menunggu'",
      variables: [Variable.withInt(apotekId)],
    ).get()).first.read<int>('c');
    final defList = await _ambilDaftarDefekta(apotekId);
    final nearExpCount = await _hitungNearExpiredCount(apotekId);

    final cekDemo = (await db.customSelect(
      "SELECT COUNT(*) AS c FROM pengguna WHERE apotek_id = ? AND username IN ('kasir1', 'gudang1', 'apoteker1')",
      variables: [Variable.withInt(apotekId)],
    ).get()).first.read<int>('c');

    return _json({
      'data': {
        'omzet_hari_ini': pjHari.read<int>('omzet'),
        'jumlah_transaksi_hari_ini': pjHari.read<int>('trx'),
        'pengajuan_menunggu': pgj,
        'near_expired_batch': nearExpCount,
        'defekta_barang': defList.length,
        'ada_data_contoh': cekDemo > 0,
      }
    });
  }

  Future<Map<String, dynamic>> _hitungLabaRugiData(int apotekId, String periode) async {
    final saldo = await _agregatSaldoPeriode(apotekId, periode, kecualikanSaldoAwal: true);
    final akunRows = await db.customSelect(
      'SELECT kode, nama, tipe, saldo_normal FROM akun WHERE apotek_id = ? ORDER BY kode ASC',
      variables: [Variable.withInt(apotekId)],
    ).get();
    final perRows = await db.customSelect(
      'SELECT status FROM periode_akuntansi WHERE apotek_id = ? AND periode = ?',
      variables: [Variable.withInt(apotekId), Variable.withString(periode)],
    ).get();
    final statusPeriode =
        perRows.isNotEmpty ? perRows.first.read<String>('status') : 'terbuka';

    final pendapatanList = <Map<String, dynamic>>[];
    final bebanList = <Map<String, dynamic>>[];
    int totalPendapatan = 0;
    int totalBeban = 0;
    int totalHpp = 0;

    for (final a in akunRows) {
      final kode = a.read<String>('kode');
      final nama = a.read<String>('nama');
      final s = saldo[kode];
      if (s == null) continue;
      if (kode.startsWith('4')) {
        final jumlah = s.kredit - s.debit;
        if (jumlah == 0) continue;
        pendapatanList.add({'akun_kode': kode, 'akun_nama': nama, 'jumlah': jumlah});
        totalPendapatan += jumlah;
      } else if (kode.startsWith('5')) {
        final jumlah = s.debit - s.kredit;
        if (jumlah == 0) continue;
        bebanList.add({'akun_kode': kode, 'akun_nama': nama, 'jumlah': jumlah});
        totalBeban += jumlah;
        if (kode == '5110') totalHpp += jumlah;
      }
    }

    final bebanOpsList = bebanList.where((b) => b['akun_kode'] != '5110').toList();
    final totalBebanOps = totalBeban - totalHpp;

    return {
      'periode': periode,
      'status_periode': statusPeriode,
      'pendapatan': pendapatanList,
      'total_pendapatan': totalPendapatan,
      'hpp': totalHpp,
      'total_hpp': totalHpp,
      'beban_operasional': bebanOpsList,
      'total_beban_operasional': totalBebanOps,
      'beban': bebanList,
      'total_beban': totalBeban,
      'laba_kotor': totalPendapatan - totalHpp,
      'laba_bersih': totalPendapatan - totalBeban,
    };
  }

  Future<ResponseBody> _handleAiInsight(int apotekId) async {
    final sekarang = _sekarang();
    final hari = _hariIni();
    final bulan = hari.substring(0, 7);
    final pjHari = (await db.customSelect(
      "SELECT COALESCE(SUM(total), 0) AS omzet, COUNT(*) AS trx FROM penjualan WHERE apotek_id = ? AND substr(waktu, 1, 10) = ?",
      variables: [Variable.withInt(apotekId), Variable.withString(hari)],
    ).get()).first;
    final pjBln = (await db.customSelect(
      "SELECT COALESCE(SUM(total), 0) AS omzet FROM penjualan WHERE apotek_id = ? AND substr(waktu, 1, 7) = ?",
      variables: [Variable.withInt(apotekId), Variable.withString(bulan)],
    ).get()).first;

    // Laba Bulan Ini menggunakan sumber jurnal yang persis sama dengan Laporan Laba Rugi
    final lr = await _hitungLabaRugiData(apotekId, bulan);
    final labaBersihBulanIni = (lr['laba_bersih'] as int);

    // Tren 7 hari terakhir (identik dengan backend: {tanggal, label, omzet, transaksi})
    final tgl7Lalu = sekarang.subtract(const Duration(days: 6)).toIso8601String().substring(0, 10);
    final trenRows = await db.customSelect(
      '''SELECT substr(waktu, 1, 10) AS tgl, COALESCE(SUM(total), 0) AS omzet, COUNT(*) AS trx
         FROM penjualan
         WHERE apotek_id = ? AND substr(waktu, 1, 10) >= ? AND substr(waktu, 1, 10) <= ?
         GROUP BY substr(waktu, 1, 10)
         ORDER BY tgl ASC''',
      variables: [
        Variable.withInt(apotekId),
        Variable.withString(tgl7Lalu),
        Variable.withString(hari),
      ],
    ).get();
    final petaTren = {
      for (final r in trenRows)
        r.read<String>('tgl'): (omzet: r.read<int>('omzet'), trx: r.read<int>('trx')),
    };
    final tren7Hari = List.generate(7, (i) {
      final d = sekarang.subtract(Duration(days: 6 - i));
      final iso = d.toIso8601String().substring(0, 10);
      final label =
          '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
      final v = petaTren[iso];
      return {
        'tanggal': iso,
        'label': label,
        'omzet': v?.omzet ?? 0,
        'transaksi': v?.trx ?? 0,
      };
    });

    // Distribusi 5 Metode Pembayaran bulan ini (identik dengan backend: {kode, label, jumlah, total, persen})
    final bayarRows = await db.customSelect(
      '''SELECT cara_bayar, COUNT(*) AS jumlah, COALESCE(SUM(total), 0) AS total
         FROM penjualan
         WHERE apotek_id = ? AND substr(waktu, 1, 7) = ?
         GROUP BY cara_bayar''',
      variables: [Variable.withInt(apotekId), Variable.withString(bulan)],
    ).get();
    final petaBayar = {
      for (final r in bayarRows)
        r.read<String>('cara_bayar'): (
          jumlah: r.read<int>('jumlah'),
          total: r.read<int>('total'),
        ),
    };
    final totalTrxBulan =
        bayarRows.fold<int>(0, (acc, r) => acc + r.read<int>('jumlah'));
    const urutanMetode = [
      ('tunai', 'Tunai'),
      ('qris', 'QRIS'),
      ('debit', 'Debit'),
      ('transfer', 'Transfer'),
      ('ewallet', 'E-Wallet'),
    ];
    final distribusiPembayaran = urutanMetode.map((m) {
      final v = petaBayar[m.$1];
      final jumlah = v?.jumlah ?? 0;
      final total = v?.total ?? 0;
      final persen =
          totalTrxBulan > 0 ? ((jumlah / totalTrxBulan) * 100).round() : 0;
      return {
        'kode': m.$1,
        'label': m.$2,
        'jumlah': jumlah,
        'total': total,
        'persen': persen,
      };
    }).toList();

    // AI Demand Forecasting (identik dengan backend: 6 barang terlaris 30 hari terakhir)
    final tgl30Lalu = sekarang
        .subtract(const Duration(days: 30))
        .toIso8601String()
        .substring(0, 10);
    final forecastRows = await db.customSelect(
      '''SELECT b.id, b.nama, b.satuan,
                COALESCE((SELECT SUM(bb.stok) FROM batch_barang bb WHERE bb.barang_id = b.id), 0) AS stok_total,
                COALESCE(SUM(bp.jumlah), 0) AS terjual_30h
         FROM barang b
         JOIN baris_penjualan bp ON bp.barang_id = b.id
         JOIN penjualan p ON p.id = bp.penjualan_id
         WHERE b.apotek_id = ? AND b.aktif = 1
           AND substr(p.waktu, 1, 10) >= ? AND substr(p.waktu, 1, 10) <= ?
         GROUP BY b.id, b.nama, b.satuan
         HAVING COALESCE(SUM(bp.jumlah), 0) > 0
         ORDER BY SUM(bp.jumlah) DESC, b.id ASC
         LIMIT 6''',
      variables: [
        Variable.withInt(apotekId),
        Variable.withString(tgl30Lalu),
        Variable.withString(hari),
      ],
    ).get();

    final forecast = forecastRows.map((r) {
      final stok = r.read<int>('stok_total');
      final terjual30 = r.read<int>('terjual_30h');
      final calcPred = ((terjual30 / 30.0) * 7.0).ceil();
      final prediksi = calcPred < 1 ? 1 : calcPred;
      final rataHarian = double.parse((terjual30 / 30.0).toStringAsFixed(1));
      final perluRestok = stok < prediksi * 2;
      final kurang = (prediksi * 2 - stok) < 1 ? 1 : (prediksi * 2 - stok);
      final satuan = r.read<String>('satuan');
      return {
        'barang_id': r.read<int>('id'),
        'nama': r.read<String>('nama'),
        'satuan': satuan,
        'stok_saat_ini': stok,
        'terjual_30_hari': terjual30,
        'rata_harian': rataHarian,
        'prediksi_minggu_depan': prediksi,
        'rekomendasi': perluRestok
            ? 'Segera pesan ulang minimal $kurang $satuan'
            : 'Stok mencukupi untuk 2 minggu ke depan',
      };
    }).toList();

    return _json({
      'data': {
        'ringkasan': {
          'omzet_hari_ini': pjHari.read<int>('omzet'),
          'transaksi_hari_ini': pjHari.read<int>('trx'),
          'omzet_bulan_ini': pjBln.read<int>('omzet'),
          'laba_bulan_ini': labaBersihBulanIni,
        },
        'tren_7_hari': tren7Hari,
        'distribusi_pembayaran': distribusiPembayaran,
        'forecast': forecast,
      }
    });
  }

  Future<ResponseBody> _handleAiTanya(int apotekId, Map<String, dynamic> body) async {
    final pertanyaan = body['pertanyaan']?.toString() ?? '';
    final bulan = _hariIni().substring(0, 7);
    final pjBln = (await db.customSelect(
      "SELECT COALESCE(SUM(total), 0) AS omzet, COALESCE(SUM(total_hpp), 0) AS hpp, COUNT(*) AS trx FROM penjualan WHERE apotek_id = ? AND substr(waktu, 1, 7) = ?",
      variables: [Variable.withInt(apotekId), Variable.withString(bulan)],
    ).get()).first;
    final defList = await _ambilDaftarDefekta(apotekId);
    final nearExpCount = await _hitungNearExpiredCount(apotekId);

    final tgl30Lalu = _sekarang().subtract(const Duration(days: 30)).toIso8601String().substring(0, 10);
    final larisRows = await db.customSelect(
      '''SELECT b.nama, COALESCE(SUM(bp.jumlah), 0) AS qty
         FROM baris_penjualan bp
         JOIN penjualan p ON p.id = bp.penjualan_id
         JOIN barang b ON b.id = bp.barang_id
         WHERE p.apotek_id = ? AND substr(p.waktu, 1, 10) >= ?
         GROUP BY b.id, b.nama
         ORDER BY qty DESC
         LIMIT 5''',
      variables: [Variable.withInt(apotekId), Variable.withString(tgl30Lalu)],
    ).get();
    final obatTerlaris = larisRows.map((r) => '${r.read<String>('nama')} (${r.read<int>('qty')})').toList();

    final jawaban = jawabAsistenLokal(
      pertanyaan: pertanyaan,
      omzetBulan: pjBln.read<int>('omzet'),
      hppBulan: pjBln.read<int>('hpp'),
      transaksiBulan: pjBln.read<int>('trx'),
      jumlahDefekta: defList.length,
      jumlahNearExpired: nearExpCount,
      obatTerlaris: obatTerlaris,
    );
    return _json({'data': {'jawaban': jawaban, 'sumber': 'analitik-lokal'}});
  }

  Future<Map<String, ({int debit, int kredit})>> _agregatSaldoPeriode(
      int apotekId, String periode, {bool kecualikanSaldoAwal = false}) async {
    final filterJenis = kecualikanSaldoAwal
        ? "AND j.jenis NOT IN ('penutup', 'saldo_awal')"
        : '';
    final rows = await db.customSelect(
      '''SELECT bj.akun_kode, COALESCE(SUM(bj.debit), 0) AS d, COALESCE(SUM(bj.kredit), 0) AS k
         FROM baris_jurnal bj
         JOIN jurnal j ON j.id = bj.jurnal_id
         WHERE bj.apotek_id = ? AND j.periode = ? $filterJenis
         GROUP BY bj.akun_kode''',
      variables: [Variable.withInt(apotekId), Variable.withString(periode)],
    ).get();
    return {
      for (final r in rows)
        r.read<String>('akun_kode'): (debit: r.read<int>('d'), kredit: r.read<int>('k')),
    };
  }

  Future<ResponseBody> _handleNeracaSaldo(int apotekId, String periode) async {
    final akhirBulan = akhirBulanDariPeriode(periode);
    final rows = await db.customSelect(
      '''SELECT bj.akun_kode,
                COALESCE(SUM(bj.debit), 0) AS d,
                COALESCE(SUM(bj.kredit), 0) AS k,
                MAX(CASE WHEN j.jenis = 'saldo_awal' THEN 1 ELSE 0 END) AS ada_sa
         FROM baris_jurnal bj
         JOIN jurnal j ON j.id = bj.jurnal_id
         WHERE bj.apotek_id = ?
           AND j.tanggal <= ?
           AND NOT (j.periode = ? AND j.jenis = 'penutup')
         GROUP BY bj.akun_kode''',
      variables: [
        Variable.withInt(apotekId),
        Variable.withString(akhirBulan),
        Variable.withString(periode),
      ],
    ).get();

    final agregat = <String, ({int debit, int kredit, bool adaSaldoAwal})>{
      for (final r in rows)
        r.read<String>('akun_kode'): (
          debit: r.read<int>('d'),
          kredit: r.read<int>('k'),
          adaSaldoAwal: r.read<int>('ada_sa') == 1,
        ),
    };

    final cekJurnal = await db.customSelect(
      '''SELECT
           COUNT(*) AS total_j,
           SUM(CASE WHEN jenis = 'saldo_awal' THEN 1 ELSE 0 END) AS sa_j,
           SUM(CASE WHEN jenis NOT IN ('saldo_awal', 'penutup') THEN 1 ELSE 0 END) AS trx_j
         FROM jurnal
         WHERE apotek_id = ? AND tanggal <= ?''',
      variables: [Variable.withInt(apotekId), Variable.withString(akhirBulan)],
    ).get();
    final saJ = cekJurnal.first.readNullable<int>('sa_j') ?? 0;
    final trxJ = cekJurnal.first.readNullable<int>('trx_j') ?? 0;
    final perRows = await db.customSelect(
      'SELECT status FROM periode_akuntansi WHERE apotek_id = ? AND periode = ?',
      variables: [Variable.withInt(apotekId), Variable.withString(periode)],
    ).get();
    final statusPeriode =
        perRows.isNotEmpty ? perRows.first.read<String>('status') : 'terbuka';

    final akunRows = await db.customSelect(
      'SELECT kode, nama FROM akun WHERE apotek_id = ? ORDER BY kode ASC',
      variables: [Variable.withInt(apotekId)],
    ).get();
    final hasil = hitungNeracaSaldoKumulatif(
      daftarAkun: akunRows
          .map((a) => (kode: a.read<String>('kode'), nama: a.read<String>('nama')))
          .toList(),
      agregatKumulatif: agregat,
    );

    return _json({
      'data': {
        'periode': periode,
        'status_periode': statusPeriode,
        'ada_saldo_awal': saJ > 0,
        'hanya_saldo_awal': saJ > 0 && trxJ == 0,
        'seimbang': hasil.seimbang,
        'baris': hasil.baris
            .map((b) => {
                  'kode': b.akunKode,
                  'nama': b.akunNama,
                  'akun_kode': b.akunKode,
                  'akun_nama': b.akunNama,
                  'debit': b.debit,
                  'kredit': b.kredit,
                  'termasuk_saldo_awal': b.termasukSaldoAwal,
                })
            .toList(),
        'total_debit': hasil.totalDebit,
        'total_kredit': hasil.totalKredit,
      }
    });
  }

  Future<ResponseBody> _handleLabaRugi(int apotekId, String periode) async {
    final data = await _hitungLabaRugiData(apotekId, periode);
    return _json({'data': data});
  }

  Future<ResponseBody> _handleBukuBesarAkun(
      int apotekId, String akunKode, String? periode) async {
    final akunRows = await db.customSelect(
      'SELECT kode, nama, saldo_normal FROM akun WHERE apotek_id = ? AND kode = ?',
      variables: [Variable.withInt(apotekId), Variable.withString(akunKode)],
    ).get();
    final saldoNormal = akunRows.isNotEmpty
        ? akunRows.first.read<String>('saldo_normal')
        : 'debit';

    final semuaBaris = await db.customSelect(
      '''SELECT j.tanggal, j.nomor, j.keterangan, j.periode, bj.debit, bj.kredit
         FROM baris_jurnal bj
         JOIN jurnal j ON j.id = bj.jurnal_id
         WHERE bj.apotek_id = ? AND bj.akun_kode = ?
         ORDER BY j.tanggal ASC, j.id ASC, bj.id ASC''',
      variables: [Variable.withInt(apotekId), Variable.withString(akunKode)],
    ).get();

    int saldoAwal = 0;
    int berjalan = 0;
    final baris = <Map<String, dynamic>>[];

    for (final r in semuaBaris) {
      final p = r.read<String>('periode');
      final d = r.read<int>('debit');
      final k = r.read<int>('kredit');
      final delta = saldoNormal == 'debit' ? (d - k) : (k - d);

      if (periode != null && periode.isNotEmpty && p.compareTo(periode) < 0) {
        saldoAwal += delta;
        berjalan += delta;
        continue;
      }
      if (periode != null && periode.isNotEmpty && p.compareTo(periode) > 0) {
        continue;
      }
      berjalan += delta;
      baris.add({
        'tanggal': r.read<String>('tanggal'),
        'nomor': r.read<String>('nomor'),
        'keterangan': r.read<String>('keterangan'),
        'debit': d,
        'kredit': k,
        'saldo_berjalan': berjalan,
      });
    }

    return _json({
      'data': {
        'akun_kode': akunKode,
        'akun_nama': akunRows.isNotEmpty ? akunRows.first.read<String>('nama') : akunKode,
        'saldo_normal': saldoNormal,
        'saldo_awal': saldoAwal,
        'saldo_akhir': berjalan,
        'baris': baris,
      }
    });
  }

  Future<ResponseBody> _handleLaporanOmzet(int apotekId, String? periode) async {
    final p = (periode != null && periode.trim().isNotEmpty) ? periode.trim() : null;
    final filter = p != null ? 'AND substr(waktu, 1, 7) = ?' : '';
    final vars = <Variable>[
      Variable.withInt(apotekId),
      if (p != null) Variable.withString(p),
    ];
    final rows = await db.customSelect(
      '''SELECT substr(waktu, 1, 10) AS tgl,
                COUNT(*) AS jumlah_transaksi,
                COALESCE(SUM(total), 0) AS omzet,
                COALESCE(SUM(total_hpp), 0) AS hpp,
                COALESCE(SUM(CASE WHEN cara_bayar = 'tunai' THEN total ELSE 0 END), 0) AS tunai,
                COALESCE(SUM(CASE WHEN cara_bayar = 'qris' THEN total ELSE 0 END), 0) AS qris,
                COALESCE(SUM(CASE WHEN cara_bayar = 'transfer' THEN total ELSE 0 END), 0) AS transfer
         FROM penjualan
         WHERE apotek_id = ? $filter
         GROUP BY substr(waktu, 1, 10)
         ORDER BY tgl DESC
         LIMIT 90''',
      variables: vars,
    ).get();

    int totTrx = 0, totOmzet = 0, totHpp = 0, totTunai = 0, totQris = 0, totTrf = 0;
    final baris = rows.map((r) {
      final trx = r.read<int>('jumlah_transaksi');
      final omz = r.read<int>('omzet');
      final hpp = r.read<int>('hpp');
      final lk = omz - hpp;
      final tun = r.read<int>('tunai');
      final qr = r.read<int>('qris');
      final trf = r.read<int>('transfer');
      totTrx += trx;
      totOmzet += omz;
      totHpp += hpp;
      totTunai += tun;
      totQris += qr;
      totTrf += trf;
      return {
        'periode': r.read<String>('tgl'),
        'jumlah_transaksi': trx,
        'omzet': omz,
        'hpp': hpp,
        'laba_kotor': lk,
        'tunai': tun,
        'qris': qr,
        'transfer': trf,
      };
    }).toList();

    return _json({
      'data': {
        'periode': p ?? 'semua',
        'baris': baris,
        'total': {
          'jumlah_transaksi': totTrx,
          'omzet': totOmzet,
          'hpp': totHpp,
          'laba_kotor': totOmzet - totHpp,
          'tunai': totTunai,
          'qris': totQris,
          'transfer': totTrf,
        },
      }
    });
  }

  Future<ResponseBody> _handleLaporanMarginKategori(int apotekId, String? periode) async {
    final p = (periode != null && periode.trim().isNotEmpty) ? periode.trim() : null;
    final filter = p != null ? 'AND substr(p.waktu, 1, 7) = ?' : '';
    final vars = <Variable>[
      Variable.withInt(apotekId),
      if (p != null) Variable.withString(p),
    ];
    final rows = await db.customSelect(
      '''SELECT b.kategori,
                COALESCE(SUM(bp.subtotal), 0) AS penjualan,
                COALESCE(SUM(pb_agg.hpp), 0) AS hpp
         FROM baris_penjualan bp
         JOIN penjualan p ON p.id = bp.penjualan_id
         JOIN barang b ON b.id = bp.barang_id
         LEFT JOIN (
           SELECT baris_penjualan_id, SUM(jumlah * harga_beli_satuan) AS hpp
           FROM pengambilan_batch
           GROUP BY baris_penjualan_id
         ) pb_agg ON pb_agg.baris_penjualan_id = bp.id
         WHERE p.apotek_id = ? $filter
         GROUP BY b.kategori''',
      variables: vars,
    ).get();

    final peta = {
      for (final r in rows)
        r.read<String>('kategori'): (
          penjualan: r.read<int>('penjualan'),
          hpp: r.read<int>('hpp'),
        ),
    };
    final hasil = ['generik', 'paten'].map((kat) {
      final v = peta[kat] ?? (penjualan: 0, hpp: 0);
      final lk = v.penjualan - v.hpp;
      final persen = v.penjualan == 0
          ? 0.0
          : ((lk * 1000) / v.penjualan).round() / 10.0;
      return {
        'kategori': kat,
        'penjualan': v.penjualan,
        'hpp': v.hpp,
        'laba_kotor': lk,
        'persen_margin': persen,
      };
    }).toList();
    return _json({'data': hasil});
  }

  Future<ResponseBody> _handleLaporanFastSlow(int apotekId, String? periode) async {
    final p = (periode != null && periode.trim().isNotEmpty) ? periode.trim() : null;
    final filter = p != null ? 'AND substr(p.waktu, 1, 7) = ?' : '';
    final hari = _hariIni();
    final vars = <Variable>[
      Variable.withInt(apotekId),
      if (p != null) Variable.withString(p),
      Variable.withString(hari),
      Variable.withInt(apotekId),
    ];
    final rows = await db.customSelect(
      '''SELECT b.id AS barang_id, b.kode, b.nama, b.satuan,
                COALESCE(j.terjual, 0) AS jumlah_terjual,
                COALESCE(s.stok_total, 0) AS stok_total
         FROM barang b
         LEFT JOIN (
           SELECT bp.barang_id, SUM(bp.jumlah) AS terjual
           FROM baris_penjualan bp
           JOIN penjualan p ON p.id = bp.penjualan_id
           WHERE p.apotek_id = ? $filter
           GROUP BY bp.barang_id
         ) j ON j.barang_id = b.id
         LEFT JOIN (
           SELECT barang_id, SUM(stok) AS stok_total
           FROM batch_barang
           WHERE tanggal_kedaluwarsa > ?
           GROUP BY barang_id
         ) s ON s.barang_id = b.id
         WHERE b.apotek_id = ? AND b.aktif = 1
         ORDER BY COALESCE(j.terjual, 0) DESC, b.kode ASC''',
      variables: vars,
    ).get();

    final semua = rows
        .map((r) => {
              'barang_id': r.read<int>('barang_id'),
              'kode': r.read<String>('kode'),
              'nama': r.read<String>('nama'),
              'satuan': r.read<String>('satuan'),
              'jumlah_terjual': r.read<int>('jumlah_terjual'),
              'stok_total': r.read<int>('stok_total'),
            })
        .toList();
    final n = semua.length;
    final k = n == 0 ? 0 : (n * 0.2).ceil();
    final fast = semua.take(k).where((x) => (x['jumlah_terjual'] as int) > 0).toList();
    final fastIds = fast.map((x) => x['barang_id']).toSet();
    final slow = semua
        .skip((n - k).clamp(0, n))
        .where((x) => !fastIds.contains(x['barang_id']))
        .toList();
    return _json({
      'data': {
        'periode': p ?? 'semua',
        'fast': fast,
        'slow': slow,
        'jumlah_sedang': (n - fast.length - slow.length).clamp(0, n),
      }
    });
  }

  Future<ResponseBody> _handleLaporanGolonganKhusus(
      int apotekId, String periode, String format) async {
    final rows = await db.customSelect(
      '''SELECT b.id, b.kode, b.nama, b.golongan, b.satuan,
                COALESCE((SELECT SUM(bb.stok) FROM batch_barang bb WHERE bb.barang_id = b.id), 0) AS stok_akhir,
                COALESCE((SELECT SUM(bp.jumlah)
                          FROM baris_penjualan bp
                          JOIN penjualan p ON p.id = bp.penjualan_id
                          WHERE bp.barang_id = b.id AND substr(p.waktu, 1, 7) = ?), 0) AS keluar_penjualan,
                COALESCE((SELECT SUM(bpg.jumlah_diajukan)
                          FROM baris_pengajuan bpg
                          JOIN pengajuan_pengurangan pg ON pg.id = bpg.pengajuan_id
                          JOIN batch_barang bb2 ON bb2.id = bpg.batch_id
                          WHERE bb2.barang_id = b.id AND pg.status = 'disetujui'
                            AND substr(COALESCE(pg.diputuskan_pada, pg.dibuat_pada), 1, 7) = ?), 0) AS keluar_pengurangan,
                COALESCE((SELECT SUM(bpen.jumlah)
                          FROM baris_penerimaan bpen
                          JOIN penerimaan pen ON pen.id = bpen.penerimaan_id
                          WHERE bpen.barang_id = b.id AND substr(pen.tanggal_faktur, 1, 7) = ?), 0) AS masuk
         FROM barang b
         WHERE b.apotek_id = ? AND b.golongan IN ('narkotika', 'psikotropika', 'prekursor')
         ORDER BY b.kode ASC''',
      variables: [
        Variable.withString(periode),
        Variable.withString(periode),
        Variable.withString(periode),
        Variable.withInt(apotekId),
      ],
    ).get();

    final baris = rows.map((r) {
      final akhir = r.read<int>('stok_akhir');
      final masuk = r.read<int>('masuk');
      final keluarPj = r.read<int>('keluar_penjualan');
      final keluarPgj = r.read<int>('keluar_pengurangan');
      final awal = (akhir + keluarPj + keluarPgj - masuk).clamp(0, 999999999);
      return {
        'kode': r.read<String>('kode'),
        'nama': r.read<String>('nama'),
        'golongan': r.read<String>('golongan'),
        'satuan': r.read<String>('satuan'),
        'stok_awal': awal,
        'masuk': masuk,
        'keluar_penjualan': keluarPj,
        'keluar_pengurangan': keluarPgj,
        'stok_akhir': akhir,
      };
    }).toList();

    if (format == 'csv') {
      final buf = StringBuffer(
          'kode,nama,golongan,satuan,stok_awal,masuk,keluar_penjualan,keluar_pengurangan,stok_akhir\n');
      for (final b in baris) {
        buf.writeln(
            '${b['kode']},"${b['nama']}",${b['golongan']},${b['satuan']},${b['stok_awal']},${b['masuk']},${b['keluar_penjualan']},${b['keluar_pengurangan']},${b['stok_akhir']}');
      }
      return ResponseBody.fromString(
        buf.toString(),
        200,
        headers: {
          Headers.contentTypeHeader: ['text/csv; charset=utf-8']
        },
      );
    }

    return _json({
      'data': {
        'periode': periode,
        'catatan': 'Bukan format resmi Dinkes/BPOM',
        'baris': baris,
      }
    });
  }

  Future<ResponseBody> _handleSaldoAwal(
      int apotekId, int userId, Map<String, dynamic> body) async {
    final kas = (body['kas'] as num?)?.toInt() ?? 0;
    final bank = (body['bank'] as num?)?.toInt() ?? 0;
    final utang = (body['utang'] as num?)?.toInt() ?? 0;
    final modal = kas + bank - utang;
    if (kas < 0 || bank < 0 || utang < 0 || (kas == 0 && bank == 0 && utang == 0)) {
      return _galat(400, 'VALIDASI_GAGAL', 'Masukkan nilai saldo awal yang valid.');
    }
    final baris = <BarisJurnalMurni>[
      if (kas > 0) BarisJurnalMurni(akunKode: '1110', debit: kas, kredit: 0),
      if (bank > 0) BarisJurnalMurni(akunKode: '1120', debit: bank, kredit: 0),
      if (utang > 0) BarisJurnalMurni(akunKode: '2110', debit: 0, kredit: utang),
      if (modal > 0)
        BarisJurnalMurni(akunKode: '3110', debit: 0, kredit: modal)
      else if (modal < 0)
        BarisJurnalMurni(akunKode: '3110', debit: modal.abs(), kredit: 0),
    ];
    await _catatJurnalOtomatis(
      apotekId: apotekId,
      userId: userId,
      jenis: 'saldo_awal',
      keterangan: 'Saldo awal kas, bank, dan modal',
      baris: baris,
    );
    return _json({'data': {'status': 'berhasil'}}, 201);
  }

  Future<ResponseBody> _handleBuatSuratPesanan(
      int apotekId, int userId, Map<String, dynamic> body) async {
    final nomor = await db.buatNomorUrut('SP', waktu: _sekarang());
    final pemasokId = (body['pemasok_id'] as num?)?.toInt() ?? 1;
    final golongan = (body['golongan']?.toString() ?? 'umum').trim().toLowerCase();
    final catatan = body['catatan']?.toString().trim();
    final rawBaris = (body['baris'] ?? body['daftar_item']) as List? ?? const [];
    final barisLengkap = <Map<String, dynamic>>[];
    for (final raw in rawBaris) {
      if (raw is! Map) continue;
      final brgId = (raw['barang_id'] as num?)?.toInt();
      final jml = (raw['jumlah'] as num?)?.toInt() ?? 1;
      String nama = raw['nama']?.toString() ?? '';
      String satuan = raw['satuan']?.toString() ?? 'strip';
      if (brgId != null && (nama.isEmpty || satuan.isEmpty)) {
        final brgRows = await db.customSelect(
          'SELECT nama, satuan FROM barang WHERE id = ? AND apotek_id = ?',
          variables: [Variable.withInt(brgId), Variable.withInt(apotekId)],
        ).get();
        if (brgRows.isNotEmpty) {
          nama = brgRows.first.read<String>('nama');
          satuan = brgRows.first.read<String>('satuan');
        }
      }
      barisLengkap.add({
        if (brgId != null) 'barang_id': brgId,
        'nama': nama,
        'satuan': satuan,
        'jumlah': jml,
        'jumlah_diterima': 0,
      });
    }
    final id = await db.customInsert(
      '''INSERT INTO surat_pesanan (apotek_id, nomor, pemasok_id, golongan, catatan, status, daftar_item_json, dibuat_oleh, dibuat_pada)
         VALUES (?, ?, ?, ?, ?, 'menunggu_ttd', ?, ?, ?)''',
      variables: [
        Variable.withInt(apotekId),
        Variable.withString(nomor),
        Variable.withInt(pemasokId),
        Variable.withString(golongan),
        (catatan == null || catatan.isEmpty) ? const Variable<String>(null) : Variable.withString(catatan),
        Variable.withString(jsonEncode(barisLengkap)),
        Variable.withInt(userId),
        Variable.withString(_sekarang().toIso8601String()),
      ],
    );
    await db.catatAuditLokal(
      apotekId: apotekId,
      penggunaId: userId,
      aksi: 'surat_pesanan.buat',
      entitas: 'surat_pesanan',
      entitasId: '$id',
      detail: {'nomor': nomor, 'golongan': golongan, 'jumlah_baris': barisLengkap.length},
    );
    return _json({'data': {'id': id, 'nomor': nomor, 'golongan': golongan, 'status': 'menunggu_ttd'}}, 201);
  }

  Future<ResponseBody> _handleBayarUtang(
      int apotekId, int userId, int id, Map<String, dynamic> body) async {
    final rows = await db.customSelect(
      'SELECT * FROM utang_pemasok WHERE id = ? AND apotek_id = ?',
      variables: [Variable.withInt(id), Variable.withInt(apotekId)],
    ).get();
    if (rows.isEmpty) {
      return _galat(404, 'TIDAK_DITEMUKAN', 'Data utang pemasok tidak ditemukan.');
    }
    final r = rows.first;
    final total = r.read<int>('total');
    final terbayarLama = r.read<int>('terbayar');
    final sisaLama = total - terbayarLama;
    final bayar = (body['jumlah'] as num?)?.toInt() ?? sisaLama;
    if (bayar <= 0) {
      return _galat(400, 'VALIDASI_GAGAL', 'Jumlah pembayaran harus lebih dari 0.');
    }
    if (bayar > sisaLama) {
      return _galat(400, 'VALIDASI_GAGAL', 'Jumlah bayar melebihi sisa utang ($sisaLama).');
    }
    final akunBayar = body['akun_bayar_kode']?.toString() ??
        ((body['cara_bayar']?.toString() == 'tunai') ? '1110' : '1120');
    final terbayarBaru = terbayarLama + bayar;
    final sisaBaru = total - terbayarBaru;
    final statusBaru = sisaBaru <= 0 ? 'lunas' : 'sebagian';
    final nomorFaktur = r.read<String>('nomor_faktur');

    await db.transaction(() async {
      await db.customStatement(
        'UPDATE utang_pemasok SET terbayar = ?, status = ? WHERE id = ? AND apotek_id = ?',
        [terbayarBaru, statusBaru, id, apotekId],
      );
      await _catatJurnalOtomatis(
        apotekId: apotekId,
        userId: userId,
        jenis: 'pembayaran_utang',
        keterangan: 'Pembayaran utang faktur $nomorFaktur',
        baris: [
          BarisJurnalMurni(akunKode: '2110', debit: bayar, kredit: 0),
          BarisJurnalMurni(akunKode: akunBayar, debit: 0, kredit: bayar),
        ],
      );
      await db.catatAuditLokal(
        apotekId: apotekId,
        penggunaId: userId,
        aksi: 'utang.bayar',
        entitas: 'utang_pemasok',
        entitasId: '$id',
        detail: {'nomor_faktur': nomorFaktur, 'jumlah': bayar, 'status': statusBaru},
      );
    });
    return _json({
      'data': {
        'id': id,
        'nomor_faktur': nomorFaktur,
        'terbayar': terbayarBaru,
        'sisa': sisaBaru,
        'status': statusBaru,
      }
    });
  }

  Future<ResponseBody> _handleDaftarPengeluaranLain(int apotekId) async {
    final rows = await db.customSelect(
      '''SELECT pl.*, a.nama AS kategori_nama, u.nama_lengkap AS dibuat_oleh_nama
         FROM pengeluaran_lain pl
         LEFT JOIN akun a ON a.apotek_id = pl.apotek_id AND a.kode = pl.kategori_akun_kode
         LEFT JOIN pengguna u ON u.id = pl.dibuat_oleh
         WHERE pl.apotek_id = ?
         ORDER BY pl.tanggal DESC, pl.id DESC
         LIMIT 100''',
      variables: [Variable.withInt(apotekId)],
    ).get();
    return _json({
      'data': rows
          .map((r) => {
                'id': r.read<int>('id'),
                'tanggal': r.read<String>('tanggal'),
                'kategori_akun_kode': r.read<String>('kategori_akun_kode'),
                'kategori_nama': r.readNullable<String>('kategori_nama') ?? r.read<String>('kategori_akun_kode'),
                'jumlah': r.read<int>('jumlah'),
                'akun_bayar_kode': r.read<String>('akun_bayar_kode'),
                'keterangan': r.read<String>('keterangan'),
                'lampiran_id': r.readNullable<String>('lampiran_id'),
                'jurnal_id': r.readNullable<int>('jurnal_id'),
                'dibuat_oleh_nama': r.readNullable<String>('dibuat_oleh_nama'),
                'dibuat_pada': r.read<String>('dibuat_pada'),
              })
          .toList()
    });
  }

  Future<ResponseBody> _handleCatatPengeluaranLain(
    int apotekId,
    int userId,
    Map<String, dynamic> body,
  ) async {
    const kategoriValid = {'5210', '5220', '5230', '5240', '5250', '5290'};
    final kat = (body['kategori_akun_kode']?.toString() ?? '').trim();
    if (!kategoriValid.contains(kat)) {
      return _galat(400, 'VALIDASI_GAGAL', 'Kategori pengeluaran tidak valid.');
    }
    final jumlah = (body['jumlah'] as num?)?.toInt() ?? 0;
    if (jumlah <= 0) {
      return _galat(400, 'VALIDASI_GAGAL', 'Jumlah pengeluaran harus lebih dari 0.');
    }
    final akunBayar = (body['akun_bayar_kode']?.toString() ?? '1110').trim();
    if (akunBayar != '1110' && akunBayar != '1120') {
      return _galat(400, 'VALIDASI_GAGAL', 'Sumber pembayaran harus Kas (1110) atau Bank (1120).');
    }
    final keterangan = (body['keterangan']?.toString() ?? '').trim();
    if (keterangan.length < 3) {
      return _galat(400, 'VALIDASI_GAGAL', 'Keterangan pengeluaran minimal 3 karakter.');
    }
    final tanggal = (body['tanggal']?.toString().trim().isNotEmpty ?? false)
        ? body['tanggal'].toString().trim().substring(0, 10)
        : _hariIni();
    final lampiranId = body['lampiran_id']?.toString().trim();
    final nowIso = _sekarang().toIso8601String();

    final id = await db.transaction(() async {
      await _catatJurnalOtomatis(
        apotekId: apotekId,
        userId: userId,
        jenis: 'manual',
        keterangan: 'Pengeluaran: $keterangan',
        baris: [
          BarisJurnalMurni(akunKode: kat, debit: jumlah, kredit: 0),
          BarisJurnalMurni(akunKode: akunBayar, debit: 0, kredit: jumlah),
        ],
      );
      final plId = await db.customInsert(
        '''INSERT INTO pengeluaran_lain
           (apotek_id, tanggal, kategori_akun_kode, jumlah, akun_bayar_kode, keterangan, lampiran_id, dibuat_oleh, dibuat_pada)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)''',
        variables: [
          Variable.withInt(apotekId),
          Variable.withString(tanggal),
          Variable.withString(kat),
          Variable.withInt(jumlah),
          Variable.withString(akunBayar),
          Variable.withString(keterangan),
          (lampiranId == null || lampiranId.isEmpty) ? const Variable<String>(null) : Variable.withString(lampiranId),
          Variable.withInt(userId),
          Variable.withString(nowIso),
        ],
      );
      await db.catatAuditLokal(
        apotekId: apotekId,
        penggunaId: userId,
        aksi: 'pengeluaran.catat',
        entitas: 'pengeluaran_lain',
        entitasId: '$plId',
        detail: {
          'kategori_akun_kode': kat,
          'jumlah': jumlah,
          'akun_bayar_kode': akunBayar,
          'keterangan': keterangan,
        },
      );
      return plId;
    });

    return _json({
      'data': {
        'id': id,
        'tanggal': tanggal,
        'kategori_akun_kode': kat,
        'jumlah': jumlah,
        'akun_bayar_kode': akunBayar,
        'keterangan': keterangan,
      }
    }, 201);
  }

  Future<ResponseBody> _handleHapusDataContoh(
      int apotekId, int userId, Map<String, dynamic> body) async {
    if ('${body['konfirmasi']}'.trim() != 'HAPUS') {
      return _galat(400, 'VALIDASI_GAGAL', 'Ketik HAPUS untuk mengonfirmasi penghapusan data contoh.');
    }
    await db.transaction(() async {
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
      ];
      for (final t in tabelHapus) {
        await db.customStatement('DELETE FROM $t WHERE apotek_id = ?', [apotekId]);
      }
      await db.customStatement(
        "DELETE FROM pengguna WHERE apotek_id = ? AND peran <> 'pemilik'",
        [apotekId],
      );
      await db.catatAuditLokal(
        apotekId: apotekId,
        penggunaId: userId,
        aksi: 'pengaturan.hapus_data_contoh',
        entitas: 'apotek',
        entitasId: '$apotekId',
      );
    });
    return _json({'data': {'status': 'berhasil'}});
  }

  Future<ResponseBody> _handleJurnalManual(int apotekId, int userId, Map<String, dynamic> body) async {
    final barisRaw = ((body['baris'] as List?) ?? const []).cast<Map<String, dynamic>>();
    final baris = barisRaw
        .map((b) => BarisJurnalMurni(
              akunKode: '${b['akun_kode']}',
              debit: (b['debit'] as num).toInt(),
              kredit: (b['kredit'] as num).toInt(),
            ))
        .toList();
    if (!apakahJurnalSeimbang(baris)) {
      return _galat(400, 'JURNAL_TIDAK_SEIMBANG', 'Total debit harus sama dengan total kredit.');
    }
    await _catatJurnalOtomatis(
      apotekId: apotekId,
      userId: userId,
      jenis: '${body['jenis'] ?? 'manual'}',
      keterangan: '${body['keterangan'] ?? 'Jurnal manual'}',
      baris: baris,
    );
    return _json({'data': {'status': 'berhasil'}}, 201);
  }

  Future<
      ({
        bool statusPkp,
        String? npwp,
        String? namaPkp,
        bool hargaTermasukPpn,
        int tarifPpnPersen,
        int dppPembilang,
        int dppPenyebut,
        String tanggalBerlakuPpn,
        bool pphFinalAktif,
        String bentukUsaha,
        String? namaApj,
        String? nomorSipa,
      })> _ambilPengaturanPajak(int apotekId) async {
    final rows = await db.customSelect(
      'SELECT * FROM pengaturan_apotek WHERE apotek_id = ?',
      variables: [Variable.withInt(apotekId)],
    ).get();
    if (rows.isEmpty) {
      return (
        statusPkp: false,
        npwp: null,
        namaPkp: null,
        hargaTermasukPpn: true,
        tarifPpnPersen: 12,
        dppPembilang: 11,
        dppPenyebut: 12,
        tanggalBerlakuPpn: '2025-01-01',
        pphFinalAktif: true,
        bentukUsaha: 'pt_perorangan',
        namaApj: null,
        nomorSipa: null,
      );
    }
    final r = rows.first;
    return (
      statusPkp: (r.readNullable<int>('status_pkp') ?? 0) == 1,
      npwp: r.readNullable<String>('npwp'),
      namaPkp: r.readNullable<String>('nama_pkp'),
      hargaTermasukPpn: (r.readNullable<int>('harga_termasuk_ppn') ?? 1) == 1,
      tarifPpnPersen: r.readNullable<int>('tarif_ppn_persen') ?? 12,
      dppPembilang: r.readNullable<int>('dpp_pembilang') ?? 11,
      dppPenyebut: r.readNullable<int>('dpp_penyebut') ?? 12,
      tanggalBerlakuPpn: r.readNullable<String>('tanggal_berlaku_ppn') ?? '2025-01-01',
      pphFinalAktif: (r.readNullable<int>('pph_final_aktif') ?? 1) == 1,
      bentukUsaha: r.readNullable<String>('bentuk_usaha') ?? 'pt_perorangan',
      namaApj: r.readNullable<String>('nama_apj'),
      nomorSipa: r.readNullable<String>('nomor_sipa'),
    );
  }

  Future<ResponseBody> _handleLaporanPajak(int apotekId, String periode) async {
    final pajak = await _ambilPengaturanPajak(apotekId);
    final tahun = periode.length >= 4 ? periode.substring(0, 4) : '${_sekarang().year}';

    // Agregasi PPN Keluaran dari tabel penjualan periode ini
    final pjRow = (await db.customSelect(
      '''SELECT COALESCE(SUM(total), 0) AS total_bruto,
                COALESCE(SUM(total - ppn_nominal), 0) AS omzet_neto,
                COALESCE(SUM(dpp_nilai_lain), 0) AS total_dpp,
                COALESCE(SUM(ppn_nominal), 0) AS total_ppn_keluaran,
                COUNT(*) AS jumlah_transaksi
         FROM penjualan
         WHERE apotek_id = ? AND substr(waktu, 1, 7) = ?''',
      variables: [Variable.withInt(apotekId), Variable.withString(periode)],
    ).get()).first;
    final omzetNeto = pjRow.read<int>('omzet_neto');
    final totalDpp = pjRow.read<int>('total_dpp');
    final ppnKeluaran = pjRow.read<int>('total_ppn_keluaran');
    final jumlahTrx = pjRow.read<int>('jumlah_transaksi');

    // Agregasi PPN Masukan dari penerimaan PO periode ini
    final poRow = (await db.customSelect(
      '''SELECT COALESCE(SUM(ppn_masukan), 0) AS total_ppn_masukan,
                COUNT(*) AS jumlah_faktur
         FROM penerimaan
         WHERE apotek_id = ? AND substr(waktu, 1, 7) = ?''',
      variables: [Variable.withInt(apotekId), Variable.withString(periode)],
    ).get()).first;
    final ppnMasukan = poRow.read<int>('total_ppn_masukan');
    final jumlahFaktur = poRow.read<int>('jumlah_faktur');

    final selisihPpn = ppnKeluaran - ppnMasukan;
    final ppnKurangBayar = selisihPpn > 0 ? selisihPpn : 0;
    final ppnLebihBayar = selisihPpn < 0 ? -selisihPpn : 0;

    // Cek apakah jurnal kompensasi PPN & PPh Final sudah diposting untuk periode ini
    final kompRows = await db.customSelect(
      "SELECT id FROM jurnal WHERE apotek_id = ? AND periode = ? AND jenis = 'kompensasi_ppn'",
      variables: [Variable.withInt(apotekId), Variable.withString(periode)],
    ).get();
    final pphRows = await db.customSelect(
      "SELECT id FROM jurnal WHERE apotek_id = ? AND periode = ? AND jenis = 'pph_final'",
      variables: [Variable.withInt(apotekId), Variable.withString(periode)],
    ).get();

    // Hitung omzet kumulatif tahun berjalan sebelum periode ini (untuk ambang Rp 500 jt OP)
    final kumRow = (await db.customSelect(
      '''SELECT COALESCE(SUM(total - ppn_nominal), 0) AS omzet_sebelum
         FROM penjualan
         WHERE apotek_id = ? AND substr(waktu, 1, 4) = ? AND substr(waktu, 1, 7) < ?''',
      variables: [
        Variable.withInt(apotekId),
        Variable.withString(tahun),
        Variable.withString(periode),
      ],
    ).get()).first;
    final omzetSebelum = kumRow.read<int>('omzet_sebelum');

    final tglAcuanPeriode = akhirBulanDariPeriode(periode);
    final tarifPpnAktif = await _ambilTarifAktif(apotekId, 'ppn', tglAcuanPeriode);
    final tarifPphAktif = await _ambilTarifAktif(apotekId, 'pph_final', tglAcuanPeriode);

    final pphFinal = hitungPphFinalBulanan(
      aktif: pajak.pphFinalAktif,
      bentukUsaha: pajak.bentukUsaha,
      omzetBulanIni: omzetNeto,
      omzetKumulatifSebelumBulanIni: omzetSebelum,
      tarifPersen: tarifPphAktif.tarifPersen,
      batasBebasTahunanOp: tarifPphAktif.batasBebasTahunanOp ?? 0,
      batasOmzetUmkm: tarifPphAktif.batasOmzetUmkm ?? batasOmzetUmkmAcuanBawaan,
    );

    final pemb = tarifPpnAktif.dppPembilang ?? dppPembilangAcuanBawaan;
    final peny = tarifPpnAktif.dppPenyebut ?? dppPenyebutAcuanBawaan;

    return _json({
      'data': {
        'periode': periode,
        'status_pkp': pajak.statusPkp,
        'npwp': pajak.npwp ?? '',
        'nama_pkp': pajak.namaPkp ?? '',
        'tarif_ppn_persen': tarifPpnAktif.tarifPersen,
        'dpp_pembilang': pemb,
        'dpp_penyebut': peny,
        'dasar_hukum_ppn': formatRingkasanTarifPpn(
          tarifPersen: tarifPpnAktif.tarifPersen,
          dppPembilang: pemb,
          dppPenyebut: peny,
          dasarHukum: tarifPpnAktif.dasarHukum,
        ),
        'dasar_hukum_pph':
            '${tarifPphAktif.dasarHukum} (PPh Final UMKM ${formatPersenRingkas(tarifPphAktif.tarifPersen)})',
        'ppn': {
          'jumlah_transaksi': jumlahTrx,
          'jumlah_faktur_masukan': jumlahFaktur,
          'omzet_kena_ppn': omzetNeto,
          'dpp_nilai_lain': totalDpp,
          'ppn_keluaran': ppnKeluaran,
          'ppn_masukan': ppnMasukan,
          'ppn_kurang_bayar': ppnKurangBayar,
          'ppn_lebih_bayar': ppnLebihBayar,
          'sudah_dikompensasi': kompRows.isNotEmpty,
        },
        'pph_final': {
          ...pphFinal.toJson(),
          'sudah_dijurnal': pphRows.isNotEmpty,
        },
      }
    });
  }

  Future<ResponseBody> _handleKompensasiPpn(int apotekId, int userId, String periode) async {
    final ada = await db.customSelect(
      "SELECT id FROM jurnal WHERE apotek_id = ? AND periode = ? AND jenis = 'kompensasi_ppn'",
      variables: [Variable.withInt(apotekId), Variable.withString(periode)],
    ).get();
    if (ada.isNotEmpty) {
      return _galat(409, 'SUDAH_DIKOMPENSASI', 'Kompensasi PPN periode $periode sudah dicatat.');
    }
    final pjRow = (await db.customSelect(
      "SELECT COALESCE(SUM(ppn_nominal), 0) AS k FROM penjualan WHERE apotek_id = ? AND substr(waktu, 1, 7) = ?",
      variables: [Variable.withInt(apotekId), Variable.withString(periode)],
    ).get()).first;
    final poRow = (await db.customSelect(
      "SELECT COALESCE(SUM(ppn_masukan), 0) AS m FROM penerimaan WHERE apotek_id = ? AND substr(waktu, 1, 7) = ?",
      variables: [Variable.withInt(apotekId), Variable.withString(periode)],
    ).get()).first;
    final ppnKeluaran = pjRow.read<int>('k');
    final ppnMasukan = poRow.read<int>('m');
    final baris = buatBarisJurnalKompensasiPpn(
      ppnKeluaran: ppnKeluaran,
      ppnMasukan: ppnMasukan,
    );
    if (baris.isEmpty) {
      return _galat(400, 'TIDAK_ADA_PPN', 'Tidak ada PPN Keluaran untuk dikompensasi pada $periode.');
    }
    final tglAkhir = akhirBulanDariPeriode(periode);
    final noJu = await db.buatNomorUrut('JU', waktu: DateTime.parse(tglAkhir));
    final jId = await db.customInsert(
      'INSERT INTO jurnal (uuid, apotek_id, nomor, tanggal, periode, jenis, keterangan, dibuat_oleh) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
      variables: [
        Variable.withString(_uuid.v4()),
        Variable.withInt(apotekId),
        Variable.withString(noJu),
        Variable.withString(tglAkhir),
        Variable.withString(periode),
        Variable.withString('kompensasi_ppn'),
        Variable.withString('Kompensasi PPN Masa $periode'),
        Variable.withInt(userId),
      ],
    );
    for (final b in baris) {
      await db.customInsert(
        'INSERT INTO baris_jurnal (apotek_id, jurnal_id, akun_kode, debit, kredit) VALUES (?, ?, ?, ?, ?)',
        variables: [
          Variable.withInt(apotekId),
          Variable.withInt(jId),
          Variable.withString(b.akunKode),
          Variable.withInt(b.debit),
          Variable.withInt(b.kredit),
        ],
      );
    }
    return _json({'data': {'status': 'berhasil', 'periode': periode}}, 201);
  }

  Future<ResponseBody> _handleJurnalPphFinal(int apotekId, int userId, String periode) async {
    final ada = await db.customSelect(
      "SELECT id FROM jurnal WHERE apotek_id = ? AND periode = ? AND jenis = 'pph_final'",
      variables: [Variable.withInt(apotekId), Variable.withString(periode)],
    ).get();
    if (ada.isNotEmpty) {
      return _galat(409, 'SUDAH_DIJURNAL', 'PPh Final UMKM periode $periode sudah dicatat.');
    }
    final lapRes = await _handleLaporanPajak(apotekId, periode);
    final lapBytes = await lapRes.stream.fold<List<int>>([], (a, b) => a..addAll(b));
    final lapData = (jsonDecode(utf8.decode(lapBytes)) as Map<String, dynamic>)['data'] as Map<String, dynamic>;
    final pph = ((lapData['pph_final'] as Map)['pph_terutang'] as num).toInt();
    final baris = buatBarisJurnalPphFinal(nominal: pph);
    if (baris.isEmpty) {
      return _galat(400, 'PPH_NOL', 'PPh Final terutang periode $periode bernilai Rp 0.');
    }
    final tarifPphStr = formatPersenRingkas(((lapData['pph_final'] as Map)['tarif_persen'] as num?) ?? tarifPphAcuanBawaan);
    final dasarPphStr = (lapData['dasar_hukum_pph'] ?? dasarHukumPphAcuanBawaan).toString();
    final tglAkhir = akhirBulanDariPeriode(periode);
    final noJu = await db.buatNomorUrut('JU', waktu: DateTime.parse(tglAkhir));
    final jId = await db.customInsert(
      'INSERT INTO jurnal (uuid, apotek_id, nomor, tanggal, periode, jenis, keterangan, dibuat_oleh) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
      variables: [
        Variable.withString(_uuid.v4()),
        Variable.withInt(apotekId),
        Variable.withString(noJu),
        Variable.withString(tglAkhir),
        Variable.withString(periode),
        Variable.withString('pph_final'),
        Variable.withString('PPh Final UMKM $tarifPphStr Masa $periode ($dasarPphStr)'),
        Variable.withInt(userId),
      ],
    );
    for (final b in baris) {
      await db.customInsert(
        'INSERT INTO baris_jurnal (apotek_id, jurnal_id, akun_kode, debit, kredit) VALUES (?, ?, ?, ?, ?)',
        variables: [
          Variable.withInt(apotekId),
          Variable.withInt(jId),
          Variable.withString(b.akunKode),
          Variable.withInt(b.debit),
          Variable.withInt(b.kredit),
        ],
      );
    }
    return _json({'data': {'status': 'berhasil', 'periode': periode, 'pph_terutang': pph}}, 201);
  }

  Future<({
    int? id,
    String jenis,
    double tarifPersen,
    int? dppPembilang,
    int? dppPenyebut,
    int? batasBebasTahunanOp,
    int? batasOmzetUmkm,
    String berlakuMulai,
    String dasarHukum,
    String? catatan,
  })> _ambilTarifAktif(int apotekId, String jenis, String tanggalYmd) async {
    final rows = await db.customSelect(
      '''SELECT id, jenis, tarif_persen, dpp_pembilang, dpp_penyebut,
                batas_bebas_tahunan_op, batas_omzet_umkm, berlaku_mulai, dasar_hukum, catatan
         FROM tarif_pajak
         WHERE apotek_id = ? AND jenis = ? AND berlaku_mulai <= ?
         ORDER BY berlaku_mulai DESC
         LIMIT 1''',
      variables: [
        Variable.withInt(apotekId),
        Variable.withString(jenis),
        Variable.withString(tanggalYmd),
      ],
    ).get();
    if (rows.isNotEmpty) {
      final r = rows.first;
      return (
        id: r.read<int>('id'),
        jenis: r.read<String>('jenis'),
        tarifPersen: r.read<double>('tarif_persen'),
        dppPembilang: r.readNullable<int>('dpp_pembilang'),
        dppPenyebut: r.readNullable<int>('dpp_penyebut'),
        batasBebasTahunanOp: r.readNullable<int>('batas_bebas_tahunan_op'),
        batasOmzetUmkm: r.readNullable<int>('batas_omzet_umkm'),
        berlakuMulai: r.read<String>('berlaku_mulai'),
        dasarHukum: r.read<String>('dasar_hukum'),
        catatan: r.readNullable<String>('catatan'),
      );
    }
    if (jenis == 'ppn') {
      return (
        id: null,
        jenis: 'ppn',
        tarifPersen: tarifPpnAcuanBawaan,
        dppPembilang: dppPembilangAcuanBawaan,
        dppPenyebut: dppPenyebutAcuanBawaan,
        batasBebasTahunanOp: null,
        batasOmzetUmkm: null,
        berlakuMulai: '2025-01-01',
        dasarHukum: dasarHukumPpnAcuanBawaan,
        catatan: null,
      );
    }
    return (
      id: null,
      jenis: 'pph_final',
      tarifPersen: tarifPphAcuanBawaan,
      dppPembilang: null,
      dppPenyebut: null,
      batasBebasTahunanOp: batasBebasOpAcuanBawaan,
      batasOmzetUmkm: batasOmzetUmkmAcuanBawaan,
      berlakuMulai: '2026-01-01',
      dasarHukum: dasarHukumPphAcuanBawaan,
      catatan: null,
    );
  }

  Future<ResponseBody?> _validasiTarifPajakLokal(
    int apotekId,
    Map<String, dynamic> body, {
    int? abaikanId,
  }) async {
    final jenis = (body['jenis'] ?? '').toString().trim();
    if (jenis != 'ppn' && jenis != 'pph_final') {
      return _galat(400, 'VALIDASI_GAGAL', 'Jenis tarif harus ppn atau pph_final.');
    }
    final tarif = (body['tarif_persen'] as num?)?.toDouble();
    if (tarif == null || tarif < 0 || (jenis == 'ppn' && tarif > 25) || (jenis == 'pph_final' && tarif > 5)) {
      return _galat(
        400,
        'VALIDASI_GAGAL',
        jenis == 'ppn' ? 'Tarif PPN harus antara 0% sampai 25%.' : 'Tarif PPh Final harus antara 0% sampai 5%.',
      );
    }
    if (jenis == 'ppn') {
      final pemb = (body['dpp_pembilang'] as num?)?.toInt() ?? 1;
      final peny = (body['dpp_penyebut'] as num?)?.toInt() ?? 1;
      if (peny <= 0 || pemb <= 0 || pemb > peny) {
        return _galat(400, 'VALIDASI_GAGAL', 'Pembilang DPP harus > 0 dan tidak melebihi penyebut.');
      }
    }
    final berlakuMulai = (body['berlaku_mulai'] ?? '').toString().trim();
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(berlakuMulai)) {
      return _galat(400, 'VALIDASI_GAGAL', 'Format tanggal berlaku mulai harus YYYY-MM-DD.');
    }
    final dasarHukum = (body['dasar_hukum'] ?? '').toString().trim();
    if (dasarHukum.length < 2) {
      return _galat(400, 'VALIDASI_GAGAL', 'Dasar hukum wajib diisi (minimal 2 karakter).');
    }
    // Cek periode ditutup
    final periode = berlakuMulai.substring(0, 7);
    final tutupRows = await db.customSelect(
      "SELECT periode FROM periode_akuntansi WHERE apotek_id = ? AND status = 'ditutup' AND periode >= ? LIMIT 1",
      variables: [Variable.withInt(apotekId), Variable.withString(periode)],
    ).get();
    if (tutupRows.isNotEmpty) {
      return _galat(
        409,
        'PERIODE_DITUTUP',
        'Tanggal berlaku $berlakuMulai berada pada atau sebelum periode yang sudah ditutup (${tutupRows.first.read<String>('periode')}).',
      );
    }
    // Cek duplikat tanggal per jenis
    final dupRows = abaikanId == null
        ? await db.customSelect(
            'SELECT id FROM tarif_pajak WHERE apotek_id = ? AND jenis = ? AND berlaku_mulai = ?',
            variables: [
              Variable.withInt(apotekId),
              Variable.withString(jenis),
              Variable.withString(berlakuMulai),
            ],
          ).get()
        : await db.customSelect(
            'SELECT id FROM tarif_pajak WHERE apotek_id = ? AND jenis = ? AND berlaku_mulai = ? AND id <> ?',
            variables: [
              Variable.withInt(apotekId),
              Variable.withString(jenis),
              Variable.withString(berlakuMulai),
              Variable.withInt(abaikanId),
            ],
          ).get();
    if (dupRows.isNotEmpty) {
      return _galat(
        409,
        'DUPLIKAT',
        'Sudah ada tarif ${jenis.toUpperCase()} untuk tanggal mulai $berlakuMulai.',
      );
    }
    return null;
  }

  Future<ResponseBody> _handleDaftarTarifPajak(int apotekId) async {
    final hariIni = _hariIni();
    final rows = await db.customSelect(
      '''SELECT id, jenis, tarif_persen, dpp_pembilang, dpp_penyebut,
                batas_bebas_tahunan_op, batas_omzet_umkm, berlaku_mulai, dasar_hukum, catatan, dibuat_pada
         FROM tarif_pajak
         WHERE apotek_id = ?
         ORDER BY jenis ASC, berlaku_mulai DESC''',
      variables: [Variable.withInt(apotekId)],
    ).get();
    final aktifPpn = await _ambilTarifAktif(apotekId, 'ppn', hariIni);
    final aktifPph = await _ambilTarifAktif(apotekId, 'pph_final', hariIni);

    Map<String, dynamic> mapAktif(
      ({
        int? id,
        String jenis,
        double tarifPersen,
        int? dppPembilang,
        int? dppPenyebut,
        int? batasBebasTahunanOp,
        int? batasOmzetUmkm,
        String berlakuMulai,
        String dasarHukum,
        String? catatan,
      }) t,
    ) =>
        {
          'id': t.id,
          'jenis': t.jenis,
          'tarif_persen': t.tarifPersen,
          'dpp_pembilang': t.dppPembilang,
          'dpp_penyebut': t.dppPenyebut,
          'batas_bebas_tahunan_op': t.batasBebasTahunanOp,
          'batas_omzet_umkm': t.batasOmzetUmkm,
          'berlaku_mulai': t.berlakuMulai,
          'dasar_hukum': t.dasarHukum,
          'catatan': t.catatan,
        };

    return _json({
      'data': {
        'tanggal_acuan': hariIni,
        'aktif_ppn': mapAktif(aktifPpn),
        'aktif_pph_final': mapAktif(aktifPph),
        'riwayat': rows.map((r) {
          final tgl = r.read<String>('berlaku_mulai');
          return {
            'id': r.read<int>('id'),
            'jenis': r.read<String>('jenis'),
            'tarif_persen': r.read<double>('tarif_persen'),
            'dpp_pembilang': r.readNullable<int>('dpp_pembilang'),
            'dpp_penyebut': r.readNullable<int>('dpp_penyebut'),
            'batas_bebas_tahunan_op': r.readNullable<int>('batas_bebas_tahunan_op'),
            'batas_omzet_umkm': r.readNullable<int>('batas_omzet_umkm'),
            'berlaku_mulai': tgl,
            'dasar_hukum': r.read<String>('dasar_hukum'),
            'catatan': r.readNullable<String>('catatan'),
            'bisa_diubah': tgl.compareTo(hariIni) > 0,
            'dibuat_pada': r.read<String>('dibuat_pada'),
          };
        }).toList(),
      }
    });
  }

  Future<ResponseBody> _handleTambahTarifPajak(
    int apotekId,
    int userId,
    Map<String, dynamic> body,
  ) async {
    final err = await _validasiTarifPajakLokal(apotekId, body);
    if (err != null) return err;

    final jenis = body['jenis'].toString().trim();
    final tarif = (body['tarif_persen'] as num).toDouble();
    final pemb = jenis == 'ppn' ? ((body['dpp_pembilang'] as num?)?.toInt() ?? 1) : 1;
    final peny = jenis == 'ppn' ? ((body['dpp_penyebut'] as num?)?.toInt() ?? 1) : 1;
    final batasOp = jenis == 'pph_final'
        ? ((body['batas_bebas_tahunan_op'] as num?)?.toInt() ?? 0)
        : batasBebasOpAcuanBawaan;
    final batasUmkm = jenis == 'pph_final'
        ? ((body['batas_omzet_umkm'] as num?)?.toInt() ?? batasOmzetUmkmAcuanBawaan)
        : batasOmzetUmkmAcuanBawaan;
    final berlakuMulai = body['berlaku_mulai'].toString().trim();
    final dasarHukum = body['dasar_hukum'].toString().trim();
    final catatan = body['catatan']?.toString().trim();
    final nowIso = _sekarang().toIso8601String();

    final id = await db.customInsert(
      '''INSERT INTO tarif_pajak
         (apotek_id, jenis, tarif_persen, dpp_pembilang, dpp_penyebut,
          batas_bebas_tahunan_op, batas_omzet_umkm, berlaku_mulai, dasar_hukum, catatan, dibuat_oleh, dibuat_pada)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)''',
      variables: [
        Variable.withInt(apotekId),
        Variable.withString(jenis),
        Variable.withReal(tarif),
        Variable.withInt(pemb),
        Variable.withInt(peny),
        Variable.withInt(batasOp),
        Variable.withInt(batasUmkm),
        Variable.withString(berlakuMulai),
        Variable.withString(dasarHukum),
        catatan == null || catatan.isEmpty ? const Variable<String>(null) : Variable.withString(catatan),
        Variable.withInt(userId),
        Variable.withString(nowIso),
      ],
    );
    await db.catatAuditLokal(
      apotekId: apotekId,
      penggunaId: userId,
      aksi: 'pajak.tambah_tarif',
      entitas: 'tarif_pajak',
      entitasId: '$id',
      detail: body,
      waktu: _sekarang(),
    );
    return _json({'data': {'id': id, ...body}}, 201);
  }

  Future<ResponseBody> _handleUbahTarifPajak(
    int apotekId,
    int userId,
    int id,
    Map<String, dynamic> body,
  ) async {
    final hariIni = _hariIni();
    final lama = await db.customSelect(
      'SELECT berlaku_mulai FROM tarif_pajak WHERE id = ? AND apotek_id = ?',
      variables: [Variable.withInt(id), Variable.withInt(apotekId)],
    ).get();
    if (lama.isEmpty) return _galat(404, 'TIDAK_DITEMUKAN', 'Tarif pajak tidak ditemukan.');
    final tglLama = lama.first.read<String>('berlaku_mulai');
    if (tglLama.compareTo(hariIni) <= 0) {
      return _galat(
        400,
        'VALIDASI_GAGAL',
        'Tarif yang sudah berlaku tidak boleh diubah. Tambahkan tarif baru dengan tanggal berlaku baru.',
      );
    }
    final err = await _validasiTarifPajakLokal(apotekId, body, abaikanId: id);
    if (err != null) return err;

    final jenis = body['jenis'].toString().trim();
    final tarif = (body['tarif_persen'] as num).toDouble();
    final pemb = jenis == 'ppn' ? ((body['dpp_pembilang'] as num?)?.toInt() ?? 1) : 1;
    final peny = jenis == 'ppn' ? ((body['dpp_penyebut'] as num?)?.toInt() ?? 1) : 1;
    final batasOp = jenis == 'pph_final'
        ? ((body['batas_bebas_tahunan_op'] as num?)?.toInt() ?? 0)
        : batasBebasOpAcuanBawaan;
    final batasUmkm = jenis == 'pph_final'
        ? ((body['batas_omzet_umkm'] as num?)?.toInt() ?? batasOmzetUmkmAcuanBawaan)
        : batasOmzetUmkmAcuanBawaan;
    final berlakuMulai = body['berlaku_mulai'].toString().trim();
    final dasarHukum = body['dasar_hukum'].toString().trim();
    final catatan = body['catatan']?.toString().trim();

    await db.customStatement(
      '''UPDATE tarif_pajak
         SET jenis = ?, tarif_persen = ?, dpp_pembilang = ?, dpp_penyebut = ?,
             batas_bebas_tahunan_op = ?, batas_omzet_umkm = ?,
             berlaku_mulai = ?, dasar_hukum = ?, catatan = ?
         WHERE id = ? AND apotek_id = ?''',
      [jenis, tarif, pemb, peny, batasOp, batasUmkm, berlakuMulai, dasarHukum, catatan, id, apotekId],
    );
    await db.catatAuditLokal(
      apotekId: apotekId,
      penggunaId: userId,
      aksi: 'pajak.ubah_tarif',
      entitas: 'tarif_pajak',
      entitasId: '$id',
      detail: body,
      waktu: _sekarang(),
    );
    return _json({'data': {'id': id, ...body}});
  }

  Future<ResponseBody> _handleHapusTarifPajak(int apotekId, int userId, int id) async {
    final hariIni = _hariIni();
    final lama = await db.customSelect(
      'SELECT berlaku_mulai, jenis FROM tarif_pajak WHERE id = ? AND apotek_id = ?',
      variables: [Variable.withInt(id), Variable.withInt(apotekId)],
    ).get();
    if (lama.isEmpty) return _galat(404, 'TIDAK_DITEMUKAN', 'Tarif pajak tidak ditemukan.');
    final tglLama = lama.first.read<String>('berlaku_mulai');
    if (tglLama.compareTo(hariIni) <= 0) {
      return _galat(
        400,
        'VALIDASI_GAGAL',
        'Tarif yang sudah atau sedang berlaku tidak boleh dihapus demi keutuhan riwayat pajak.',
      );
    }
    await db.customStatement('DELETE FROM tarif_pajak WHERE id = ? AND apotek_id = ?', [id, apotekId]);
    await db.catatAuditLokal(
      apotekId: apotekId,
      penggunaId: userId,
      aksi: 'pajak.hapus_tarif',
      entitas: 'tarif_pajak',
      entitasId: '$id',
      detail: {'berlaku_mulai': tglLama, 'jenis': lama.first.read<String>('jenis')},
      waktu: _sekarang(),
    );
    return _json({'data': {'status': 'dihapus', 'id': id}});
  }

  Future<ResponseBody> _handleKembalikanTarifBawaan(int apotekId, int userId) async {
    final hariIni = _hariIni();
    final periode = hariIni.substring(0, 7);
    final tutup = await db.customSelect(
      "SELECT periode FROM periode_akuntansi WHERE apotek_id = ? AND status = 'ditutup' AND periode >= ? LIMIT 1",
      variables: [Variable.withInt(apotekId), Variable.withString(periode)],
    ).get();
    if (tutup.isNotEmpty) {
      return _galat(409, 'PERIODE_DITUTUP', 'Periode $periode sudah ditutup.');
    }
    final nowIso = _sekarang().toIso8601String();
    await db.customStatement(
      '''INSERT INTO tarif_pajak (apotek_id, jenis, tarif_persen, dpp_pembilang, dpp_penyebut, berlaku_mulai, dasar_hukum, catatan, dibuat_oleh, dibuat_pada)
         VALUES (?, 'ppn', ?, ?, ?, ?, ?, 'Dikembalikan ke acuan bawaan', ?, ?)
         ON CONFLICT(apotek_id, jenis, berlaku_mulai) DO UPDATE SET
           tarif_persen = excluded.tarif_persen, dpp_pembilang = excluded.dpp_pembilang,
           dpp_penyebut = excluded.dpp_penyebut, dasar_hukum = excluded.dasar_hukum, catatan = excluded.catatan''',
      [apotekId, tarifPpnAcuanBawaan, dppPembilangAcuanBawaan, dppPenyebutAcuanBawaan, hariIni, dasarHukumPpnAcuanBawaan, userId, nowIso],
    );
    await db.customStatement(
      '''INSERT INTO tarif_pajak (apotek_id, jenis, tarif_persen, batas_bebas_tahunan_op, batas_omzet_umkm, berlaku_mulai, dasar_hukum, catatan, dibuat_oleh, dibuat_pada)
         VALUES (?, 'pph_final', ?, ?, ?, ?, ?, 'Dikembalikan ke acuan bawaan', ?, ?)
         ON CONFLICT(apotek_id, jenis, berlaku_mulai) DO UPDATE SET
           tarif_persen = excluded.tarif_persen, batas_bebas_tahunan_op = excluded.batas_bebas_tahunan_op,
           batas_omzet_umkm = excluded.batas_omzet_umkm, dasar_hukum = excluded.dasar_hukum, catatan = excluded.catatan''',
      [apotekId, tarifPphAcuanBawaan, batasBebasOpAcuanBawaan, batasOmzetUmkmAcuanBawaan, hariIni, dasarHukumPphAcuanBawaan, userId, nowIso],
    );
    await db.catatAuditLokal(
      apotekId: apotekId,
      penggunaId: userId,
      aksi: 'pajak.kembalikan_bawaan',
      entitas: 'tarif_pajak',
      entitasId: hariIni,
      detail: {'berlaku_mulai': hariIni},
      waktu: _sekarang(),
    );
    return _json({'data': {'status': 'berhasil', 'berlaku_mulai': hariIni}}, 201);
  }

  Future<ResponseBody> _handleAmbilPengaturan(int apotekId) async {
    final r = (await db.customSelect(
      '''SELECT a.kode, a.nama, a.alamat, a.telepon, p.*
         FROM apotek a JOIN pengaturan_apotek p ON p.apotek_id = a.id WHERE a.id = ?''',
      variables: [Variable.withInt(apotekId)],
    ).get()).first;
    final hariIni = _hariIni();
    final tarifPpnAktif = await _ambilTarifAktif(apotekId, 'ppn', hariIni);
    final tarifPphAktif = await _ambilTarifAktif(apotekId, 'pph_final', hariIni);
    return _json({
      'data': {
        'apotek': {
          'kode': r.read<String>('kode'),
          'nama': r.read<String>('nama'),
          'alamat': r.readNullable<String>('alamat'),
          'telepon': r.readNullable<String>('telepon'),
        },
        'batas_near_expired_hari': r.read<int>('batas_near_expired_hari'),
        'laporan_bulanan_tanggal': r.read<int>('laporan_bulanan_tanggal'),
        'kepala_struk': r.read<String>('kepala_struk'),
        'kaki_struk': r.read<String>('kaki_struk'),
        'qris_lampiran_id': r.readNullable<String>('qris_lampiran_id'),
        'bank_nama': r.readNullable<String>('bank_nama'),
        'bank_nomor_rekening': r.readNullable<String>('bank_nomor_rekening'),
        'bank_atas_nama': r.readNullable<String>('bank_atas_nama'),
        'status_pkp': (r.readNullable<int>('status_pkp') ?? 0) == 1,
        'npwp': r.readNullable<String>('npwp') ?? '',
        'nama_pkp': r.readNullable<String>('nama_pkp') ?? '',
        'harga_termasuk_ppn': (r.readNullable<int>('harga_termasuk_ppn') ?? 1) == 1,
        'tarif_ppn_persen': tarifPpnAktif.tarifPersen,
        'dpp_pembilang': tarifPpnAktif.dppPembilang ?? 1,
        'dpp_penyebut': tarifPpnAktif.dppPenyebut ?? 1,
        'dasar_hukum_ppn': tarifPpnAktif.dasarHukum,
        'tanggal_berlaku_ppn': tarifPpnAktif.berlakuMulai,
        'pph_final_aktif': (r.readNullable<int>('pph_final_aktif') ?? 1) == 1,
        'tarif_pph_persen': tarifPphAktif.tarifPersen,
        'batas_bebas_tahunan_op': tarifPphAktif.batasBebasTahunanOp ?? 0,
        'batas_omzet_umkm': tarifPphAktif.batasOmzetUmkm ?? batasOmzetUmkmAcuanBawaan,
        'dasar_hukum_pph': tarifPphAktif.dasarHukum,
        'bentuk_usaha': r.readNullable<String>('bentuk_usaha') ?? 'pt_perorangan',
        'nama_apj': r.readNullable<String>('nama_apj') ?? '',
        'nomor_sipa': r.readNullable<String>('nomor_sipa') ?? '',
        'wajib_pindai_batch': bacaBool(r.data['wajib_pindai_batch']),
      }
    });
  }

  Future<ResponseBody> _handleUbahPengaturan(int apotekId, int userId, Map<String, dynamic> body) async {
    if (body['nama'] != null) {
      await db.customStatement('UPDATE apotek SET nama = ? WHERE id = ?', [body['nama'], apotekId]);
    }
    int? boolToInt(dynamic v) => v == null ? null : (v == true || v == 1 ? 1 : 0);
    final hapusQris = body.containsKey('qris_lampiran_id') &&
        (body['qris_lampiran_id'] == null ||
            body['qris_lampiran_id'].toString().trim().isEmpty);
    await db.customStatement(
      '''UPDATE pengaturan_apotek
         SET batas_near_expired_hari = COALESCE(?, batas_near_expired_hari),
             laporan_bulanan_tanggal = COALESCE(?, laporan_bulanan_tanggal),
             kepala_struk = COALESCE(?, kepala_struk),
             kaki_struk = COALESCE(?, kaki_struk),
             qris_lampiran_id = CASE WHEN ? = 1 THEN NULL ELSE COALESCE(?, qris_lampiran_id) END,
             bank_nama = COALESCE(?, bank_nama),
             bank_nomor_rekening = COALESCE(?, bank_nomor_rekening),
             bank_atas_nama = COALESCE(?, bank_atas_nama),
             status_pkp = COALESCE(?, status_pkp),
             npwp = COALESCE(?, npwp),
             nama_pkp = COALESCE(?, nama_pkp),
             harga_termasuk_ppn = COALESCE(?, harga_termasuk_ppn),
             tarif_ppn_persen = COALESCE(?, tarif_ppn_persen),
             dpp_pembilang = COALESCE(?, dpp_pembilang),
             dpp_penyebut = COALESCE(?, dpp_penyebut),
             tanggal_berlaku_ppn = COALESCE(?, tanggal_berlaku_ppn),
             pph_final_aktif = COALESCE(?, pph_final_aktif),
             bentuk_usaha = COALESCE(?, bentuk_usaha),
             nama_apj = COALESCE(?, nama_apj),
             nomor_sipa = COALESCE(?, nomor_sipa),
             wajib_pindai_batch = COALESCE(?, wajib_pindai_batch)
         WHERE apotek_id = ?''',
      [
        body['batas_near_expired_hari'],
        body['laporan_bulanan_tanggal'],
        body['kepala_struk'],
        body['kaki_struk'],
        hapusQris ? 1 : 0,
        hapusQris ? null : body['qris_lampiran_id'],
        body['bank_nama'],
        body['bank_nomor_rekening'],
        body['bank_atas_nama'],
        boolToInt(body['status_pkp']),
        body['npwp'],
        body['nama_pkp'],
        boolToInt(body['harga_termasuk_ppn']),
        body['tarif_ppn_persen'],
        body['dpp_pembilang'],
        body['dpp_penyebut'],
        body['tanggal_berlaku_ppn'],
        boolToInt(body['pph_final_aktif']),
        body['bentuk_usaha'],
        body['nama_apj'],
        body['nomor_sipa'],
        boolToInt(body['wajib_pindai_batch']),
        apotekId,
      ],
    );
    return _handleAmbilPengaturan(apotekId);
  }

  Future<ResponseBody> _handleBuatPengguna(int apotekId, Map<String, dynamic> body) async {
    final id = await db.customInsert(
      '''INSERT INTO pengguna (uuid, apotek_id, username, nama_lengkap, kata_sandi_hash, peran, aktif, wajib_ganti_sandi, dibuat_pada)
         VALUES (?, ?, ?, ?, ?, ?, 1, 0, ?)''',
      variables: [
        Variable.withString(_uuid.v4()),
        Variable.withInt(apotekId),
        Variable.withString('${body['username']}'.trim().toLowerCase()),
        Variable.withString('${body['nama_lengkap']}'.trim()),
        Variable.withString(SandiLokal.hashKataSandi('${body['kata_sandi_awal']}')),
        Variable.withString('${body['peran']}'),
        Variable.withString(_sekarang().toIso8601String()),
      ],
    );
    return _json({'data': {'id': id}}, 201);
  }

  Future<ResponseBody> _handleDaftarAsetTetap(int apotekId) async {
    final rows = await db.customSelect(
      'SELECT * FROM aset_tetap WHERE apotek_id = ? ORDER BY id ASC',
      variables: [Variable.withInt(apotekId)],
    ).get();
    return _json({
      'data': rows
          .map((r) {
            final perolehan = r.read<int>('nilai_perolehan');
            final akum = r.read<int>('akumulasi_penyusutan');
            return {
              'id': r.read<int>('id'),
              'kode': r.read<String>('kode'),
              'nama': r.read<String>('nama'),
              'nilai_perolehan': perolehan,
              'umur_manfaat_bulan': r.read<int>('umur_manfaat_bulan'),
              'akumulasi_penyusutan': akum,
              'nilai_buku': (perolehan - akum).clamp(0, perolehan),
              'tanggal_perolehan': r.read<String>('tanggal_perolehan'),
            };
          })
          .toList()
    });
  }

  Future<ResponseBody> _handleBuatAsetTetap(
      int apotekId, Map<String, dynamic> body) async {
    final id = await db.customInsert(
      '''INSERT INTO aset_tetap (apotek_id, kode, nama, nilai_perolehan, umur_manfaat_bulan, akumulasi_penyusutan, tanggal_perolehan)
         VALUES (?, ?, ?, ?, ?, 0, ?)''',
      variables: [
        Variable.withInt(apotekId),
        Variable.withString('${body['kode'] ?? 'AST-01'}'.trim().toUpperCase()),
        Variable.withString('${body['nama'] ?? 'Peralatan Apotek'}'.trim()),
        Variable.withInt((body['nilai_perolehan'] as num?)?.toInt() ?? 0),
        Variable.withInt((body['umur_manfaat_bulan'] as num?)?.toInt() ?? 60),
        Variable.withString(
            (body['tanggal_perolehan']?.toString() ?? _hariIni())),
      ],
    );
    return _json({'data': {'id': id}}, 201);
  }

  Future<ResponseBody> _handleSusutkanAset(
      int apotekId, int userId, Map<String, dynamic> body) async {
    final periode = (body['periode']?.toString() ?? _hariIni().substring(0, 7));
    final rows = await db.customSelect(
      'SELECT * FROM aset_tetap WHERE apotek_id = ?',
      variables: [Variable.withInt(apotekId)],
    ).get();
    int jumlah = 0;
    int totalNominal = 0;
    await db.transaction(() async {
      for (final r in rows) {
        final id = r.read<int>('id');
        final perolehan = r.read<int>('nilai_perolehan');
        final umur = r.read<int>('umur_manfaat_bulan').clamp(1, 600);
        final akum = r.read<int>('akumulasi_penyusutan');
        final sisa = perolehan - akum;
        if (sisa <= 0) continue;
        final beban = (perolehan ~/ umur).clamp(1, sisa);
        await db.customStatement(
          'UPDATE aset_tetap SET akumulasi_penyusutan = akumulasi_penyusutan + ? WHERE id = ?',
          [beban, id],
        );
        jumlah++;
        totalNominal += beban;
      }
      if (totalNominal > 0) {
        await _catatJurnalOtomatis(
          apotekId: apotekId,
          userId: userId,
          jenis: 'penyusutan',
          keterangan: 'Penyusutan aset tetap periode $periode',
          baris: [
            BarisJurnalMurni(akunKode: '5130', debit: totalNominal, kredit: 0),
            BarisJurnalMurni(akunKode: '1211', debit: 0, kredit: totalNominal),
          ],
        );
      }
    });
    return _json({
      'data': {
        'periode': periode,
        'jumlah_aset_disusutkan': jumlah,
        'total_nominal': totalNominal,
      }
    });
  }

  Future<ResponseBody> _handleDaftarAnggaran(
      int apotekId, String periode) async {
    final saldo = await _agregatSaldoPeriode(apotekId, periode,
        kecualikanSaldoAwal: true);
    final rows = await db.customSelect(
      '''SELECT ang.id, ang.periode, ang.akun_kode, ang.nominal_anggaran,
                COALESCE(a.nama, ang.akun_kode) AS akun_nama
         FROM anggaran ang
         LEFT JOIN akun a ON a.apotek_id = ang.apotek_id AND a.kode = ang.akun_kode
         WHERE ang.apotek_id = ? AND ang.periode = ?
         ORDER BY ang.akun_kode ASC''',
      variables: [Variable.withInt(apotekId), Variable.withString(periode)],
    ).get();
    return _json({
      'data': rows.map((r) {
        final kode = r.read<String>('akun_kode');
        final nom = r.read<int>('nominal_anggaran');
        final s = saldo[kode];
        final realisasi = s == null ? 0 : (s.debit - s.kredit);
        return {
          'id': r.read<int>('id'),
          'periode': periode,
          'akun_kode': kode,
          'akun_nama': r.read<String>('akun_nama'),
          'nominal_anggaran': nom,
          'realisasi': realisasi,
          'melampaui': realisasi > nom,
        };
      }).toList(),
    });
  }

  Future<ResponseBody> _handleSimpanAnggaran(
      int apotekId, Map<String, dynamic> body) async {
    final periode = (body['periode']?.toString() ?? _hariIni().substring(0, 7));
    final akunKode = '${body['akun_kode'] ?? '5210'}';
    final nominal = (body['nominal_anggaran'] as num?)?.toInt() ?? 0;
    await db.customStatement(
      'DELETE FROM anggaran WHERE apotek_id = ? AND periode = ? AND akun_kode = ?',
      [apotekId, periode, akunKode],
    );
    final id = await db.customInsert(
      'INSERT INTO anggaran (apotek_id, periode, akun_kode, nominal_anggaran) VALUES (?, ?, ?, ?)',
      variables: [
        Variable.withInt(apotekId),
        Variable.withString(periode),
        Variable.withString(akunKode),
        Variable.withInt(nominal),
      ],
    );
    return _json({'data': {'id': id}}, 201);
  }

  static const int _maksUkuranLampiranBytes = 5 * 1024 * 1024; // 5 MB

  /// Deteksi tipe MIME gambar sebenarnya dari magic bytes (bukan ekstensi nama berkas).
  static String? _deteksiMimeGambar(Uint8List bytes) {
    if (bytes.length < 4) return null;
    // PNG: 89 50 4E 47
    if (bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E && bytes[3] == 0x47) {
      return 'image/png';
    }
    // JPEG: FF D8 FF
    if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) {
      return 'image/jpeg';
    }
    // WebP: RIFF....WEBP
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'image/webp';
    }
    return null;
  }

  /// Cari urutan byte [needle] di dalam [haystack] mulai indeks [start].
  static int _indexOfBytes(Uint8List haystack, List<int> needle, [int start = 0]) {
    if (needle.isEmpty || start < 0 || start + needle.length > haystack.length) return -1;
    for (int i = start; i <= haystack.length - needle.length; i++) {
      bool cocok = true;
      for (int j = 0; j < needle.length; j++) {
        if (haystack[i + j] != needle[j]) {
          cocok = false;
          break;
        }
      }
      if (cocok) return i;
    }
    return -1;
  }

  Future<ResponseBody> _handleUnggahLampiran(
    int apotekId,
    RequestOptions options,
    Stream<Uint8List>? requestStream,
  ) async {
    final id = _uuid.v4();
    String jenis = 'faktur';
    String nama = 'lampiran.jpg';
    Uint8List bytes = Uint8List(0);

    final data = options.data;
    if (data is FormData) {
      for (final f in data.fields) {
        if (f.key == 'jenis') jenis = f.value;
      }
      if (data.files.isNotEmpty) {
        nama = data.files.first.value.filename ?? nama;
      }
    }

    // Baca byte langsung dari requestStream (karena Dio sudah mem-finalize FormData ke requestStream!)
    if (requestStream != null) {
      final rawChunks = await requestStream.toList();
      final rawBody = Uint8List.fromList(rawChunks.expand((c) => c).toList());
      String? boundary;
      if (data is FormData) {
        boundary = data.boundary;
      } else {
        final ct = options.contentType ?? options.headers[Headers.contentTypeHeader]?.toString() ?? '';
        final m = RegExp(r'boundary=([^;\s]+)').firstMatch(ct);
        boundary = m?.group(1);
      }

      if (boundary != null && boundary.isNotEmpty) {
        final sep = utf8.encode('--$boundary');
        final crlf2 = [13, 10, 13, 10];
        int pos = _indexOfBytes(rawBody, sep, 0);
        while (pos >= 0) {
          final partStart = pos + sep.length;
          if (partStart + 2 <= rawBody.length &&
              rawBody[partStart] == 45 &&
              rawBody[partStart + 1] == 45) {
            break; // --boundary-- akhir multipart
          }
          final nextPos = _indexOfBytes(rawBody, sep, partStart);
          if (nextPos < 0) break;
          final headerEnd = _indexOfBytes(rawBody, crlf2, partStart);
          if (headerEnd > partStart && headerEnd < nextPos) {
            final headerStr = utf8.decode(rawBody.sublist(partStart, headerEnd), allowMalformed: true);
            var bodyEnd = nextPos;
            if (bodyEnd >= 2 && rawBody[bodyEnd - 2] == 13 && rawBody[bodyEnd - 1] == 10) {
              bodyEnd -= 2;
            }
            final partBytes = rawBody.sublist(headerEnd + 4, bodyEnd);
            if (headerStr.contains('filename=')) {
              bytes = partBytes;
              final fn = RegExp(r'filename="([^"]+)"').firstMatch(headerStr);
              if (fn != null) nama = fn.group(1)!;
            } else if (headerStr.contains('name="jenis"')) {
              jenis = utf8.decode(partBytes, allowMalformed: true).trim();
            }
          }
          pos = nextPos;
        }
      }
    }

    const jenisValid = {'faktur', 'bukti_pengurangan', 'qris', 'resep', 'nota_beban'};
    if (!jenisValid.contains(jenis)) {
      return _galat(400, 'VALIDASI_GAGAL', 'Jenis lampiran tidak valid.');
    }
    if (bytes.isEmpty) {
      return _galat(400, 'BERKAS_KOSONG', 'Berkas gambar kosong atau gagal dibaca.');
    }
    if (bytes.length > _maksUkuranLampiranBytes) {
      return _galat(413, 'BERKAS_TERLALU_BESAR', 'Ukuran gambar maksimal 5 MB.');
    }
    final mime = _deteksiMimeGambar(bytes);
    if (mime == null) {
      return _galat(
        400,
        'FORMAT_TIDAK_DIDUKUNG',
        'Berkas bukan gambar yang didukung. Gunakan format PNG, JPG, atau WebP.',
      );
    }

    await db.customInsert(
      'INSERT INTO lampiran (id, apotek_id, jenis, nama_berkas, tipe_mime, data_base64, dibuat_pada) VALUES (?, ?, ?, ?, ?, ?, ?)',
      variables: [
        Variable.withString(id),
        Variable.withInt(apotekId),
        Variable.withString(jenis),
        Variable.withString(nama),
        Variable.withString(mime),
        Variable.withString(base64Encode(bytes)),
        Variable.withString(_sekarang().toIso8601String()),
      ],
    );
    return _json({'data': {'id': id, 'tipe_mime': mime, 'ukuran': bytes.length}}, 201);
  }

  Future<ResponseBody> _handleIntegritasStok(int apotekId) async {
    final totalBatchRow = await db.customSelect(
      'SELECT COUNT(*) AS c FROM batch_barang WHERE apotek_id = ?',
      variables: [Variable.withInt(apotekId)],
    ).get();
    final totalBatch = totalBatchRow.first.read<int>('c');
    final tidakCocok = await db.periksaIntegritasStokApotek(apotekId);
    return _json({
      'data': {
        'status': tidakCocok.isEmpty ? 'cocok' : 'tidak_cocok',
        'total_batch': totalBatch,
        'jumlah_tidak_cocok': tidakCocok.length,
        'batch_tidak_cocok': tidakCocok.map((e) => e.keJson()).toList(),
      },
    });
  }

  Future<ResponseBody> _handleKartuStok(
    int apotekId,
    Map<String, dynamic> query,
  ) async {
    final barangId = int.tryParse('${query['barang_id'] ?? ''}');
    if (barangId == null || barangId <= 0) {
      return _galat(400, 'VALIDASI_GAGAL', 'Parameter barang_id wajib diisi.');
    }
    final batchIdRaw = query['batch_id']?.toString();
    final batchId = (batchIdRaw != null && batchIdRaw.isNotEmpty)
        ? int.tryParse(batchIdRaw)
        : null;
    final dari = query['dari']?.toString();
    final sampai = query['sampai']?.toString();
    final jenis = query['jenis']?.toString();

    final brgRows = await db.customSelect(
      'SELECT id, kode, nama, golongan, satuan, lokasi_rak FROM barang WHERE id = ? AND apotek_id = ?',
      variables: [Variable.withInt(barangId), Variable.withInt(apotekId)],
    ).get();
    if (brgRows.isEmpty) {
      return _galat(404, 'TIDAK_DITEMUKAN', 'Barang tidak ditemukan.');
    }
    final brg = brgRows.first;

    final batchRows = await db.customSelect(
      '''SELECT id, nomor_batch, tanggal_kedaluwarsa, stok, perlu_cek_opname
         FROM batch_barang
         WHERE barang_id = ? AND apotek_id = ?
         ORDER BY tanggal_kedaluwarsa ASC, id ASC''',
      variables: [Variable.withInt(barangId), Variable.withInt(apotekId)],
    ).get();

    final batches = batchRows
        .map((r) => {
              'id': r.read<int>('id'),
              'nomor_batch': r.read<String>('nomor_batch'),
              'tanggal_kedaluwarsa': r.read<String>('tanggal_kedaluwarsa'),
              'stok': r.read<int>('stok'),
              'perlu_cek_opname': bacaBool(r.data['perlu_cek_opname']),
            })
        .toList();

    if (batchId != null && !batches.any((b) => b['id'] == batchId)) {
      return _galat(404, 'TIDAK_DITEMUKAN', 'Batch tidak ditemukan.');
    }

    final filterBatches = batchId != null
        ? batches.where((b) => b['id'] == batchId).toList()
        : batches;

    final stokSistemSaatIni =
        filterBatches.fold<int>(0, (acc, b) => acc + (b['stok'] as int));
    final batchAktif = batches.where((b) => (b['stok'] as int) > 0).toList();
    final edTerdekat = batchAktif.isEmpty
        ? null
        : batchAktif.first['tanggal_kedaluwarsa'] as String;

    final mutasiRows = await db.customSelect(
      '''SELECT ms.id, ms.batch_id, bb.nomor_batch, bb.tanggal_kedaluwarsa,
                ms.jenis, ms.jumlah, ms.waktu, ms.sumber_tipe, ms.sumber_id,
                ms.nomor_dokumen, ms.keterangan, u.nama_lengkap AS pengguna_nama,
                ms.sisa_batch_setelah, ms.bukan_fefo, ms.alasan_bukan_fefo
         FROM mutasi_stok ms
         JOIN batch_barang bb ON bb.id = ms.batch_id
         LEFT JOIN pengguna u ON u.id = ms.pengguna_id
         WHERE ms.apotek_id = ? AND ms.barang_id = ?
           ${batchId != null ? 'AND ms.batch_id = ?' : ''}
         ORDER BY ms.waktu ASC, ms.id ASC''',
      variables: [
        Variable.withInt(apotekId),
        Variable.withInt(barangId),
        if (batchId != null) Variable.withInt(batchId),
      ],
    ).get();

    final tidakCocok = periksaIntegritasStok(
      batches: filterBatches
          .map((b) => BatchIntegritasInput(
                batchId: b['id'] as int,
                barangId: barangId,
                nomorBatch: b['nomor_batch'] as String,
                namaBarang: brg.read<String>('nama'),
                stok: b['stok'] as int,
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

    final hasil = bangunKartuStok(
      semuaMutasi: mutasiRows
          .map((r) => BarisMutasiKartuInput(
                id: r.read<int>('id'),
                batchId: r.read<int>('batch_id'),
                nomorBatch: r.read<String>('nomor_batch'),
                tanggalKedaluwarsa: r.read<String>('tanggal_kedaluwarsa'),
                jenis: r.read<String>('jenis'),
                jumlah: r.read<int>('jumlah'),
                waktu: r.read<String>('waktu'),
                sumberTipe: r.readNullable<String>('sumber_tipe'),
                sumberId: r.readNullable<int>('sumber_id'),
                nomorDokumen: r.readNullable<String>('nomor_dokumen'),
                keterangan: r.readNullable<String>('keterangan'),
                pengguna: r.readNullable<String>('pengguna_nama'),
                bukanFefo: bacaBool(r.data['bukan_fefo']),
                alasanBukanFefo: r.readNullable<String>('alasan_bukan_fefo'),
              ))
          .toList(),
      dari: (dari != null && dari.isNotEmpty) ? dari : null,
      sampai: (sampai != null && sampai.isNotEmpty) ? sampai : null,
      jenisFilter: (jenis != null && jenis.isNotEmpty) ? jenis : null,
      stokSistemSaatIni: stokSistemSaatIni,
      integritasCocok: tidakCocok.isEmpty,
    );

    return _json({
      'data': {
        'barang': {
          'id': brg.read<int>('id'),
          'kode': brg.read<String>('kode'),
          'nama': brg.read<String>('nama'),
          'golongan': brg.read<String>('golongan'),
          'satuan': brg.read<String>('satuan'),
          'lokasi_rak': brg.readNullable<String>('lokasi_rak'),
        },
        'ringkasan': {
          'stok_sistem': stokSistemSaatIni,
          'jumlah_batch_aktif': batchAktif.length,
          'ed_terdekat': edTerdekat,
        },
        'batches': batches,
        'periode': {
          'dari': (dari != null && dari.isNotEmpty) ? dari : null,
          'sampai': (sampai != null && sampai.isNotEmpty) ? sampai : null,
        },
        'saldo_awal_periode': hasil.saldoAwalPeriode,
        'baris': hasil.baris.map((b) => b.keJson()).toList(),
        'saldo_akhir_periode': hasil.saldoAkhirPeriode,
        'stok_sistem_saat_ini': hasil.stokSistemSaatIni,
        'status_integritas': hasil.statusIntegritas,
      },
    });
  }

  Future<Map<String, dynamic>> _hitungPratinjauFefoMap(
    int apotekId,
    List<Map<String, dynamic>> baris,
  ) async {
    final hariIni = _hariIni();
    final tglKini = DateTime.parse(hariIni);
    final items = <Map<String, dynamic>>[];
    final fragmenVersi = <String>[];
    bool semuaCukup = true;

    for (final it in baris) {
      final brgId = (it['barang_id'] as num).toInt();
      final qty = (it['jumlah'] as num).toInt();
      final brgRows = await db.customSelect(
        'SELECT id, kode, nama, satuan, lokasi_rak FROM barang WHERE id = ? AND apotek_id = ?',
        variables: [Variable.withInt(brgId), Variable.withInt(apotekId)],
      ).get();
      if (brgRows.isEmpty) continue;
      final brg = brgRows.first;
      final rak = brg.readNullable<String>('lokasi_rak');

      final btRows = await db.customSelect(
        'SELECT * FROM batch_barang WHERE barang_id = ? AND apotek_id = ? ORDER BY tanggal_kedaluwarsa ASC, id ASC',
        variables: [Variable.withInt(brgId), Variable.withInt(apotekId)],
      ).get();
      final semuaBatch = btRows
          .map((r) => BatchStokFefo(
                id: r.read<int>('id'),
                barangId: brgId,
                nomorBatch: r.read<String>('nomor_batch'),
                tanggalKedaluwarsa: r.read<String>('tanggal_kedaluwarsa'),
                hargaBeli: r.read<int>('harga_beli'),
                stok: r.read<int>('stok'),
              ))
          .toList();

      final alokasi = alokasiStokFefo(
        semuaBatchBarang: semuaBatch,
        jumlahDiminta: qty,
        hariIniIso: hariIni,
      );

      String statusItem = 'cukup';
      if (!alokasi.ok) {
        semuaCukup = false;
        final adaAktif = semuaBatch.any(
          (b) => b.stok > 0 && b.tanggalKedaluwarsa.compareTo(hariIni) > 0,
        );
        final adaKedaluwarsa = semuaBatch.any(
          (b) => b.stok > 0 && b.tanggalKedaluwarsa.compareTo(hariIni) <= 0,
        );
        statusItem = (!adaAktif && adaKedaluwarsa)
            ? 'semua_batch_kedaluwarsa'
            : 'stok_tidak_cukup';
      }

      final pengambilan = alokasi.pengambilan.map((p) {
        final ed = DateTime.tryParse(p.tanggalKedaluwarsa);
        final sisaHari = ed == null ? 0 : ed.difference(tglKini).inDays;
        return {
          'batch_id': p.batchId,
          'nomor_batch': p.nomorBatch,
          'tanggal_kedaluwarsa': p.tanggalKedaluwarsa,
          'sisa_hari': sisaHari,
          'jumlah': p.jumlah,
          'lokasi_rak': rak,
        };
      }).toList();

      final bagian = alokasi.pengambilan.map((p) => '${p.batchId}=${p.jumlah}').join('+');
      fragmenVersi.add('$brgId:$bagian');

      items.add({
        'barang_id': brgId,
        'kode': brg.read<String>('kode'),
        'nama_barang': brg.read<String>('nama'),
        'satuan': brg.read<String>('satuan'),
        'lokasi_rak': rak,
        'jumlah_diminta': qty,
        'status': statusItem,
        'pengambilan': pengambilan,
        'semua_batch_tersedia': semuaBatch
            .where((b) => b.stok > 0)
            .map((b) => {
                  'batch_id': b.id,
                  'nomor_batch': b.nomorBatch,
                  'tanggal_kedaluwarsa': b.tanggalKedaluwarsa,
                  'stok': b.stok,
                  'kedaluwarsa': b.tanggalKedaluwarsa.compareTo(hariIni) <= 0,
                })
            .toList(),
      });
    }

    return {
      'versi_alokasi': 'fefo-${fragmenVersi.join('|')}',
      'semua_cukup': semuaCukup,
      'item': items,
    };
  }

  Future<ResponseBody> _handlePratinjauFefo(
    int apotekId,
    Map<String, dynamic> body,
  ) async {
    final baris = ((body['baris'] as List?) ?? const []).cast<Map<String, dynamic>>();
    if (baris.isEmpty) {
      return _galat(400, 'VALIDASI_GAGAL', 'Daftar barang untuk pratinjau FEFO tidak boleh kosong.');
    }
    final data = await _hitungPratinjauFefoMap(apotekId, baris);
    return _json({'data': data});
  }

  Future<ResponseBody> _handleLaporanKepatuhanFefo(
    int apotekId,
    Map<String, dynamic> query,
  ) async {
    final hariIni = _hariIni();
    final dari = (query['dari']?.toString().trim().isNotEmpty ?? false)
        ? query['dari'].toString().trim()
        : '${hariIni.substring(0, 7)}-01';
    final sampai = (query['sampai']?.toString().trim().isNotEmpty ?? false)
        ? query['sampai'].toString().trim()
        : hariIni;

    final rows = await db.customSelect(
      '''SELECT pb.id, pb.jumlah, pb.bukan_fefo, pb.alasan_bukan_fefo,
                p.nomor AS nomor_penjualan, p.waktu,
                b.nama AS barang_nama, bb.id AS batch_id, bb.nomor_batch, bb.tanggal_kedaluwarsa,
                u.nama_lengkap AS kasir_nama
         FROM pengambilan_batch pb
         JOIN baris_penjualan bp ON bp.id = pb.baris_penjualan_id
         JOIN penjualan p ON p.id = bp.penjualan_id
         JOIN barang b ON b.id = bp.barang_id
         JOIN batch_barang bb ON bb.id = pb.batch_id
         LEFT JOIN pengguna u ON u.id = p.kasir_id
         WHERE pb.apotek_id = ?
           AND substr(p.waktu, 1, 10) >= ?
           AND substr(p.waktu, 1, 10) <= ?
         ORDER BY p.waktu DESC, pb.id DESC''',
      variables: [
        Variable.withInt(apotekId),
        Variable.withString(dari),
        Variable.withString(sampai),
      ],
    ).get();

    int totalPengambilan = rows.length;
    int bukanFefo = 0;
    final daftarPenyimpangan = <Map<String, dynamic>>[];

    for (final r in rows) {
      final isOverride = bacaBool(r.data['bukan_fefo']);
      if (isOverride) {
        bukanFefo++;
        daftarPenyimpangan.add({
          'id': r.read<int>('id'),
          'waktu': r.read<String>('waktu'),
          'nomor_penjualan': r.read<String>('nomor_penjualan'),
          'barang_nama': r.read<String>('barang_nama'),
          'nomor_batch': r.read<String>('nomor_batch'),
          'tanggal_kedaluwarsa': r.read<String>('tanggal_kedaluwarsa'),
          'jumlah': r.read<int>('jumlah'),
          'alasan_bukan_fefo': r.readNullable<String>('alasan_bukan_fefo') ?? '-',
          'kasir': r.readNullable<String>('kasir_nama') ?? 'Kasir',
        });
      }
    }

    final sesuaiFefo = totalPengambilan - bukanFefo;
    final persen = totalPengambilan == 0
        ? 100.0
        : double.parse(((sesuaiFefo / totalPengambilan) * 100).toStringAsFixed(1));

    final dilewatiRows = await db.customSelect(
      '''SELECT bb.id AS batch_id, bb.nomor_batch, bb.tanggal_kedaluwarsa, bb.stok,
                bb.perlu_cek_opname, b.nama AS barang_nama
         FROM batch_barang bb
         JOIN barang b ON b.id = bb.barang_id
         WHERE bb.apotek_id = ? AND bb.perlu_cek_opname = 1
         ORDER BY bb.tanggal_kedaluwarsa ASC''',
      variables: [Variable.withInt(apotekId)],
    ).get();

    return _json({
      'data': {
        'periode': {'dari': dari, 'sampai': sampai},
        'total_pengambilan': totalPengambilan,
        'sesuai_fefo': sesuaiFefo,
        'bukan_fefo': bukanFefo,
        'persen_kepatuhan': persen,
        'daftar_penyimpangan': daftarPenyimpangan,
        'batch_sering_dilewati': dilewatiRows
            .map((r) => {
                  'batch_id': r.read<int>('batch_id'),
                  'nomor_batch': r.read<String>('nomor_batch'),
                  'barang_nama': r.read<String>('barang_nama'),
                  'tanggal_kedaluwarsa': r.read<String>('tanggal_kedaluwarsa'),
                  'stok': r.read<int>('stok'),
                  'perlu_cek_opname': bacaBool(r.data['perlu_cek_opname']),
                })
            .toList(),
      },
    });
  }
}

class _GalatAlokasiBerubah implements Exception {
  final Map<String, dynamic> pratinjauBaru;
  const _GalatAlokasiBerubah(this.pratinjauBaru);
}
