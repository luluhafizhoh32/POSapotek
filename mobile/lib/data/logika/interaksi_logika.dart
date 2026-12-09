import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import '../../inti/format.dart';

class AturanInteraksiObat {
  final List<String> obatA;
  final List<String> obatB;
  final String judul;
  final String tingkat; // 'tinggi' | 'sedang' | 'rendah'
  final String mekanisme;
  final String saran;

  const AturanInteraksiObat({
    required this.obatA,
    required this.obatB,
    required this.judul,
    required this.tingkat,
    required this.mekanisme,
    required this.saran,
  });

  factory AturanInteraksiObat.dariJson(Map<String, dynamic> j) =>
      AturanInteraksiObat(
        obatA: (j['obatA'] as List).cast<String>(),
        obatB: (j['obatB'] as List).cast<String>(),
        judul: j['judul'] as String,
        tingkat: j['tingkat'] as String,
        mekanisme: j['mekanisme'] as String,
        saran: j['saran'] as String,
      );
}

List<AturanInteraksiObat>? _cacheAturan;

/// Memuat aturan interaksi dari satu sumber bersama `assets/shared/aturan_interaksi.json`.
Future<List<AturanInteraksiObat>> muatAturanInteraksiBersama() async {
  if (_cacheAturan != null) return _cacheAturan!;
  final raw = await rootBundle.loadString('assets/shared/aturan_interaksi.json');
  final decoded = jsonDecode(raw) as List<dynamic>;
  _cacheAturan = decoded
      .map((e) => AturanInteraksiObat.dariJson(e as Map<String, dynamic>))
      .toList();
  return _cacheAturan!;
}

bool _cocokKata(String namaObat, List<String> kataKunci) {
  final norm = namaObat.toLowerCase();
  return kataKunci.any((k) => norm.contains(k));
}

/// Evaluasi interaksi obat murni (identik dengan backend `POST /ai/cek-interaksi`).
Map<String, dynamic> evaluasiInteraksiObat({
  required List<String> daftarObat,
  required List<AturanInteraksiObat> aturan,
}) {
  final peringatan = <Map<String, dynamic>>[];

  for (final a in aturan) {
    final cocokA = daftarObat.where((o) => _cocokKata(o, a.obatA)).toList();
    final cocokB = daftarObat.where((o) => _cocokKata(o, a.obatB)).toList();
    if (cocokA.isNotEmpty && cocokB.isNotEmpty) {
      peringatan.add({
        'judul': a.judul,
        'tingkat': a.tingkat,
        'obat_terlibat': [...cocokA, ...cocokB],
        'mekanisme': a.mekanisme,
        'saran': a.saran,
      });
    }
  }

  final statusKeamanan = peringatan.any((p) => p['tingkat'] == 'tinggi')
      ? 'tinggi'
      : peringatan.any((p) => p['tingkat'] == 'sedang')
          ? 'sedang'
          : peringatan.isNotEmpty
              ? 'rendah'
              : 'aman';

  return {
    'status_keamanan': statusKeamanan,
    'jumlah_interaksi': peringatan.length,
    'peringatan': peringatan,
    'disclaimer':
        'Hasil analisis ini adalah alat bantu pendukung keputusan klinis. Keputusan akhir tetap menjadi tanggung jawab Apoteker Penanggung Jawab.',
  };
}

/// Analitik lokal untuk Asisten AI di Mode Lokal (tanpa kunci Gemini di APK).
String jawabAsistenLokal({
  required String pertanyaan,
  required int omzetBulan,
  required int hppBulan,
  required int transaksiBulan,
  required int jumlahDefekta,
  required int jumlahNearExpired,
  required List<String> obatTerlaris,
}) {
  final q = pertanyaan.toLowerCase();
  final labaKotor = omzetBulan - hppBulan;

  if (q.contains('omzet') || q.contains('penjualan') || q.contains('pendapatan')) {
    return 'Ringkasan data lokal bulan ini:\n'
        '• Total Omzet: ${formatRupiah(omzetBulan)}\n'
        '• Jumlah Transaksi: $transaksiBulan transaksi\n'
        '• Estimasi Laba Kotor: ${formatRupiah(labaKotor)}\n\n'
        '(Jawaban dari data lokal)';
  }
  if (q.contains('laba') || q.contains('untung') || q.contains('margin')) {
    final persen = omzetBulan > 0 ? ((labaKotor / omzetBulan) * 100).round() : 0;
    return 'Ringkasan laba bulan ini (data lokal):\n'
        '• Pendapatan: ${formatRupiah(omzetBulan)}\n'
        '• HPP: ${formatRupiah(hppBulan)}\n'
        '• Laba Kotor: ${formatRupiah(labaKotor)} ($persen%)\n\n'
        '(Jawaban dari data lokal)';
  }
  if (q.contains('stok') || q.contains('defekta') || q.contains('habis') || q.contains('menipis')) {
    return 'Kondisi stok saat ini (data lokal):\n'
        '• Obat dengan stok menipis (defekta): $jumlahDefekta item\n'
        '• Batch mendekati kedaluwarsa: $jumlahNearExpired batch\n'
        'Silakan periksa tab Stok & FEFO di menu Gudang untuk penjadwalan pesan ulang.\n\n'
        '(Jawaban dari data lokal)';
  }
  if (q.contains('laris') || q.contains('terbaik') || q.contains('top')) {
    final daftar = obatTerlaris.isEmpty
        ? 'Belum ada transaksi penjualan pada periode ini.'
        : obatTerlaris.asMap().entries.map((e) => '${e.key + 1}. ${e.value}').join('\n');
    return 'Obat paling laris (data lokal):\n$daftar\n\n(Jawaban dari data lokal)';
  }

  return 'Ringkasan apotek saat ini (data lokal):\n'
      '• Omzet bulan ini: ${formatRupiah(omzetBulan)} ($transaksiBulan transaksi)\n'
      '• Laba kotor: ${formatRupiah(labaKotor)}\n'
      '• Stok menipis (defekta): $jumlahDefekta item\n'
      '• Batch mendekati ED: $jumlahNearExpired batch\n\n'
      'Anda dapat menanyakan detail tentang omzet, laba, stok menipis, atau obat terlaris.\n'
      '(Jawaban dari data lokal)';
}
