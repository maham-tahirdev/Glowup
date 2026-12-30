import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'seed_data.dart';

final seedServiceProvider = Provider<SeedService>((ref) {
  return SeedService(FirebaseFirestore.instance);
});

class SeedResult {
  const SeedResult({
    required this.businesses,
    required this.customers,
    required this.appointments,
    required this.reviews,
    required this.visits,
  });

  final int businesses;
  final int customers;
  final int appointments;
  final int reviews;
  final int visits;
}

/// Debug-only idempotent Firestore seeder and cleanup service.
class SeedService {
  SeedService(this._firestore);

  final FirebaseFirestore _firestore;
  static const int _maxBatchOps = 400;

  Future<SeedResult> seedAll() async {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day, 10, 0);
    final writer = _BatchWriter(_firestore, _maxBatchOps);

    // 1. Seed ~20 customer user docs (Firestore only)
    for (var i = 0; i < SeedData.customers.length; i++) {
      final c = SeedData.customers[i];
      final custId = 'seed_v1_cust_${(i + 1).toString().padLeft(2, '0')}';
      final slug = c.name.toLowerCase().replaceAll(' ', '.');
      writer.set(_firestore.collection('users').doc(custId), {
        'role': 'customer',
        'name': c.name,
        'email': '$slug@lahore.example.pk',
        'phone': c.phone,
        'seedBatch': SeedData.seedBatchId,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }

    // Track reviews per business so ratingAvg & ratingCount are computed from real review docs.
    final reviewsByBiz = <String, List<int>>{};
    var appointmentCount = 0;
    var reviewCount = 0;
    var visitCount = 0;

    // 2. Seed appointments, reviews (completed only), payments, visits, products, expenses
    for (var bIdx = 0; bIdx < SeedData.salons.length; bIdx++) {
      final salon = SeedData.salons[bIdx];
      final svc0 = salon.services[0];
      final svc1 = salon.services[1 % salon.services.length];
      final staff0Id = '${salon.id}_staff_01';
      final staff1Id = '${salon.id}_staff_02';
      final res0Id = '${salon.id}_res_01';
      final res1Id = '${salon.id}_res_02';

      // 3 past completed appointments + 3 reviews + 3 payments per salon
      for (var p = 0; p < 3; p++) {
        appointmentCount++;
        final aptId =
            'seed_v1_apt_${(bIdx + 1).toString().padLeft(2, '0')}_past_${p + 1}';
        final custIdx = (bIdx * 2 + p) % SeedData.customers.length;
        final custId =
            'seed_v1_cust_${(custIdx + 1).toString().padLeft(2, '0')}';
        final svc = p.isEven ? svc0 : svc1;
        final start = todayStart.subtract(Duration(days: p + 1, hours: -p));
        final end = start.add(Duration(minutes: svc.durationMin));

        writer.set(_firestore.collection('appointments').doc(aptId), {
          'bizId': salon.id,
          'customerId': custId,
          'services': [
            {
              'name': svc.name,
              'price': svc.price,
              'durationMin': svc.durationMin,
            },
          ],
          'staffId': p.isEven ? staff0Id : staff1Id,
          'resourceId': p.isEven ? res0Id : res1Id,
          'start': Timestamp.fromDate(start),
          'end': Timestamp.fromDate(end),
          'source': p == 0 ? 'marketplace' : 'direct',
          'status': 'completed',
          'seedBatch': SeedData.seedBatchId,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });

        writer.set(
          _firestore
              .collection('businesses')
              .doc(salon.id)
              .collection('bookedSlots')
              .doc(aptId),
          {
            'businessId': salon.id,
            'staffId': p.isEven ? staff0Id : staff1Id,
            'resourceId': p.isEven ? res0Id : res1Id,
            'start': Timestamp.fromDate(start),
            'end': Timestamp.fromDate(end),
            'appointmentId': aptId,
            'status': 'completed',
            'seedBatch': SeedData.seedBatchId,
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          },
        );

        // Review linked strictly to completed appointment
        reviewCount++;
        final rating = (bIdx + p) % 5 == 0 ? 4 : 5;
        reviewsByBiz.putIfAbsent(salon.id, () => []).add(rating);
        final revId =
            'seed_v1_rev_${(bIdx + 1).toString().padLeft(2, '0')}_${p + 1}';
        writer.set(_firestore.collection('reviews').doc(revId), {
          'bizId': salon.id,
          'customerId': custId,
          'appointmentId': aptId,
          'rating': rating,
          'text':
              SeedData.reviewComments[(bIdx + p) % SeedData.reviewComments.length],
          'ownerReply': p == 0
              ? 'Thank you for visiting ${salon.name}! Looking forward to seeing you again.'
              : null,
          'seedBatch': SeedData.seedBatchId,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });

        // Payment linked to completed appointment
        final payId =
            'seed_v1_pay_${(bIdx + 1).toString().padLeft(2, '0')}_${p + 1}';
        writer.set(_firestore.collection('payments').doc(payId), {
          'bizId': salon.id,
          'appointmentId': aptId,
          'amount': svc.price,
          'discount': 0,
          'method': p == 1 ? 'card' : 'cash',
          'status': 'paid',
          'seedBatch': SeedData.seedBatchId,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      // 1 upcoming appointment per salon
      appointmentCount++;
      final futureAptId =
          'seed_v1_apt_${(bIdx + 1).toString().padLeft(2, '0')}_next';
      final futureCustIdx = (bIdx + 5) % SeedData.customers.length;
      final futureCustId =
          'seed_v1_cust_${(futureCustIdx + 1).toString().padLeft(2, '0')}';
      final futureStart = todayStart.add(const Duration(days: 1, hours: 3));
      final futureEnd = futureStart.add(Duration(minutes: svc0.durationMin));
      writer.set(_firestore.collection('appointments').doc(futureAptId), {
        'bizId': salon.id,
        'customerId': futureCustId,
        'services': [
          {
            'name': svc0.name,
            'price': svc0.price,
            'durationMin': svc0.durationMin,
          },
        ],
        'staffId': staff0Id,
        'resourceId': res0Id,
        'start': Timestamp.fromDate(futureStart),
        'end': Timestamp.fromDate(futureEnd),
        'source': 'marketplace',
        'status': 'confirmed',
        'seedBatch': SeedData.seedBatchId,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      writer.set(
        _firestore
            .collection('businesses')
            .doc(salon.id)
            .collection('bookedSlots')
            .doc(futureAptId),
        {
          'businessId': salon.id,
          'staffId': staff0Id,
          'resourceId': res0Id,
          'start': Timestamp.fromDate(futureStart),
          'end': Timestamp.fromDate(futureEnd),
          'appointmentId': futureAptId,
          'status': 'confirmed',
          'seedBatch': SeedData.seedBatchId,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        },
      );

      // Live queue visits today for Royal Cuts (biz_01) & Velvet & Rose Studio (biz_05)
      if (bIdx == 0 || bIdx == 4) {
        const liveStages = ['in_service', 'checked_in', 'waiting'];
        for (var q = 0; q < liveStages.length; q++) {
          appointmentCount++;
          visitCount++;
          final qAptId =
              'seed_v1_apt_${(bIdx + 1).toString().padLeft(2, '0')}_today_${q + 1}';
          final qVisitId =
              'seed_v1_vis_${(bIdx + 1).toString().padLeft(2, '0')}_${q + 1}';
          final qCustIdx = (bIdx + q + 10) % SeedData.customers.length;
          final qCustId =
              'seed_v1_cust_${(qCustIdx + 1).toString().padLeft(2, '0')}';
          final svc = salon.services[q % salon.services.length];
          final qStart = now.subtract(Duration(minutes: q == 0 ? 10 : 0));
          final qEnd = qStart.add(Duration(minutes: svc.durationMin));

          writer.set(_firestore.collection('appointments').doc(qAptId), {
            'bizId': salon.id,
            'customerId': qCustId,
            'services': [
              {
                'name': svc.name,
                'price': svc.price,
                'durationMin': svc.durationMin,
              },
            ],
            'staffId': staff0Id,
            'resourceId': res0Id,
            'start': Timestamp.fromDate(qStart),
            'end': Timestamp.fromDate(qEnd),
            'source': q == 2 ? 'walkin' : 'marketplace',
            'status': liveStages[q],
            'seedBatch': SeedData.seedBatchId,
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });
          writer.set(
            _firestore
                .collection('businesses')
                .doc(salon.id)
                .collection('bookedSlots')
                .doc(qAptId),
            {
              'businessId': salon.id,
              'staffId': staff0Id,
              'resourceId': res0Id,
              'start': Timestamp.fromDate(qStart),
              'end': Timestamp.fromDate(qEnd),
              'appointmentId': qAptId,
              'status': liveStages[q],
              'seedBatch': SeedData.seedBatchId,
              'createdAt': FieldValue.serverTimestamp(),
              'updatedAt': FieldValue.serverTimestamp(),
            },
          );

          writer.set(_firestore.collection('visits').doc(qVisitId), {
            'appointmentId': qAptId,
            'bizId': salon.id,
            'customerId': qCustId,
            'stage': liveStages[q],
            'durationMin': svc.durationMin,
            'startedAt': q == 0 ? Timestamp.fromDate(qStart) : null,
            'expectedEnd': Timestamp.fromDate(qEnd),
            'seedBatch': SeedData.seedBatchId,
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });
          writer.set(
            _firestore
                .collection('businesses')
                .doc(salon.id)
                .collection('queueEntries')
                .doc(qVisitId),
            {
              'businessId': salon.id,
              'visitId': qVisitId,
              'stage': liveStages[q],
              'expectedDurationMin': svc.durationMin,
              'seedBatch': SeedData.seedBatchId,
              'createdAt': FieldValue.serverTimestamp(),
              'updatedAt': FieldValue.serverTimestamp(),
            },
          );
        }
      }

      // 2 products + 1 stockMovement + 1 expense per salon for owner dashboard/reports
      final prodId = 'seed_v1_prod_${(bIdx + 1).toString().padLeft(2, '0')}';
      writer.set(_firestore.collection('products').doc(prodId), {
        'bizId': salon.id,
        'name': 'Moroccan Argan Serum 100ml',
        'stock': bIdx == 0 ? 2 : 12,
        'unit': 'bottle',
        'cost': 1400,
        'seedBatch': SeedData.seedBatchId,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      final moveId = 'seed_v1_mov_${(bIdx + 1).toString().padLeft(2, '0')}';
      writer.set(_firestore.collection('stockMovements').doc(moveId), {
        'bizId': salon.id,
        'productId': prodId,
        'qty': -1,
        'reason': 'service_usage',
        'seedBatch': SeedData.seedBatchId,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      final expId = 'seed_v1_exp_${(bIdx + 1).toString().padLeft(2, '0')}';
      writer.set(_firestore.collection('expenses').doc(expId), {
        'bizId': salon.id,
        'category': 'Supplies & Utilities',
        'amount': 8500 + (bIdx * 500),
        'date': Timestamp.fromDate(todayStart.subtract(const Duration(days: 2))),
        'seedBatch': SeedData.seedBatchId,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }

    // 3. Seed 10 businesses with computed ratingAvg & ratingCount + services, staff, resources
    for (final salon in SeedData.salons) {
      final ratings = reviewsByBiz[salon.id] ?? const <int>[];
      final ratingCount = ratings.length;
      final ratingAvg = ratingCount == 0
          ? 0.0
          : double.parse(
              (ratings.reduce((a, b) => a + b) / ratingCount).toStringAsFixed(1),
            );

      final bizRef = _firestore.collection('businesses').doc(salon.id);
      writer.set(
        bizRef,
        {
          'ownerId': salon.ownerId,
          'name': salon.name,
          'category': salon.category,
          'subtype': salon.subtype,
          'area': salon.area,
          'address': salon.address,
          'geo': {'lat': salon.lat, 'lng': salon.lng},
          'hours': salon.hours,
          'phone': salon.phone,
          'status': 'approved',
          'ratingAvg': ratingAvg,
          'ratingCount': ratingCount,
          'coverUrl': salon.coverUrl,
          'gallery': salon.gallery,
          'policies': salon.policies,
          'seedBatch': SeedData.seedBatchId,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        },
        merge: true,
      );

      for (var s = 0; s < salon.services.length; s++) {
        final svc = salon.services[s];
        final svcId = '${salon.id}_srv_${(s + 1).toString().padLeft(2, '0')}';
        writer.set(bizRef.collection('services').doc(svcId), {
          'name': svc.name,
          'category': svc.category,
          'price': svc.price,
          'durationMin': svc.durationMin,
          'materialCost': svc.materialCost,
          'commissionRule': {'type': 'percent', 'value': 30},
          'seedBatch': SeedData.seedBatchId,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      for (var st = 0; st < salon.staffNames.length; st++) {
        final staffId =
            '${salon.id}_staff_${(st + 1).toString().padLeft(2, '0')}';
        writer.set(bizRef.collection('staff').doc(staffId), {
          'name': salon.staffNames[st],
          'skills': ['Hair', 'Styling', 'Consultation'],
          'shifts': {'monFri': '10:00-19:00', 'satSun': '11:00-20:00'},
          'role': st == 0 ? 'Senior Stylist' : 'Stylist',
          'status': 'active',
          'permissions': {'viewCommission': true},
          'seedBatch': SeedData.seedBatchId,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      for (var r = 0; r < salon.resourceCount; r++) {
        final resId = '${salon.id}_res_${(r + 1).toString().padLeft(2, '0')}';
        final labelPrefix = salon.resourceType == 'room' ? 'Room' : 'Chair';
        writer.set(bizRef.collection('resources').doc(resId), {
          'name': '$labelPrefix ${r + 1}',
          'type': salon.resourceType,
          'seedBatch': SeedData.seedBatchId,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    }

    await writer.flush();

    if (kDebugMode) {
      for (final salon in SeedData.salons) {
        final snap = await _firestore
            .collection('businesses')
            .doc(salon.id)
            .get();
        debugPrint(
          'Seeded business ${salon.id} (${salon.name}): '
          'coverUrl=${snap.data()?['coverUrl']}',
        );
      }
    }

    return SeedResult(
      businesses: SeedData.salons.length,
      customers: SeedData.customers.length,
      appointments: appointmentCount,
      reviews: reviewCount,
      visits: visitCount,
    );
  }

  /// Removes only documents carrying `seedBatch == SeedData.seedBatchId`.
  Future<int> removeSeedData() async {
    var deletedCount = 0;
    final writer = _BatchWriter(_firestore, _maxBatchOps);

    // Delete business subcollections first
    final bizSnap = await _firestore
        .collection('businesses')
        .where('seedBatch', isEqualTo: SeedData.seedBatchId)
        .get();

    for (final bizDoc in bizSnap.docs) {
      for (final sub in const [
        'services',
        'staff',
        'resources',
        'bookedSlots',
        'queueEntries',
      ]) {
        final subSnap = await bizDoc.reference
            .collection(sub)
            .where('seedBatch', isEqualTo: SeedData.seedBatchId)
            .get();
        for (final doc in subSnap.docs) {
          writer.delete(doc.reference);
          deletedCount++;
        }
      }
      writer.delete(bizDoc.reference);
      deletedCount++;
    }

    const topCollections = [
      'appointments',
      'visits',
      'payments',
      'reviews',
      'products',
      'stockMovements',
      'expenses',
      'users',
    ];

    for (final col in topCollections) {
      final snap = await _firestore
          .collection(col)
          .where('seedBatch', isEqualTo: SeedData.seedBatchId)
          .get();
      for (final doc in snap.docs) {
        writer.delete(doc.reference);
        deletedCount++;
      }
    }

    await writer.flush();
    return deletedCount;
  }

  /// One-time idempotent backfill creating `businesses/{bizId}/bookedSlots/{aptId}`
  /// for all existing appointments and `businesses/{bizId}/queueEntries/{visitId}`
  /// for all existing visits.
  Future<({int bookedSlots, int queueEntries})> backfillSlotsAndQueue() async {
    final aptSnap = await _firestore.collection('appointments').get();
    final visitSnap = await _firestore.collection('visits').get();
    final writer = _BatchWriter(_firestore, _maxBatchOps);
    var slotCount = 0;
    var queueCount = 0;

    for (final doc in aptSnap.docs) {
      final data = doc.data();
      final bizId = data['bizId'] as String?;
      if (bizId == null || bizId.isEmpty) continue;

      writer.set(
        _firestore
            .collection('businesses')
            .doc(bizId)
            .collection('bookedSlots')
            .doc(doc.id),
        {
          'businessId': bizId,
          'staffId': (data['staffId'] as String?) ?? '',
          'resourceId': (data['resourceId'] as String?) ?? '',
          'start': data['start'],
          'end': data['end'],
          'appointmentId': doc.id,
          'status': (data['status'] as String?) ?? 'confirmed',
          if (data['seedBatch'] != null) 'seedBatch': data['seedBatch'],
          'createdAt': data['createdAt'] ?? FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        },
      );
      slotCount++;
    }

    for (final doc in visitSnap.docs) {
      final data = doc.data();
      final bizId = data['bizId'] as String?;
      if (bizId == null || bizId.isEmpty) continue;

      writer.set(
        _firestore
            .collection('businesses')
            .doc(bizId)
            .collection('queueEntries')
            .doc(doc.id),
        {
          'businessId': bizId,
          'visitId': doc.id,
          'stage': (data['stage'] as String?) ?? 'waiting',
          'expectedDurationMin':
              (data['durationMin'] as num?)?.toInt() ?? 30,
          if (data['seedBatch'] != null) 'seedBatch': data['seedBatch'],
          'createdAt': data['createdAt'] ?? FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        },
      );
      queueCount++;
    }

    await writer.flush();
    return (bookedSlots: slotCount, queueEntries: queueCount);
  }
}

class _BatchWriter {
  _BatchWriter(this._firestore, this._maxOps)
    : _batch = _firestore.batch();

  final FirebaseFirestore _firestore;
  final int _maxOps;
  WriteBatch _batch;
  int _ops = 0;

  void set(
    DocumentReference<Map<String, dynamic>> ref,
    Map<String, dynamic> data, {
    bool merge = false,
  }) {
    _batch.set(ref, data, merge ? SetOptions(merge: true) : null);
    _ops++;
    if (_ops >= _maxOps) {
      _pendingFlushes.add(_batch.commit());
      _batch = _firestore.batch();
      _ops = 0;
    }
  }

  void delete(DocumentReference<Map<String, dynamic>> ref) {
    _batch.delete(ref);
    _ops++;
    if (_ops >= _maxOps) {
      _pendingFlushes.add(_batch.commit());
      _batch = _firestore.batch();
      _ops = 0;
    }
  }

  final List<Future<void>> _pendingFlushes = [];

  Future<void> flush() async {
    if (_ops > 0) {
      _pendingFlushes.add(_batch.commit());
      _batch = _firestore.batch();
      _ops = 0;
    }
    await Future.wait(_pendingFlushes);
    _pendingFlushes.clear();
  }
}
