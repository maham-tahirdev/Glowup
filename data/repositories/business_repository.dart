import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/business_model.dart';

final businessRepositoryProvider = Provider<BusinessRepository>((ref) {
  return BusinessRepository(FirebaseFirestore.instance);
});

/// Repository for `businesses/{bizId}` documents. Screens never access Firestore directly.
class BusinessRepository {
  BusinessRepository(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _businesses =>
      _firestore.collection('businesses');

  Stream<BusinessModel?> watchOwnerBusiness(String ownerId) {
    return _businesses
        .where('ownerId', isEqualTo: ownerId)
        .limit(1)
        .snapshots()
        .map((query) {
          if (query.docs.isEmpty) return null;
          final doc = query.docs.first;
          return BusinessModel.fromMap(doc.id, doc.data());
        });
  }

  Future<BusinessModel?> getBusinessById(String bizId) async {
    final snap = await _businesses.doc(bizId).get();
    final data = snap.data();
    if (!snap.exists || data == null) return null;
    return BusinessModel.fromMap(snap.id, data);
  }

  Future<String> createPendingBusiness({
    required String ownerId,
    required String name,
    required BusinessCategory category,
    required String subtype,
    required String address,
    required String phone,
    required Map<String, String> hours,
    String policies = '',
  }) async {
    final doc = _businesses.doc();
    final model = BusinessModel(
      id: doc.id,
      ownerId: ownerId,
      name: name.trim(),
      category: category,
      subtype: subtype.trim(),
      address: address.trim(),
      phone: phone.trim(),
      hours: hours,
      status: BusinessStatus.pending,
      policies: policies.trim(),
    );
    await doc.set(model.toCreateMap());
    return doc.id;
  }

  Future<void> updateBusinessSetup({
    required String bizId,
    required String name,
    required BusinessCategory category,
    required String subtype,
    required String address,
    required String phone,
    required Map<String, String> hours,
    String policies = '',
    String? area,
    double? lat,
    double? lng,
    String? coverUrl,
    List<String>? gallery,
  }) async {
    final updates = <String, dynamic>{
      'name': name.trim(),
      'category': category.key,
      'subtype': subtype.trim(),
      'address': address.trim(),
      'phone': phone.trim(),
      'hours': hours,
      'policies': policies.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (area != null) updates['area'] = area.trim();
    if (lat != null && lng != null) {
      updates['geo'] = {'lat': lat, 'lng': lng};
    }
    if (coverUrl != null) {
      updates['coverUrl'] = coverUrl.isEmpty ? null : coverUrl;
    }
    if (gallery != null) {
      updates['gallery'] = gallery;
    }
    await _businesses.doc(bizId).update(updates);
  }

  Future<void> updateStaffUsesApp({
    required String bizId,
    required bool staffUsesApp,
  }) async {
    await _businesses.doc(bizId).update({
      'staffUsesApp': staffUsesApp,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
