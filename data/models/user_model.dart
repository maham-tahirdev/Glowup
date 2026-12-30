import 'package:cloud_firestore/cloud_firestore.dart';
import 'user_role.dart';

/// Firestore document model for `users/{uid}`.
class UserModel {
  const UserModel({
    required this.uid,
    required this.role,
    required this.name,
    required this.email,
    required this.phone,
    this.bizId,
    this.inviteCode,
    this.photoUrl,
    this.createdAt,
    this.updatedAt,
  });

  final String uid;
  final UserRole role;
  final String name;
  final String email;
  final String phone;
  final String? bizId;
  final String? inviteCode;
  final String? photoUrl;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory UserModel.fromMap(String uid, Map<String, dynamic> map) {
    return UserModel(
      uid: uid,
      role: UserRole.fromKey(map['role'] as String?),
      name: (map['name'] as String?) ?? '',
      email: (map['email'] as String?) ?? '',
      phone: (map['phone'] as String?) ?? '',
      bizId: map['bizId'] as String?,
      inviteCode: map['inviteCode'] as String?,
      photoUrl: map['photoUrl'] as String?,
      createdAt: _parseTimestamp(map['createdAt']),
      updatedAt: _parseTimestamp(map['updatedAt']),
    );
  }

  Map<String, dynamic> toCreateMap() {
    return {
      'role': role.key,
      'name': name,
      'email': email,
      'phone': phone,
      if (bizId != null) 'bizId': bizId,
      if (inviteCode != null) 'inviteCode': inviteCode,
      if (photoUrl != null) 'photoUrl': photoUrl,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  static DateTime? _parseTimestamp(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }
}
