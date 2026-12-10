import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import '../app/komponen.dart';
import '../app/token.dart';
import 'format.dart';

/// Daftar satuan obat baku (dipilih dari dropdown, tidak diketik bebas).
const List<String> daftarSatuanObat = [
  'strip',
  'tablet',
  'kapsul',
  'botol',
  'tube',
  'sachet',
  'box',
  'ampul',
  'vial',
  'pcs',
];

/// Daftar bank Indonesia untuk EDC & Rekening Apotek.
const List<String> daftarBankIndonesia = [
  'BRI',
  'BNI',
  'Mandiri',
  'BCA',
  'BSI',
  'BTN',
  'Bank Riau Kepri',
  'CIMB Niaga',
  'Danamon',
  'Permata',
  'Lainnya',
];

/// Hapus spasi awal/akhir dan ubah spasi ganda menjadi satu spasi.
String rapikanTeks(String teks) =>
    teks.trim().replaceAll(RegExp(r'\s+'), ' ');

/// Kapitalisasi awal kata untuk nama orang (menjaga gelar seperti "dr." tetap rapi).
String kapitalTiapKata(String teks) {
  final bersih = rapikanTeks(teks);
  if (bersih.isEmpty) return '';
  return bersih.split(' ').map((kata) {
    if (kata.isEmpty) return kata;
    if (kata.toLowerCase() == 'dr.' || kata.toLowerCase() == 'drg.') {
      return kata.toLowerCase();
    }
    return '${kata[0].toUpperCase()}${kata.substring(1)}';
  }).join(' ');
}

/// Normalisasi nomor telepon: ubah awalan +62 / 628 menjadi 08 dan sisakan angka saja.
String normalisasiTelepon(String teks) {
  var s = teks.trim();
  if (s.startsWith('+62')) {
    s = '0${s.substring(3)}';
  } else if (s.startsWith('628')) {
    s = '0${s.substring(2)}';
  }
  return s.replaceAll(RegExp(r'[^0-9]'), '');
}

/// ============================================================================
/// FORMATTER TERPUSAT (mencegah karakter ilegal sejak diketik)
/// ============================================================================
abstract final class FormatIsian {
  static final TextInputFormatter hanyaAngka =
      FilteringTextInputFormatter.digitsOnly;

  /// Hanya huruf, spasi, titik, koma, apostrof, tanda hubung (untuk nama orang & gelar).
  static final TextInputFormatter hanyaHuruf =
      FilteringTextInputFormatter.allow(RegExp(r"[a-zA-ZÀ-ÿ\s\.,'\-]"));

  /// Kode barang/pemasok/batch: huruf/angka/tanda hubung, tanpa spasi, otomatis huruf besar.
  static final List<TextInputFormatter> hurufAngka = [
    FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9\-]')),
    _KapitalOtomatisFormatter(),
  ];

  /// Nomor Approval / Referensi EDC: hanya huruf & angka, otomatis huruf besar.
  static final List<TextInputFormatter> referensiEdc = [
    FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9]')),
    _KapitalOtomatisFormatter(),
  ];

  /// Nomor Faktur PBF / Nomor Resep: huruf/angka/- / ., otomatis huruf besar.
  static final List<TextInputFormatter> nomorDokumen = [
    FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9\-\/\.]')),
    _KapitalOtomatisFormatter(),
  ];

  /// Nama barang: huruf, angka, spasi, . , - / ( ) %
  static final TextInputFormatter namaBarang =
      FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9À-ÿ\s\.,\-\/\(\)%]'));

  /// Username: huruf kecil, angka, titik, garis bawah, tanpa spasi, otomatis huruf kecil.
  static final List<TextInputFormatter> username = [
    FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9\._]')),
    _HurufKecilOtomatisFormatter(),
  ];

  /// Format ribuan rupiah saat mengetik (maks 999.999.999).
  static TextInputFormatter formatRupiahSaatKetik({int maks = 999999999}) =>
      _RupiahSaatKetikFormatter(maks: maks);

  /// Telepon: angka saja, otomatis ubah +62 -> 0, maks 13 digit.
  static final TextInputFormatter formatTelepon = _TeleponFormatter();

  /// Mencegah angka yang diketik melebihi nilai maksimum (mis. usia > 120).
  static TextInputFormatter batasAngkaMaks(int maks) =>
      _BatasAngkaMaksFormatter(maks);

  /// Membatasi struk 58 mm maksimal 3 baris x 32 karakter per baris.
  static TextInputFormatter batasStruk58mm({
    int maksBaris = 3,
    int maksPerBaris = 32,
  }) =>
      _BatasStrukFormatter(maksBaris: maksBaris, maksPerBaris: maksPerBaris);
}

