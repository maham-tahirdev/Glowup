import 'package:cloud_firestore/cloud_firestore.dart';

/// Firestore document model for `visits/{id}`.
class VisitModel {
  const VisitModel({
    required this.id,
    required this.appointmentId,
    required this.bizId,
    required this.customerId,
    required this.stage,
    required this.durationMin,
    this.customerName = '',
    this.customerPhone = '',
    this.servicesSummary = '',
    this.staffId = '',
    this.staffName = '',
    this.resourceId = '',
    this.resourceName = '',
    this.note = '',
    this.paymentStatus = 'unpaid',
    this.startedAt,
    this.expectedEnd,
    this.createdAt,
  });

  final String id;
  final String appointmentId;
  final String bizId;
  final String customerId;
  final String stage;
  final int durationMin;
  final String customerName;
  final String customerPhone;
  final String servicesSummary;
  final String staffId;
  final String staffName;
  final String resourceId;
  final String resourceName;
  final String note;
  final String paymentStatus;
  final DateTime? startedAt;
  final DateTime? expectedEnd;
  final DateTime? createdAt;

  bool get isActiveInQueue =>
      stage == 'waiting' ||
      stage == 'checked_in' ||
      stage == 'in_service' ||
      stage == 'paused' ||
      stage == 'ready_for_checkout';

  bool isSameDay(DateTime date) {
    final ref = createdAt ?? expectedEnd;
    if (ref == null) return false;
    return ref.year == date.year &&
        ref.month == date.month &&
        ref.day == date.day;
  }

  factory VisitModel.fromMap(String id, Map<String, dynamic> map) {
    final startedTs = map['startedAt'];
    final expectedTs = map['expectedEnd'];
    final createdTs = map['createdAt'];
    return VisitModel(
      id: id,
      appointmentId: (map['appointmentId'] as String?) ?? id,
      bizId: (map['bizId'] as String?) ?? '',
      customerId: (map['customerId'] as String?) ?? '',
      stage: (map['stage'] as String?) ?? 'waiting',
      durationMin: (map['durationMin'] as num?)?.toInt() ?? 30,
      customerName: (map['customerName'] as String?) ?? '',
      customerPhone: (map['customerPhone'] as String?) ?? '',
      servicesSummary: (map['servicesSummary'] as String?) ?? '',
      staffId: (map['staffId'] as String?) ?? '',
      staffName: (map['staffName'] as String?) ?? '',
      resourceId: (map['resourceId'] as String?) ?? '',
      resourceName: (map['resourceName'] as String?) ?? '',
      note: (map['note'] as String?) ?? '',
      paymentStatus: (map['paymentStatus'] as String?) ?? 'unpaid',
      startedAt: startedTs is Timestamp ? startedTs.toDate() : null,
      expectedEnd: expectedTs is Timestamp ? expectedTs.toDate() : null,
      createdAt: createdTs is Timestamp ? createdTs.toDate() : null,
    );
  }
}
