import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import 'app_ui.dart';
import 'gambar_jaringan.dart';

export 'gambar_jaringan.dart';

/// Membuka pratinjau foto layar penuh yang mendukung cubit/perbesar (pinch-to-zoom).
Future<void> bukaPratinjauFotoPenuh(
  BuildContext context,
  ImageProvider imageProvider, {
  String? judul,
}) {
  return showDialog<void>(
    context: context,
    useSafeArea: false,
    barrierColor: Colors.black.withValues(alpha: 0.92),
    builder: (dialogContext) => Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(
              minScale: 1.0,
              maxScale: 4.0,
              child: Center(
                child: Image(
                  image: imageProvider,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  if (judul != null && judul.isNotEmpty)
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(AppRadii.pill),
                        ),
                        child: Text(
                          judul,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    )
                  else
                    const Spacer(),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Tutup pratinjau',
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black.withValues(alpha: 0.55),
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Penampil foto materi/kuis beresolusi tinggi dengan dukungan `.jxl`,
/// `FilterQuality.high`, tanpa pemotongan (`BoxFit.contain`), dan ketuk-untuk-zoom.
class MateriGambarView extends StatelessWidget {
  const MateriGambarView({
    super.key,
    required this.url,
    this.height,
    this.width = double.infinity,
    this.fit = BoxFit.contain,
    this.borderRadius,
    this.enableZoom = true,
    this.judulPratinjau,
    this.backgroundColor = AppColors.surfaceTonal,
    this.errorHeight = 120,
    this.errorWidget,
  });

  final String url;
  final double? height;
  final double width;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final bool enableZoom;
  final String? judulPratinjau;
  final Color backgroundColor;
  final double errorHeight;
  final Widget? errorWidget;

  @override
  Widget build(BuildContext context) {
    final provider = gambarJaringan(url);
    final radius = borderRadius ?? BorderRadius.circular(AppRadii.md);

    Widget image = Container(
      width: width,
      height: height,
      color: backgroundColor,
      child: Image(
        image: provider,
        width: width,
        height: height,
        fit: fit,
        filterQuality: FilterQuality.high,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return SizedBox(
            height: height ?? errorHeight,
            child: const Center(
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        },
        errorBuilder: (_, __, ___) =>
            errorWidget ??
            Container(
              height: height ?? errorHeight,
              width: width,
              alignment: Alignment.center,
              color: AppColors.surfaceMuted,
              child: const Icon(
                Icons.broken_image_rounded,
                color: AppColors.textMuted,
              ),
            ),
      ),
    );

    if (enableZoom) {
      image = Stack(
        children: [
          image,
          Positioned(
            right: 8,
            bottom: 8,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                ),
                child: const Icon(
                  Icons.zoom_out_map_rounded,
                  size: 16,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      );
      image = GestureDetector(
        onTap: () => bukaPratinjauFotoPenuh(
          context,
          provider,
          judul: judulPratinjau,
        ),
        child: image,
      );
    }

    return ClipRRect(
      borderRadius: radius,
      child: image,
    );
  }
}
