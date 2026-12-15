import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../inti/drift_db.dart';
import '../../../inti/galat.dart';
import '../../../inti/klien_api.dart';
import '../../../inti/konversi.dart';
import '../../../inti/printer.dart';

class ItemBarangPos {
  final int id;
  final String kode;
  final String? barcode;
  final String nama;
  final String satuan;
  final String golongan;
  final String kategori;
  final int hargaJual;
  final int stokTotal;
  final bool aktif;

  const ItemBarangPos({
    required this.id,
    required this.kode,
    this.barcode,
    required this.nama,
    required this.satuan,
    this.golongan = 'bebas',
    this.kategori = 'generik',
    required this.hargaJual,
    required this.stokTotal,
    this.aktif = true,
  });

  factory ItemBarangPos.dariJson(Map<String, dynamic> j) => ItemBarangPos(
        id: (j['id'] as num).toInt(),
        kode: j['kode'] as String,
        barcode: j['barcode'] as String?,
        nama: j['nama'] as String,
        satuan: j['satuan'] as String,
        golongan: (j['golongan'] as String?) ?? 'bebas',
        kategori: (j['kategori'] as String?) ?? 'generik',
        hargaJual: (j['harga_jual'] as num).toInt(),
        stokTotal: (j['stok_total'] as num).toInt(),
        aktif: bacaBool(j['aktif'], bawaan: true),
      );

  factory ItemBarangPos.dariCache(BarangCache c) => ItemBarangPos(
        id: c.id,
        kode: c.kode,
        barcode: c.barcode,
        nama: c.nama,
        satuan: c.satuan,
        golongan: c.golongan,
        kategori: c.kategori,
        hargaJual: c.hargaJual,
        stokTotal: c.stokTotal,
      );
}

class BarisPratinjau {
  final int barangId;
  final String status; // ok | stok_tidak_cukup | semua_batch_kedaluwarsa | barang_nonaktif
  final int stokTersedia;
  final int subtotal;

  const BarisPratinjau({
    required this.barangId,
    required this.status,
    required this.stokTersedia,
    required this.subtotal,
  });
}

class HasilPratinjau {
  final Map<int, BarisPratinjau> perBarang;
  final int total;
  final bool dapatDisimpan;

  const HasilPratinjau({
    required this.perBarang,
    required this.total,
    required this.dapatDisimpan,
  });
}

class InfoPembayaranNontunai {
  final String id;
  final String cara;
  final int jumlah;
  final String kodeBayar;
  final String status;
  final DateTime kedaluwarsaPada;

  const InfoPembayaranNontunai({
    required this.id,
    required this.cara,
    required this.jumlah,
    required this.kodeBayar,
    required this.status,
    required this.kedaluwarsaPada,
  });

  factory InfoPembayaranNontunai.dariJson(Map<String, dynamic> j) => InfoPembayaranNontunai(
        id: j['id'] as String,
        cara: j['cara'] as String,
        jumlah: (j['jumlah'] as num).toInt(),
        kodeBayar: j['kode_bayar'] as String,
        status: j['status'] as String,
        kedaluwarsaPada: DateTime.parse(j['kedaluwarsa_pada'] as String),
      );
}

class HasilSimpanPenjualan {
  final int id;
  final String nomor;
  final String waktu;
  final int total;
  final int? kembalian;
  final String caraBayar;

  const HasilSimpanPenjualan({
    required this.id,
    required this.nomor,
    required this.waktu,
    required this.total,
    this.kembalian,
    required this.caraBayar,
  });
}

abstract interface class PenjualanRepositori {
  bool get terakhirDariCache;
  Future<List<ItemBarangPos>> cariBarang({String? q, String? barcode});
  Future<void> segarkanCacheBarang();
  Future<HasilPratinjau> pratinjau(List<({int barangId, int jumlah})> baris);
  Future<InfoPembayaranNontunai> buatPembayaranNontunai(String cara, int jumlah);
  Future<InfoPembayaranNontunai> cekPembayaranNontunai(String id);
  Future<InfoPembayaranNontunai> simulasiBayar(String id);
  Future<HasilSimpanPenjualan> simpanPenjualan({
    required String kunciIdempoten,
    required Map<String, dynamic> payload,
  });
  Future<List<Map<String, dynamic>>> daftarRiwayat({String? dari, String? sampai});
  Future<DataStruk> ambilStruk(int penjualanId);
}

class PenjualanRepositoriApi implements PenjualanRepositori {
  final KlienApi _klien;
  final BasisDataLokal _db;
  bool _terakhirDariCache = false;

  PenjualanRepositoriApi(this._klien, this._db);

  @override
  bool get terakhirDariCache => _terakhirDariCache;

  @override
  Future<List<ItemBarangPos>> cariBarang({String? q, String? barcode}) async {
    try {
      final res = await _klien.kirim(
        () => _klien.dio.get(
          '/barang',
          queryParameters: {
            if (q != null && q.isNotEmpty) 'q': q,
            if (barcode != null && barcode.isNotEmpty) 'barcode': barcode,
            'aktif': 'true',
            'per_halaman': 30,
          },
        ),
      );
      final list = res.data['data'] as List;
      _terakhirDariCache = false;
      return list.map((e) => ItemBarangPos.dariJson(e as Map<String, dynamic>)).toList();
    } on GalatApi catch (g) {
      if (g.adalahGalatJaringan) {
        _terakhirDariCache = true;
        final cached = await _db.cariCacheBarang(barcode ?? q ?? '');
        return cached.map(ItemBarangPos.dariCache).toList();
      }
      debugPrint('GalatApi saat cariBarang (bukan offline): ${g.kode} - ${g.pesan}');
      rethrow;
    } on DioException catch (e) {
      final jaringan = e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout;
      if (jaringan) {
        _terakhirDariCache = true;
        final cached = await _db.cariCacheBarang(barcode ?? q ?? '');
        return cached.map(ItemBarangPos.dariCache).toList();
      }
      debugPrint('DioException saat cariBarang: $e');
      rethrow;
    } catch (e, st) {
      debugPrint('Galat parsing/internal saat cariBarang: $e\n$st');
      rethrow;
    }
  }

