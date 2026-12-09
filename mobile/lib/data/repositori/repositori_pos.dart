import '../../inti/klien_api.dart';

/// Antarmuka repositori terpusat untuk mendukung dua mode:
/// - Mode Server (via REST API Fastify + PostgreSQL)
/// - Mode Lokal (via SQLite Drift + aturan bisnis lokal)
///
/// Kedua implementasi mengembalikan bentuk data Map/List identik sehingga
/// layar UI tidak perlu tahu mode mana yang aktif.

abstract interface class RepositoriBarang {
  Future<List<Map<String, dynamic>>> daftar({String? q, int perHalaman = 100});
  Future<Map<String, dynamic>> buat(Map<String, dynamic> data);
  Future<List<Map<String, dynamic>>> daftarBatch(int barangId);
  Future<Map<String, dynamic>> daftarFefo();
}

abstract interface class RepositoriPenjualanPos {
  Future<Map<String, dynamic>> pratinjau(List<Map<String, dynamic>> baris);
  Future<Map<String, dynamic>> simpan(
      Map<String, dynamic> payload, String kunciIdempoten);
  Future<List<Map<String, dynamic>>> riwayat();
}

abstract interface class RepositoriResep {
  Future<List<Map<String, dynamic>>> daftar({String? status});
  Future<Map<String, dynamic>> verifikasi(Map<String, dynamic> payload);
  Future<Map<String, dynamic>> tolak(Map<String, dynamic> payload);
  Future<Map<String, dynamic>> tebus(int resepId, {int? penjualanId});
}

abstract interface class RepositoriOpname {
  Future<List<Map<String, dynamic>>> daftarBatch({bool denganStok = true});
  Future<Map<String, dynamic>> tinjau(List<Map<String, dynamic>> baris);
  Future<Map<String, dynamic>> simpan(
      Map<String, dynamic> payload, String kunciIdempoten);
  Future<List<Map<String, dynamic>>> riwayat();
}

abstract interface class RepositoriAkuntansi {
  Future<Map<String, dynamic>> neracaSaldo(String periode);
  Future<Map<String, dynamic>> labaRugi(String periode);
  Future<Map<String, dynamic>> simpanJurnalManual(Map<String, dynamic> payload);
  Future<Map<String, dynamic>> tutupPeriode(String periode);
}

abstract interface class RepositoriAi {
  Future<Map<String, dynamic>> cekInteraksi(List<String> daftarObat);
  Future<Map<String, dynamic>> insight();
  Future<Map<String, dynamic>> tanya(String pertanyaan);
}

/// Implementasi default berbasis `KlienApi` (bekerja untuk Mode Server lewat HTTP
/// dan Mode Lokal lewat AdapterLokalPos yang terpasang pada KlienApi).
class RepositoriBarangApi implements RepositoriBarang {
  final KlienApi _k;
  const RepositoriBarangApi(this._k);

  @override
  Future<List<Map<String, dynamic>>> daftar(
      {String? q, int perHalaman = 100}) async {
    final res = await _k.kirim(() => _k.dio.get('/barang', queryParameters: {
          if (q != null && q.isNotEmpty) 'q': q,
          'per_halaman': perHalaman,
        }));
    return (res.data['data'] as List).cast<Map<String, dynamic>>();
  }

  @override
  Future<Map<String, dynamic>> buat(Map<String, dynamic> data) async {
    final res = await _k.kirim(() => _k.dio.post('/barang', data: data));
    return res.data['data'] as Map<String, dynamic>;
  }

  @override
  Future<List<Map<String, dynamic>>> daftarBatch(int barangId) async {
    final res = await _k.kirim(() => _k.dio.get('/barang/$barangId/batch'));
    return (res.data['data'] as List).cast<Map<String, dynamic>>();
  }

  @override
  Future<Map<String, dynamic>> daftarFefo() async {
    final res = await _k.kirim(() => _k.dio.get('/batch/fefo'));
    return res.data['data'] as Map<String, dynamic>;
  }
}

class RepositoriResepApi implements RepositoriResep {
  final KlienApi _k;
  const RepositoriResepApi(this._k);

  @override
  Future<List<Map<String, dynamic>>> daftar({String? status}) async {
    final res = await _k.kirim(() => _k.dio.get('/resep-terverifikasi',
        queryParameters: {if (status != null) 'status': status}));
    return (res.data['data'] as List).cast<Map<String, dynamic>>();
  }

  @override
  Future<Map<String, dynamic>> verifikasi(Map<String, dynamic> payload) async {
    final res =
        await _k.kirim(() => _k.dio.post('/resep-terverifikasi', data: payload));
    return res.data['data'] as Map<String, dynamic>;
  }

  @override
  Future<Map<String, dynamic>> tolak(Map<String, dynamic> payload) async {
    final res = await _k
        .kirim(() => _k.dio.post('/resep-terverifikasi/tolak', data: payload));
    return res.data['data'] as Map<String, dynamic>;
  }

  @override
  Future<Map<String, dynamic>> tebus(int resepId, {int? penjualanId}) async {
    final res = await _k.kirim(() => _k.dio.post(
          '/resep-terverifikasi/$resepId/tebus',
          data: {if (penjualanId != null) 'penjualan_id': penjualanId},
        ));
    return res.data['data'] as Map<String, dynamic>;
  }
}

class RepositoriAiApi implements RepositoriAi {
  final KlienApi _k;
  const RepositoriAiApi(this._k);

  @override
  Future<Map<String, dynamic>> cekInteraksi(List<String> daftarObat) async {
    final res = await _k.kirim(() => _k.dio
        .post('/ai/cek-interaksi', data: {'daftar_obat': daftarObat}));
    return res.data['data'] as Map<String, dynamic>;
  }

  @override
  Future<Map<String, dynamic>> insight() async {
    final res = await _k.kirim(() => _k.dio.get('/ai/insight'));
    return res.data['data'] as Map<String, dynamic>;
  }

  @override
  Future<Map<String, dynamic>> tanya(String pertanyaan) async {
    final res = await _k.kirim(
        () => _k.dio.post('/ai/tanya', data: {'pertanyaan': pertanyaan}));
    return res.data['data'] as Map<String, dynamic>;
  }
}