class _KapitalOtomatisFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return newValue.copyWith(text: newValue.text.toUpperCase());
  }
}

class _HurufKecilOtomatisFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return newValue.copyWith(text: newValue.text.toLowerCase());
  }
}

class _BatasAngkaMaksFormatter extends TextInputFormatter {
  final int maks;
  const _BatasAngkaMaksFormatter(this.maks);

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }
    final nilai = int.tryParse(digits);
    if (nilai == null || nilai > maks) {
      return oldValue;
    }
    return TextEditingValue(
      text: digits,
      selection: TextSelection.collapsed(offset: digits.length),
    );
  }
}

class _RupiahSaatKetikFormatter extends TextInputFormatter {
  final int maks;
  const _RupiahSaatKetikFormatter({this.maks = 999999999});

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }
    final nilai = int.tryParse(digits);
    if (nilai == null || nilai > maks) {
      return oldValue;
    }
    final formatted = formatRibuan(nilai);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

class _TeleponFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var digits = normalisasiTelepon(newValue.text);
    if (digits.length > 13) {
      digits = digits.substring(0, 13);
    }
    return TextEditingValue(
      text: digits,
      selection: TextSelection.collapsed(offset: digits.length),
    );
  }
}

class _BatasStrukFormatter extends TextInputFormatter {
  final int maksBaris;
  final int maksPerBaris;
  const _BatasStrukFormatter({
    required this.maksBaris,
    required this.maksPerBaris,
  });

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final baris = newValue.text.split('\n');
    if (baris.length > maksBaris) return oldValue;
    for (final b in baris) {
      if (b.length > maksPerBaris) return oldValue;
    }
    return newValue;
  }
}

/// ============================================================================
/// VALIDATOR TERPUSAT (mengembalikan pesan galat Bahasa Indonesia atau null)
/// ============================================================================
abstract final class ValidasiIsian {
  static String? wajib(String? v, {String namaKolom = 'Kolom ini'}) {
    if (v == null || rapikanTeks(v).isEmpty) {
      return '$namaKolom wajib diisi.';
    }
    return null;
  }

  static String? panjang(
    String? v,
    int min,
    int maks, {
    String namaKolom = 'Kolom ini',
    bool opsional = false,
  }) {
    final bersih = rapikanTeks(v ?? '');
    if (bersih.isEmpty) {
      return opsional ? null : '$namaKolom wajib diisi.';
    }
    if (bersih.length < min) {
      return '$namaKolom minimal $min karakter.';
    }
    if (bersih.length > maks) {
      return '$namaKolom maksimal $maks karakter.';
    }
    return null;
  }

  static String? rentangAngka(
    String? v,
    int min,
    int maks, {
    String namaKolom = 'Nilai',
    bool opsional = false,
    String satuan = '',
  }) {
    final bersih = (v ?? '').trim();
    if (bersih.isEmpty) {
      return opsional ? null : '$namaKolom wajib diisi.';
    }
    if (!RegExp(r'^\d+$').hasMatch(bersih)) {
      return '$namaKolom hanya boleh berisi angka bulat.';
    }
    final n = int.tryParse(bersih);
    if (n == null || n < min || n > maks) {
      final suf = satuan.isNotEmpty ? ' $satuan' : '';
      return '$namaKolom harus antara $min–$maks$suf.';
    }
    return null;
  }

  static String? nama(
    String? v, {
    String namaKolom = 'Nama',
    bool opsional = false,
  }) {
    final bersih = rapikanTeks(v ?? '');
    if (bersih.isEmpty) {
      return opsional ? null : '$namaKolom wajib diisi.';
    }
    if (bersih.length < 3 || bersih.length > 100) {
      return '$namaKolom harus 3–100 karakter.';
    }
    if (!RegExp(r"^[a-zA-ZÀ-ÿ\s\.,'\-]+$").hasMatch(bersih)) {
      return '$namaKolom tidak boleh mengandung angka atau simbol aneh.';
    }
    return null;
  }

