import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/appointment_model.dart';
import '../models/business_model.dart';
import '../models/resource_model.dart';
import '../models/service_model.dart';
import '../models/staff_model.dart';
import '../models/visit_model.dart';
import 'appointment_repository.dart';
import 'notification_repository.dart';

final visitRepositoryProvider = Provider<VisitRepository>((ref) {
  return VisitRepository(
    FirebaseFirestore.instance,
    ref.watch(notificationRepositoryProvider),
  );
});

final businessVisitsProvider = StreamProvider.family<List<VisitModel>, String>((
  ref,
  bizId,
) {
  return ref.watch(visitRepositoryProvider).watchBusinessVisits(bizId);
});

/// Repository for live salon operations (`visits`, `appointments`, `bookedSlots`, `queueEntries`).
class VisitRepository {
  VisitRepository(this._firestore, this._notifications);

  final FirebaseFirestore _firestore;
  final NotificationRepository _notifications;

  CollectionReference<Map<String, dynamic>> get _visits =>
      _firestore.collection('visits');

  CollectionReference<Map<String, dynamic>> get _appointments =>
      _firestore.collection('appointments');

  Stream<List<VisitModel>> watchBusinessVisits(String bizId) {
    return _visits
        .where('bizId', isEqualTo: bizId)
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((d) => VisitModel.fromMap(d.id, d.data()))
              .toList(),
        );
  }

  /// Creates a walk-in appointment (`source: "walkin"`), a `waiting` visit,
  /// `bookedSlots`, and `queueEntries` atomically in one transaction.
  Future<String> createWalkIn({
    required BusinessModel business,
    required String customerName,
    required String customerPhone,
    required List<ServiceModel> services,
    required StaffModel staff,
    required ResourceModel resource,
  }) async {
    final now = DateTime.now();
    final totalDuration = services.fold<int>(
      0,
      (acc, s) => acc + s.durationMin,
    );
    final totalPrice = services.fold<int>(0, (acc, s) => acc + s.price);
    final end = now.add(Duration(minutes: totalDuration));
    final servicesSummary = services.map((s) => s.name).join(', ');

    final aptRef = _appointments.doc();
    final visitRef = _visits.doc(aptRef.id);
    final bookedSlotRef = _firestore
        .collection('businesses')
        .doc(business.id)
        .collection('bookedSlots')
        .doc(aptRef.id);
    final queueRef = _firestore
        .collection('businesses')
        .doc(business.id)
        .collection('queueEntries')
        .doc(aptRef.id);
    final lockRefs = _lockRefsForRange(
      bizId: business.id,
      staffId: staff.id,
      resourceId: resource.id,
      start: now,
      end: end,
    );

    final serviceSnapshots = services
        .map(
          (s) => AppointmentServiceItem(
            id: s.id,
            name: s.name,
            price: s.price,
            durationMin: s.durationMin,
          ).toMap(),
        )
        .toList();

    try {
      await _firestore.runTransaction((tx) async {
        for (final lockRef in lockRefs) {
          final snap = await tx.get(lockRef);
          if (snap.exists && snap.data()?['status'] == 'booked') {
            throw const BookingConflictException(
              'Selected specialist or chair is already booked right now.',
            );
          }
        }

        for (final lockRef in lockRefs) {
          tx.set(lockRef, {
            'appointmentId': aptRef.id,
            'bizId': business.id,
            'customerId': '',
            'status': 'booked',
            'createdAt': FieldValue.serverTimestamp(),
          });
        }

        tx.set(aptRef, {
          'bizId': business.id,
          'bizName': business.name,
          'customerId': '',
          'customerName': customerName.trim(),
          'customerPhone': customerPhone.trim(),
          'services': serviceSnapshots,
          'staffId': staff.id,
          'staffName': staff.name,
          'resourceId': resource.id,
          'start': Timestamp.fromDate(now),
          'end': Timestamp.fromDate(end),
          'totalPrice': totalPrice,
          'totalDurationMin': totalDuration,
          'source': 'walkin',
          'status': 'waiting',
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });

        tx.set(visitRef, {
          'appointmentId': aptRef.id,
          'bizId': business.id,
          'customerId': '',
          'customerName': customerName.trim(),
          'customerPhone': customerPhone.trim(),
          'servicesSummary': servicesSummary,
          'staffId': staff.id,
          'staffName': staff.name,
          'resourceId': resource.id,
          'resourceName': resource.name,
          'stage': 'waiting',
          'durationMin': totalDuration,
          'paymentStatus': 'unpaid',
          'expectedEnd': Timestamp.fromDate(end),
          'timestamps': {'waiting': FieldValue.serverTimestamp()},
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });

        tx.set(bookedSlotRef, {
          'businessId': business.id,
          'staffId': staff.id,
          'resourceId': resource.id,
          'start': Timestamp.fromDate(now),
          'end': Timestamp.fromDate(end),
          'appointmentId': aptRef.id,
          'status': 'waiting',
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });

        tx.set(queueRef, {
          'businessId': business.id,
          'visitId': aptRef.id,
          'stage': 'waiting',
          'expectedDurationMin': totalDuration,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });
    } on FirebaseException catch (e) {
      debugPrint(
        'createWalkIn failed [${e.code}]: ${e.message} '
        '(apt=appointments/${aptRef.id}, visit=visits/${aptRef.id}, '
        'slot=businesses/${business.id}/bookedSlots/${aptRef.id}, '
        'queue=businesses/${business.id}/queueEntries/${aptRef.id}, '
        'locks=${lockRefs.map((r) => r.path).join(', ')})',
      );
      rethrow;
    }

    return aptRef.id;
  }

  /// Checks in a confirmed appointment from the owner Live Board.
  Future<void> checkInAppointment(
    AppointmentModel apt, {
    String resourceName = '',
  }) async {
    final now = DateTime.now();
    final expectedEnd = now.add(Duration(minutes: apt.totalDurationMin));
    final visitRef = _visits.doc(apt.id);
    final aptRef = _appointments.doc(apt.id);
    final queueRef = _firestore
        .collection('businesses')
        .doc(apt.bizId)
        .collection('queueEntries')
        .doc(apt.id);
    final bookedSlotRef = _firestore
        .collection('businesses')
        .doc(apt.bizId)
        .collection('bookedSlots')
        .doc(apt.id);

    await _firestore.runTransaction((tx) async {
      final visitSnap = await tx.get(visitRef);
      final queueSnap = await tx.get(queueRef);
      final slotSnap = await tx.get(bookedSlotRef);

      tx.set(
        visitRef,
        {
          'appointmentId': apt.id,
          'bizId': apt.bizId,
          'customerId': apt.customerId,
          'customerName': apt.customerName,
          'customerPhone': apt.customerPhone,
          'servicesSummary': apt.servicesSummary,
          'staffId': apt.staffId,
          'staffName': apt.staffName,
          'resourceId': apt.resourceId,
          if (resourceName.isNotEmpty) 'resourceName': resourceName,
          'stage': 'checked_in',
          'durationMin': apt.totalDurationMin,
          'paymentStatus': 'unpaid',
          'expectedEnd': Timestamp.fromDate(expectedEnd),
          'timestamps.checked_in': FieldValue.serverTimestamp(),
          if (!visitSnap.exists) 'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      tx.set(
        queueRef,
        {
          'businessId': apt.bizId,
          'visitId': apt.id,
          'stage': 'checked_in',
          'expectedDurationMin': apt.totalDurationMin,
          if (!queueSnap.exists) 'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      if (slotSnap.exists) {
        tx.update(bookedSlotRef, {
          'status': 'checked_in',
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      tx.update(aptRef, {
        'status': 'checked_in',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  /// Transitions a visit stage and keeps `appointments`, `queueEntries`, and `bookedSlots` in sync.
  /// Records `actorId` and `actorRole` with timestamps. Completing does NOT mark payment received.
  Future<void> transitionStage({
    required VisitModel visit,
    required String newStage,
    required String actorId,
    required String actorRole,
  }) async {
    final now = DateTime.now();
    final visitRef = _visits.doc(visit.id);
    final aptRef = _appointments.doc(visit.appointmentId);
    final queueRef = _firestore
        .collection('businesses')
        .doc(visit.bizId)
        .collection('queueEntries')
        .doc(visit.id);
    final bookedSlotRef = _firestore
        .collection('businesses')
        .doc(visit.bizId)
        .collection('bookedSlots')
        .doc(visit.appointmentId);

    await _firestore.runTransaction((tx) async {
      final aptSnap = await tx.get(aptRef);
      final queueSnap = await tx.get(queueRef);
      final slotSnap = await tx.get(bookedSlotRef);

      final visitUpdates = <String, dynamic>{
        'stage': newStage,
        'lastActorId': actorId,
        'lastActorRole': actorRole,
        'timestamps.$newStage': FieldValue.serverTimestamp(),
        'stageHistory': FieldValue.arrayUnion([
          {
            'stage': newStage,
            'actorId': actorId,
            'actorRole': actorRole,
            'at': Timestamp.fromDate(now),
          },
        ]),
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (newStage == 'in_service') {
        if (visit.startedAt == null) {
          visitUpdates['startedAt'] = Timestamp.fromDate(now);
        }
        visitUpdates['expectedEnd'] = Timestamp.fromDate(
          now.add(Duration(minutes: visit.durationMin)),
        );
      }
      if (newStage == 'completed') {
        visitUpdates['completedAt'] = FieldValue.serverTimestamp();
      }
      tx.update(visitRef, visitUpdates);

      if (aptSnap.exists) {
        tx.update(aptRef, {
          'status': newStage,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      if (queueSnap.exists) {
        tx.update(queueRef, {
          'stage': newStage,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } else {
        tx.set(queueRef, {
          'businessId': visit.bizId,
          'visitId': visit.id,
          'stage': newStage,
          'expectedDurationMin': visit.durationMin,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      if (slotSnap.exists) {
        tx.update(bookedSlotRef, {
          'status': newStage,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    });

    if (visit.customerId.isNotEmpty) {
      final notif = switch (newStage) {
        'checked_in' => (
          type: 'visit_arrived',
          title: 'Checked In',
          message: 'You are checked in for ${visit.servicesSummary}.',
        ),
        'in_service' => (
          type: 'visit_in_service',
          title: 'Service Started',
          message: '${visit.servicesSummary} is now in progress.',
        ),
        'completed' => (
          type: 'visit_completed',
          title: 'Visit Completed',
          message:
              '${visit.servicesSummary} is complete. We would love your review!',
        ),
        _ => null,
      };
      if (notif != null) {
        await _notifications.createNotification(
          targetUid: visit.customerId,
          title: notif.title,
          message: notif.message,
          type: notif.type,
          relatedId: visit.appointmentId,
          bizId: visit.bizId,
        );
      }
    }
  }

  /// Assigns or changes staff & chair/room on a visit, preventing overlap with any
  /// visit currently `in_service` using that staff member or chair.
  Future<void> assignStaffAndResource({
    required VisitModel visit,
    required StaffModel staff,
    required ResourceModel resource,
    required List<VisitModel> activeBusinessVisits,
  }) async {
    final conflict = findOverlappingInService(
      targetVisit: visit,
      staffId: staff.id,
      resourceId: resource.id,
      activeVisits: activeBusinessVisits,
    );
    if (conflict != null) {
      throw BookingConflictException(conflict);
    }

    final visitRef = _visits.doc(visit.id);
    final aptRef = _appointments.doc(visit.appointmentId);
    final bookedSlotRef = _firestore
        .collection('businesses')
        .doc(visit.bizId)
        .collection('bookedSlots')
        .doc(visit.appointmentId);

    await _firestore.runTransaction((tx) async {
      final aptSnap = await tx.get(aptRef);
      final slotSnap = await tx.get(bookedSlotRef);

      tx.update(visitRef, {
        'staffId': staff.id,
        'staffName': staff.name,
        'resourceId': resource.id,
        'resourceName': resource.name,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      if (aptSnap.exists) {
        tx.update(aptRef, {
          'staffId': staff.id,
          'staffName': staff.name,
          'resourceId': resource.id,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      if (slotSnap.exists) {
        tx.update(bookedSlotRef, {
          'staffId': staff.id,
          'resourceId': resource.id,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    });
  }

  Future<void> updateVisitNote({
    required String visitId,
    required String note,
  }) async {
    await _visits.doc(visitId).update({
      'note': note.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Pure helper checking if `staffId` or `resourceId` is already `in_service`
  /// on another overlapping visit.
  static String? findOverlappingInService({
    required VisitModel targetVisit,
    required String staffId,
    required String resourceId,
    required List<VisitModel> activeVisits,
  }) {
    final targetStart = targetVisit.startedAt ?? targetVisit.createdAt ?? DateTime.now();
    final targetEnd =
        targetVisit.expectedEnd ??
        targetStart.add(Duration(minutes: targetVisit.durationMin));

    for (final other in activeVisits) {
      if (other.id == targetVisit.id) continue;
      if (other.stage != 'in_service') continue;

      final otherStart = other.startedAt ?? other.createdAt ?? DateTime.now();
      final otherEnd =
          other.expectedEnd ??
          otherStart.add(Duration(minutes: other.durationMin));

      final overlaps =
          otherStart.isBefore(targetEnd) && otherEnd.isAfter(targetStart);
      if (!overlaps) continue;

      if (staffId.isNotEmpty && other.staffId == staffId) {
        return '${other.staffName.isNotEmpty ? other.staffName : 'This specialist'} is already in service.';
      }
      if (resourceId.isNotEmpty && other.resourceId == resourceId) {
        return '${other.resourceName.isNotEmpty ? other.resourceName : 'This chair/room'} is already in service.';
      }
    }
    return null;
  }

  List<DocumentReference<Map<String, dynamic>>> _lockRefsForRange({
    required String bizId,
    required String staffId,
    required String resourceId,
    required DateTime start,
    required DateTime end,
  }) {
    final locksCol = _firestore
        .collection('businesses')
        .doc(bizId)
        .collection('slotLocks');
    final refs = <DocumentReference<Map<String, dynamic>>>[];

    const bucketMs = 15 * 60 * 1000;
    final startBucket = start.millisecondsSinceEpoch ~/ bucketMs;
    final endBucket = (end.millisecondsSinceEpoch - 1) ~/ bucketMs;

    for (var b = startBucket; b <= endBucket; b++) {
      if (staffId.isNotEmpty) {
        refs.add(locksCol.doc('staff_${staffId}_$b'));
      }
      if (resourceId.isNotEmpty) {
        refs.add(locksCol.doc('res_${resourceId}_$b'));
      }
    }
    return refs;
  }
}
