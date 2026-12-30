import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/app_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/async_states.dart';
import '../../data/repositories/notification_repository.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(authStateProvider).valueOrNull?.uid;
    final itemsAsync = ref.watch(userNotificationsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (uid != null &&
              (itemsAsync.valueOrNull?.any((n) => !n.read) ?? false))
            TextButton(
              onPressed: () => ref
                  .read(notificationRepositoryProvider)
                  .markAllAsRead(
                    uid: uid,
                    items: itemsAsync.valueOrNull ?? const [],
                  ),
              child: const Text('Mark all read'),
            ),
        ],
      ),
      body: itemsAsync.when(
        loading: () => const LoadingStateView(itemCount: 4),
        error: (err, _) {
          final isOffline =
              err is FirebaseException && err.code == 'unavailable';
          return isOffline
              ? OfflineStateView(
                  onRetry: () => ref.invalidate(userNotificationsProvider),
                )
              : ErrorStateView(
                  message: 'Could not load notifications.',
                  onRetry: () => ref.invalidate(userNotificationsProvider),
                );
        },
        data: (items) {
          if (items.isEmpty) {
            return const EmptyStateView(
              icon: Icons.notifications_none_rounded,
              title: 'No notifications yet',
              message:
                  'Booking confirmations, live visit updates, and replies will appear here.',
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final item = items[index];
              final style = _styleForType(item.type);
              final timeText = item.createdAt != null
                  ? '${AppFormatters.shortDate(item.createdAt!)} · ${AppFormatters.time(item.createdAt!)}'
                  : '';

              return AppCard(
                color: item.read
                    ? null
                    : style.color.withValues(alpha: 0.08),
                onTap: uid == null || item.read
                    ? null
                    : () => ref.read(notificationRepositoryProvider).markAsRead(
                          uid: uid,
                          itemId: item.id,
                        ),
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: style.color.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(style.icon, color: style.color, size: 20),
                  ),
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.title,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      if (!item.read)
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: AppColors.pink,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 2),
                      Text(item.message),
                      if (timeText.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          timeText,
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  static ({IconData icon, Color color}) _styleForType(String type) {
    return switch (type) {
      'booking_confirmed' || 'booking_rescheduled' => (
        icon: Icons.event_available_rounded,
        color: AppColors.green,
      ),
      'booking_cancelled' => (
        icon: Icons.cancel_outlined,
        color: AppColors.coral,
      ),
      'visit_arrived' || 'visit_in_service' => (
        icon: Icons.content_cut_rounded,
        color: AppColors.pink,
      ),
      'visit_completed' => (
        icon: Icons.check_circle_outline_rounded,
        color: AppColors.teal,
      ),
      'review_reply' => (
        icon: Icons.rate_review_outlined,
        color: AppColors.gold,
      ),
      _ => (
        icon: Icons.notifications_none_rounded,
        color: AppColors.purple,
      ),
    };
  }
}
