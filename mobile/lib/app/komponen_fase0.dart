import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../inti/format.dart';
import 'komponen.dart';
import 'komponen_v2.dart';
import 'token.dart';

/// Chip status berwarna konsisten di seluruh aplikasi.
/// Menunggu = kuning/amber, Disahkan/Berhasil = hijau, Ditolak = merah,
/// Info = biru, Netral = abu-abu.
class ChipStatus extends StatelessWidget {
  final String label;
  final VarianStatus varian;
  final IconData? ikon;
  final bool padat;

  const ChipStatus({
    super.key,
    required this.label,
    this.varian = VarianStatus.neutral,
    this.ikon,
    this.padat = false,
  });

  /// Buat ChipStatus otomatis dari kode status backend (snake_case).
  factory ChipStatus.dariKode(
    String? kode, {
    Key? key,
    String? labelKustom,
    bool padat = false,
  }) {
    final k = (kode ?? '').toLowerCase();
    final varian = switch (k) {
      'disahkan' ||
      'disetujui' ||
      'ditebus' ||
      'sudah_ditebus' ||
      'lunas' ||
      'diterima' ||
      'berhasil' ||
      'selesai' ||
      'aman' ||
      'aktif' ||
      'diposting' =>
        VarianStatus.success,
      'menunggu' ||
      'menunggu_ttd' ||
      'menunggu_pengesahan' ||
      'tertunda' ||
      'sebagian' ||
      'sedang' ||
      'draf' =>
        VarianStatus.warning,
      'ditolak' ||
      'dibatalkan' ||
      'gagal' ||
      'tinggi' ||
      'bahaya' ||
      'kedaluwarsa' ||
      'nonaktif' =>
        VarianStatus.danger,
      'siap_ditebus' || 'terkirim' || 'terbuka' || 'belum_lunas' =>
        VarianStatus.info,
      _ => VarianStatus.neutral,
    };
    return ChipStatus(
      key: key,
      label: labelKustom ?? labelStatus(kode),
      varian: varian,
      padat: padat,
    );
  }

