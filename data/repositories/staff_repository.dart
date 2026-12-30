import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/staff_model.dart';

final staffRepositoryProvider = Provider<StaffRepository>((ref) {
  return StaffRepository(FirebaseFirestore.instance);
});

final ownerStaffListProvider = StreamProvider.family<List<StaffModel>, String>(
  (ref, bizId) => ref.watch(staffRepositoryProvider).watchAllStaff(bizId),
);

/// Repository for `businesses/{bizId}/staff` and `staffInvites`.
class StaffRepository {
  StaffRepository(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> _staffCol(String bizId) =>
      _firestore.collection('businesses').doc(bizId).collection('staff');

  Stream<List<StaffModel>> watchAllStaff(String bizId) {
    return _staffCol(bizId).snapshots().map(
      (snap) => snap.docs
          .map((d) => StaffModel.fromMap(d.id, d.data()))
          .toList(),
    );
  }

  Future<({String staffId, String? inviteCode})> saveStaff({
    required String bizId,
    required String bizName,
    String? staffId,
    required String name,
    required String phone,
    required String role,
    required List<String> skills,
    required Map<String, String> shifts,
    required List<String> leaveDates,
    String? invitedEmail,
    String? photoUrl,
    bool isActive = true,
  }) async {
    final docRef = staffId != null
        ? _staffCol(bizId).doc(staffId)
        : _staffCol(bizId).doc();
    final normalizedEmail = invitedEmail?.trim().toLowerCase() ?? '';

    final payload = <String, dynamic>{
      'name': name.trim(),
      'phone': phone.trim(),
      'role': role.trim(),
      'skills': skills,
      'shifts': shifts,
      'leaveDates': leaveDates,
      'photoUrl': photoUrl,
      if (normalizedEmail.isNotEmpty) 'invitedEmail': normalizedEmail,
      'status': isActive ? 'active' : 'inactive',
      'updatedAt': FieldValue.serverTimestamp(),
    };

    if (staffId == null) {
      String? code;
      final batch = _firestore.batch();
      if (normalizedEmail.isNotEmpty) {
        code = generateInviteCode();
        payload['inviteCode'] = code;
        batch.set(_firestore.collection('staffInvites').doc(code), {
          'businessId': bizId,
          'bizId': bizId,
          'bizName': bizName,
          'staffId': docRef.id,
          'email': normalizedEmail,
          'status': 'pending',
          'used': false,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      payload['createdAt'] = FieldValue.serverTimestamp();
      payload['permissions'] = {'viewCommission': true};
      batch.set(docRef, payload);
      await batch.commit();
      return (staffId: docRef.id, inviteCode: code);
    } else {
      await docRef.set(payload, SetOptions(merge: true));
      return (staffId: docRef.id, inviteCode: null);
    }
  }

  Future<void> toggleStaffActive({
    required String bizId,
    required String staffId,
    required bool isActive,
  }) async {
    await _staffCol(bizId).doc(staffId).update({
      'status': isActive ? 'active' : 'inactive',
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Creates an owner-issued 6-char invite code in `staffInvites/{code}` linked to `staffId`.
  Future<String> createStaffInvite({
    required String bizId,
    required String bizName,
    required String staffId,
    required String email,
  }) async {
    final code = generateInviteCode();
    final normalizedEmail = email.trim().toLowerCase();
    final batch = _firestore.batch();
    batch.set(_firestore.collection('staffInvites').doc(code), {
      'businessId': bizId,
      'bizId': bizId,
      'bizName': bizName,
      'staffId': staffId,
      'email': normalizedEmail,
      'status': 'pending',
      'used': false,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    batch.update(_staffCol(bizId).doc(staffId), {
      'inviteCode': code,
      'invitedEmail': normalizedEmail,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
    return code;
  }

  static String generateInviteCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rng = Random.secure();
    return List.generate(6, (_) => chars[rng.nextInt(chars.length)]).join();
  }
}