  static String? usia(String? v, {bool satuanBulan = false, bool opsional = true}) {
    final bersih = (v ?? '').trim();
    if (bersih.isEmpty) {
      return opsional ? null : 'Usia wajib diisi.';
    }
    if (!RegExp(r'^\d+$').hasMatch(bersih)) {
      return 'Usia hanya boleh berupa angka.';
    }
    final n = int.tryParse(bersih);
    if (satuanBulan) {
      if (n == null || n < 0 || n > 11) {
        return 'Usia dalam bulan harus 0–11 bulan.';
      }
    } else {
      if (n == null || n < 0 || n > 120) {
        return 'Usia harus 0–120 tahun.';
      }
    }
    return null;
  }

  static String? telepon(String? v, {bool wajibIsi = false}) {
    final bersih = normalisasiTelepon(v ?? '');
    if (bersih.isEmpty) {
      return wajibIsi ? 'Nomor telepon wajib diisi.' : null;
    }
    if (!bersih.startsWith('08') || bersih.length < 10 || bersih.length > 13) {
      return 'Nomor telepon harus 10–13 digit dan diawali 08.';
    }
    return null;
  }

  static String? username(String? v) {
    final bersih = (v ?? '').trim().toLowerCase();
    if (bersih.isEmpty) return 'Username wajib diisi.';
    if (bersih.length < 4 || bersih.length > 30) {
      return 'Username harus 4–30 karakter.';
    }
    if (!RegExp(r'^[a-z0-9\._]+$').hasMatch(bersih)) {
      return 'Username hanya boleh huruf kecil, angka, titik, atau garis bawah.';
    }
    return null;
  }

  static String? kataSandi(String? v, {bool cekKekuatan = true}) {
    final s = v ?? '';
    if (s.isEmpty) return 'Kata sandi wajib diisi.';
    if (!cekKekuatan) return null;
    if (s.length < 8 || s.length > 64) {
      return 'Kata sandi harus 8–64 karakter.';
    }
    final adaHuruf = RegExp(r'[a-zA-Z]').hasMatch(s);
    final adaAngka = RegExp(r'[0-9]').hasMatch(s);
    if (!adaHuruf || !adaAngka) {
      return 'Kata sandi wajib mengandung kombinasi huruf dan angka.';
    }
    return null;
  }

  static String? ulangiKataSandi(String? v, String kataSandiBaru) {
    if (v == null || v.isEmpty) return 'Ulangi kata sandi baru wajib diisi.';
    if (v != kataSandiBaru) return 'Konfirmasi kata sandi tidak sama.';
    return null;
  }

  static String? kode(String? v, {String namaKolom = 'Kode'}) {
    final bersih = (v ?? '').trim().toUpperCase();
    if (bersih.isEmpty) return '$namaKolom wajib diisi.';
    if (bersih.length < 2 || bersih.length > 20) {
      return '$namaKolom harus 2–20 karakter.';
    }
    if (!RegExp(r'^[A-Z0-9\-]+$').hasMatch(bersih)) {
      return '$namaKolom hanya boleh huruf, angka, dan tanda hubung.';
    }
    return null;
  }

  static String? barcode(String? v) {
    final bersih = (v ?? '').trim();
    if (bersih.isEmpty) return null;
    if (!RegExp(r'^\d{8,14}$').hasMatch(bersih)) {
      return 'Barcode harus 8–14 digit angka.';
    }
    return null;
  }

  static String? nomorBatch(String? v) {
    final bersih = (v ?? '').trim().toUpperCase();
    if (bersih.isEmpty) return 'Nomor batch wajib diisi.';
    if (bersih.length < 3 || bersih.length > 30) {
      return 'Nomor batch harus 3–30 karakter.';
    }
    if (!RegExp(r'^[A-Z0-9\-]+$').hasMatch(bersih)) {
      return 'Nomor batch hanya boleh huruf, angka, dan tanda hubung.';
    }
    return null;
  }

  static String? namaBarang(String? v) {
    final bersih = rapikanTeks(v ?? '');
    if (bersih.isEmpty) return 'Nama barang wajib diisi.';
    if (bersih.length < 3 || bersih.length > 120) {
      return 'Nama barang harus 3–120 karakter.';
    }
    if (!RegExp(r'^[a-zA-Z0-9À-ÿ\s\.,\-\/\(\)%]+$').hasMatch(bersih)) {
      return 'Nama barang mengandung karakter tidak diizinkan.';
    }
    return null;
  }