  @override
  Widget build(BuildContext context) {
    final (bg, fg, defaultIcon) = switch (varian) {
      VarianStatus.success => (
          AppColors.successBg,
          AppColors.success,
          LucideIcons.checkCircle2
        ),
      VarianStatus.warning => (
          AppColors.warningBg,
          AppColors.warning,
          LucideIcons.clock
        ),
      VarianStatus.danger => (
          AppColors.dangerBg,
          AppColors.danger,
          LucideIcons.xCircle
        ),
      VarianStatus.info => (
          AppColors.infoBg,
          AppColors.info,
          LucideIcons.info
        ),
      VarianStatus.neutral => (
          AppColors.surfaceAlt,
          AppColors.textSecondary,
          LucideIcons.circleDot
        ),
    };

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: padat ? 8 : 10,
        vertical: padat ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(ikon ?? defaultIcon, size: padat ? 12 : 13, color: fg),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TokenTipografi.keterangan.copyWith(
                fontSize: padat ? 11 : 12,
                color: fg,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartu daftar standar (pengganti daftar teks polos).
class KartuDaftar extends StatelessWidget {
  final IconData? ikon;
  final Color? warnaIkon;
  final Color? latarIkon;
  final String judul;
  final String? subjudul;
  final List<String> meta;
  final Widget? status;
  final Widget? trailing;
  final Widget? bawah;
  final bool tampilPanah;
  final VoidCallback? onTap;

  const KartuDaftar({
    super.key,
    this.ikon,
    this.warnaIkon,
    this.latarIkon,
    required this.judul,
    this.subjudul,
    this.meta = const [],
    this.status,
    this.trailing,
    this.bawah,
    this.tampilPanah = true,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final wIkon = warnaIkon ?? AppColors.primary;
    final lIkon = latarIkon ?? AppColors.primaryTint;

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(TokenRadius.sedang),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(TokenRadius.sedang),
        child: Container(
          padding: const EdgeInsets.all(TokenJarak.j4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(TokenRadius.sedang),
            border: Border.all(color: AppColors.border),
            boxShadow: AppShadows.card,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (ikon != null) ...[
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: lIkon,
                        borderRadius: BorderRadius.circular(TokenRadius.kecil),
                      ),
                      child: Icon(ikon, size: 20, color: wIkon),
                    ),
                    const SizedBox(width: TokenJarak.j3),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                judul,
                                style: TokenTipografi.dasar.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            if (status != null) ...[
                              const SizedBox(width: 8),
                              status!,
                            ],
                          ],
                        ),
                        if (subjudul != null && subjudul!.trim().isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            subjudul!,
                            style: TokenTipografi.tabel.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                        if (meta.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              for (int i = 0; i < meta.length; i++)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (i > 0)
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(right: 8),
                                        child: Text(
                                          '•',
                                          style: TokenTipografi.keterangan
                                              .copyWith(
                                            color: AppColors.textMuted,
                                          ),
                                        ),
                                      ),
                                    Text(
                                      meta[i],
                                      style: TokenTipografi.keterangan.copyWith(
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (trailing != null) ...[
                    const SizedBox(width: 8),
                    trailing!,
                  ],
                  if (tampilPanah && onTap != null) ...[
                    const SizedBox(width: 4),
                    const Padding(
                      padding: EdgeInsets.only(top: 2),
                      child: Icon(
                        LucideIcons.chevronRight,
                        size: 18,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ],
              ),
              if (bawah != null) ...[
                const SizedBox(height: TokenJarak.j3),
                bawah!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Bidang pemilih tanggal (tidak bisa diketik manual, tidak ada "YYYY-MM-DD").
class PilihTanggal extends StatelessWidget {
  final String label;
  final DateTime? nilai;
  final ValueChanged<DateTime> onPilih;
  final VoidCallback? onHapus;
  final DateTime? tanggalMin;
  final DateTime? tanggalMaks;
  final String hint;
  final String? pesanGalat;
  final bool aktif;

  const PilihTanggal({
    super.key,
    required this.label,
    required this.nilai,
    required this.onPilih,
    this.onHapus,
    this.tanggalMin,
    this.tanggalMaks,
    this.hint = 'Pilih tanggal',
    this.pesanGalat,
    this.aktif = true,
  });

  Future<void> _bukaKalender(BuildContext context) async {
    if (!aktif) return;
    final sekarang = DateTime.now();
    final min = tanggalMin ?? DateTime(2020, 1, 1);
    final maks = tanggalMaks ?? DateTime(sekarang.year + 10, 12, 31);
    var awal = nilai ?? sekarang;
    if (awal.isBefore(min)) awal = min;
    if (awal.isAfter(maks)) awal = maks;

    final hasil = await showDatePicker(
      context: context,
      initialDate: awal,
      firstDate: min,
      lastDate: maks,
      locale: const Locale('id', 'ID'),
      helpText: label,
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );
    if (hasil != null) {
      onPilih(hasil);
    }
  }

  @override
  Widget build(BuildContext context) {
    final adaGalat = pesanGalat != null && pesanGalat!.isNotEmpty;
    final teks = nilai != null ? formatTanggalPendek(nilai) : hint;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label.isNotEmpty) ...[
          Text(
            label,
            style: TokenTipografi.tabel.copyWith(
              fontWeight: FontWeight.w600,
              color: adaGalat ? AppColors.danger : AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
        ],
        Material(
          color: aktif ? AppColors.surface : AppColors.surfaceAlt,
          borderRadius: BorderRadius.circular(TokenRadius.kecil),
          child: InkWell(
            onTap: aktif ? () => _bukaKalender(context) : null,
            borderRadius: BorderRadius.circular(TokenRadius.kecil),
            child: Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(TokenRadius.kecil),
                border: Border.all(
                  color: adaGalat ? AppColors.danger : AppColors.borderStrong,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    LucideIcons.calendar,
                    size: 18,
                    color: aktif ? AppColors.primary : AppColors.textMuted,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      teks,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TokenTipografi.dasar.copyWith(
                        color: nilai != null
                            ? AppColors.textPrimary
                            : AppColors.textMuted,
                        fontWeight:
                            nilai != null ? FontWeight.w500 : FontWeight.w400,
                      ),
                    ),
                  ),
                  if (nilai != null && onHapus != null && aktif)
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(LucideIcons.x,
                          size: 16, color: AppColors.textMuted),
                      onPressed: onHapus,
                      tooltip: 'Hapus tanggal',
                    )
                  else
                    const Icon(
                      LucideIcons.chevronDown,
                      size: 16,
                      color: AppColors.textMuted,
                    ),
                ],
              ),
            ),
          ),
        ),
        if (adaGalat) ...[
          const SizedBox(height: 4),
          Text(
            pesanGalat!,
            style: TokenTipografi.keterangan.copyWith(color: AppColors.danger),
          ),
        ],
      ],
    );
  }
}

/// Bidang pemilih bulan & tahun (menampilkan "Desember 2026", menyimpan ISO "2026-12").
class PilihBulan extends StatelessWidget {
  final String label;
  final DateTime nilai;
  final ValueChanged<DateTime> onPilih;
  final int? tahunMin;
  final int? tahunMaks;
  final bool padat;

  const PilihBulan({
    super.key,
    this.label = 'Periode Bulan',
    required this.nilai,
    required this.onPilih,
    this.tahunMin,
    this.tahunMaks,
    this.padat = false,
  });

  static const _namaBulanPendek = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  Future<void> _bukaDialogBulan(BuildContext context) async {
    final minTahun = tahunMin ?? 2020;
    final maksTahun = tahunMaks ?? (DateTime.now().year + 2);
    int tahunAktif = nilai.year.clamp(minTahun, maksTahun);

    final hasil = await showDialog<DateTime>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => AlertDialog(
          title: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                onPressed: tahunAktif > minTahun
                    ? () => setStateDialog(() => tahunAktif--)
                    : null,
                icon: const Icon(LucideIcons.chevronLeft, size: 20),
                tooltip: 'Tahun sebelumnya',
              ),
              Text(
                '$tahunAktif',
                style: TokenTipografi.subjudul,
              ),
              IconButton(
                onPressed: tahunAktif < maksTahun
                    ? () => setStateDialog(() => tahunAktif++)
                    : null,
                icon: const Icon(LucideIcons.chevronRight, size: 20),
                tooltip: 'Tahun berikutnya',
              ),
            ],
          ),
          content: SizedBox(
            width: 300,
            child: GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 2.0,
              ),
              itemCount: 12,
              itemBuilder: (_, idx) {
                final bulan = idx + 1;
                final terpilih =
                    tahunAktif == nilai.year && bulan == nilai.month;
                return Material(
                  color:
                      terpilih ? AppColors.primary : AppColors.surfaceAlt,
                  borderRadius: BorderRadius.circular(TokenRadius.kecil),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(TokenRadius.kecil),
                    onTap: () =>
                        Navigator.of(ctx).pop(DateTime(tahunAktif, bulan, 1)),
                    child: Center(
                      child: Text(
                        _namaBulanPendek[idx],
                        style: TokenTipografi.tabel.copyWith(
                          fontWeight: FontWeight.w600,
                          color: terpilih
                              ? AppColors.textOnPrimary
                              : AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Batal'),
            ),
            TextButton(
              onPressed: () {
                final now = DateTime.now();
                Navigator.of(ctx).pop(DateTime(now.year, now.month, 1));
              },
              child: const Text('Bulan Ini'),
            ),
          ],
        ),
      ),
    );

    if (hasil != null) {
      onPilih(hasil);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isi = Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(TokenRadius.kecil),
      child: InkWell(
        onTap: () => _bukaDialogBulan(context),
        borderRadius: BorderRadius.circular(TokenRadius.kecil),
        child: Container(
          height: padat ? 40 : 48,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(TokenRadius.kecil),
            border: Border.all(color: AppColors.borderStrong),
          ),
          child: Row(
            mainAxisSize: padat ? MainAxisSize.min : MainAxisSize.max,
            children: [
              const Icon(LucideIcons.calendarRange,
                  size: 17, color: AppColors.primary),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  formatBulanTahun(nilai),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TokenTipografi.dasar.copyWith(
                    fontSize: padat ? 13 : 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              const Icon(LucideIcons.chevronDown,
                  size: 16, color: AppColors.textMuted),
            ],
          ),
        ),
      ),
    );

    if (label.isEmpty || padat) return isi;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TokenTipografi.tabel.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        isi,
      ],
    );
  }
}

