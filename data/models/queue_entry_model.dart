import 'package:cloud_firestore/cloud_firestore.dart';

/// Privacy-safe live queue entry under `businesses/{bizId}/queueEntries/{visitId}`.
/// Contains no customer name, phone, or user ID.
class QueueEntryModel {
  const QueueEntryModel({
    required this.visitId,
    required this.businessId,
    required this.stage,
    required this.expectedDurationMin,
    this.createdAt,
  });

  final String visitId;
  final String businessId;
  final String stage;
  final int expectedDurationMin;
  final DateTime? createdAt;

  bool get isActiveInQueue =>
      stage == 'waiting' ||
      stage == 'checked_in' ||
      stage == 'in_service' ||
      stage == 'paused' ||
      stage == 'ready_for_checkout';

  factory QueueEntryModel.fromMap(String id, Map<String, dynamic> map) {
    final ts = map['createdAt'];
    return QueueEntryModel(
      visitId: (map['visitId'] as String?) ?? id,
      businessId: (map['businessId'] as String?) ?? '',
      stage: (map['stage'] as String?) ?? 'waiting',
      expectedDurationMin:
          (map['expectedDurationMin'] as num?)?.toInt() ?? 30,
      createdAt: ts is Timestamp ? ts.toDate() : null,
    );
  }
}