  static String? rupiah(
    String? v, {
    int min = 1,
    int maks = 999999999,
    String namaKolom = 'Nominal',
  }) {
    final bersih = (v ?? '').trim();
    if (bersih.isEmpty) return '$namaKolom wajib diisi.';
    final nominal = parseRupiahInput(bersih);
    if (nominal < min) {
      return '$namaKolom minimal ${formatRupiah(min)}.';
    }
    if (nominal > maks) {
      return '$namaKolom maksimal ${formatRupiah(maks)}.';
    }
    return null;
  }

  static String? persen(String? v, {bool opsional = false}) =>
      rentangAngka(v, 0, 100,
          namaKolom: 'Persentase', opsional: opsional, satuan: '%');

  static String? nomorRekening(String? v, {bool opsional = true}) {
    final bersih = (v ?? '').replaceAll(RegExp(r'[^0-9]'), '');
    if (bersih.isEmpty) {
      return opsional ? null : 'Nomor rekening wajib diisi.';
    }
    if (bersih.length < 8 || bersih.length > 16) {
      return 'Nomor rekening harus 8–16 digit angka.';
    }
    return null;
  }

  static String? referensiEdc(String? v) {
    final bersih = (v ?? '').trim().toUpperCase();
    if (bersih.isEmpty) return 'Nomor approval / referensi EDC wajib diisi.';
    if (bersih.length < 6 || bersih.length > 20) {
      return 'Nomor approval EDC harus 6–20 karakter.';
    }
    if (!RegExp(r'^[A-Z0-9]+$').hasMatch(bersih)) {
      return 'Nomor approval hanya boleh huruf dan angka.';
    }
    return null;
  }

  static String? nomorFaktur(String? v) {
    final bersih = (v ?? '').trim().toUpperCase();
    if (bersih.isEmpty) return 'Nomor faktur wajib diisi.';
    if (bersih.length < 3 || bersih.length > 40) {
      return 'Nomor faktur harus 3–40 karakter.';
    }
    if (!RegExp(r'^[A-Z0-9\-\/\.]+$').hasMatch(bersih)) {
      return 'Nomor faktur hanya boleh huruf, angka, -, /, atau titik.';
    }
    return null;
  }

  static String? nomorResep(String? v, {bool opsional = false}) {
    final bersih = (v ?? '').trim().toUpperCase();
    if (bersih.isEmpty) {
      return opsional ? null : 'Nomor resep wajib diisi.';
    }
    if (bersih.length < 3 || bersih.length > 40) {
      return 'Nomor resep harus 3–40 karakter.';
    }
    if (!RegExp(r'^[A-Z0-9\-\/]+$').hasMatch(bersih)) {
      return 'Nomor resep hanya boleh huruf, angka, -, atau /.';
    }
    return null;
  }

  static String? alasanWajib(String? v) =>
      panjang(v, 10, 500, namaKolom: 'Alasan');

  static String? urlServer(String? v) {
    final bersih = (v ?? '').trim();
    if (bersih.isEmpty) return 'Alamat server wajib diisi.';
    final uri = Uri.tryParse(bersih);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      return 'URL harus diawali http:// atau https:// dengan alamat host valid.';
    }
    if (uri.hasPort && (uri.port < 1 || uri.port > 65535)) {
      return 'Port server harus antara 1–65535.';
    }
    return null;
  }

  static String? struk58mm(String? v, {String namaKolom = 'Teks struk'}) {
    final s = v ?? '';
    if (s.isEmpty) return null;
    final baris = s.split('\n');
    if (baris.length > 3) return '$namaKolom maksimal 3 baris.';
    for (final b in baris) {
      if (b.length > 32) {
        return 'Setiap baris $namaKolom maksimal 32 karakter (kertas 58 mm).';
      }
    }
    return null;
  }

  /// Hitung skor kekuatan kata sandi (0: sangat lemah, 1: lemah, 2: sedang, 3: kuat).
  static int skorKataSandi(String sandi) {
    if (sandi.isEmpty) return 0;
    int skor = 0;
    if (sandi.length >= 8) skor++;
    if (RegExp(r'[a-zA-Z]').hasMatch(sandi) &&
        RegExp(r'[0-9]').hasMatch(sandi)) {
      skor++;
    }
    if (sandi.length >= 12 ||
        RegExp(r'[A-Z]').hasMatch(sandi) &&
            RegExp(r'[a-z]').hasMatch(sandi) &&
            RegExp(r'[^a-zA-Z0-9]').hasMatch(sandi)) {
      skor++;
    }
    return skor;
  }
}

