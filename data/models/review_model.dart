import 'package:cloud_firestore/cloud_firestore.dart';

/// Review document model under `reviews/{appointmentId}`.
class ReviewModel {
  const ReviewModel({
    required this.id,
    required this.bizId,
    required this.customerId,
    required this.appointmentId,
    required this.rating,
    required this.text,
    this.customerName = '',
    this.ownerReply,
    this.ownerRepliedAt,
    this.createdAt,
  });

  final String id;
  final String bizId;
  final String customerId;
  final String appointmentId;
  final int rating;
  final String text;
  final String customerName;
  final String? ownerReply;
  final DateTime? ownerRepliedAt;
  final DateTime? createdAt;

  factory ReviewModel.fromMap(String id, Map<String, dynamic> map) {
    final ts = map['createdAt'];
    final replyTs = map['ownerRepliedAt'];
    return ReviewModel(
      id: id,
      bizId: (map['bizId'] as String?) ?? '',
      customerId: (map['customerId'] as String?) ?? '',
      appointmentId: (map['appointmentId'] as String?) ?? id,
      rating: (map['rating'] as num?)?.toInt() ?? 0,
      text: (map['text'] as String?) ?? '',
      customerName: (map['customerName'] as String?) ?? '',
      ownerReply: map['ownerReply'] as String?,
      ownerRepliedAt: replyTs is Timestamp ? replyTs.toDate() : null,
      createdAt: ts is Timestamp ? ts.toDate() : null,
    );
  }
}
