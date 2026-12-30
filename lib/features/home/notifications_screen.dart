import 'package:flutter/material.dart';

import '../../core/routes/app_routes.dart';
import '../../core/utils/format_utils.dart';
import '../../models/engagement_models.dart';
import '../../repositories/engagement_repository.dart';
import '../../services/firebase/auth_service.dart';
import '../../shared/widgets/state_views.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  IconData _iconFor(String type) => switch (type) {
        'community' => Icons.groups_rounded,
        'achievement' => Icons.emoji_events_rounded,
        'exam' => Icons.assignment_rounded,
        'admission' => Icons.school_rounded,
        'course' || 'learning' => Icons.menu_book_rounded,
        'security' => Icons.shield_rounded,
        _ => Icons.notifications_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final uid = AuthService().currentUser?.uid;
    final bodyColor =
        Theme.of(context).textTheme.bodyMedium?.color ?? AppColors.textSecondary;
    final textColor =
        Theme.of(context).textTheme.headlineLarge?.color ?? AppColors.textPrimary;

    if (uid == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Notifications')),
        body: const EmptyView(
          message: 'Sign in to see your notifications.',
          icon: Icons.notifications_off_outlined,
        ),
      );
    }

    final repository = NotificationRepository();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          IconButton(
            tooltip: 'Mark all as read',
            icon: const Icon(Icons.done_all_rounded),
            onPressed: () async {
              try {
                await repository.markAllRead();
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Could not update notifications. Try again.')),
                  );
                }
              }
            },
          ),
        ],
      ),
      body: StreamBuilder<List<NotificationModel>>(
        stream: repository.watchByUser(uid),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ErrorView(message: 'Could not load notifications: ${snapshot.error}');
          }
          if (!snapshot.hasData) return const LoadingView();
          final items = snapshot.data!;
          if (items.isEmpty) {
            return const EmptyView(
              message: 'You’re all caught up. New updates will appear here.',
              icon: Icons.notifications_none_rounded,
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: items.length,
            separatorBuilder: (_, __) => const Divider(height: 1, indent: 68),
            itemBuilder: (context, i) {
              final notification = items[i];
              return ListTile(
                onTap: () async {
                  if (!notification.isRead) {
                    try {
                      await repository.markRead(notification.notificationId);
                    } catch (_) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Could not mark this notification as read.')),
                        );
                      }
                    }
                  }
                  final destination = notification.deepLink;
                  if (context.mounted &&
                      destination != null &&
                      AppRoutes.routes.containsKey(destination)) {
                    Navigator.of(context).pushNamed(destination);
                  }
                },
                leading: CircleAvatar(
                  backgroundColor: (notification.isRead
                          ? AppColors.textSecondary
                          : AppColors.primaryBlue)
                      .withValues(alpha: 0.12),
                  child: Icon(
                    _iconFor(notification.type),
                    color: notification.isRead
                        ? AppColors.textSecondary
                        : AppColors.primaryBlue,
                    size: 20,
                  ),
                ),
                title: Text(
                  notification.title,
                  style: notification.isRead
                      ? AppTextStyles.bodyLarge(bodyColor)
                      : AppTextStyles.titleMedium(textColor),
                ),
                subtitle: Text(
                  notification.body,
                  style: AppTextStyles.bodySmall(bodyColor),
                ),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      FormatUtils.relative(notification.createdAt),
                      style: AppTextStyles.bodySmall(bodyColor),
                    ),
                    if (!notification.isRead)
                      Container(
                        margin: const EdgeInsets.only(top: 7),
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: AppColors.primaryBlue,
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
