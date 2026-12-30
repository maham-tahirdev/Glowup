import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/app_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/async_states.dart';
import '../../data/models/chat_message_model.dart';
import '../../data/models/conversation_model.dart';
import '../../data/models/user_role.dart';
import '../../data/repositories/message_repository.dart';

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({
    super.key,
    required this.conversationId,
    required this.isBusinessMode,
  });

  final String conversationId;
  final bool isBusinessMode;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _textCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  bool _sending = false;
  bool _markedReadOnce = false;

  @override
  void dispose() {
    _textCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _markReadIfNeeded(ConversationModel conv) {
    final unread = widget.isBusinessMode
        ? conv.unreadForBusiness
        : conv.unreadForCustomer;
    if (unread > 0 || !_markedReadOnce) {
      _markedReadOnce = true;
      if (unread > 0) {
        ref
            .read(messageRepositoryProvider)
            .markConversationRead(
              conversationId: conv.id,
              asBusiness: widget.isBusinessMode,
            )
            .catchError((_) {});
      }
    }
  }

  Future<void> _send(ConversationModel conv) async {
    final text = _textCtrl.text.trim();
    if (text.isEmpty || _sending) return;
    if (text.length > ChatMessageModel.maxLength) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Message must be 1000 characters or fewer.'),
        ),
      );
      return;
    }

    final profile = ref.read(currentUserProfileProvider).valueOrNull;
    final uid = ref.read(authStateProvider).valueOrNull?.uid;
    if (uid == null) return;

    final senderRole = widget.isBusinessMode
        ? (profile?.role == UserRole.staff ? 'staff' : 'owner')
        : 'customer';

    setState(() => _sending = true);
    try {
      await ref
          .read(messageRepositoryProvider)
          .sendMessage(
            conversation: conv,
            senderId: uid,
            senderRole: senderRole,
            text: text,
          );
      _textCtrl.clear();
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent + 80,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    } on FirebaseException catch (e) {
      if (!mounted) return;
      final msg = e.code == 'unavailable'
          ? 'You are offline. Message could not be sent.'
          : (e.message ?? 'Could not send message.');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not send message: $e')));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final convAsync = ref.watch(
      conversationStreamProvider(widget.conversationId),
    );
    final msgsAsync = ref.watch(messagesStreamProvider(widget.conversationId));

    return convAsync.when(
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('Chat')),
        body: const LoadingStateView(itemCount: 4),
      ),
      error: (err, _) {
        final isOffline = err is FirebaseException && err.code == 'unavailable';
        void retry() => ref.invalidate(
          conversationStreamProvider(widget.conversationId),
        );
        return Scaffold(
          appBar: AppBar(title: const Text('Chat')),
          body: isOffline
              ? OfflineStateView(onRetry: retry)
              : ErrorStateView(
                  message: 'Could not open conversation.',
                  onRetry: retry,
                ),
        );
      },
      data: (conv) {
        if (conv == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Chat')),
            body: const EmptyStateView(
              icon: Icons.chat_bubble_outline_rounded,
              title: 'Conversation not found',
              message: 'This chat thread is unavailable.',
            ),
          );
        }

        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _markReadIfNeeded(conv);
        });

        final title = widget.isBusinessMode
            ? (conv.customerName.isNotEmpty ? conv.customerName : 'Customer')
            : (conv.businessName.isNotEmpty ? conv.businessName : 'Salon');

        return Scaffold(
          appBar: AppBar(title: Text(title)),
          body: Column(
            children: [
              Expanded(
                child: msgsAsync.when(
                  loading: () => const LoadingStateView(itemCount: 4),
                  error: (err, _) {
                    final isOffline =
                        err is FirebaseException && err.code == 'unavailable';
                    void retry() => ref.invalidate(
                      messagesStreamProvider(widget.conversationId),
                    );
                    if (isOffline) {
                      return OfflineStateView(onRetry: retry);
                    }
                    return ErrorStateView(
                      message: 'Could not load messages.',
                      onRetry: retry,
                    );
                  },
                  data: (messages) {
                    if (messages.isEmpty) {
                      return EmptyStateView(
                        icon: Icons.waving_hand_outlined,
                        title: 'Start the conversation',
                        message: widget.isBusinessMode
                            ? 'Send a reply to ${conv.customerName}.'
                            : 'Say hello to ${conv.businessName}.',
                      );
                    }

                    return ListView.builder(
                      controller: _scrollCtrl,
                      padding: const EdgeInsets.all(16),
                      itemCount: messages.length,
                      itemBuilder: (context, index) {
                        final msg = messages[index];
                        final isMe = widget.isBusinessMode
                            ? !msg.isFromCustomer
                            : msg.isFromCustomer;

                        return _MessageBubble(
                          message: msg,
                          isMe: isMe,
                          showBusinessBadge:
                              widget.isBusinessMode && !msg.isFromCustomer,
                        );
                      },
                    );
                  },
                ),
              ),
              SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    border: Border(
                      top: BorderSide(
                        color: Theme.of(
                          context,
                        ).dividerColor.withValues(alpha: 0.4),
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _textCtrl,
                          maxLength: ChatMessageModel.maxLength,
                          maxLines: 3,
                          minLines: 1,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _send(conv),
                          decoration: const InputDecoration(
                            hintText: 'Write a message...',
                            counterText: '',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        onPressed: _sending ? null : () => _send(conv),
                        icon: _sending
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.send_rounded),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.isMe,
    required this.showBusinessBadge,
  });

  final ChatMessageModel message;
  final bool isMe;
  final bool showBusinessBadge;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bubbleColor = isMe
        ? AppColors.pink
        : scheme.surfaceContainerHighest;
    final textColor = isMe ? Colors.white : scheme.onSurface;
    final timeLabel = message.createdAt != null
        ? AppFormatters.time(message.createdAt!)
        : '';

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.76,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: bubbleColor,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isMe ? 16 : 4),
            bottomRight: Radius.circular(isMe ? 4 : 16),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                message.text,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: textColor),
              ),
            ),
            if (timeLabel.isNotEmpty || showBusinessBadge) ...[
              const SizedBox(height: 4),
              Text(
                showBusinessBadge
                    ? '${message.senderRole == 'staff' ? 'Staff' : 'Owner'} · $timeLabel'
                    : timeLabel,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontSize: 11,
                  color: textColor.withValues(alpha: 0.75),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