/// ============================================================================
/// PRESET KOLOM SIAP PAKAI (di atas IsianTeksPos)
/// ============================================================================

class IsianNamaOrang extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String? placeholder;
  final String? pesanSalah;
  final bool opsional;
  final ValueChanged<String>? onChanged;

  const IsianNamaOrang({
    super.key,
    required this.controller,
    required this.label,
    this.placeholder,
    this.pesanSalah,
    this.opsional = false,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return IsianTeksPos(
      controller: controller,
      label: label,
      placeholder: placeholder,
      pesanSalah: pesanSalah,
      maxLength: 100,
      keyboardType: TextInputType.name,
      textCapitalization: TextCapitalization.words,
      inputFormatters: [FormatIsian.hanyaHuruf],
      validator: (v) =>
          ValidasiIsian.nama(v, namaKolom: label, opsional: opsional),
      onChanged: onChanged,
    );
  }
}

/// Kolom Usia dengan pilihan satuan Tahun (0–120) atau Bulan (0–11 untuk bayi).
class IsianUsia extends StatelessWidget {
  final TextEditingController controller;
  final String satuan; // 'tahun' | 'bulan'
  final ValueChanged<String> onUbahSatuan;
  final ValueChanged<String>? onChanged;
  final bool opsional;

  const IsianUsia({
    super.key,
    required this.controller,
    required this.satuan,
    required this.onUbahSatuan,
    this.onChanged,
    this.opsional = true,
  });

  @override
  Widget build(BuildContext context) {
    final adalahBulan = satuan == 'bulan';
    final maks = adalahBulan ? 11 : 120;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: IsianTeksPos(
            controller: controller,
            label: adalahBulan ? 'Usia (bln)' : 'Usia (th)',
            placeholder: adalahBulan ? '0–11' : '0–120',
            maxLength: adalahBulan ? 2 : 3,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FormatIsian.hanyaAngka,
              FormatIsian.batasAngkaMaks(maks),
            ],
            validator: (v) => ValidasiIsian.usia(
              v,
              satuanBulan: adalahBulan,
              opsional: opsional,
            ),
            onChanged: onChanged,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 2,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Satuan',
                style: TokenTipografi.tabel.copyWith(
                  fontWeight: FontWeight.w600,
                  color: TokenTeks.sekunder,
                ),
              ),
              const SizedBox(height: TokenJarak.j1),
              DropdownButtonFormField<String>(
                initialValue: satuan,
                isExpanded: true,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: TokenLatar.latar,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(TokenRadius.kecil),
                    borderSide: const BorderSide(color: TokenGaris.isian),
                  ),
                ),
                items: const [
                  DropdownMenuItem(value: 'tahun', child: Text('Tahun')),
                  DropdownMenuItem(value: 'bulan', child: Text('Bulan')),
                ],
                onChanged: (v) {
                  if (v != null) {
                    final angka = int.tryParse(controller.text.trim());
                    if (v == 'bulan' && angka != null && angka > 11) {
                      controller.clear();
                    }
                    onUbahSatuan(v);
                  }
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class IsianTelepon extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final bool wajibIsi;
  final String? pesanSalah;
  final ValueChanged<String>? onChanged;

  const IsianTelepon({
    super.key,
    required this.controller,
    this.label = 'Telepon',
    this.wajibIsi = false,
    this.pesanSalah,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return IsianTeksPos(
      controller: controller,
      label: label,
      placeholder: '0812xxxxxxxx',
      pesanSalah: pesanSalah,
      maxLength: 13,
      keyboardType: TextInputType.phone,
      inputFormatters: [FormatIsian.formatTelepon],
      validator: (v) => ValidasiIsian.telepon(v, wajibIsi: wajibIsi),
      onChanged: onChanged,
    );
  }
}

class IsianKode extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String? placeholder;
  final String? pesanSalah;
  final int maxLength;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onChanged;

  const IsianKode({
    super.key,
    required this.controller,
    required this.label,
    this.placeholder,
    this.pesanSalah,
    this.maxLength = 20,
    this.validator,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return IsianTeksPos(
      controller: controller,
      label: label,
      placeholder: placeholder,
      pesanSalah: pesanSalah,
      maxLength: maxLength,
      textCapitalization: TextCapitalization.characters,
      inputFormatters: FormatIsian.hurufAngka,
      validator: validator ?? (v) => ValidasiIsian.kode(v, namaKolom: label),
      onChanged: onChanged,
    );
  }
}

class IsianKataSandi extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final String? placeholder;
  final String? pesanSalah;
  final bool cekKekuatan;
  final bool tampilkanIndikator;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onFieldSubmitted;

  const IsianKataSandi({
    super.key,
    required this.controller,
    this.label = 'Kata Sandi',
    this.placeholder,
    this.pesanSalah,
    this.cekKekuatan = true,
    this.tampilkanIndikator = false,
    this.validator,
    this.onChanged,
    this.onFieldSubmitted,
  });

  @override
  State<IsianKataSandi> createState() => _IsianKataSandiState();
}

