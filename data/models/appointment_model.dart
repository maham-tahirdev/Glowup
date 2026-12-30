import 'package:cloud_firestore/cloud_firestore.dart';

/// Snapshot of a booked service stored on `appointments/{id}`.
class AppointmentServiceItem {
  const AppointmentServiceItem({
    required this.id,
    required this.name,
    required this.price,
    required this.durationMin,
  });

  final String id;
  final String name;
  final int price;
  final int durationMin;

  factory AppointmentServiceItem.fromMap(Map<String, dynamic> map) {
    return AppointmentServiceItem(
      id: (map['id'] as String?) ?? '',
      name: (map['name'] as String?) ?? '',
      price: (map['price'] as num?)?.toInt() ?? 0,
      durationMin: (map['durationMin'] as num?)?.toInt() ?? 30,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'price': price,
    'durationMin': durationMin,
  };
}

/// Firestore document model for `appointments/{id}`.
class AppointmentModel {
  const AppointmentModel({
    required this.id,
    required this.bizId,
    required this.bizName,
    required this.customerId,
    required this.services,
    required this.staffId,
    required this.staffName,
    required this.resourceId,
    required this.start,
    required this.end,
    required this.source,
    required this.status,
    required this.totalPrice,
    required this.totalDurationMin,
    this.customerName = '',
    this.customerPhone = '',
  });

  final String id;
  final String bizId;
  final String bizName;
  final String customerId;
  final List<AppointmentServiceItem> services;
  final String staffId;
  final String staffName;
  final String resourceId;
  final DateTime start;
  final DateTime end;
  final String source;
  final String status;
  final int totalPrice;
  final int totalDurationMin;
  final String customerName;
  final String customerPhone;

  String get servicesSummary =>
      services.map((s) => s.name).where((n) => n.isNotEmpty).join(', ');

  bool get isUpcoming =>
      status == 'confirmed' ||
      status == 'waiting' ||
      status == 'checked_in' ||
      status == 'in_service' ||
      status == 'paused' ||
      status == 'ready_for_checkout';

  bool get isLiveQueue =>
      status == 'waiting' ||
      status == 'checked_in' ||
      status == 'in_service' ||
      status == 'paused' ||
      status == 'ready_for_checkout';

  bool isSameDay(DateTime date) =>
      start.year == date.year &&
      start.month == date.month &&
      start.day == date.day;

  /// Allows cancellation at least 2 hours before start when still confirmed.
  bool canCancelAt(DateTime now) {
    if (status != 'confirmed') return false;
    return start.difference(now) >= const Duration(hours: 2);
  }

  factory AppointmentModel.fromMap(String id, Map<String, dynamic> map) {
    final rawServices = map['services'];
    final services = <AppointmentServiceItem>[];
    if (rawServices is List) {
      for (final item in rawServices) {
        if (item is Map<String, dynamic>) {
          services.add(AppointmentServiceItem.fromMap(item));
        } else if (item is Map) {
          services.add(
            AppointmentServiceItem.fromMap(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    final computedPrice = services.fold<int>(0, (acc, s) => acc + s.price);
    final computedDuration = services.fold<int>(
      0,
      (acc, s) => acc + s.durationMin,
    );

    final startTs = map['start'];
    final endTs = map['end'];
    final start = startTs is Timestamp ? startTs.toDate() : DateTime.now();
    final end = endTs is Timestamp
        ? endTs.toDate()
        : start.add(Duration(minutes: computedDuration));

    return AppointmentModel(
      id: id,
      bizId: (map['bizId'] as String?) ?? '',
      bizName: (map['bizName'] as String?) ?? '',
      customerId: (map['customerId'] as String?) ?? '',
      services: services,
      staffId: (map['staffId'] as String?) ?? '',
      staffName: (map['staffName'] as String?) ?? '',
      resourceId: (map['resourceId'] as String?) ?? '',
      start: start,
      end: end,
      source: (map['source'] as String?) ?? 'marketplace',
      status: (map['status'] as String?) ?? 'confirmed',
      totalPrice: (map['totalPrice'] as num?)?.toInt() ?? computedPrice,
      totalDurationMin:
          (map['totalDurationMin'] as num?)?.toInt() ?? computedDuration,
      customerName: (map['customerName'] as String?) ?? '',
      customerPhone: (map['customerPhone'] as String?) ?? '',
    );
  }
}
