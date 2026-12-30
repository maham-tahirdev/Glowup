import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/resource_model.dart';

final resourceRepositoryProvider = Provider<ResourceRepository>((ref) {
  return ResourceRepository(FirebaseFirestore.instance);
});

final ownerResourcesProvider =
    StreamProvider.family<List<ResourceModel>, String>(
      (ref, bizId) =>
          ref.watch(resourceRepositoryProvider).watchAllResources(bizId),
    );

/// Repository for `businesses/{bizId}/resources` (chairs and rooms).
class ResourceRepository {
  ResourceRepository(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> _col(String bizId) =>
      _firestore.collection('businesses').doc(bizId).collection('resources');

  Stream<List<ResourceModel>> watchAllResources(String bizId) {
    return _col(bizId).snapshots().map(
      (snap) => snap.docs
          .map((d) => ResourceModel.fromMap(d.id, d.data()))
          .toList(),
    );
  }

  Future<void> saveResource({
    required String bizId,
    String? resourceId,
    required String name,
    required String type,
    bool isActive = true,
  }) async {
    final docRef = resourceId != null ? _col(bizId).doc(resourceId) : _col(bizId).doc();
    final payload = <String, dynamic>{
      'name': name.trim(),
      'type': type,
      'isActive': isActive,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (resourceId == null) {
      payload['createdAt'] = FieldValue.serverTimestamp();
      await docRef.set(payload);
    } else {
      await docRef.set(payload, SetOptions(merge: true));
    }
  }

  Future<void> toggleResourceActive({
    required String bizId,
    required String resourceId,
    required bool isActive,
  }) async {
    await _col(bizId).doc(resourceId).update({
      'isActive': isActive,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
