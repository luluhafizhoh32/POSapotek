/// Parser GS1 DataMatrix / GS1-128 untuk nomor batch (10), ED (17), dan GTIN (01).
library;

class HasilGs1 {
  final String? gtin;
  final String? nomorBatch;
  final String? tanggalKedaluwarsa; // YYYY-MM-DD
  final String? serial;

  const HasilGs1({
    this.gtin,
    this.nomorBatch,
    this.tanggalKedaluwarsa,
    this.serial,
  });

  bool get valid => nomorBatch != null || tanggalKedaluwarsa != null || gtin != null;
}

bool _adalahKabisat(int tahun) =>
    (tahun % 4 == 0 && tahun % 100 != 0) || (tahun % 400 == 0);

int _hariDalamBulan(int tahun, int bulan) {
  switch (bulan) {
    case 2:
      return _adalahKabisat(tahun) ? 29 : 28;
    case 4:
    case 6:
    case 9:
    case 11:
      return 30;
    default:
      return 31;
  }
}

/// Konversi tanggal GS1 `YYMMDD` menjadi `YYYY-MM-DD`.
/// Mendukung hari `00` (berarti akhir bulan sesuai spesifikasi GS1).
String? parseTanggalGs1(String yymmdd) {
  if (yymmdd.length != 6 || !RegExp(r'^\d{6}$').hasMatch(yymmdd)) {
    return null;
  }
  final yy = int.parse(yymmdd.substring(0, 2));
  final mm = int.parse(yymmdd.substring(2, 4));
  final dd = int.parse(yymmdd.substring(4, 6));
  if (mm < 1 || mm > 12) return null;

  final tahun = 2000 + yy;
  final maksHari = _hariDalamBulan(tahun, mm);
  final hari = dd == 0 ? maksHari : dd;
  if (hari < 1 || hari > maksHari) return null;

  return '${tahun.toString().padLeft(4, '0')}-${mm.toString().padLeft(2, '0')}-${hari.toString().padLeft(2, '0')}';
}

/// Mem-parse string barcode GS1 DataMatrix atau GS1-128.
/// Mendukung:
/// - Format tanda kurung human-readable: `(01)08991234567890(17)270300(10)AMX2410A`
/// - Format mentah scanner dengan awalan `]d2` / `]C1` / `]Q3` dan pemisah FNC1/GS (`\x1D`)
/// Mengembalikan `null` jika input tidak valid atau tidak mengandung AI GS1 yang dikenali.
HasilGs1? parseGs1Barcode(String mentah) {
  var s = mentah.trim();
  if (s.isEmpty) return null;

  // Hapus symbology identifier GS1 opsional (]d2, ]C1, ]e0, ]Q3)
  if (s.startsWith(']') && s.length >= 3) {
    s = s.substring(3);
  }
  // Hapus FNC1 di awal jika ada
  if (s.startsWith('\x1D')) {
    s = s.substring(1);
  }

  String? gtin;
  String? batch;
  String? ed;
  String? serial;

  // Mode 1: Format tanda kurung (01)...(17)...(10)...
  if (s.contains('(') && s.contains(')')) {
    final re = RegExp(r'\((\d{2,4})\)([^\(\x1D]+)');
    final matches = re.allMatches(s).toList();
    if (matches.isEmpty) return null;
    for (final m in matches) {
      final ai = m.group(1)!;
      final val = m.group(2)!.trim();
      if (ai == '01') {
        if (!RegExp(r'^\d{14}$').hasMatch(val)) return null;
        gtin = val;
      } else if (ai == '17') {
        final tgl = parseTanggalGs1(val);
        if (tgl == null) return null;
        ed = tgl;
      } else if (ai == '10') {
        if (val.isEmpty || val.length > 20) return null;
        batch = val.toUpperCase();
      } else if (ai == '21') {
        if (val.isEmpty || val.length > 20) return null;
        serial = val;
      }
    }
    final res = HasilGs1(
      gtin: gtin,
      nomorBatch: batch,
      tanggalKedaluwarsa: ed,
      serial: serial,
    );
    return res.valid ? res : null;
  }

  // Mode 2: Format mentah GS1 (AI tetap + AI variabel dipisah \x1D)
  int i = 0;
  while (i < s.length) {
    if (s.codeUnitAt(i) == 0x1D) {
      i++;
      continue;
    }
    if (i + 2 > s.length) return null;
    final ai2 = s.substring(i, i + 2);

    if (ai2 == '01') {
      // Fixed length 14 digits
      if (i + 16 > s.length) return null;
      final val = s.substring(i + 2, i + 16);
      if (!RegExp(r'^\d{14}$').hasMatch(val)) return null;
      gtin = val;
      i += 16;
    } else if (ai2 == '17') {
      // Fixed length 6 digits YYMMDD
      if (i + 8 > s.length) return null;
      final val = s.substring(i + 2, i + 8);
      final tgl = parseTanggalGs1(val);
      if (tgl == null) return null;
      ed = tgl;
      i += 8;
    } else if (ai2 == '10' || ai2 == '21') {
      // Variable length 1..20 chars terminated by \x1D or end of string
      i += 2;
      final gsIdx = s.indexOf('\x1D', i);
      final end = gsIdx == -1 ? s.length : gsIdx;
      final val = s.substring(i, end).trim();
      if (val.isEmpty || val.length > 20) return null;
      if (ai2 == '10') {
        batch = val.toUpperCase();
      } else {
        serial = val;
      }
      i = gsIdx == -1 ? s.length : gsIdx + 1;
    } else {
      // AI tidak dikenali -> bukan barcode GS1 valid
      return null;
    }
  }

  final res = HasilGs1(
    gtin: gtin,
    nomorBatch: batch,
    tanggalKedaluwarsa: ed,
    serial: serial,
  );
  return res.valid ? res : null;
}
