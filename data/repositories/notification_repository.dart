import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/app_state.dart';
import '../models/notification_item_model.dart';

final notificationRepositoryProvider = Provider<NotificationRepository>((ref) {
  return NotificationRepository(FirebaseFirestore.instance);
});

final userNotificationsProvider = StreamProvider<List<NotificationItemModel>>((
  ref,
) {
  final uid = ref.watch(authStateProvider).valueOrNull?.uid;
  if (uid == null) return Stream.value(const []);
  return ref.watch(notificationRepositoryProvider).watchNotifications(uid);
});

final unreadNotificationCountProvider = Provider<int>((ref) {
  final items = ref.watch(userNotificationsProvider).valueOrNull ?? const [];
  return items.where((n) => !n.read).length;
});

/// Repository for `notifications/{uid}/items`.
class NotificationRepository {
  NotificationRepository(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> _items(String uid) =>
      _firestore.collection('notifications').doc(uid).collection('items');

  Stream<List<NotificationItemModel>> watchNotifications(String uid) {
    return _items(uid)
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((d) => NotificationItemModel.fromMap(d.id, d.data()))
              .toList(),
        );
  }

  Future<void> markAsRead({
    required String uid,
    required String itemId,
  }) async {
    await _items(uid).doc(itemId).update({'read': true});
  }

  Future<void> markAllAsRead({
    required String uid,
    required List<NotificationItemModel> items,
  }) async {
    final unread = items.where((i) => !i.read).toList();
    if (unread.isEmpty) return;
    final batch = _firestore.batch();
    for (final item in unread) {
      batch.update(_items(uid).doc(item.id), {'read': true});
    }
    await batch.commit();
  }

  /// Writes an in-app notification for `targetUid`.
  /// When called by an owner/staff for a customer, `bizId` must match the
  /// related appointment/review so Firestore rules can verify authorization.
  Future<void> createNotification({
    required String targetUid,
    required String title,
    required String message,
    required String type,
    required String relatedId,
    String? bizId,
  }) async {
    if (targetUid.isEmpty) return;
    try {
      await _items(targetUid).add({
        'title': title,
        'message': message,
        'type': type,
        'relatedId': relatedId,
        if (bizId != null && bizId.isNotEmpty) 'bizId': bizId,
        'read': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      debugPrint(
        'Notification write skipped [${e.code}]: ${e.message} (target=$targetUid)',
      );
    }
  }
}
