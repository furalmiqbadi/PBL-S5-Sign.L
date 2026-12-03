import 'package:material_ui/material_ui.dart';

import '../../models/notification_model.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'time_labels.dart';
import 'user_avatar.dart';

/// Kartu satu notifikasi.
///
/// Notifikasi belum dibaca ditampilkan dengan latar biru sangat muda, sedangkan
/// yang sudah dibaca berlatar putih. Keduanya memakai bayangan lembut.
class NotificationTile extends StatelessWidget {
  const NotificationTile({
    super.key,
    required this.notification,
    this.onTap,
    this.onAction,
  });

  final AppNotification notification;
  final VoidCallback? onTap;
  final VoidCallback? onAction;

  Color get _categoryColor {
    switch (notification.category) {
      case NotificationCategory.komunitas:
        return AppColors.primary;
      case NotificationCategory.belajar:
        return AppColors.tertiary;
      case NotificationCategory.pencapaian:
        return AppColors.secondary;
      case NotificationCategory.chat:
        return AppColors.primary;
    }
  }

  IconData get _categoryIcon {
    switch (notification.category) {
      case NotificationCategory.komunitas:
        return Icons.groups_rounded;
      case NotificationCategory.belajar:
        return Icons.local_fire_department_rounded;
      case NotificationCategory.pencapaian:
        return Icons.workspace_premium_rounded;
      case NotificationCategory.chat:
        return Icons.chat_bubble_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isRead = notification.isRead;

    return Semantics(
      button: true,
      label: '${notification.title}. ${notification.body}',
      child: Material(
        color: isRead ? Colors.transparent : AppColors.pinkSofter,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 76),
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(
                  color: isRead ? Colors.transparent : AppColors.primary,
                  width: 3,
                ),
                bottom: BorderSide(
                  color: AppColors.border.withValues(alpha: 0.6),
                  width: 1,
                ),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _buildLeading(),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              notification.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.titleSmall.copyWith(
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            notificationTime(notification.time),
                            maxLines: 1,
                            style: AppTextStyles.labelSmall.copyWith(
                              color: AppColors.textMuted,
                            ),
                          ),
                          if (!isRead) ...[
                            const SizedBox(width: 6),
                            const Icon(
                              Icons.circle,
                              size: 7,
                              color: AppColors.primary,
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        notification.body,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: AppColors.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLeading() {
    if (notification.avatarUrl != null && notification.avatarUrl!.isNotEmpty) {
      return UserAvatar(
        imageUrl: notification.avatarUrl,
        name: notification.title,
        size: 44,
      );
    }

    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: _categoryColor.withValues(alpha: 0.14),
        shape: BoxShape.circle,
      ),
      child: Icon(_categoryIcon, color: _categoryColor, size: 22),
    );
  }
}