  @override
  Future<void> segarkanCacheBarang() async {
    try {
      final res = await _klien.kirim(
        () => _klien.dio.get('/barang', queryParameters: {'aktif': 'true', 'per_halaman': 100}),
      );
      final list = (res.data['data'] as List).cast<Map<String, dynamic>>();
      await _db.simpanCacheBarang(list);
    } catch (e) {
      // Penyegaran cache katalog latar belakang; boleh gagal saat offline
      debugPrint('Gagal menyegarkan cache katalog barang: $e');
    }
  }

  @override
  Future<HasilPratinjau> pratinjau(List<({int barangId, int jumlah})> baris) async {
    final res = await _klien.kirim(
      () => _klien.dio.post(
        '/penjualan/pratinjau',
        data: {
          'baris': baris.map((b) => {'barang_id': b.barangId, 'jumlah': b.jumlah}).toList(),
        },
      ),
    );
    final d = res.data['data'] as Map<String, dynamic>;
    final map = <int, BarisPratinjau>{};
    for (final raw in d['baris'] as List) {
      final r = raw as Map<String, dynamic>;
      final bId = (r['barang_id'] as num).toInt();
      map[bId] = BarisPratinjau(
        barangId: bId,
        status: r['status'] as String,
        stokTersedia: (r['stok_tersedia'] as num).toInt(),
        subtotal: (r['subtotal'] as num).toInt(),
      );
    }
    return HasilPratinjau(
      perBarang: map,
      total: (d['total'] as num).toInt(),
      dapatDisimpan: bacaBool(d['dapat_disimpan']),
    );
  }

  @override
  Future<InfoPembayaranNontunai> buatPembayaranNontunai(String cara, int jumlah) async {
    final res = await _klien.kirim(
      () => _klien.dio.post('/pembayaran-nontunai', data: {'cara': cara, 'jumlah': jumlah}),
    );
    return InfoPembayaranNontunai.dariJson(res.data['data'] as Map<String, dynamic>);
  }

  @override
  Future<InfoPembayaranNontunai> cekPembayaranNontunai(String id) async {
    final res = await _klien.kirim(() => _klien.dio.get('/pembayaran-nontunai/$id'));
    return InfoPembayaranNontunai.dariJson(res.data['data'] as Map<String, dynamic>);
  }

  @override
  Future<InfoPembayaranNontunai> simulasiBayar(String id) async {
    final res = await _klien.kirim(() => _klien.dio.post('/pembayaran-nontunai/$id/simulasi-bayar'));
    return InfoPembayaranNontunai.dariJson(res.data['data'] as Map<String, dynamic>);
  }

  @override
  Future<HasilSimpanPenjualan> simpanPenjualan({
    required String kunciIdempoten,
    required Map<String, dynamic> payload,
  }) async {
    final res = await _klien.kirim(
      () => _klien.dio.post(
        '/penjualan',
        data: payload,
        options: Options(headers: {'Idempotency-Key': kunciIdempoten}),
      ),
    );
    final d = res.data['data'] as Map<String, dynamic>;
    return HasilSimpanPenjualan(
      id: (d['id'] as num).toInt(),
      nomor: d['nomor'] as String,
      waktu: d['waktu'] as String,
      total: (d['total'] as num).toInt(),
      kembalian: d['kembalian'] != null ? (d['kembalian'] as num).toInt() : null,
      caraBayar: d['cara_bayar'] as String,
    );
  }

  @override
  Future<List<Map<String, dynamic>>> daftarRiwayat({String? dari, String? sampai}) async {
    final res = await _klien.kirim(
      () => _klien.dio.get(
        '/penjualan',
        queryParameters: {
          if (dari != null) 'tanggal_dari': dari,
          if (sampai != null) 'tanggal_sampai': sampai,
          'per_halaman': 50,
        },
      ),
    );
    return (res.data['data'] as List).cast<Map<String, dynamic>>();
  }

  @override
  Future<DataStruk> ambilStruk(int penjualanId) async {
    final res = await _klien.kirim(() => _klien.dio.get('/penjualan/$penjualanId/struk'));
    final d = res.data['data'] as Map<String, dynamic>;
    return DataStruk(
      kepala: (d['kepala'] ?? '') as String,
      nomor: d['nomor'] as String,
      waktu: d['waktu'] as String,
      kasir: d['kasir'] as String,
      baris: (d['baris'] as List).map((raw) {
        final b = raw as Map<String, dynamic>;
        return (
          nama: b['nama'] as String,
          jumlah: (b['jumlah'] as num).toInt(),
          hargaSatuan: (b['harga_satuan'] as num).toInt(),
          subtotal: (b['subtotal'] as num).toInt(),
        );
      }).toList(),
      total: (d['total'] as num).toInt(),
      caraBayar: d['cara_bayar'] as String,
      uangDiterima: d['uang_diterima'] != null ? (d['uang_diterima'] as num).toInt() : null,
      kembalian: d['kembalian'] != null ? (d['kembalian'] as num).toInt() : null,
      kaki: (d['kaki'] ?? '') as String,
    );
  }
}

final penjualanRepositoriProvider = Provider<PenjualanRepositori>((ref) {
  return PenjualanRepositoriApi(ref.read(klienApiProvider), ref.read(basisDataLokalProvider));
});