/// Pemilih item dari daftar dengan pencarian bottom-sheet dan tombol "+ Tambah baru".
class PilihDariDaftar<T> extends StatelessWidget {
  final String label;
  final String hint;
  final T? nilaiTerpilih;
  final List<T> daftar;
  final String Function(T item) labelItem;
  final String? Function(T item)? subjudulItem;
  final Widget? Function(T item)? trailingItem;
  final ValueChanged<T> onPilih;
  final String? pesanGalat;
  final String? labelTambahBaru;
  final Future<T?> Function(BuildContext context)? onTambahBaru;
  final String? labelKelola;
  final VoidCallback? onKelola;
  final IconData? ikon;
  final bool aktif;

  const PilihDariDaftar({
    super.key,
    required this.label,
    required this.daftar,
    required this.labelItem,
    required this.onPilih,
    this.nilaiTerpilih,
    this.subjudulItem,
    this.trailingItem,
    this.hint = 'Pilih dari daftar',
    this.pesanGalat,
    this.labelTambahBaru,
    this.onTambahBaru,
    this.labelKelola,
    this.onKelola,
    this.ikon,
    this.aktif = true,
  });

  Future<void> _bukaSheet(BuildContext context) async {
    if (!aktif) return;
    final hasil = await showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => _SheetPilihDaftar<T>(
        judul: label.isNotEmpty ? label : 'Pilih Item',
        daftar: daftar,
        nilaiTerpilih: nilaiTerpilih,
        labelItem: labelItem,
        subjudulItem: subjudulItem,
        trailingItem: trailingItem,
        labelTambahBaru: labelTambahBaru,
        onTambahBaru: onTambahBaru,
        labelKelola: labelKelola,
        onKelola: onKelola,
      ),
    );
    if (hasil != null) {
      onPilih(hasil);
    }
  }

  @override
  Widget build(BuildContext context) {
    final adaGalat = pesanGalat != null && pesanGalat!.isNotEmpty;
    final teks = nilaiTerpilih != null ? labelItem(nilaiTerpilih as T) : hint;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label.isNotEmpty) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TokenTipografi.tabel.copyWith(
                    fontWeight: FontWeight.w600,
                    color: adaGalat ? AppColors.danger : AppColors.textPrimary,
                  ),
                ),
              ),
              if (onKelola != null)
                TextButton(
                  onPressed: onKelola,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 28),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    labelKelola ?? 'Kelola',
                    style: TokenTipografi.keterangan.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
        ],
        Material(
          color: aktif ? AppColors.surface : AppColors.surfaceAlt,
          borderRadius: BorderRadius.circular(TokenRadius.kecil),
          child: InkWell(
            onTap: aktif ? () => _bukaSheet(context) : null,
            borderRadius: BorderRadius.circular(TokenRadius.kecil),
            child: Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(TokenRadius.kecil),
                border: Border.all(
                  color: adaGalat ? AppColors.danger : AppColors.borderStrong,
                ),
              ),
              child: Row(
                children: [
                  if (ikon != null) ...[
                    Icon(ikon, size: 18, color: AppColors.primary),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Text(
                      teks,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TokenTipografi.dasar.copyWith(
                        color: nilaiTerpilih != null
                            ? AppColors.textPrimary
                            : AppColors.textMuted,
                        fontWeight: nilaiTerpilih != null
                            ? FontWeight.w500
                            : FontWeight.w400,
                      ),
                    ),
                  ),
                  const Icon(LucideIcons.chevronDown,
                      size: 16, color: AppColors.textMuted),
                ],
              ),
            ),
          ),
        ),
        if (adaGalat) ...[
          const SizedBox(height: 4),
          Text(
            pesanGalat!,
            style: TokenTipografi.keterangan.copyWith(color: AppColors.danger),
          ),
        ],
      ],
    );
  }
}

