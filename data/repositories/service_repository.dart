import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/service_model.dart';
import '../models/staff_model.dart';
import 'salon_repository.dart';

final serviceRepositoryProvider = Provider<ServiceRepository>((ref) {
  return ServiceRepository(FirebaseFirestore.instance);
});

/// Active services for customer-facing salon profile, booking, and search.
final salonServicesProvider = StreamProvider.family<List<ServiceModel>, String>(
  (ref, bizId) => ref.watch(serviceRepositoryProvider).watchServices(bizId),
);

/// All services (active + disabled) for owner management.
final ownerServicesProvider = StreamProvider.family<List<ServiceModel>, String>(
  (ref, bizId) => ref.watch(serviceRepositoryProvider).watchAllServices(bizId),
);

/// Active staff for customer-facing salon profile and booking.
final salonStaffProvider = StreamProvider.family<List<StaffModel>, String>(
  (ref, bizId) => ref.watch(serviceRepositoryProvider).watchStaff(bizId),
);

/// Maps `bizId -> List<ServiceModel>` across approved salons for search & min-price display.
final approvedServicesIndexProvider =
    FutureProvider<Map<String, List<ServiceModel>>>((ref) async {
      final salons = await ref.watch(approvedSalonsProvider.future);
      final repo = ref.watch(serviceRepositoryProvider);
      final result = <String, List<ServiceModel>>{};
      await Future.wait(
        salons.map((salon) async {
          result[salon.id] = await repo.getServices(salon.id);
        }),
      );
      return result;
    });

/// Repository for `businesses/{bizId}/services` and active `staff`.
class ServiceRepository {
  ServiceRepository(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> _servicesCol(String bizId) =>
      _firestore.collection('businesses').doc(bizId).collection('services');

  Stream<List<ServiceModel>> watchServices(String bizId) {
    return _servicesCol(bizId).snapshots().map(
      (snap) => snap.docs
          .map((doc) => ServiceModel.fromMap(doc.id, doc.data()))
          .where((s) => s.isActive)
          .toList(),
    );
  }

  Stream<List<ServiceModel>> watchAllServices(String bizId) {
    return _servicesCol(bizId).snapshots().map(
      (snap) => snap.docs
          .map((doc) => ServiceModel.fromMap(doc.id, doc.data()))
          .toList(),
    );
  }

  Future<List<ServiceModel>> getServices(String bizId) async {
    final snap = await _servicesCol(bizId).get();
    return snap.docs
        .map((doc) => ServiceModel.fromMap(doc.id, doc.data()))
        .where((s) => s.isActive)
        .toList();
  }

  Future<void> saveService({
    required String bizId,
    String? serviceId,
    required ServiceModel service,
  }) async {
    final docRef = serviceId != null
        ? _servicesCol(bizId).doc(serviceId)
        : _servicesCol(bizId).doc();
    final payload = service.toMap()
      ..['updatedAt'] = FieldValue.serverTimestamp();
    if (serviceId == null) {
      payload['createdAt'] = FieldValue.serverTimestamp();
      await docRef.set(payload);
    } else {
      await docRef.set(payload, SetOptions(merge: true));
    }
  }

  Future<void> toggleServiceActive({
    required String bizId,
    required String serviceId,
    required bool isActive,
  }) async {
    await _servicesCol(bizId).doc(serviceId).update({
      'isActive': isActive,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteService({
    required String bizId,
    required String serviceId,
  }) async {
    await _servicesCol(bizId).doc(serviceId).delete();
  }

  Stream<List<StaffModel>> watchStaff(String bizId) {
    return _firestore
        .collection('businesses')
        .doc(bizId)
        .collection('staff')
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => StaffModel.fromMap(doc.id, doc.data()))
              .where((s) => s.isActive)
              .toList(),
        );
  }
}
