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
      child: Image.asset(
        assetPath,
        fit: BoxFit.contain, // tampilkan seluruh gambar, tidak dipotong
        errorBuilder: (_, __, ___) => const Center(
          child: Icon(
            Icons.image_not_supported_rounded,
            size: 48,
            color: AppColors.textMuted,
          ),
        ),
      ),
    );
  }
}
