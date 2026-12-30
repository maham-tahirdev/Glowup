import 'package:cloud_firestore/cloud_firestore.dart';

/// In-app notification document under `notifications/{uid}/items/{itemId}`.
/// Contains no sensitive customer or payment data.
class NotificationItemModel {
  const NotificationItemModel({
    required this.id,
    required this.title,
    required this.message,
    required this.type,
    required this.relatedId,
    required this.read,
    this.createdAt,
  });

  final String id;
  final String title;
  final String message;
  final String type;
  final String relatedId;
  final bool read;
  final DateTime? createdAt;

  factory NotificationItemModel.fromMap(String id, Map<String, dynamic> map) {
    final ts = map['createdAt'];
    return NotificationItemModel(
      id: id,
      title: (map['title'] as String?) ?? '',
      message: (map['message'] as String?) ?? '',
      type: (map['type'] as String?) ?? 'general',
      relatedId: (map['relatedId'] as String?) ?? '',
      read: (map['read'] as bool?) ?? false,
      createdAt: ts is Timestamp ? ts.toDate() : null,
    );
  }
}
