import 'package:cloud_firestore/cloud_firestore.dart';

/// Represents a single message inside `conversations/{convId}/messages/{id}`.
class ChatMessageModel {
  const ChatMessageModel({
    required this.id,
    required this.senderId,
    required this.senderRole,
    required this.text,
    this.createdAt,
  });

  static const int maxLength = 1000;

  final String id;
  final String senderId;
  final String senderRole; // 'customer' | 'owner' | 'staff'
  final String text;
  final DateTime? createdAt;

  bool get isFromCustomer => senderRole == 'customer';

  factory ChatMessageModel.fromMap(String id, Map<String, dynamic> map) {
    final ts = map['createdAt'];
    return ChatMessageModel(
      id: id,
      senderId: (map['senderId'] ?? '') as String,
      senderRole: (map['senderRole'] ?? 'customer') as String,
      text: (map['text'] ?? '') as String,
      createdAt: ts is Timestamp ? ts.toDate() : null,
    );
  }
}
