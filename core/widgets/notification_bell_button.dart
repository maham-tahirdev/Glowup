import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../data/models/notification_item_model.dart';
import '../../data/repositories/notification_repository.dart';

/// Bell icon with unread count badge that also shows a SnackBar when a new
/// unread notification arrives while the app is open.
class NotificationBellButton extends ConsumerWidget {
  const NotificationBellButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unreadCount = ref.watch(unreadNotificationCountProvider);

    ref.listen<AsyncValue<List<NotificationItemModel>>>(
      userNotificationsProvider,
      (previous, next) {
        final prevList = previous?.valueOrNull;
        final nextList = next.valueOrNull;
        if (prevList == null || nextList == null || nextList.isEmpty) return;

        final prevIds = prevList.map((e) => e.id).toSet();
        final newest = nextList.first;
        if (!prevIds.contains(newest.id) && !newest.read) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${newest.title}: ${newest.message}'),
              action: SnackBarAction(
                label: 'View',
                onPressed: () => context.push('/notifications'),
              ),
            ),
          );
        }
      },
    );

    return IconButton(
      onPressed: () => context.push('/notifications'),
      tooltip: 'Notifications',
      icon: unreadCount > 0
          ? Badge.count(
              count: unreadCount,
              child: const Icon(Icons.notifications_none_rounded),
            )
          : const Icon(Icons.notifications_none_rounded),
    );
  }
}
