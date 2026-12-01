import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:koni_jxl_flutter/koni_jxl_flutter.dart';
import 'package:path_provider/path_provider.dart';

/// Mengubah foto menjadi WebP agar ukuran file lebih ringan
/// (umumnya 25-35% lebih kecil daripada JPEG dengan kualitas sama).
class ImageCompressService {
  static Future<String> toJxlUnder1Mb(
    String inputPath, {
    int maxWidth = 1280,
  }) async {
    final buffer = await ui.ImmutableBuffer.fromFilePath(inputPath);
    try {
      final descriptor = await ui.ImageDescriptor.encoded(buffer);
      try {
        final longest = descriptor.width > descriptor.height
            ? descriptor.width
            : descriptor.height;
        for (final limit in [
          maxWidth,
          maxWidth * 3 ~/ 4,
          maxWidth ~/ 2,
          maxWidth ~/ 4,
        ]) {
          final scale = longest <= limit ? 1.0 : limit / longest;
          final codec = await descriptor.instantiateCodec(
            targetWidth: (descriptor.width * scale).round().clamp(
              1,
              descriptor.width,
            ),
            targetHeight: (descriptor.height * scale).round().clamp(
              1,
              descriptor.height,
            ),
          );
          try {
            final frame = await codec.getNextFrame();
            try {
              final bytes = await encodeJxlLossyFromUiImage(frame.image);
              if (bytes.length <= 1000000) {
                final dir = await getTemporaryDirectory();
                final file = File(
                  '${dir.path}/img_${DateTime.now().microsecondsSinceEpoch}.jxl',
                );
                await file.writeAsBytes(bytes);
                return file.path;
              }
            } finally {
              frame.image.dispose();
            }
          } finally {
            codec.dispose();
          }
        }
      } finally {
        descriptor.dispose();
      }
    } finally {
      buffer.dispose();
    }
    throw StateError('Foto tidak bisa dikompres ke JPEG XL maksimal 1 MB.');
  }

  /// Mengembalikan path file WebP hasil kompresi.
  /// Bila gagal, path asli dikembalikan supaya unggahan tetap berjalan.
  static Future<String> toWebP(
    String inputPath, {
    int maxWidth = 1280,
    int quality = 70,
  }) async {
    // Plugin ini hanya untuk Android/iOS. Di web, image_picker sudah
    // melakukan resize sehingga file asli dipakai langsung.
    if (kIsWeb) return inputPath;

    try {
      final dir = await getTemporaryDirectory();
      final target =
          '${dir.path}/img_${DateTime.now().microsecondsSinceEpoch}.webp';

      final result = await FlutterImageCompress.compressAndGetFile(
        inputPath,
        target,
        format: CompressFormat.webp,
        quality: quality,
        minWidth: maxWidth,
        minHeight: maxWidth,
      );

      return result?.path ?? inputPath;
    } catch (e) {
      debugPrint('[ImageCompress] Gagal konversi WebP: $e');
      return inputPath;
    }
  }
}
