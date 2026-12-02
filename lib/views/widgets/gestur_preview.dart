import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

class GesturPreview extends StatelessWidget {
  final String assetPath;
  const GesturPreview({super.key, required this.assetPath});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 224,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: GestureDetector(
        onTap: () {
          showDialog<void>(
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
                        child: Image.asset(
                          assetPath,
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.high,
                        ),
                      ),
                    ),
                  ),
                  SafeArea(
                    child: Align(
                      alignment: Alignment.topRight,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: IconButton(
                          tooltip: 'Tutup pratinjau',
                          onPressed: () => Navigator.of(dialogContext).pop(),
                          style: IconButton.styleFrom(
                            backgroundColor:
                                Colors.black.withValues(alpha: 0.55),
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
        child: Image.asset(
          assetPath,
          fit: BoxFit.contain, // tampilkan seluruh gambar, tidak dipotong
          filterQuality: FilterQuality.high,
        errorBuilder: (_, __, ___) => const Center(
          child: Icon(
            Icons.image_not_supported_rounded,
            size: 48,
            color: AppColors.textMuted,
          ),
        ),
        ),
      ),
    );
  }
}
