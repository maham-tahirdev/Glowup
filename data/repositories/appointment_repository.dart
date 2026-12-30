import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/app_state.dart';
import '../models/appointment_model.dart';
import '../models/queue_entry_model.dart';
import '../models/salon_model.dart';
import '../models/service_model.dart';
import 'availability_repository.dart';

class BookingConflictException implements Exception {
  const BookingConflictException(this.message);
  final String message;
  @override
  String toString() => message;
}

class QueuePosition {
  const QueuePosition({
    required this.position,
    required this.visitsAhead,
    required this.estimatedWaitMin,
  });

  final int position;
  final int visitsAhead;
  final int estimatedWaitMin;
}

final appointmentRepositoryProvider = Provider<AppointmentRepository>((ref) {
  return AppointmentRepository(FirebaseFirestore.instance);
});

final customerAppointmentsProvider = StreamProvider<List<AppointmentModel>>((
  ref,
) {
  final uid = ref.watch(authStateProvider).valueOrNull?.uid;
  if (uid == null) return Stream.value(const []);
  return ref.watch(appointmentRepositoryProvider).watchCustomerAppointments(uid);
});

final appointmentDetailProvider =
    StreamProvider.family<AppointmentModel?, String>((ref, id) {
      return ref.watch(appointmentRepositoryProvider).watchAppointment(id);
    });

final salonQueueEntriesProvider =
    StreamProvider.family<List<QueueEntryModel>, String>((ref, bizId) {
      return ref.watch(appointmentRepositoryProvider).watchSalonQueueEntries(
        bizId,
      );
    });

final businessAppointmentsProvider =
    StreamProvider.family<List<AppointmentModel>, String>((ref, bizId) {
      return ref
          .watch(appointmentRepositoryProvider)
          .watchBusinessAppointments(bizId);
    });

/// Repository for atomic appointment creation, cancellation, rescheduling, and check-in.
class AppointmentRepository {
  AppointmentRepository(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _appointments =>
      _firestore.collection('appointments');

  CollectionReference<Map<String, dynamic>> get _visits =>
      _firestore.collection('visits');

  Stream<List<AppointmentModel>> watchCustomerAppointments(String uid) {
    return _appointments
        .where('customerId', isEqualTo: uid)
        .orderBy('start', descending: true)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((d) => AppointmentModel.fromMap(d.id, d.data()))
              .toList(),
        );
  }

