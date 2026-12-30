import 'package:cloud_firestore/cloud_firestore.dart';

/// Represents a 1-on-1 conversation between a customer and a salon business.
/// Document ID format: `{customerId}_{businessId}`.
class ConversationModel {
  const ConversationModel({
    required this.id,
    required this.businessId,
    required this.customerId,
    required this.customerName,
    required this.businessName,
    required this.lastMessage,
    this.lastMessageAt,
    this.unreadForBusiness = 0,
    this.unreadForCustomer = 0,
  });

  final String id;
  final String businessId;
  final String customerId;
  final String customerName;
  final String businessName;
  final String lastMessage;
  final DateTime? lastMessageAt;
  final int unreadForBusiness;
  final int unreadForCustomer;

  static String buildId({
    required String customerId,
    required String businessId,
  }) => '${customerId}_$businessId';

  factory ConversationModel.fromMap(String id, Map<String, dynamic> map) {
    final ts = map['lastMessageAt'];
    return ConversationModel(
      id: id,
      businessId: (map['businessId'] ?? '') as String,
      customerId: (map['customerId'] ?? '') as String,
      customerName: (map['customerName'] ?? '') as String,
      businessName: (map['businessName'] ?? '') as String,
      lastMessage: (map['lastMessage'] ?? '') as String,
      lastMessageAt: ts is Timestamp ? ts.toDate() : null,
      unreadForBusiness: (map['unreadForBusiness'] as num?)?.toInt() ?? 0,
      unreadForCustomer: (map['unreadForCustomer'] as num?)?.toInt() ?? 0,
    );
  }
}
