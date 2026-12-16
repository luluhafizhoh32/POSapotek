/// Parser & validator CSV untuk Import Barang + Stok Awal (Poin 8d).
class BarisImportBarangCsv {
  final int nomorBaris;
  final String nama;
  final String kode;
  final String? barcode;
  final String kategori;
  final String golongan;
  final String satuan;
  final int hargaJual;
  final int hargaBeli;
  final int stokMinimum;
  final String? nomorBatch;
  final String? tanggalKedaluwarsa;
  final int jumlahStok;
  final List<String> galat;

  const BarisImportBarangCsv({
    required this.nomorBaris,
    required this.nama,
    required this.kode,
    this.barcode,
    required this.kategori,
    required this.golongan,
    required this.satuan,
    required this.hargaJual,
    required this.hargaBeli,
    required this.stokMinimum,
    this.nomorBatch,
    this.tanggalKedaluwarsa,
    required this.jumlahStok,
    required this.galat,
  });

  bool get valid => galat.isEmpty;

  Map<String, dynamic> kePayloadBarang() => {
        if (kode.isNotEmpty) 'kode': kode,
        'nama': nama,
        if (barcode != null && barcode!.isNotEmpty) 'barcode': barcode,
        'kategori': kategori,
        'golongan': golongan,
        'satuan': satuan,
        'harga_beli_referensi': hargaBeli,
        'harga_jual': hargaJual,
        'stok_minimum': stokMinimum,
        if (jumlahStok > 0)
          'stok_awal': {
            'nomor_batch': nomorBatch!,
            'tanggal_kedaluwarsa': tanggalKedaluwarsa!,
            'jumlah': jumlahStok,
            'harga_beli': hargaBeli,
          },
      };
}

const String templateCsvBarang =
    'nama,kode,barcode,kategori,golongan,satuan,harga_jual,harga_beli,stok_minimum,nomor_batch,tanggal_kedaluwarsa,jumlah_stok\n'
    'Paracetamol 500 mg,PCT-500,8991001000011,generik,bebas,strip,4500,3200,20,PCT2601A,2028-06-30,50\n'
    'Amoxicillin 500 mg,AMX-500,8991001000172,generik,keras,strip,12000,8500,15,AMX2601A,2028-05-31,30\n';

const _golonganValid = {
  'bebas',
  'bebas_terbatas',
  'keras',
  'prekursor',
  'psikotropika',
  'narkotika',
};

const _kategoriValid = {'generik', 'paten'};

List<String> _pecahBarisCsv(String line) {
  final hasil = <String>[];
  final buf = StringBuffer();
  bool dalamKutip = false;
  for (int i = 0; i < line.length; i++) {
    final c = line[i];
    if (c == '"') {
      if (dalamKutip && i + 1 < line.length && line[i + 1] == '"') {
        buf.write('"');
        i++;
      } else {
        dalamKutip = !dalamKutip;
      }
    } else if (c == ',' && !dalamKutip) {
      hasil.add(buf.toString().trim());
      buf.clear();
    } else {
      buf.write(c);
    }
  }
  hasil.add(buf.toString().trim());
  return hasil;
}

List<BarisImportBarangCsv> parseDanValidasiCsvBarang(String csvMentah) {
  final barisTeks = csvMentah
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n')
      .split('\n')
      .where((l) => l.trim().isNotEmpty)
      .toList();
  if (barisTeks.isEmpty) return const [];

  // Lewati header jika baris pertama diawali 'nama'
  int mulai = 0;
  if (barisTeks.first.toLowerCase().startsWith('nama,')) {
    mulai = 1;
  }

  final hasil = <BarisImportBarangCsv>[];
  final kodeTerpakai = <String>{};
  final reTanggal = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  for (int i = mulai; i < barisTeks.length; i++) {
    final kol = _pecahBarisCsv(barisTeks[i]);
    String ambil(int idx) => idx < kol.length ? kol[idx].trim() : '';

    final nama = ambil(0);
    final kode = ambil(1).toUpperCase();
    final barcode = ambil(2);
    final kategori = ambil(3).isEmpty ? 'generik' : ambil(3).toLowerCase();
    final golongan = ambil(4).isEmpty ? 'bebas' : ambil(4).toLowerCase();
    final satuan = ambil(5).isEmpty ? 'strip' : ambil(5).toLowerCase();
    final hargaJual = int.tryParse(ambil(6).replaceAll('.', '')) ?? -1;
    final hargaBeli = int.tryParse(ambil(7).replaceAll('.', '')) ?? -1;
    final stokMin = int.tryParse(ambil(8).replaceAll('.', '')) ?? 0;
    final nomorBatch = ambil(9).toUpperCase();
    final tglEd = ambil(10);
    final jmlStok = int.tryParse(ambil(11).replaceAll('.', '')) ?? 0;

    final galat = <String>[];
    if (nama.length < 2) galat.add('Nama minimal 2 karakter');
    if (kode.isNotEmpty) {
      if (kode.length < 2) {
        galat.add('Kode barang minimal 2 karakter (atau kosongkan agar dibuat otomatis)');
      } else if (!kodeTerpakai.add(kode)) {
        galat.add('Kode duplikat di dalam CSV');
      }
    }
    if (!_kategoriValid.contains(kategori)) {
      galat.add('Kategori harus generik atau paten');
    }
    if (!_golonganValid.contains(golongan)) {
      galat.add('Golongan tidak dikenal ($golongan)');
    }
    if (hargaBeli < 0) galat.add('Harga beli tidak valid');
    if (hargaJual <= 0) {
      galat.add('Harga jual harus > 0');
    } else if (hargaBeli > 0 && hargaJual <= hargaBeli) {
      galat.add('Harga jual harus lebih besar dari harga beli');
    }
    if (stokMin < 0) galat.add('Stok minimum tidak boleh negatif');
    if (jmlStok < 0) galat.add('Jumlah stok awal tidak boleh negatif');
    if (jmlStok > 0) {
      if (nomorBatch.isEmpty) galat.add('Nomor batch wajib jika stok awal > 0');
      if (!reTanggal.hasMatch(tglEd) || DateTime.tryParse(tglEd) == null) {
        galat.add('Format tanggal kedaluwarsa harus YYYY-MM-DD');
      }
      if (hargaBeli <= 0) {
        galat.add('Harga beli wajib > 0 jika stok awal > 0');
      }
    }

    hasil.add(BarisImportBarangCsv(
      nomorBaris: i + 1,
      nama: nama,
      kode: kode,
      barcode: barcode.isEmpty ? null : barcode,
      kategori: kategori,
      golongan: golongan,
      satuan: satuan,
      hargaJual: hargaJual < 0 ? 0 : hargaJual,
      hargaBeli: hargaBeli < 0 ? 0 : hargaBeli,
      stokMinimum: stokMin < 0 ? 0 : stokMin,
      nomorBatch: nomorBatch.isEmpty ? null : nomorBatch,
      tanggalKedaluwarsa: tglEd.isEmpty ? null : tglEd,
      jumlahStok: jmlStok < 0 ? 0 : jmlStok,
      galat: galat,
    ));
  }
  return hasil;
}

String buatCsvBarisGagal(List<BarisImportBarangCsv> barisGagal) {
  final buf = StringBuffer('baris,kode,nama,alasan_gagal\n');
  for (final b in barisGagal) {
    buf.writeln('${b.nomorBaris},"${b.kode}","${b.nama}","${b.galat.join('; ')}"');
  }
  return buf.toString();
}
