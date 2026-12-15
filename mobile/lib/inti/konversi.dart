/// Helper konversi tipe toleran untuk data JSON dari API (Mode Server & Mode Lokal SQLite).
///
/// Menangani variasi representasi boolean (`true`/`false`, `1`/`0`, `"1"`/`"0"`, `"true"`/`"false"`)
/// tanpa memicu `TypeError` saat parsing respons.
bool bacaBool(dynamic nilai, {bool bawaan = false}) {
  if (nilai == null) return bawaan;
  if (nilai is bool) return nilai;
  if (nilai is num) return nilai != 0;
  if (nilai is String) {
    final s = nilai.trim().toLowerCase();
    if (s == 'true' || s == '1' || s == 't' || s == 'ya' || s == 'yes') {
      return true;
    }
    if (s == 'false' || s == '0' || s == 'f' || s == 'tidak' || s == 'no' || s.isEmpty) {
      return false;
    }
  }
  return bawaan;
}

int bacaInt(dynamic nilai, {int bawaan = 0}) {
  if (nilai == null) return bawaan;
  if (nilai is int) return nilai;
  if (nilai is num) return nilai.toInt();
  if (nilai is String) return int.tryParse(nilai.trim()) ?? bawaan;
  return bawaan;
}

double bacaDouble(dynamic nilai, {double bawaan = 0.0}) {
  if (nilai == null) return bawaan;
  if (nilai is double) return nilai;
  if (nilai is num) return nilai.toDouble();
  if (nilai is String) return double.tryParse(nilai.trim().replaceAll(',', '.')) ?? bawaan;
  return bawaan;
}

String bacaString(dynamic nilai, {String bawaan = ''}) {
  if (nilai == null) return bawaan;
  return nilai.toString();
}
