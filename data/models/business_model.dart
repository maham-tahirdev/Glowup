import 'package:cloud_firestore/cloud_firestore.dart';

enum BusinessCategory {
  men(key: 'men', label: "Men's"),
  women(key: 'women', label: "Women's"),
  unisex(key: 'unisex', label: 'Unisex');

  const BusinessCategory({required this.key, required this.label});
  final String key;
  final String label;

  static BusinessCategory fromKey(String? key) {
    return BusinessCategory.values.firstWhere(
      (c) => c.key == key,
      orElse: () => BusinessCategory.unisex,
    );
  }
}

enum BusinessStatus {
  pending(key: 'pending', label: 'Pending Approval'),
  approved(key: 'approved', label: 'Approved'),
  rejected(key: 'rejected', label: 'Needs Updates'),
  suspended(key: 'suspended', label: 'Suspended');

  const BusinessStatus({required this.key, required this.label});
  final String key;
  final String label;

  static BusinessStatus fromKey(String? key) {
    return BusinessStatus.values.firstWhere(
      (s) => s.key == key,
      orElse: () => BusinessStatus.pending,
    );
  }
}

/// Firestore document model for `businesses/{bizId}`.
class BusinessModel {
  const BusinessModel({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.category,
    required this.subtype,
    required this.address,
    required this.phone,
    required this.hours,
    required this.status,
    this.area = '',
    this.lat,
    this.lng,
    this.coverUrl,
    this.gallery = const [],
    this.ratingAvg = 0.0,
    this.ratingCount = 0,
    this.policies = '',
    this.staffUsesApp = true,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String ownerId;
  final String name;
  final BusinessCategory category;
  final String subtype;
  final String address;
  final String phone;
  final Map<String, String> hours;
  final BusinessStatus status;
  final String area;
  final double? lat;
  final double? lng;
  final String? coverUrl;
  final List<String> gallery;
  final double ratingAvg;
  final int ratingCount;
  final String policies;
  final bool staffUsesApp;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory BusinessModel.fromMap(String id, Map<String, dynamic> map) {
    final rawHours = map['hours'];
    final parsedHours = <String, String>{};
    if (rawHours is Map) {
      for (final entry in rawHours.entries) {
        parsedHours[entry.key.toString()] = entry.value.toString();
      }
    }

    final geo = map['geo'];
    double? lat;
    double? lng;
    if (geo is Map) {
      lat = (geo['lat'] as num?)?.toDouble();
      lng = (geo['lng'] as num?)?.toDouble();
    }

    final rawGallery = map['gallery'];
    final gallery = rawGallery is List
        ? rawGallery.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
        : const <String>[];

    return BusinessModel(
      id: id,
      ownerId: (map['ownerId'] as String?) ?? '',
      name: (map['name'] as String?) ?? '',
      category: BusinessCategory.fromKey(map['category'] as String?),
      subtype: (map['subtype'] as String?) ?? '',
      address: (map['address'] as String?) ?? '',
      phone: (map['phone'] as String?) ?? '',
      hours: parsedHours,
      status: BusinessStatus.fromKey(map['status'] as String?),
      area: (map['area'] as String?) ?? '',
      lat: lat,
      lng: lng,
      coverUrl: map['coverUrl'] as String?,
      gallery: gallery,
      ratingAvg: (map['ratingAvg'] as num?)?.toDouble() ?? 0.0,
      ratingCount: (map['ratingCount'] as num?)?.toInt() ?? 0,
      policies: (map['policies'] as String?) ?? '',
      staffUsesApp: (map['staffUsesApp'] as bool?) ?? true,
      createdAt: _parseTimestamp(map['createdAt']),
      updatedAt: _parseTimestamp(map['updatedAt']),
    );
  }

  Map<String, dynamic> toCreateMap() {
    return {
      'ownerId': ownerId,
      'name': name,
      'category': category.key,
      'subtype': subtype,
      'address': address,
      'area': area,
      'phone': phone,
      'hours': hours,
      'status': BusinessStatus.pending.key,
      if (lat != null && lng != null) 'geo': {'lat': lat, 'lng': lng},
      if (coverUrl != null) 'coverUrl': coverUrl,
      'gallery': gallery,
      'ratingAvg': 0.0,
      'ratingCount': 0,
      'policies': policies,
      'staffUsesApp': staffUsesApp,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  static DateTime? _parseTimestamp(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }
}
