import 'package:flutter_test/flutter_test.dart';
import 'package:pharmapos_mobile/data/logika/akuntansi_logika.dart';
import 'package:pharmapos_mobile/data/logika/fefo_logika.dart';
import 'package:pharmapos_mobile/data/logika/interaksi_logika.dart';
import 'package:pharmapos_mobile/data/logika/sandi_lokal.dart';

void main() {
  group('SandiLokal (PBKDF2-HMAC-SHA256)', () {
    test('hash dengan salt acak dan verifikasi sandi benar/salah', () {
      final hash1 = SandiLokal.hashKataSandi('Demo12345');
      final hash2 = SandiLokal.hashKataSandi('Demo12345');
      expect(hash1, isNot(hash2)); // salt unik
      expect(hash1.startsWith('pbkdf2_sha256\$10000\$'), isTrue);
      expect(SandiLokal.verifikasiKataSandi('Demo12345', hash1), isTrue);
      expect(SandiLokal.verifikasiKataSandi('Salah1234', hash1), isFalse);
    });
  });

  group('FEFO Logika Murni', () {
    test('alokasi lintas 2 batch sesuai ED tercepat dan lewati batch kedaluwarsa',
        () {
      final batches = [
        const BatchStokFefo(
          id: 1,
          barangId: 10,
          nomorBatch: 'B-EXP',
          tanggalKedaluwarsa: '2026-12-01', // sudah lewat
          hargaBeli: 5000,
          stok: 50,
        ),
        const BatchStokFefo(
          id: 2,
          barangId: 10,
          nomorBatch: 'B-02',
          tanggalKedaluwarsa: '2027-06-30',
          hargaBeli: 6500,
          stok: 20,
        ),
        const BatchStokFefo(
          id: 3,
          barangId: 10,
          nomorBatch: 'B-01',
          tanggalKedaluwarsa: '2027-02-15', // paling dekat layak jual
          hargaBeli: 6000,
          stok: 10,
        ),
      ];

      final hasil = alokasiStokFefo(
        semuaBatchBarang: batches,
        jumlahDiminta: 15,
        hariIniIso: '2026-12-10',
      );
      expect(hasil.ok, isTrue);
      expect(hasil.pengambilan, hasLength(2));
      expect(hasil.pengambilan[0].nomorBatch, 'B-01');
      expect(hasil.pengambilan[0].jumlah, 10);
      expect(hasil.pengambilan[1].nomorBatch, 'B-02');
      expect(hasil.pengambilan[1].jumlah, 5);
      expect(hasil.totalHpp, 10 * 6000 + 5 * 6500);
    });

    test('mengembalikan semua_batch_kedaluwarsa bila semua batch lewat ED', () {
      final hasil = alokasiStokFefo(
        semuaBatchBarang: const [
          BatchStokFefo(
            id: 1,
            barangId: 10,
            nomorBatch: 'B-EXP',
            tanggalKedaluwarsa: '2026-11-01',
            hargaBeli: 5000,
            stok: 10,
          ),
        ],
        jumlahDiminta: 1,
        hariIniIso: '2026-12-10',
      );
      expect(hasil.status, 'semua_batch_kedaluwarsa');
    });

    test('AB-01: batch yang kedaluwarsa hari ini tidak dijual, yang kedaluwarsa besok dijual', () {
      BatchStokFefo batch(int id, String ed) => BatchStokFefo(
            id: id,
            barangId: 10,
            nomorBatch: 'B-$id',
            tanggalKedaluwarsa: ed,
            hargaBeli: 5000,
            stok: 5,
          );
      final hariIni = alokasiStokFefo(
        semuaBatchBarang: [batch(1, '2026-12-10')],
        jumlahDiminta: 1,
        hariIniIso: '2026-12-10',
      );
      expect(hariIni.status, 'semua_batch_kedaluwarsa');
      final besok = alokasiStokFefo(
        semuaBatchBarang: [batch(1, '2026-12-10'), batch(2, '2026-12-11')],
        jumlahDiminta: 5,
        hariIniIso: '2026-12-10',
      );
      expect(besok.pengambilan.map((p) => p.batchId).toList(), [2]);
    });
  });

  group('Akuntansi Logika Murni', () {
    test('jurnal penjualan, penerimaan, pengurangan selalu seimbang & laba rugi akurat',
        () {
      final jTerima = buatBarisJurnalPenerimaan(total: 100000);
      expect(apakahJurnalSeimbang(jTerima), isTrue);

      final jJual = buatBarisJurnalPenjualan(
        caraBayar: 'tunai',
        total: 150000,
        totalHpp: 92500,
      );
      expect(apakahJurnalSeimbang(jJual), isTrue);

      final jKurang = buatBarisJurnalPengurangan(totalNilai: 12000);
      expect(apakahJurnalSeimbang(jKurang), isTrue);

      final lr = hitungLabaRugiDariSaldo({
        '4110': (debit: 0, kredit: 150000),
        '5110': (debit: 92500, kredit: 0),
        '5120': (debit: 12000, kredit: 0),
      });
      expect(lr.pendapatan, 150000);
      expect(lr.hpp, 92500);
      expect(lr.labaKotor, 57500);
      expect(lr.bebanOperasional, 12000);
      expect(lr.labaBersih, 45500);
    });
  });

  group('Interaksi Obat & Asisten Lokal', () {
    test('mendeteksi interaksi Simvastatin + Klaritromisin', () {
      final hasil = evaluasiInteraksiObat(
        daftarObat: ['Simvastatin 20 mg', 'Klaritromisin 500 mg'],
        aturan: const [
          AturanInteraksiObat(
            obatA: ['simvastatin'],
            obatB: ['klaritromisin'],
            judul: 'Simvastatin + Klaritromisin',
            tingkat: 'tinggi',
            mekanisme: 'CYP3A4',
            saran: 'Konfirmasi dokter',
          ),
        ],
      );
      expect(hasil['status_keamanan'], 'tinggi');
      expect(hasil['jumlah_interaksi'], 1);
    });

    test('asisten lokal menyertakan keterangan data lokal', () {
      final jwb = jawabAsistenLokal(
        pertanyaan: 'berapa omzet bulan ini?',
        omzetBulan: 150000,
        hppBulan: 92500,
        transaksiBulan: 3,
        jumlahDefekta: 2,
        jumlahNearExpired: 1,
        obatTerlaris: ['Paracetamol 500 mg (15 strip)'],
      );
      expect(jwb, contains('Rp150.000'));
      expect(jwb, contains('Jawaban dari data lokal'));
    });
  });
}
