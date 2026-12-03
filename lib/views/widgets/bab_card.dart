import 'package:material_ui/material_ui.dart';
import '../../models/bab_model.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'app_ui.dart';

class BabCard extends StatelessWidget {
  final Bab bab;
  final VoidCallback? onTap;

  /// Materi yang jadi target berikutnya diberi penekanan visual.
  final bool sorot;

  const BabCard({super.key, required this.bab, this.onTap, this.sorot = false});

  @override
  Widget build(BuildContext context) {
    if (bab.isLocked) return _buildLockedCard();
    return _buildActiveCard();
  }

  Widget _buildActiveCard() {
    final highlight = sorot || bab.isInProgress;
    final card = AppCard(
      onTap: onTap,
      padding: EdgeInsets.fromLTRB(highlight ? 24 : 18, 18, 18, 18),
      color: highlight ? AppColors.pinkSofter : null,
      borderColor:
          highlight ? AppColors.primary.withValues(alpha: 0.35) : AppColors.border,
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    _buildNumberBadge(bab.number, highlight),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            bab.subtitle,
                            style: AppTextStyles.labelXSmall.copyWith(
                              color: highlight
                                  ? AppColors.primary
                                  : AppColors.textSecondary,
                              letterSpacing: 0.4,
                            ),
                          ),
                          Text(
                            bab.title,
                            style: AppTextStyles.titleLarge,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _buildProgressBadge(highlight),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _buildThumbnail(highlight: highlight),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      bab.description,
                      style: AppTextStyles.bodySmall.copyWith(height: 1.33),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.menu_book,
                            size: 14, color: AppColors.textSecondary),
                        const SizedBox(width: 4),
                        Text(
                          '${bab.babTotal} Bab',
                          style: AppTextStyles.labelXSmall
                              .copyWith(color: AppColors.textSecondary),
                        ),
                        if (bab.kuisTotal > 0) ...[
                          const SizedBox(width: 16),
                          const Icon(Icons.assignment_outlined,
                              size: 14, color: AppColors.textSecondary),
                          const SizedBox(width: 4),
                          Text(
                            '${bab.kuisTotal} Kuis',
                            style: AppTextStyles.labelXSmall
                                .copyWith(color: AppColors.textSecondary),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (highlight) ...[
            const SizedBox(height: 16),
            _buildProgressBar(),
          ],
        ],
      ),
    );
    if (!highlight) return card;
    // Aksen tepi kiri: penanda "sedang berlangsung" tanpa menambah warna baru.
    return Stack(
      children: [
        card,
        Positioned(
          left: 0,
          top: 16,
          bottom: 16,
          child: Container(
            width: 4,
            decoration: const BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.horizontal(right: Radius.circular(4)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLockedCard() {
    return Opacity(
      opacity: 0.85,
      child: AppCard(
        padding: const EdgeInsets.all(18),
        color: AppColors.surfaceTonal,
        shadows: null,
        child: Column(
          children: [
            Row(
              children: [
                _buildNumberBadge(bab.number, false),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.lock,
                              size: 12, color: AppColors.textMuted),
                          const SizedBox(width: 4),
                          Text(
                            bab.subtitle,
                            style: AppTextStyles.labelXSmall,
                          ),
                        ],
                      ),
                      Text(
                        bab.title,
                        style: AppTextStyles.titleLarge
                            .copyWith(color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                _buildThumbnail(isLocked: true),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        bab.description,
                        style: AppTextStyles.bodySmall
                            .copyWith(color: AppColors.textMuted, height: 1.33),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(Icons.menu_book,
                              size: 14, color: AppColors.textMuted),
                          const SizedBox(width: 4),
                          Text(
                            '${bab.babTotal} Bab',
                            style: AppTextStyles.labelXSmall
                                .copyWith(fontWeight: FontWeight.w400),
                          ),
                          if (bab.kuisTotal > 0) ...[
                            const SizedBox(width: 16),
                            const Icon(Icons.assignment_outlined,
                                size: 14, color: AppColors.textMuted),
                            const SizedBox(width: 4),
                            Text(
                              '${bab.kuisTotal} Kuis',
                              style: AppTextStyles.labelXSmall
                                  .copyWith(fontWeight: FontWeight.w400),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNumberBadge(String number, bool isActive) {
    return Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: isActive ? AppColors.primary : AppColors.border,
        shape: BoxShape.circle,
      ),
      child: Text(
        number,
        style: AppTextStyles.labelMedium.copyWith(
          color: isActive ? AppColors.textOnPrimary : AppColors.textPrimary,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildProgressBadge(bool highlight) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: highlight ? AppColors.pinkSoft : AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(9999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (highlight) ...[
            Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
          ],
          Text(
            bab.isInProgress ? '${(bab.progress * 100).toInt()}%' : 'Baru',
            style: AppTextStyles.labelXSmall.copyWith(
              color: highlight ? AppColors.primary : AppColors.textSecondary,
              fontWeight: highlight ? FontWeight.w700 : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildThumbnail({bool isLocked = false, bool highlight = false}) {
    return Container(
      width: 80,
      height: 80,
      decoration: BoxDecoration(
        color: isLocked ? Colors.white : AppColors.fieldFill,
        borderRadius: BorderRadius.circular(16),
        border: highlight
            ? Border.all(color: AppColors.primary, width: 2)
            : null,
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.asset(
              'assets/images/bisindo.jpg',
              fit: BoxFit.cover,
              // Bila gambar gagal dimuat, biarkan warna latar kartu terlihat.
              errorBuilder: (_, __, ___) => const SizedBox.expand(),
            ),
          ),
          if (isLocked)
            Container(
              decoration: BoxDecoration(
                color: AppColors.border.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(16),
              ),
              alignment: Alignment.topRight,
              padding: const EdgeInsets.all(6),
              child: const Icon(Icons.lock_outline_rounded,
                  size: 14, color: AppColors.textSecondary),
            ),
        ],
      ),
    );
  }

  Widget _buildProgressBar() {
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(9999),
          child: LinearProgressIndicator(
            value: bab.progress,
            backgroundColor: AppColors.pinkSoft,
            valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
            minHeight: 6,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              bab.progressText,
              style: AppTextStyles.labelXSmall
                  .copyWith(color: AppColors.textSecondary),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Lanjut Belajar',
                  style: AppTextStyles.labelMedium.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.arrow_forward_rounded,
                    size: 15, color: AppColors.primary),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
