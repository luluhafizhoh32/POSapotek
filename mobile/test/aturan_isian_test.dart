import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pharmapos_mobile/inti/aturan_isian.dart';

TextEditingValue _ketik(TextInputFormatter f, String lama, String baru) {
  return f.formatEditUpdate(
    TextEditingValue(text: lama),
    TextEditingValue(text: baru),
  );
}

void main() {
  group('Formatter aturan_isian.dart', () {
    test('Usia: "12tg" terfilter jadi "12" dan > 120 ditolak formatter', () {
      final fAngka = FormatIsian.hanyaAngka;
      expect(_ketik(fAngka, '', '12tg').text, '12');

      final fMaks = FormatIsian.batasAngkaMaks(120);
      expect(_ketik(fMaks, '12', '120').text, '120');
      expect(_ketik(fMaks, '12', '121').text, '12'); // ditolak
    });

    test('Telepon: "0812abc" terfilter jadi angka & +62 diubah menjadi 0', () {
      final f = FormatIsian.formatTelepon;
      expect(_ketik(f, '', '0812abc3456').text, '08123456');
      expect(_ketik(f, '', '+628123456789').text, '08123456789');
      expect(_ketik(f, '', '08123456789012345').text.length, 13);
    });

    test('Rupiah: "15000" tampil "15.000" dan melebihi 999.999.999 ditolak', () {
      final f = FormatIsian.formatRupiahSaatKetik();
      expect(_ketik(f, '', '15000').text, '15.000');
      expect(_ketik(f, '999.999.999', '1000000000').text, '999.999.999');
    });

    test('Nama orang menolak angka tetapi mengizinkan gelar dr., Sp.PD', () {
      final f = FormatIsian.hanyaHuruf;
      expect(_ketik(f, '', 'dr. Cintya, Sp.PD').text, 'dr. Cintya, Sp.PD');
      expect(_ketik(f, '', 'Budi 123').text, 'Budi ');
    });

    test('Kode otomatis huruf besar tanpa spasi', () {
      var val = const TextEditingValue(text: 'pct-500 a');
      for (final f in FormatIsian.hurufAngka) {
        val = f.formatEditUpdate(TextEditingValue.empty, val);
      }
      expect(val.text, 'PCT-500A');
    });
  });

  group('Validator aturan_isian.dart', () {
    test('Usia tahun (0-120) & bulan (0-11)', () {
      expect(ValidasiIsian.usia('12tg'), isNotNull);
      expect(ValidasiIsian.usia('121'), isNotNull);
      expect(ValidasiIsian.usia('0'), isNull);
      expect(ValidasiIsian.usia('120'), isNull);
      expect(ValidasiIsian.usia('12', satuanBulan: true), isNotNull);
      expect(ValidasiIsian.usia('11', satuanBulan: true), isNull);
    });

    test('Kata sandi wajib >= 8 karakter dengan huruf & angka', () {
      expect(ValidasiIsian.kataSandi('abcdefgh'), isNotNull); // tanpa angka
      expect(ValidasiIsian.kataSandi('12345678'), isNotNull); // tanpa huruf
      expect(ValidasiIsian.kataSandi('abc123'), isNotNull); // < 8
      expect(ValidasiIsian.kataSandi('Demo12345'), isNull);
    });

    test('Telepon, barcode, nomor rekening, URL server, alasan', () {
      expect(ValidasiIsian.telepon('08123456789'), isNull);
      expect(ValidasiIsian.telepon('0211234567'), isNotNull);
      expect(ValidasiIsian.telepon('08123'), isNotNull);

      expect(ValidasiIsian.barcode('899000100001'), isNull);
      expect(ValidasiIsian.barcode('12345'), isNotNull);

      expect(ValidasiIsian.nomorRekening('1042008912'), isNull);
      expect(ValidasiIsian.nomorRekening('1234'), isNotNull);

      expect(ValidasiIsian.urlServer('http://192.168.1.5:3000'), isNull);
      expect(ValidasiIsian.urlServer('localhost:3000'), isNotNull);

      expect(ValidasiIsian.alasanWajib('rusak'), isNotNull); // < 10
      expect(ValidasiIsian.alasanWajib('Kemasan rusak terkena air hujan'), isNull);
    });

    test('Helper rapikanTeks & kapitalTiapKata', () {
      expect(rapikanTeks('  budi   santoso  '), 'budi santoso');
      expect(kapitalTiapKata('  dr. rina   kusuma  '), 'dr. Rina Kusuma');
    });
  });
}