class _SheetPilihDaftar<T> extends StatefulWidget {
  final String judul;
  final List<T> daftar;
  final T? nilaiTerpilih;
  final String Function(T item) labelItem;
  final String? Function(T item)? subjudulItem;
  final Widget? Function(T item)? trailingItem;
  final String? labelTambahBaru;
  final Future<T?> Function(BuildContext context)? onTambahBaru;
  final String? labelKelola;
  final VoidCallback? onKelola;

  const _SheetPilihDaftar({
    required this.judul,
    required this.daftar,
    required this.labelItem,
    this.nilaiTerpilih,
    this.subjudulItem,
    this.trailingItem,
    this.labelTambahBaru,
    this.onTambahBaru,
    this.labelKelola,
    this.onKelola,
  });

  @override
  State<_SheetPilihDaftar<T>> createState() => _SheetPilihDaftarState<T>();
}

class _SheetPilihDaftarState<T> extends State<_SheetPilihDaftar<T>> {
  String _cari = '';

  @override
  Widget build(BuildContext context) {
    final q = _cari.trim().toLowerCase();
    final tersaring = q.isEmpty
        ? widget.daftar
        : widget.daftar.where((item) {
            final l = widget.labelItem(item).toLowerCase();
            final s = (widget.subjudulItem?.call(item) ?? '').toLowerCase();
            return l.contains(q) || s.contains(q);
          }).toList();

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.72,
          child: Column(
            children: [
              const SizedBox(height: 8),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderStrong,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(widget.judul,
                          style: TokenTipografi.subjudul),
                    ),
                    if (widget.onKelola != null)
                      TextButton(
                        onPressed: () {
                          Navigator.of(context).pop();
                          widget.onKelola!();
                        },
                        child: Text(widget.labelKelola ?? 'Kelola'),
                      ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(LucideIcons.x, size: 20),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  autofocus: false,
                  onChanged: (v) => setState(() => _cari = v),
                  decoration: InputDecoration(
                    hintText: 'Cari...',
                    prefixIcon: const Icon(LucideIcons.search, size: 18),
                    isDense: true,
                    filled: true,
                    fillColor: AppColors.surfaceAlt,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(TokenRadius.kecil),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: tersaring.isEmpty
                    ? KeadaanKosong(
                        ikon: LucideIcons.searchX,
                        judul: 'Tidak ditemukan',
                        deskripsi: q.isEmpty
                            ? 'Belum ada data tersedia.'
                            : 'Tidak ada hasil untuk "$q".',
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                        itemCount: tersaring.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 6),
                        itemBuilder: (_, i) {
                          final item = tersaring[i];
                          final aktif = widget.nilaiTerpilih == item;
                          final sub = widget.subjudulItem?.call(item);
                          final trail = widget.trailingItem?.call(item);
                          return Material(
                            color: aktif
                                ? AppColors.primaryTint
                                : AppColors.surface,
                            borderRadius:
                                BorderRadius.circular(TokenRadius.kecil),
                            child: InkWell(
                              borderRadius:
                                  BorderRadius.circular(TokenRadius.kecil),
                              onTap: () => Navigator.of(context).pop(item),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  borderRadius:
                                      BorderRadius.circular(TokenRadius.kecil),
                                  border: Border.all(
                                    color: aktif
                                        ? AppColors.primary
                                        : AppColors.border,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            widget.labelItem(item),
                                            style:
                                                TokenTipografi.dasar.copyWith(
                                              fontWeight: FontWeight.w600,
                                              color: aktif
                                                  ? AppColors.primary
                                                  : AppColors.textPrimary,
                                            ),
                                          ),
                                          if (sub != null &&
                                              sub.trim().isNotEmpty) ...[
                                            const SizedBox(height: 2),
                                            Text(
                                              sub,
                                              style: TokenTipografi.keterangan
                                                  .copyWith(
                                                color: AppColors.textSecondary,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    if (trail != null) ...[
                                      const SizedBox(width: 8),
                                      trail,
                                    ],
                                    if (aktif) ...[
                                      const SizedBox(width: 8),
                                      const Icon(LucideIcons.check,
                                          size: 18, color: AppColors.primary),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
              if (widget.onTambahBaru != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                  decoration: const BoxDecoration(
                    color: AppColors.surface,
                    border: Border(top: BorderSide(color: AppColors.border)),
                  ),
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final baru = await widget.onTambahBaru!(context);
                      if (baru != null && context.mounted) {
                        Navigator.of(context).pop(baru);
                      }
                    },
                    icon: const Icon(LucideIcons.plus, size: 18),
                    label: Text(widget.labelTambahBaru ?? 'Tambah Baru'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Alias standar untuk input Rupiah dengan pemisah ribuan otomatis ("Rp 15.000").
class IsianRupiah extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String? pesanSalah;
  final ValueChanged<int>? onChangedNominal;

  const IsianRupiah({
    super.key,
    required this.controller,
    required this.label,
    this.pesanSalah,
    this.onChangedNominal,
  });

  @override
  Widget build(BuildContext context) {
    return IsianRupiahPos(
      controller: controller,
      label: label,
      pesanSalah: pesanSalah,
      onChangedNominal: onChangedNominal,
    );
  }
}

/// Stepper jumlah barang (tombol - / angka dapat diketik / tombol +).
class IsianJumlah extends StatefulWidget {
  final int nilai;
  final ValueChanged<int> onUbah;
  final int min;
  final int? maks;
  final String? satuan;
  final bool padat;

  const IsianJumlah({
    super.key,
    required this.nilai,
    required this.onUbah,
    this.min = 0,
    this.maks,
    this.satuan,
    this.padat = false,
  });

  @override
  State<IsianJumlah> createState() => _IsianJumlahState();
}

class _IsianJumlahState extends State<IsianJumlah> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: '${widget.nilai}');
  }

  @override
  void didUpdateWidget(covariant IsianJumlah oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.nilai != widget.nilai && _ctrl.text != '${widget.nilai}') {
      _ctrl.text = '${widget.nilai}';
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _setNilai(int v) {
    var baru = v;
    if (baru < widget.min) baru = widget.min;
    if (widget.maks != null && baru > widget.maks!) baru = widget.maks!;
    if (baru != widget.nilai) {
      widget.onUbah(baru);
    }
    _ctrl.text = '$baru';
  }

  @override
  Widget build(BuildContext context) {
    final tinggi = widget.padat ? 34.0 : 40.0;
    final bisaKurang = widget.nilai > widget.min;
    final bisaTambah = widget.maks == null || widget.nilai < widget.maks!;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _tombolStepper(
          ikon: LucideIcons.minus,
          aktif: bisaKurang,
          tinggi: tinggi,
          onTap: () => _setNilai(widget.nilai - 1),
        ),
        const SizedBox(width: 6),
        SizedBox(
          width: widget.padat ? 54 : 64,
          height: tinggi,
          child: TextField(
            controller: _ctrl,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: TokenTipografi.dasar.copyWith(
              fontWeight: FontWeight.w700,
              fontSize: widget.padat ? 13 : 14,
            ),
            decoration: InputDecoration(
              contentPadding: EdgeInsets.zero,
              isDense: true,
              filled: true,
              fillColor: AppColors.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(TokenRadius.kecil),
                borderSide: const BorderSide(color: AppColors.borderStrong),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(TokenRadius.kecil),
                borderSide: const BorderSide(color: AppColors.borderStrong),
              ),
            ),
            onChanged: (teks) {
              final parsed = int.tryParse(teks);
              if (parsed != null) {
                var baru = parsed;
                if (baru < widget.min) baru = widget.min;
                if (widget.maks != null && baru > widget.maks!) {
                  baru = widget.maks!;
                }
                widget.onUbah(baru);
              }
            },
          ),
        ),
        const SizedBox(width: 6),
        _tombolStepper(
          ikon: LucideIcons.plus,
          aktif: bisaTambah,
          tinggi: tinggi,
          onTap: () => _setNilai(widget.nilai + 1),
        ),
        if (widget.satuan != null && widget.satuan!.isNotEmpty) ...[
          const SizedBox(width: 8),
          Text(
            widget.satuan!,
            style: TokenTipografi.tabel.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ],
    );
  }

  Widget _tombolStepper({
    required IconData ikon,
    required bool aktif,
    required double tinggi,
    required VoidCallback onTap,
  }) {
    return Material(
      color: aktif ? AppColors.primaryTint : AppColors.surfaceAlt,
      borderRadius: BorderRadius.circular(TokenRadius.kecil),
      child: InkWell(
        onTap: aktif ? onTap : null,
        borderRadius: BorderRadius.circular(TokenRadius.kecil),
        child: Container(
          width: tinggi,
          height: tinggi,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(TokenRadius.kecil),
            border: Border.all(
              color: aktif ? AppColors.primarySoft : AppColors.border,
            ),
          ),
          child: Icon(
            ikon,
            size: 16,
            color: aktif ? AppColors.primary : AppColors.textMuted,
          ),
        ),
      ),
    );
  }
}

/// Tampilan keadaan kosong ramah dengan ikon besar, judul, penjelasan, dan tombol aksi.
class KeadaanKosong extends StatelessWidget {
  final IconData ikon;
  final String judul;
  final String? deskripsi;
  final String? labelAksi;
  final VoidCallback? onAksi;

  const KeadaanKosong({
    super.key,
    required this.ikon,
    required this.judul,
    this.deskripsi,
    this.labelAksi,
    this.onAksi,
  });

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      ikon: ikon,
      judul: judul,
      keterangan: deskripsi ?? '',
      labelTombol: labelAksi,
      onAksi: onAksi,
    );
  }
}

/// Item dampak perubahan untuk ditampilkan pada RingkasanHasil.
class DampakHasil {
  final IconData ikon;
  final String teks;
  final Color? warna;

  const DampakHasil({
    this.ikon = LucideIcons.checkCircle2,
    required this.teks,
    this.warna,
  });
}

/// Layar / kartu ringkasan setelah menyimpan data (menjelaskan apa saja yang berubah).
class RingkasanHasil extends StatelessWidget {
  final String judul;
  final String? subjudul;
  final List<DampakHasil> daftarDampak;
  final String labelUtama;
  final VoidCallback onUtama;
  final String? labelSekunder;
  final VoidCallback? onSekunder;
  final String? labelTersier;
  final VoidCallback? onTersier;
  final IconData ikon;
  final Color warnaIkon;
  final Color latarIkon;

  const RingkasanHasil({
    super.key,
    required this.judul,
    this.subjudul,
    this.daftarDampak = const [],
    required this.labelUtama,
    required this.onUtama,
    this.labelSekunder,
    this.onSekunder,
    this.labelTersier,
    this.onTersier,
    this.ikon = LucideIcons.checkCircle2,
    this.warnaIkon = AppColors.success,
    this.latarIkon = AppColors.successBg,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(TokenJarak.j5),
          child: Container(
            padding: const EdgeInsets.all(TokenJarak.j5),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(TokenRadius.besar),
              border: Border.all(color: AppColors.border),
              boxShadow: AppShadows.card,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: latarIkon,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(ikon, size: 34, color: warnaIkon),
                ),
                const SizedBox(height: TokenJarak.j4),
                Text(
                  judul,
                  textAlign: TextAlign.center,
                  style: TokenTipografi.seksi,
                ),
                if (subjudul != null && subjudul!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    subjudul!,
                    textAlign: TextAlign.center,
                    style: TokenTipografi.tabel
                        .copyWith(color: AppColors.textSecondary),
                  ),
                ],
                if (daftarDampak.isNotEmpty) ...[
                  const SizedBox(height: TokenJarak.j4),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(TokenJarak.j3),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(TokenRadius.sedang),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Ringkasan Perubahan',
                          style: TokenTipografi.keterangan.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        for (int i = 0; i < daftarDampak.length; i++) ...[
                          if (i > 0) const SizedBox(height: 8),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                daftarDampak[i].ikon,
                                size: 16,
                                color: daftarDampak[i].warna ?? AppColors.success,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  daftarDampak[i].teks,
                                  style: TokenTipografi.tabel.copyWith(
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: TokenJarak.j5),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: onUtama,
                    child: Text(labelUtama),
                  ),
                ),
                if (labelSekunder != null && onSekunder != null) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: onSekunder,
                      child: Text(labelSekunder!),
                    ),
                  ),
                ],
                if (labelTersier != null && onTersier != null) ...[
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: onTersier,
                    child: Text(labelTersier!),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Banner kecil di atas layar yang HANYA muncul saat ada data antrean offline belum terkirim.
class BannerAntreanOffline extends StatelessWidget {
  final int jumlah;
  final VoidCallback onKirimSekarang;

  const BannerAntreanOffline({
    super.key,
    required this.jumlah,
    required this.onKirimSekarang,
  });

  @override
  Widget build(BuildContext context) {
    if (jumlah <= 0) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: const BoxDecoration(
        color: AppColors.warningBg,
        border: Border(bottom: BorderSide(color: Color(0xFFFDE68A))),
      ),
      child: Row(
        children: [
          const Icon(LucideIcons.wifiOff, size: 16, color: AppColors.warning),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$jumlah transaksi belum terkirim (offline)',
              style: TokenTipografi.tabel.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(
            onPressed: onKirimSekarang,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              'Kirim sekarang',
              style: TokenTipografi.tabel.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
