import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import '../app/token.dart';

class HasilFotoTerpilih {
  final String path;
  final Uint8List bytes;
  final String nama;

  const HasilFotoTerpilih({
    required this.path,
    required this.bytes,
    required this.nama,
  });
}

/// Memilih foto dari Kamera atau Galeri dengan kompresi otomatis (maks 1600px, kualitas 80).
Future<HasilFotoTerpilih?> pilihFotoTerpadu(
  BuildContext context, {
  String judul = 'Pilih Sumber Foto',
  String namaBawaan = 'lampiran.jpg',
}) async {
  final sumber = await showModalBottomSheet<ImageSource>(
    context: context,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(judul, style: TokenTipografi.subjudul),
            const SizedBox(height: 6),
            Text(
              'Foto otomatis dikompres (maks 1600 px) agar ringan disimpan.',
              style: TokenTipografi.keterangan,
            ),
            const SizedBox(height: 14),
            if (!kIsWeb)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.primaryTint,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(LucideIcons.camera,
                      size: 20, color: AppColors.primary),
                ),
                title: const Text('Ambil Foto dengan Kamera'),
                subtitle: const Text('Langsung potret faktur atau bukti fisik'),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.infoBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(LucideIcons.image,
                    size: 20, color: AppColors.info),
              ),
              title: const Text('Pilih dari Galeri'),
              subtitle: const Text('Ambil gambar yang sudah tersimpan'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    ),
  );

  if (sumber == null) return null;

  final picker = ImagePicker();
  final file = await picker.pickImage(
    source: sumber,
    maxWidth: 1600,
    maxHeight: 1600,
    imageQuality: 80,
  );
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  return HasilFotoTerpilih(
    path: file.path,
    bytes: bytes,
    nama: file.name.isNotEmpty ? file.name : namaBawaan,
  );
}
