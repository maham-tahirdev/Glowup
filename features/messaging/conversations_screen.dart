import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/app_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/async_states.dart';
import '../../core/widgets/salon_avatar.dart';
import '../../data/models/conversation_model.dart';
import '../../data/models/user_role.dart';
import '../../data/repositories/message_repository.dart';

class ConversationsScreen extends ConsumerWidget {
  const ConversationsScreen({
    super.key,
    required this.isBusinessMode,
  });

  final bool isBusinessMode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentUserProfileProvider).valueOrNull;
    final ownerBiz = ref.watch(ownerBusinessProvider).valueOrNull;

    final String bizId = isBusinessMode
        ? (profile?.role == UserRole.owner
              ? (ownerBiz?.id ?? '')
              : (profile?.bizId ?? ''))
        : '';

    final AsyncValue<List<ConversationModel>> asyncConvs = isBusinessMode
        ? (bizId.isEmpty
              ? const AsyncValue.data(<ConversationModel>[])
              : ref.watch(businessConversationsProvider(bizId)))
        : ref.watch(customerConversationsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(isBusinessMode ? 'Salon Messages' : 'Messages'),
      ),
      body: asyncConvs.when(
        loading: () => const LoadingStateView(itemCount: 4),
        error: (err, _) {
          final isOffline =
              err is FirebaseException && err.code == 'unavailable';
          void retry() {
            if (isBusinessMode && bizId.isNotEmpty) {
              ref.invalidate(businessConversationsProvider(bizId));
            } else {
              ref.invalidate(customerConversationsProvider);
            }
          }
          if (isOffline) {
            return OfflineStateView(onRetry: retry);
          }
          return ErrorStateView(
            message: 'Could not load conversations.',
            onRetry: retry,
          );
        },
        data: (conversations) {
          if (conversations.isEmpty) {
            return EmptyStateView(
              icon: Icons.chat_bubble_outline_rounded,
              title: 'No conversations yet',
              message: isBusinessMode
                  ? 'Customer messages to your salon will appear here.'
                  : 'Open any salon profile and tap Message to start chatting.',
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: conversations.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final conv = conversations[index];
              final title = isBusinessMode
                  ? (conv.customerName.isNotEmpty
                        ? conv.customerName
                        : 'Customer')
                  : (conv.businessName.isNotEmpty
                        ? conv.businessName
                        : 'Salon');
              final unreadCount = isBusinessMode
                  ? conv.unreadForBusiness
                  : conv.unreadForCustomer;
              final hasUnread = unreadCount > 0;
              final subtitle = conv.lastMessage.isNotEmpty
                  ? conv.lastMessage
                  : 'No messages yet';

              final timeText = _formatTimestamp(conv.lastMessageAt);
              final routePrefix = isBusinessMode
                  ? (profile?.role == UserRole.staff
                        ? '/staff/messages'
                        : '/owner/messages')
                  : '/customer/messages';

              return AppCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                onTap: () => context.push('$routePrefix/${conv.id}'),
                child: Row(
                  children: [
                    SalonAvatar(name: title, size: 48),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  title,
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(
                                        fontWeight: hasUnread
                                            ? FontWeight.w700
                                            : FontWeight.w600,
                                      ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (timeText.isNotEmpty) ...[
                                const SizedBox(width: 8),
                                Text(
                                  timeText,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        fontWeight: hasUnread
                                            ? FontWeight.w600
                                            : FontWeight.normal,
                                      ),
                                ),
                              ),
                              if (hasUnread) ...[
                                const SizedBox(width: 8),
                                Container(
                                  width: 10,
                                  height: 10,
                                  decoration: const BoxDecoration(
                                    color: AppColors.pink,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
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

  static String _formatTimestamp(DateTime? dt) {
    if (dt == null) return '';
    final now = DateTime.now();
    final sameDay =
        dt.year == now.year && dt.month == now.month && dt.day == now.day;
    return sameDay ? AppFormatters.time(dt) : AppFormatters.shortDate(dt);
  }
}