  Stream<List<AppointmentModel>> watchBusinessAppointments(String bizId) {
    return _appointments
        .where('bizId', isEqualTo: bizId)
        .orderBy('start', descending: false)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((d) => AppointmentModel.fromMap(d.id, d.data()))
              .toList(),
        );
  }

  Stream<AppointmentModel?> watchAppointment(String id) {
    return _appointments.doc(id).snapshots().map((snap) {
      final data = snap.data();
      if (!snap.exists || data == null) return null;
      return AppointmentModel.fromMap(snap.id, data);
    });
  }

  Stream<List<QueueEntryModel>> watchSalonQueueEntries(String bizId) {
    return _firestore
        .collection('businesses')
        .doc(bizId)
        .collection('queueEntries')
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((d) => QueueEntryModel.fromMap(d.id, d.data()))
              .where((q) => q.isActiveInQueue)
              .toList(),
        );
  }

  DocumentReference<Map<String, dynamic>> _bookedSlotRef(
    String bizId,
    String appointmentId,
  ) {
    return _firestore
        .collection('businesses')
        .doc(bizId)
        .collection('bookedSlots')
        .doc(appointmentId);
  }

  /// Creates an appointment inside a Firestore transaction using 15-min slot locks
  /// and writes a privacy-safe `businesses/{bizId}/bookedSlots/{aptId}` mirror.
  Future<String> createAppointment({
    required SalonModel salon,
    required String customerId,
    required List<ServiceModel> services,
    required AvailabilitySlot slot,
    String customerName = '',
    String customerPhone = '',
  }) async {
    final aptRef = _appointments.doc();
    final bookedSlotRef = _bookedSlotRef(salon.id, aptRef.id);
    final lockRefs = _lockRefsForRange(
      bizId: salon.id,
      staffId: slot.staffId,
      resourceId: slot.resourceId,
      start: slot.start,
      end: slot.end,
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
    final totalPrice = services.fold<int>(0, (acc, s) => acc + s.price);
    final totalDuration = services.fold<int>(
      0,
      (acc, s) => acc + s.durationMin,
    );

    await _firestore.runTransaction((tx) async {
      for (final lockRef in lockRefs) {
        final snap = await tx.get(lockRef);
        if (snap.exists && snap.data()?['status'] == 'booked') {
          throw const BookingConflictException(
            'This time slot was just booked. Please select another slot.',
          );
        }
      }

      for (final lockRef in lockRefs) {
        tx.set(lockRef, {
          'appointmentId': aptRef.id,
          'bizId': salon.id,
          'customerId': customerId,
          'status': 'booked',
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      tx.set(aptRef, {
        'bizId': salon.id,
        'bizName': salon.name,
        'customerId': customerId,
        if (customerName.isNotEmpty) 'customerName': customerName,
        if (customerPhone.isNotEmpty) 'customerPhone': customerPhone,
        'services': serviceSnapshots,
        'staffId': slot.staffId,
        'staffName': slot.staffName,
        'resourceId': slot.resourceId,
        'start': Timestamp.fromDate(slot.start),
        'end': Timestamp.fromDate(slot.end),
        'totalPrice': totalPrice,
        'totalDurationMin': totalDuration,
        'source': 'marketplace',
        'status': 'confirmed',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      tx.set(bookedSlotRef, {
        'businessId': salon.id,
        'staffId': slot.staffId,
        'resourceId': slot.resourceId,
        'start': Timestamp.fromDate(slot.start),
        'end': Timestamp.fromDate(slot.end),
        'appointmentId': aptRef.id,
        'status': 'confirmed',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });

    return aptRef.id;
  }

  Future<void> cancelAppointment(AppointmentModel apt) async {
    final aptRef = _appointments.doc(apt.id);
    final bookedSlotRef = _bookedSlotRef(apt.bizId, apt.id);
    final lockRefs = _lockRefsForRange(
      bizId: apt.bizId,
      staffId: apt.staffId,
      resourceId: apt.resourceId,
      start: apt.start,
      end: apt.end,
    );

    await _firestore.runTransaction((tx) async {
      final slotSnap = await tx.get(bookedSlotRef);
      tx.update(aptRef, {
        'status': 'cancelled',
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (slotSnap.exists) {
        tx.update(bookedSlotRef, {
          'status': 'cancelled',
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      for (final lockRef in lockRefs) {
        tx.delete(lockRef);
      }
    });
  }

  Future<void> rescheduleAppointment({
    required AppointmentModel existing,
    required AvailabilitySlot newSlot,
  }) async {
    final aptRef = _appointments.doc(existing.id);
    final bookedSlotRef = _bookedSlotRef(existing.bizId, existing.id);
    final oldLocks = _lockRefsForRange(
      bizId: existing.bizId,
      staffId: existing.staffId,
      resourceId: existing.resourceId,
      start: existing.start,
      end: existing.end,
    );
    final newLocks = _lockRefsForRange(
      bizId: existing.bizId,
      staffId: newSlot.staffId,
      resourceId: newSlot.resourceId,
      start: newSlot.start,
      end: newSlot.end,
    );

    final oldIds = oldLocks.map((r) => r.id).toSet();

    await _firestore.runTransaction((tx) async {
      for (final lockRef in newLocks) {
        if (oldIds.contains(lockRef.id)) continue;
        final snap = await tx.get(lockRef);
        if (snap.exists && snap.data()?['status'] == 'booked') {
          throw const BookingConflictException(
            'That time slot was just booked. Please pick another time.',
          );
        }
      }
      final slotSnap = await tx.get(bookedSlotRef);

      for (final oldRef in oldLocks) {
        tx.delete(oldRef);
      }

      for (final newRef in newLocks) {
        tx.set(newRef, {
          'appointmentId': existing.id,
          'bizId': existing.bizId,
          'customerId': existing.customerId,
          'status': 'booked',
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      tx.update(aptRef, {
        'staffId': newSlot.staffId,
        'staffName': newSlot.staffName,
        'resourceId': newSlot.resourceId,
        'start': Timestamp.fromDate(newSlot.start),
        'end': Timestamp.fromDate(newSlot.end),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      final bookedSlotPayload = {
        'businessId': existing.bizId,
        'staffId': newSlot.staffId,
        'resourceId': newSlot.resourceId,
        'start': Timestamp.fromDate(newSlot.start),
        'end': Timestamp.fromDate(newSlot.end),
        'appointmentId': existing.id,
        'status': existing.status,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (slotSnap.exists) {
        tx.update(bookedSlotRef, bookedSlotPayload);
      } else {
        tx.set(bookedSlotRef, {
          ...bookedSlotPayload,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
    });
  }

  /// Marks customer as arrived ("checked_in") and atomically updates
  /// `visits/{apt.id}`, `appointments/{apt.id}`, `bookedSlots/{apt.id}`, and `queueEntries/{apt.id}`.
  Future<void> checkInAppointment(AppointmentModel apt) async {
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

    try {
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
    } on FirebaseException catch (e) {
      debugPrint(
        'checkInAppointment failed [${e.code}]: ${e.message} '
        '(visit=visits/${apt.id}, queue=businesses/${apt.bizId}/queueEntries/${apt.id}, '
        'slot=businesses/${apt.bizId}/bookedSlots/${apt.id}, apt=appointments/${apt.id})',
      );
      rethrow;
    }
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

  /// Computes real queue position and estimated wait time from privacy-safe `queueEntries`.
  static QueuePosition computeQueuePosition({
    required String myVisitId,
    required List<QueueEntryModel> queueEntries,
  }) {
    final ordered = List<QueueEntryModel>.from(queueEntries)
      ..sort((a, b) {
        final ca = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final cb = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return ca.compareTo(cb);
      });

    var aheadCount = 0;
    var waitMin = 0;

    for (final q in ordered) {
      if (q.visitId == myVisitId) {
        break;
      }
      aheadCount++;
      waitMin += q.expectedDurationMin;
    }

    return QueuePosition(
      position: aheadCount + 1,
      visitsAhead: aheadCount,
      estimatedWaitMin: waitMin,
    );
  }
}
