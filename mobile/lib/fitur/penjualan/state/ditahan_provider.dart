import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../inti/drift_db.dart';
import '../../../inti/sesi.dart';

/// Keranjang yang sedang diminta untuk dipulihkan dari daftar "Ditahan".
final keranjangDipulihkanProvider =
    StateProvider<List<Map<String, dynamic>>?>((ref) => null);

class DitahanNotifier extends StateNotifier<List<KeranjangDitahan>> {
  final Ref _ref;
  DitahanNotifier(this._ref) : super(const []);

  int? get _penggunaId => _ref.read(sesiProvider).pengguna?.id;

  Future<void> muat() async {
    final uid = _penggunaId;
    if (uid == null) {
      state = const [];
      return;
    }
    final db = _ref.read(basisDataLokalProvider);
    state = await db.daftarDitahan(uid);
  }

  Future<void> tahanKeranjang({
    required String label,
    required List<Map<String, dynamic>> items,
  }) async {
    final uid = _penggunaId;
    if (uid == null || items.isEmpty) return;
    final total = items.fold<int>(
      0,
      (sum, e) =>
          sum +
          ((e['harga_jual'] as num).toInt() * (e['jumlah'] as num).toInt()),
    );
    final jumlahItem = items.fold<int>(
      0,
      (sum, e) => sum + (e['jumlah'] as num).toInt(),
    );
    final db = _ref.read(basisDataLokalProvider);
    await db.simpanDitahan(
      penggunaId: uid,
      label: label.trim().isEmpty ? 'Pelanggan Tanpa Nama' : label.trim(),
      payloadJson: jsonEncode(items),
      totalEstimasi: total,
      jumlahItem: jumlahItem,
    );
    await muat();
  }

  Future<List<Map<String, dynamic>>> ambilDanHapus(KeranjangDitahan item) async {
    final db = _ref.read(basisDataLokalProvider);
    await db.hapusDitahan(item.id);
    await muat();
    final decoded = jsonDecode(item.payloadJson) as List<dynamic>;
    return decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<void> hapus(int id) async {
    final db = _ref.read(basisDataLokalProvider);
    await db.hapusDitahan(id);
    await muat();
  }
}

final ditahanProvider =
    StateNotifierProvider<DitahanNotifier, List<KeranjangDitahan>>(
  (ref) => DitahanNotifier(ref),
);
