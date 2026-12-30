import 'package:cloud_firestore/cloud_firestore.dart';

/// Privacy-safe slot occupancy document under `businesses/{bizId}/bookedSlots/{appointmentId}`.
/// Contains no customer name, phone, or user ID.
class BookedSlotModel {
  const BookedSlotModel({
    required this.appointmentId,
    required this.businessId,
    required this.staffId,
    required this.resourceId,
    required this.start,
    required this.end,
    required this.status,
  });

  final String appointmentId;
  final String businessId;
  final String staffId;
  final String resourceId;
  final DateTime start;
  final DateTime end;
  final String status;

  factory BookedSlotModel.fromMap(String id, Map<String, dynamic> map) {
    final startTs = map['start'];
    final endTs = map['end'];
    final start = startTs is Timestamp ? startTs.toDate() : DateTime.now();
    final end = endTs is Timestamp ? endTs.toDate() : start;
    return BookedSlotModel(
      appointmentId: (map['appointmentId'] as String?) ?? id,
      businessId: (map['businessId'] as String?) ?? '',
      staffId: (map['staffId'] as String?) ?? '',
      resourceId: (map['resourceId'] as String?) ?? '',
      start: start,
      end: end,
      status: (map['status'] as String?) ?? 'confirmed',
    );
  }
}
