import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../inti/format.dart';
import 'token.dart';

/// Logo resmi PharmaPOS (kotak squircle emerald dengan palang medis putih tebal seperti video).
class LogoPharmaPos extends StatelessWidget {
  final double ukuran;
  final bool terbalik;

  const LogoPharmaPos({
    super.key,
    this.ukuran = 44,
    this.terbalik = false,
  });

  @override
  Widget build(BuildContext context) {
    final tebal = ukuran * 0.19;
    final panjang = ukuran * 0.52;
    final warnaPalang = terbalik ? WarnaMentah.utama600 : Colors.white;

    return Container(
      width: ukuran,
      height: ukuran,
      decoration: BoxDecoration(
        gradient: terbalik
            ? null
            : const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF10B981), Color(0xFF047857)],
              ),
        color: terbalik ? Colors.white : null,
        borderRadius: BorderRadius.circular(ukuran * 0.28),
        boxShadow: [
          BoxShadow(
            color: terbalik ? const Color(0x2B000000) : const Color(0x40059669),
            blurRadius: ukuran * 0.25,
            offset: Offset(0, ukuran * 0.1),
          ),
        ],
      ),
      child: Center(
        child: SizedBox(
          width: panjang,
          height: panjang,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: panjang,
                height: tebal,
                decoration: BoxDecoration(
                  color: warnaPalang,
                  borderRadius: BorderRadius.circular(tebal * 0.25),
                ),
              ),
              Container(
                width: tebal,
                height: panjang,
                decoration: BoxDecoration(
                  color: warnaPalang,
                  borderRadius: BorderRadius.circular(tebal * 0.25),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Header Gradient PharmaPOS dengan logo + badge peran (KASIR / APOTEKER / GUDANG / OWNER).
class AppBarPharma extends StatelessWidget implements PreferredSizeWidget {
  final String peranLabel;
  final String? subjudul;
  final VoidCallback? onBukaNotifikasi;
  final int jumlahNotifikasi;
  final List<Widget>? aksiTambahan;

  const AppBarPharma({
    super.key,
    required this.peranLabel,
    this.subjudul,
    this.onBukaNotifikasi,
    this.jumlahNotifikasi = 0,
    this.aksiTambahan,
  });

  @override
  Size get preferredSize => const Size.fromHeight(68);

  @override
  Widget build(BuildContext context) {
    final bisaKembali = Navigator.of(context).canPop();
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(
          bottom: BorderSide(color: AppColors.border, width: 1),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(bisaKembali ? 6 : 12, 8, 12, 8),
          child: Row(
            children: [
              if (bisaKembali) ...[
                IconButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(
                    LucideIcons.arrowLeft,
                    size: 20,
                    color: AppColors.textPrimary,
                  ),
                  tooltip: 'Kembali',
                ),
                const SizedBox(width: 2),
              ],
              const LogoPharmaPos(ukuran: 32),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      subjudul ?? 'PharmaPOS',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TokenTipografi.subjudul.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                        height: 1.1,
                      ),
                    ),
                    Text(
                      'PharmaPOS · Kasir & Manajemen Apotek',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TokenTipografi.keterangan.copyWith(
                        color: AppColors.textSecondary,
                        height: 1.15,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 100),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.primaryTint,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.primarySoft),
                  ),
                  child: Text(
                    peranLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TokenTipografi.keterangan.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
              ),
              if (aksiTambahan != null) ...aksiTambahan!,
              if (onBukaNotifikasi != null)
                IconButton(
                  onPressed: onBukaNotifikasi,
                  icon: Badge(
                    isLabelVisible: jumlahNotifikasi > 0,
                    label: Text('$jumlahNotifikasi'),
                    child: const Icon(LucideIcons.bell,
                        color: AppColors.textPrimary),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

enum JenisTombol { utama, sekunder, bahaya }

/// 1. Tombol (tinggi 48, radius 4)
class TombolPos extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final JenisTombol jenis;
  final IconData? ikon;
  final bool penuh;
  final bool memuat;

  const TombolPos({
    super.key,
    required this.label,
    required this.onPressed,
    this.jenis = JenisTombol.utama,
    this.ikon,
    this.penuh = true,
    this.memuat = false,
  });

  @override
  Widget build(BuildContext context) {
    final aktif = onPressed != null && !memuat;

    Color latar;
    Color warnaTeks;
    BorderSide? garis;

    switch (jenis) {
      case JenisTombol.utama:
        latar = aktif ? TokenAksi.utama : TokenLatar.nonaktif;
        warnaTeks = aktif ? TokenTeks.diUtama : TokenTeks.nonaktif;
        garis = null;
      case JenisTombol.sekunder:
        latar = aktif ? TokenLatar.latar : TokenLatar.nonaktif;
        warnaTeks = aktif ? TokenTeks.utama : TokenTeks.nonaktif;
        garis = BorderSide(
          color: aktif ? TokenGaris.isian : TokenGaris.pemisah,
          width: TokenGarisTebal.t1,
        );
      case JenisTombol.bahaya:
        latar = aktif ? TokenStatus.bahayaTeks : TokenLatar.nonaktif;
        warnaTeks = aktif ? TokenTeks.diUtama : TokenTeks.nonaktif;
        garis = null;
    }

    final child = memuat
        ? SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(warnaTeks),
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (ikon != null) ...[
                Icon(ikon, size: TokenUkuran.ukuranIkon, color: warnaTeks),
                const SizedBox(width: TokenJarak.j2),
              ],
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TokenTipografi.dasar.copyWith(
                      color: warnaTeks,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          );

    return ConstrainedBox(
      constraints: BoxConstraints(
        minWidth: penuh ? double.infinity : 0,
        minHeight: TokenUkuran.tinggiTombol,
      ),
      child: ElevatedButton(
        onPressed: aktif ? onPressed : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: latar,
          disabledBackgroundColor: TokenLatar.nonaktif,
          foregroundColor: warnaTeks,
          elevation: 0,
          shadowColor: Colors.transparent,
          padding: const EdgeInsets.symmetric(
            horizontal: TokenJarak.j4,
            vertical: TokenJarak.j2,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(TokenRadius.kecil),
            side: garis ?? BorderSide.none,
          ),
        ),
        child: child,
      ),
    );
  }
}

/// 2. Isian teks (tinggi 48, garis-isian 1 px; fokus 2 px; salah bahaya-600 2 px + pesan)
class IsianTeksPos extends StatelessWidget {
  final TextEditingController? controller;
  final String label;
  final String? placeholder;
  final String? pesanSalah;
  final String? teksBantu;
  final bool sembunyikan;
  final Widget? akhiran;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onEditingComplete;
  final ValueChanged<String>? onFieldSubmitted;
  final bool readOnly;
  final int maksBaris;
  final int? maxLength;
  final bool tampilkanPenghitung;
  final FormFieldValidator<String>? validator;
  final TextCapitalization textCapitalization;
  final AutovalidateMode? autovalidateMode;
  final Widget? awalan;
  final FocusNode? focusNode;
  final TextInputAction? textInputAction;

  const IsianTeksPos({
    super.key,
    this.controller,
    required this.label,
    this.placeholder,
    this.pesanSalah,
    this.teksBantu,
    this.sembunyikan = false,
    this.akhiran,
    this.awalan,
    this.keyboardType,
    this.inputFormatters,
    this.onChanged,
    this.onEditingComplete,
    this.onFieldSubmitted,
    this.readOnly = false,
    this.maksBaris = 1,
    this.maxLength,
    this.tampilkanPenghitung = false,
    this.validator,
    this.textCapitalization = TextCapitalization.none,
    this.autovalidateMode,
    this.focusNode,
    this.textInputAction,
  });

  @override
  Widget build(BuildContext context) {
    final adaSalah = pesanSalah != null && pesanSalah!.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label.isNotEmpty) ...[
          Text(
            label,
            style: TokenTipografi.tabel.copyWith(
              fontWeight: FontWeight.w600,
              color: TokenTeks.sekunder,
            ),
          ),
          const SizedBox(height: TokenJarak.j1),
        ],
        TextFormField(
          controller: controller,
          focusNode: focusNode,
          obscureText: sembunyikan,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          onChanged: onChanged,
          onEditingComplete: onEditingComplete,
          onFieldSubmitted: onFieldSubmitted,
          readOnly: readOnly,
          maxLines: maksBaris,
          maxLength: maxLength,
          textCapitalization: textCapitalization,
          textInputAction: textInputAction,
          validator: validator,
          autovalidateMode: autovalidateMode ??
              (validator != null
                  ? AutovalidateMode.onUserInteraction
                  : AutovalidateMode.disabled),
          style: TokenTipografi.dasar,
          decoration: InputDecoration(
            hintText: placeholder,
            hintStyle:
                TokenTipografi.dasar.copyWith(color: TokenTeks.placeholder),
            filled: true,
            fillColor: readOnly ? TokenLatar.nonaktif : TokenLatar.latar,
            counterText: tampilkanPenghitung ? null : '',
            errorText: adaSalah ? pesanSalah : null,
            errorMaxLines: 2,
            helperText:
                !adaSalah && teksBantu != null && teksBantu!.isNotEmpty
                    ? teksBantu
                    : null,
            helperMaxLines: 2,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: TokenJarak.j3,
              vertical: 12,
            ),
            prefixIcon: awalan == null
                ? null
                : Padding(
                    padding: const EdgeInsets.only(left: 12, right: 6),
                    child: Center(widthFactor: 1.0, child: awalan),
                  ),
            prefixIconConstraints:
                const BoxConstraints(minWidth: 0, minHeight: 0),
            suffixIcon: akhiran,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(TokenRadius.kecil),
              borderSide: BorderSide(
                color: adaSalah ? TokenStatus.bahayaTeks : TokenGaris.isian,
                width: adaSalah ? TokenGarisTebal.t2 : TokenGarisTebal.t1,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(TokenRadius.kecil),
              borderSide: BorderSide(
                color: adaSalah ? TokenStatus.bahayaTeks : TokenAksi.fokus,
                width: TokenGarisTebal.t2,
              ),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(TokenRadius.kecil),
              borderSide: const BorderSide(
                color: TokenStatus.bahayaTeks,
                width: TokenGarisTebal.t2,
              ),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(TokenRadius.kecil),
              borderSide: const BorderSide(
                color: TokenStatus.bahayaTeks,
                width: TokenGarisTebal.t2,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 3. Isian angka rupiah (pemisah ribuan titik, awalan Rp, papan angka)
class IsianRupiahPos extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String? pesanSalah;
  final ValueChanged<int>? onChangedNominal;

  const IsianRupiahPos({
    super.key,
    required this.controller,
    required this.label,
    this.pesanSalah,
    this.onChangedNominal,
  });

  @override
  Widget build(BuildContext context) {
    final adaSalah = pesanSalah != null && pesanSalah!.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TokenTipografi.tabel.copyWith(
            fontWeight: FontWeight.w600,
            color: TokenTeks.sekunder,
          ),
        ),
        const SizedBox(height: TokenJarak.j1),
        SizedBox(
          height: TokenUkuran.tinggiIsian,
          child: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            style: TokenTipografi.angkaTabular(TokenTipografi.dasar),
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              _FormatterRibuan(),
            ],
            onChanged: (teks) {
              if (onChangedNominal != null) {
                onChangedNominal!(parseRupiahInput(teks));
              }
            },
            decoration: InputDecoration(
              prefixText: 'Rp ',
              prefixStyle: TokenTipografi.dasar.copyWith(
                color: TokenTeks.sekunder,
                fontWeight: FontWeight.w600,
              ),
              filled: true,
              fillColor: TokenLatar.latar,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: TokenJarak.j3,
                vertical: TokenJarak.j2,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(TokenRadius.kecil),
                borderSide: BorderSide(
                  color: adaSalah ? TokenStatus.bahayaTeks : TokenGaris.isian,
                  width: adaSalah ? TokenGarisTebal.t2 : TokenGarisTebal.t1,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(TokenRadius.kecil),
                borderSide: BorderSide(
                  color: adaSalah ? TokenStatus.bahayaTeks : TokenAksi.fokus,
                  width: TokenGarisTebal.t2,
                ),
              ),
            ),
          ),
        ),
        if (adaSalah) ...[
          const SizedBox(height: TokenJarak.j1),
          Text(
            pesanSalah!,
            style: TokenTipografi.keterangan
                .copyWith(color: TokenStatus.bahayaTeks),
          ),
        ],
      ],
    );
  }
}

class _FormatterRibuan extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return const TextEditingValue();
    final angka = int.tryParse(digits) ?? 0;
    final formatted = formatRibuan(angka);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

/// 4. Daftar pilihan (baris 48, penanda terpilih latar-terpilih)
class DaftarPilihanPos<T> extends StatelessWidget {
  final String label;
  final T? nilai;
  final List<({T nilai, String teks})> opsi;
  final ValueChanged<T> onPilih;

  const DaftarPilihanPos({
    super.key,
    required this.label,
    required this.nilai,
    required this.opsi,
    required this.onPilih,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TokenTipografi.tabel.copyWith(
            fontWeight: FontWeight.w600,
            color: TokenTeks.sekunder,
          ),
        ),
        const SizedBox(height: TokenJarak.j1),
        Container(
          decoration: BoxDecoration(
            color: TokenLatar.latar,
            border:
                Border.all(color: TokenGaris.isian, width: TokenGarisTebal.t1),
            borderRadius: BorderRadius.circular(TokenRadius.kecil),
          ),
          child: Column(
            children: opsi.map((o) {
              final terpilih = o.nilai == nilai;
              return InkWell(
                onTap: () => onPilih(o.nilai),
                child: Container(
                  height: TokenUkuran.tinggiBarisDaftar,
                  padding:
                      const EdgeInsets.symmetric(horizontal: TokenJarak.j3),
                  color: terpilih ? TokenLatar.terpilih : Colors.transparent,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          o.teks,
                          style: TokenTipografi.dasar.copyWith(
                            fontWeight:
                                terpilih ? FontWeight.w600 : FontWeight.w400,
                          ),
                        ),
                      ),
                      if (terpilih)
                        const Icon(LucideIcons.check,
                            size: 20, color: TokenAksi.utama),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}

/// 5. Tabel data sebagai daftar baris (baris >= 48, kepala 40 latar-kepala-tabel, angka rata kanan)
class TabelBarisPos extends StatelessWidget {
  final List<String> kepala;
  final List<List<String>> baris;
  final List<bool>? rataKanan;

  const TabelBarisPos({
    super.key,
    required this.kepala,
    required this.baris,
    this.rataKanan,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: TokenLatar.latar,
        border:
            Border.all(color: TokenGaris.pemisah, width: TokenGarisTebal.t1),
        borderRadius: BorderRadius.circular(TokenRadius.kecil),
      ),
      child: Column(
        children: [
          Container(
            height: TokenUkuran.tinggiKepalaTabel,
            color: TokenLatar.kepalaTabel,
            padding: const EdgeInsets.symmetric(horizontal: TokenJarak.j3),
            child: Row(
              children: List.generate(kepala.length, (i) {
                final kanan = rataKanan != null && i < rataKanan!.length
                    ? rataKanan![i]
                    : false;
                return Expanded(
                  child: Text(
                    kepala[i],
                    textAlign: kanan ? TextAlign.right : TextAlign.left,
                    style: TokenTipografi.tabel
                        .copyWith(fontWeight: FontWeight.w600),
                  ),
                );
              }),
            ),
          ),
          ...List.generate(baris.length, (idx) {
            final row = baris[idx];
            return Container(
              constraints: const BoxConstraints(
                  minHeight: TokenUkuran.tinggiBarisDaftar),
              padding: const EdgeInsets.symmetric(
                horizontal: TokenJarak.j3,
                vertical: TokenJarak.j2,
              ),
              decoration: BoxDecoration(
                color: idx.isOdd ? TokenLatar.selang : TokenLatar.latar,
                border: const Border(
                  top: BorderSide(
                      color: TokenGaris.pemisah, width: TokenGarisTebal.t1),
                ),
              ),
              child: Row(
                children: List.generate(row.length, (i) {
                  final kanan = rataKanan != null && i < rataKanan!.length
                      ? rataKanan![i]
                      : false;
                  return Expanded(
                    child: Text(
                      row[i],
                      textAlign: kanan ? TextAlign.right : TextAlign.left,
                      style: kanan
                          ? TokenTipografi.angkaTabular(TokenTipografi.tabel)
                          : TokenTipografi.tabel,
                    ),
                  );
                }),
              ),
            );
          }),
        ],
      ),
    );
  }
}

enum JenisPesan { berhasil, peringatan, bahaya, informasi }

/// 6. Pesan (4 jenis, penanda kiri 4 px, ikon + teks)
class PesanPos extends StatelessWidget {
  final JenisPesan jenis;
  final String teks;

  const PesanPos({super.key, required this.jenis, required this.teks});

  @override
  Widget build(BuildContext context) {
    final (Color warnaTeks, Color warnaLatar, IconData ikon) = switch (jenis) {
      JenisPesan.berhasil => (
          TokenStatus.berhasilTeks,
          TokenStatus.berhasilLatar,
          LucideIcons.checkCircle2
        ),
      JenisPesan.peringatan => (
          TokenStatus.peringatanTeks,
          TokenStatus.peringatanLatar,
          LucideIcons.alertTriangle
        ),
      JenisPesan.bahaya => (
          TokenStatus.bahayaTeks,
          TokenStatus.bahayaLatar,
          LucideIcons.alertCircle
        ),
      JenisPesan.informasi => (
          TokenStatus.informasiTeks,
          TokenStatus.informasiLatar,
          LucideIcons.info
        ),
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(TokenJarak.j3),
      decoration: BoxDecoration(
        color: warnaLatar,
        border: Border(
          left:
              BorderSide(color: warnaTeks, width: TokenGarisTebal.penandaPesan),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(ikon, size: TokenUkuran.ukuranIkon, color: warnaTeks),
          const SizedBox(width: TokenJarak.j2),
          Expanded(
            child: Text(
              teks,
              style: TokenTipografi.tabel
                  .copyWith(color: warnaTeks, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

/// 7. Kotak dialog (radius 8, bayangan-dialog, tombol di bawah)
Future<T?> tampilkanDialogPos<T>({
  required BuildContext context,
  required String judul,
  required Widget isi,
  required List<Widget> tombol,
}) {
  return showDialog<T>(
    context: context,
    barrierColor: TokenLatar.lapisanDialog,
    builder: (ctx) => Dialog(
      backgroundColor: TokenLatar.latar,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TokenRadius.sedang),
      ),
      child: Container(
        padding: const EdgeInsets.all(TokenJarak.j4),
        decoration: BoxDecoration(
          color: TokenLatar.latar,
          borderRadius: BorderRadius.circular(TokenRadius.sedang),
          boxShadow: TokenBayangan.dialog,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(judul, style: TokenTipografi.seksi),
            const SizedBox(height: TokenJarak.j3),
            isi,
            const SizedBox(height: TokenJarak.j4),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: tombol
                  .map((w) => Padding(
                        padding: const EdgeInsets.only(left: TokenJarak.j2),
                        child: w,
                      ))
                  .toList(),
            ),
          ],
        ),
      ),
    ),
  );
}

/// 8. Penanda status (lencana radius 4, ikon + teks)
class LencanaStatusPos extends StatelessWidget {
  final String status;

  const LencanaStatusPos({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final (String label, Color warnaTeks, Color warnaLatar, IconData ikon) =
        switch (status) {
      'tertunda' => (
          'Tertunda',
          TokenStatus.informasiTeks,
          TokenStatus.informasiLatar,
          LucideIcons.clock
        ),
      'mengirim' => (
          'Mengirim',
          TokenStatus.informasiTeks,
          TokenStatus.informasiLatar,
          LucideIcons.upload
        ),
      'gagal' => (
          'Gagal',
          TokenStatus.bahayaTeks,
          TokenStatus.bahayaLatar,
          LucideIcons.xCircle
        ),
      'menunggu' => (
          'Menunggu pengesahan',
          TokenStatus.peringatanTeks,
          TokenStatus.peringatanLatar,
          LucideIcons.clock
        ),
      'sudah_dihitung' => (
          'Sudah dihitung',
          TokenStatus.berhasilTeks,
          TokenStatus.berhasilLatar,
          LucideIcons.checkCircle2
        ),
      'belum_dihitung' => (
          'Belum dihitung',
          TokenStatus.informasiTeks,
          TokenStatus.informasiLatar,
          LucideIcons.clock
        ),
      'disahkan' => (
          'Disahkan',
          TokenStatus.berhasilTeks,
          TokenStatus.berhasilLatar,
          LucideIcons.checkCircle2
        ),
      'ditolak' => (
          'Ditolak',
          TokenStatus.bahayaTeks,
          TokenStatus.bahayaLatar,
          LucideIcons.xCircle
        ),
      'dikembalikan' => (
          'Dikembalikan',
          TokenStatus.informasiTeks,
          TokenStatus.informasiLatar,
          LucideIcons.rotateCcw
        ),
      'mendekati' => (
          'Mendekati kedaluwarsa',
          TokenStatus.peringatanTeks,
          TokenStatus.peringatanLatar,
          LucideIcons.alertTriangle
        ),
      'kedaluwarsa' => (
          'Kedaluwarsa',
          TokenStatus.bahayaTeks,
          TokenStatus.bahayaLatar,
          LucideIcons.alertCircle
        ),
      'terbuka' => (
          'Terbuka',
          TokenStatus.informasiTeks,
          TokenStatus.informasiLatar,
          LucideIcons.unlock
        ),
      'ditutup' => (
          'Ditutup',
          TokenStatus.berhasilTeks,
          TokenStatus.berhasilLatar,
          LucideIcons.lock
        ),
      'terbit' => (
          'Terbit',
          TokenStatus.berhasilTeks,
          TokenStatus.berhasilLatar,
          LucideIcons.checkCircle2
        ),
      'belum_terkirim' => (
          'Belum terkirim',
          TokenStatus.peringatanTeks,
          TokenStatus.peringatanLatar,
          LucideIcons.alertTriangle
        ),
      _ => (status, TokenTeks.sekunder, TokenLatar.selang, LucideIcons.info),
    };

    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: TokenJarak.j2, vertical: TokenJarak.j1),
      decoration: BoxDecoration(
        color: warnaLatar,
        borderRadius: BorderRadius.circular(TokenRadius.kecil),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(ikon, size: 16, color: warnaTeks),
          const SizedBox(width: TokenJarak.j1),
          Text(
            label,
            style: TokenTipografi.keterangan.copyWith(
              color: warnaTeks,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Tampilkan pesan berhasil yang jelas & terlihat (SnackBar hijau, 3 detik, otomatis hilang).
void tampilkanBerhasil(
  BuildContext context,
  String teks, {
  Duration durasi = const Duration(seconds: 3),
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Row(
        children: [
          const Icon(LucideIcons.checkCircle2, color: Colors.white, size: 18),
          const SizedBox(width: 8),
          Expanded(child: Text(teks)),
        ],
      ),
      backgroundColor: AppColors.success,
      behavior: SnackBarBehavior.floating,
      duration: durasi,
    ),
  );
}

/// Tampilkan pesan gagal yang jelas & terlihat (SnackBar merah, 4 detik, otomatis hilang).
void tampilkanGagal(
  BuildContext context,
  String teks, {
  Duration durasi = const Duration(seconds: 4),
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Row(
        children: [
          const Icon(LucideIcons.alertCircle, color: Colors.white, size: 18),
          const SizedBox(width: 8),
          Expanded(child: Text(teks)),
        ],
      ),
      backgroundColor: AppColors.danger,
      behavior: SnackBarBehavior.floating,
      duration: durasi,
    ),
  );
}
