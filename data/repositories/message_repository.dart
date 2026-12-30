import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/app_state.dart';
import '../models/chat_message_model.dart';
import '../models/conversation_model.dart';
import 'notification_repository.dart';

final messageRepositoryProvider = Provider<MessageRepository>((ref) {
  return MessageRepository(
    FirebaseFirestore.instance,
    ref.read(notificationRepositoryProvider),
  );
});

final customerConversationsProvider = StreamProvider<List<ConversationModel>>((
  ref,
) {
  final uid = ref.watch(authStateProvider).valueOrNull?.uid;
  if (uid == null) return Stream.value(const []);
  return ref
      .watch(messageRepositoryProvider)
      .watchCustomerConversations(uid);
});

final businessConversationsProvider =
    StreamProvider.family<List<ConversationModel>, String>((ref, bizId) {
      if (bizId.isEmpty) return Stream.value(const []);
      return ref
          .watch(messageRepositoryProvider)
          .watchBusinessConversations(bizId);
    });

final conversationStreamProvider =
    StreamProvider.family<ConversationModel?, String>((ref, conversationId) {
      return ref
          .watch(messageRepositoryProvider)
          .watchConversation(conversationId);
    });

final messagesStreamProvider =
    StreamProvider.family<List<ChatMessageModel>, String>((
      ref,
      conversationId,
    ) {
      return ref
          .watch(messageRepositoryProvider)
          .watchMessages(conversationId);
    });

final customerUnreadMessagesCountProvider = Provider<int>((ref) {
  final list = ref.watch(customerConversationsProvider).valueOrNull ?? const [];
  return list.fold<int>(0, (total, c) => total + c.unreadForCustomer);
});

/// Repository for `conversations/{customerId_bizId}` and `messages/{id}`.
class MessageRepository {
  MessageRepository(this._firestore, this._notifications);

  final FirebaseFirestore _firestore;
  final NotificationRepository _notifications;

  CollectionReference<Map<String, dynamic>> get _conversations =>
      _firestore.collection('conversations');

  Stream<List<ConversationModel>> watchCustomerConversations(String uid) {
    return _conversations
        .where('customerId', isEqualTo: uid)
        .orderBy('lastMessageAt', descending: true)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((d) => ConversationModel.fromMap(d.id, d.data()))
              .toList(),
        );
  }

  Stream<List<ConversationModel>> watchBusinessConversations(String bizId) {
    return _conversations
        .where('businessId', isEqualTo: bizId)
        .orderBy('lastMessageAt', descending: true)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((d) => ConversationModel.fromMap(d.id, d.data()))
              .toList(),
        );
  }

  Stream<ConversationModel?> watchConversation(String conversationId) {
    return _conversations.doc(conversationId).snapshots().map((snap) {
      if (!snap.exists || snap.data() == null) return null;
      return ConversationModel.fromMap(snap.id, snap.data()!);
    });
  }

  Stream<List<ChatMessageModel>> watchMessages(String conversationId) {
    return _conversations
        .doc(conversationId)
        .collection('messages')
        .orderBy('createdAt', descending: false)
        .limit(200)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((d) => ChatMessageModel.fromMap(d.id, d.data()))
              .toList(),
        );
  }

  /// Opens an existing conversation or creates `conversations/{customerId_bizId}`.
  Future<ConversationModel> openOrCreateConversation({
    required String customerId,
    required String customerName,
    required String businessId,
    required String businessName,
  }) async {
    final convId = ConversationModel.buildId(
      customerId: customerId,
      businessId: businessId,
    );
    final docRef = _conversations.doc(convId);
    final snap = await docRef.get();
    if (snap.exists && snap.data() != null) {
      return ConversationModel.fromMap(snap.id, snap.data()!);
    }

    final safeCustomerName =
        customerName.trim().isNotEmpty ? customerName.trim() : 'Customer';
    await docRef.set({
      'businessId': businessId,
      'customerId': customerId,
      'customerName': safeCustomerName,
      'businessName': businessName,
      'lastMessage': '',
      'lastMessageAt': FieldValue.serverTimestamp(),
      'unreadForBusiness': 0,
      'unreadForCustomer': 0,
    });

    return ConversationModel(
      id: convId,
      businessId: businessId,
      customerId: customerId,
      customerName: safeCustomerName,
      businessName: businessName,
      lastMessage: '',
      lastMessageAt: DateTime.now(),
    );
  }

  /// Validates [text], writes the message and updates unread counters in one
  /// batch, then writes an in-app notification for the recipient.
  Future<void> sendMessage({
    required ConversationModel conversation,
    required String senderId,
    required String senderRole,
    required String text,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Message cannot be empty.');
    }
    if (trimmed.length > ChatMessageModel.maxLength) {
      throw ArgumentError(
        'Message cannot exceed ${ChatMessageModel.maxLength} characters.',
      );
    }

    final convRef = _conversations.doc(conversation.id);
    final msgRef = convRef.collection('messages').doc();
    final isCustomerSender = senderRole == 'customer';

    final batch = _firestore.batch();
    batch.set(msgRef, {
      'senderId': senderId,
      'senderRole': senderRole,
      'text': trimmed,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.update(convRef, {
      'lastMessage': trimmed,
      'lastMessageAt': FieldValue.serverTimestamp(),
      if (isCustomerSender) ...{
        'unreadForBusiness': FieldValue.increment(1),
        'unreadForCustomer': 0,
      } else ...{
        'unreadForCustomer': FieldValue.increment(1),
        'unreadForBusiness': 0,
      },
    });
    await batch.commit();

    // Notify the recipient using the existing notifications collection.
    final preview = trimmed.length > 80 ? '${trimmed.substring(0, 77)}...' : trimmed;
    if (isCustomerSender) {
      try {
        final bizSnap = await _firestore
            .collection('businesses')
            .doc(conversation.businessId)
            .get();
        final ownerId = (bizSnap.data()?['ownerId'] ?? '') as String;
        if (ownerId.isNotEmpty) {
          await _notifications.createNotification(
            targetUid: ownerId,
            title: 'New message from ${conversation.customerName}',
            message: preview,
            type: 'new_message',
            relatedId: conversation.id,
            bizId: conversation.businessId,
          );
        }
      } on FirebaseException catch (e) {
        debugPrint('Could not notify business owner of message: ${e.code}');
      }
    } else {
      await _notifications.createNotification(
        targetUid: conversation.customerId,
        title: 'New message from ${conversation.businessName}',
        message: preview,
        type: 'new_message',
        relatedId: conversation.id,
        bizId: conversation.businessId,
      );
    }
  }

  Future<void> markConversationRead({
    required String conversationId,
    required bool asBusiness,
  }) async {
    await _conversations.doc(conversationId).update({
      if (asBusiness) 'unreadForBusiness': 0 else 'unreadForCustomer': 0,
    });
  }
}
