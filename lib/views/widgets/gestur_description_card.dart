import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../../models/gestur_model.dart';

class GesturDescriptionCard extends StatelessWidget {
  final Gestur gestur;
  const GesturDescriptionCard({super.key, required this.gestur});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Bentuk tangan untuk ${gestur.huruf}',
            style: AppTextStyles.titleLarge,
          ),
          const SizedBox(height: 12),
          // Daftar langkah
          ...gestur.deskripsiLangkah.map(
            (langkah) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: AppColors.secondary,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      langkah,
                      style: AppTextStyles.bodyMedium.copyWith(height: 1.63),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