class _IsianKataSandiState extends State<IsianKataSandi> {
  bool _sembunyi = true;

  @override
  Widget build(BuildContext context) {
    final skor = ValidasiIsian.skorKataSandi(widget.controller.text);
    final (labelSkor, warnaSkor) = switch (skor) {
      0 => ('', AppColors.border),
      1 => ('Lemah — minimal 8 karakter dengan huruf & angka', AppColors.danger),
      2 => ('Sedang — sudah memenuhi syarat', AppColors.warning),
      _ => ('Kuat', AppColors.success),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        IsianTeksPos(
          controller: widget.controller,
          label: widget.label,
          placeholder: widget.placeholder ?? 'Minimal 8 karakter (huruf & angka)',
          pesanSalah: widget.pesanSalah,
          sembunyikan: _sembunyi,
          maxLength: 64,
          validator: widget.validator ??
              (v) => ValidasiIsian.kataSandi(v,
                  cekKekuatan: widget.cekKekuatan),
          onChanged: (v) {
            if (widget.tampilkanIndikator) setState(() {});
            widget.onChanged?.call(v);
          },
          onFieldSubmitted: widget.onFieldSubmitted,
          akhiran: IconButton(
            onPressed: () => setState(() => _sembunyi = !_sembunyi),
            icon: Icon(
              _sembunyi ? LucideIcons.eye : LucideIcons.eyeOff,
              size: 18,
              color: AppColors.textSecondary,
            ),
            tooltip: _sembunyi ? 'Tampilkan kata sandi' : 'Sembunyikan kata sandi',
          ),
        ),
        if (widget.tampilkanIndikator && widget.controller.text.isNotEmpty) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              for (int i = 1; i <= 3; i++) ...[
                if (i > 1) const SizedBox(width: 4),
                Expanded(
                  child: Container(
                    height: 4,
                    decoration: BoxDecoration(
                      color: i <= skor ? warnaSkor : AppColors.surfaceAlt,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          Text(
            labelSkor,
            style: TokenTipografi.keterangan.copyWith(color: warnaSkor),
          ),
        ],
      ],
    );
  }
}

class IsianCatatan extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String? placeholder;
  final String? pesanSalah;
  final int maxLength;
  final int minLength;
  final bool wajibIsi;
  final int maksBaris;
  final ValueChanged<String>? onChanged;

  const IsianCatatan({
    super.key,
    required this.controller,
    required this.label,
    this.placeholder,
    this.pesanSalah,
    this.maxLength = 250,
    this.minLength = 0,
    this.wajibIsi = false,
    this.maksBaris = 3,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return IsianTeksPos(
      controller: controller,
      label: label,
      placeholder: placeholder,
      pesanSalah: pesanSalah,
      maxLength: maxLength,
      maksBaris: maksBaris,
      tampilkanPenghitung: true,
      textCapitalization: TextCapitalization.sentences,
      validator: (v) {
        if (wajibIsi || minLength > 0) {
          return ValidasiIsian.panjang(
            v,
            minLength > 0 ? minLength : 1,
            maxLength,
            namaKolom: label,
            opsional: !wajibIsi,
          );
        }
        return ValidasiIsian.panjang(
          v,
          0,
          maxLength,
          namaKolom: label,
          opsional: true,
        );
      },
      onChanged: onChanged,
    );
  }
}
