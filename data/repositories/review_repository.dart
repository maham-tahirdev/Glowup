import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/appointment_model.dart';
import '../models/review_model.dart';

class ReviewException implements Exception {
  const ReviewException(this.message, {this.isOffline = false});
  final String message;
  final bool isOffline;
  @override
  String toString() => message;
}

final reviewRepositoryProvider = Provider<ReviewRepository>((ref) {
  return ReviewRepository(FirebaseFirestore.instance);
});

final salonReviewsProvider = StreamProvider.family<List<ReviewModel>, String>(
  (ref, bizId) => ref.watch(reviewRepositoryProvider).watchSalonReviews(bizId),
);

final appointmentReviewProvider =
    StreamProvider.family<ReviewModel?, String>(
      (ref, appointmentId) => ref
          .watch(reviewRepositoryProvider)
          .watchReviewByAppointment(appointmentId),
    );

/// Repository for verified booking reviews.
class ReviewRepository {
  ReviewRepository(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _reviews =>
      _firestore.collection('reviews');

  Stream<List<ReviewModel>> watchSalonReviews(String bizId) {
    return _reviews
        .where('bizId', isEqualTo: bizId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => ReviewModel.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  Stream<ReviewModel?> watchReviewByAppointment(String appointmentId) {
    return _reviews.doc(appointmentId).snapshots().map((snap) {
      final data = snap.data();
      if (!snap.exists || data == null) return null;
      return ReviewModel.fromMap(snap.id, data);
    });
  }

  /// Submits a verified review (`reviews/{appointment.id}`) and updates
  /// `businesses/{bizId}.ratingAvg` & `ratingCount` inside one transaction.
  Future<void> submitReview({
    required AppointmentModel appointment,
    required String currentUid,
    required int rating,
    required String comment,
    String customerName = '',
  }) async {
    if (appointment.customerId != currentUid) {
      throw const ReviewException('You can only review your own bookings.');
    }
    if (appointment.status != 'completed') {
      throw const ReviewException(
        'Only completed appointments can be reviewed.',
      );
    }
    if (rating < 1 || rating > 5) {
      throw const ReviewException('Rating must be between 1 and 5 stars.');
    }

    final reviewRef = _reviews.doc(appointment.id);
    final bizRef = _firestore.collection('businesses').doc(appointment.bizId);

    try {
      await _firestore.runTransaction((tx) async {
        final existingReview = await tx.get(reviewRef);
        if (existingReview.exists) {
          throw const ReviewException(
            'You have already reviewed this booking.',
          );
        }

        final bizSnap = await tx.get(bizRef);
        final bizData = bizSnap.data() ?? const <String, dynamic>{};
        final oldAvg = (bizData['ratingAvg'] as num?)?.toDouble() ?? 0.0;
        final oldCount = (bizData['ratingCount'] as num?)?.toInt() ?? 0;

        final updated = computeUpdatedRating(
          currentAvg: oldAvg,
          currentCount: oldCount,
          newRating: rating,
        );

        tx.set(reviewRef, {
          'bizId': appointment.bizId,
          'customerId': currentUid,
          'customerName': customerName.trim(),
          'appointmentId': appointment.id,
          'rating': rating,
          'text': comment.trim(),
          'ownerReply': null,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });

        tx.update(bizRef, {
          'ratingAvg': updated.ratingAvg,
          'ratingCount': updated.ratingCount,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });
    } on ReviewException {
      rethrow;
    } on FirebaseException catch (e) {
      if (e.code == 'unavailable') {
        throw const ReviewException(
          'You are offline. Check your connection and try again.',
          isOffline: true,
        );
      }
      if (e.code == 'permission-denied') {
        throw const ReviewException(
          'Only the customer of a completed booking can submit one review.',
        );
      }
      throw ReviewException(e.message ?? 'Could not submit review.');
    }
  }

  /// Pure helper for computing updated business rating average and count.
  static ({double ratingAvg, int ratingCount}) computeUpdatedRating({
    required double currentAvg,
    required int currentCount,
    required int newRating,
  }) {
    final nextCount = currentCount + 1;
    final nextAvg = double.parse(
      (((currentAvg * currentCount) + newRating) / nextCount).toStringAsFixed(
        1,
      ),
    );
    return (ratingAvg: nextAvg, ratingCount: nextCount);
  }
}
