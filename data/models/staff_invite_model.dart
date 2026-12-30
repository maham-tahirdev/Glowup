import 'package:cloud_firestore/cloud_firestore.dart';

/// Firestore document model for `staffInvites/{inviteCode}`.
class StaffInviteModel {
  const StaffInviteModel({
    required this.code,
    required this.bizId,
    required this.bizName,
    required this.email,
    required this.status,
    required this.used,
    this.staffId,
    this.usedBy,
    this.createdAt,
  });

  final String code;
  final String bizId;
  final String bizName;
  final String email;
  final String status;
  final bool used;
  final String? staffId;
  final String? usedBy;
  final DateTime? createdAt;

  bool get isPending => status == 'pending' && !used;

  factory StaffInviteModel.fromMap(String code, Map<String, dynamic> map) {
    final ts = map['createdAt'];
    final used = (map['used'] as bool?) ?? false;
    return StaffInviteModel(
      code: code,
      bizId: (map['bizId'] as String?) ?? (map['businessId'] as String?) ?? '',
      bizName: (map['bizName'] as String?) ?? '',
      email: (map['email'] as String?) ?? '',
      status: (map['status'] as String?) ?? (used ? 'accepted' : 'pending'),
      used: used,
      staffId: map['staffId'] as String?,
      usedBy: map['usedBy'] as String?,
      createdAt: ts is Timestamp ? ts.toDate() : null,
    );
  }
}
