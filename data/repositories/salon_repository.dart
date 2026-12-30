import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/app_state.dart';
import '../models/salon_model.dart';

class ActiveBookingBanner {
  const ActiveBookingBanner({
    required this.id,
    required this.bizId,
    required this.bizName,
    required this.serviceSummary,
    required this.status,
    required this.start,
  });

  final String id;
  final String bizId;
  final String bizName;
  final String serviceSummary;
  final String status;
  final DateTime? start;
}

final salonRepositoryProvider = Provider<SalonRepository>((ref) {
  return SalonRepository(FirebaseFirestore.instance);
});

final approvedSalonsProvider = StreamProvider<List<SalonModel>>((ref) {
  return ref.watch(salonRepositoryProvider).watchApprovedSalons();
});

final salonDetailProvider = StreamProvider.family<SalonModel?, String>((
  ref,
  bizId,
) {
  return ref.watch(salonRepositoryProvider).watchSalon(bizId);
});

final favoriteSalonIdsProvider = StreamProvider<Set<String>>((ref) {
  final uid = ref.watch(authStateProvider).valueOrNull?.uid;
  if (uid == null) return Stream.value(const <String>{});
  return ref.watch(salonRepositoryProvider).watchFavoriteIds(uid);
});

final activeBookingBannerProvider = StreamProvider<ActiveBookingBanner?>((ref) {
  final uid = ref.watch(authStateProvider).valueOrNull?.uid;
  if (uid == null) return Stream.value(null);
  return ref.watch(salonRepositoryProvider).watchActiveBooking(uid);
});

/// Repository for approved salon discovery, favorites, and active customer booking.
class SalonRepository {
  SalonRepository(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _businesses =>
      _firestore.collection('businesses');

  Stream<List<SalonModel>> watchApprovedSalons() {
    return _businesses
        .where('status', isEqualTo: 'approved')
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => SalonModel.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  Stream<SalonModel?> watchSalon(String bizId) {
    return _businesses.doc(bizId).snapshots().map((snap) {
      final data = snap.data();
      if (!snap.exists || data == null || data['status'] != 'approved') {
        return null;
      }
      return SalonModel.fromMap(snap.id, data);
    });
  }

  Stream<Set<String>> watchFavoriteIds(String uid) {
    return _firestore
        .collection('favorites')
        .doc(uid)
        .collection('salons')
        .snapshots()
        .map((snap) => snap.docs.map((d) => d.id).toSet());
  }

  Future<void> toggleFavorite({
    required String uid,
    required SalonModel salon,
    required bool currentlyFavorite,
  }) async {
    final docRef = _firestore
        .collection('favorites')
        .doc(uid)
        .collection('salons')
        .doc(salon.id);

    if (currentlyFavorite) {
      await docRef.delete();
    } else {
      await docRef.set({
        'bizId': salon.id,
        'name': salon.name,
        'area': salon.area,
        'category': salon.category.key,
        'subtype': salon.subtype,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
  }

  Stream<ActiveBookingBanner?> watchActiveBooking(String uid) {
    const activeStatuses = {'confirmed', 'waiting', 'checked_in', 'in_service'};
    return _firestore
        .collection('appointments')
        .where('customerId', isEqualTo: uid)
        .orderBy('start', descending: true)
        .limit(10)
        .snapshots()
        .map((snap) {
          for (final doc in snap.docs) {
            final data = doc.data();
            final status = (data['status'] as String?) ?? '';
            if (!activeStatuses.contains(status)) continue;
            final rawServices = data['services'];
            var serviceSummary = 'Salon Appointment';
            if (rawServices is List && rawServices.isNotEmpty) {
              final first = rawServices.first;
              if (first is Map && first['name'] != null) {
                serviceSummary = first['name'].toString();
              }
            }
            final startTs = data['start'];
            return ActiveBookingBanner(
              id: doc.id,
              bizId: (data['bizId'] as String?) ?? '',
              bizName: (data['bizName'] as String?) ?? '',
              serviceSummary: serviceSummary,
              status: status,
              start: startTs is Timestamp ? startTs.toDate() : null,
            );
          }
          return null;
        });
  }
}
