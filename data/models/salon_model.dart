import 'package:geolocator/geolocator.dart';
import 'business_model.dart';

/// Approved salon discovery model backed by `businesses/{bizId}`.
class SalonModel {
  const SalonModel({
    required this.id,
    required this.name,
    required this.category,
    required this.subtype,
    required this.area,
    required this.address,
    required this.phone,
    required this.hours,
    required this.ratingAvg,
    required this.ratingCount,
    this.lat,
    this.lng,
    this.coverUrl,
    this.gallery = const [],
    this.policies = '',
  });

  final String id;
  final String name;
  final BusinessCategory category;
  final String subtype;
  final String area;
  final String address;
  final String phone;
  final Map<String, String> hours;
  final double ratingAvg;
  final int ratingCount;
  final double? lat;
  final double? lng;
  final String? coverUrl;
  final List<String> gallery;
  final String policies;

  factory SalonModel.fromMap(String id, Map<String, dynamic> map) {
    final geo = map['geo'];
    double? lat;
    double? lng;
    if (geo is Map) {
      lat = (geo['lat'] as num?)?.toDouble();
      lng = (geo['lng'] as num?)?.toDouble();
    }

    final rawHours = map['hours'];
    final hours = <String, String>{};
    if (rawHours is Map) {
      for (final entry in rawHours.entries) {
        hours[entry.key.toString()] = entry.value.toString();
      }
    }

    final rawGallery = map['gallery'];
    final gallery = rawGallery is List
        ? rawGallery.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
        : const <String>[];

    final address = (map['address'] as String?) ?? '';
    final explicitArea = (map['area'] as String?) ?? '';
    final derivedArea = explicitArea.isNotEmpty
        ? explicitArea
        : _deriveAreaFromAddress(address);

    return SalonModel(
      id: id,
      name: (map['name'] as String?) ?? '',
      category: BusinessCategory.fromKey(map['category'] as String?),
      subtype: (map['subtype'] as String?) ?? '',
      area: derivedArea,
      address: address,
      phone: (map['phone'] as String?) ?? '',
      hours: hours,
      ratingAvg: (map['ratingAvg'] as num?)?.toDouble() ?? 0.0,
      ratingCount: (map['ratingCount'] as num?)?.toInt() ?? 0,
      lat: lat,
      lng: lng,
      coverUrl: map['coverUrl'] as String?,
      gallery: gallery,
      policies: (map['policies'] as String?) ?? '',
    );
  }

  /// Computes real distance in km using Geolocator, or null if coordinates are missing.
  double? distanceKmFrom(double? userLat, double? userLng) {
    if (userLat == null || userLng == null || lat == null || lng == null) {
      return null;
    }
    final meters = Geolocator.distanceBetween(userLat, userLng, lat!, lng!);
    return meters / 1000.0;
  }

  /// Computes open/closed status from `hours` map, or null if hours are unavailable/unparseable.
  bool? isOpenAt(DateTime time) {
    final isWeekend =
        time.weekday == DateTime.saturday || time.weekday == DateTime.sunday;
    final rangeStr = isWeekend
        ? (hours['satSun'] ?? hours['monFri'])
        : (hours['monFri'] ?? hours['satSun']);
    if (rangeStr == null || rangeStr.trim().isEmpty) return null;

    final parts = rangeStr.split(RegExp(r'\s*[–-]\s*'));
    if (parts.length != 2) return null;

    final openMinutes = _parseTimeMinutes(parts[0]);
    final closeMinutes = _parseTimeMinutes(parts[1]);
    if (openMinutes == null || closeMinutes == null) return null;

    final nowMinutes = time.hour * 60 + time.minute;
    if (closeMinutes >= openMinutes) {
      return nowMinutes >= openMinutes && nowMinutes <= closeMinutes;
    }
    return nowMinutes >= openMinutes || nowMinutes <= closeMinutes;
  }

  static int? _parseTimeMinutes(String raw) {
    final match = RegExp(
      r'^(\d{1,2}):(\d{2})\s*(AM|PM)$',
      caseSensitive: false,
    ).firstMatch(raw.trim());
    if (match == null) return null;
    var hour = int.tryParse(match.group(1)!);
    final minute = int.tryParse(match.group(2)!);
    final period = match.group(3)!.toUpperCase();
    if (hour == null || minute == null) return null;
    if (period == 'PM' && hour != 12) hour += 12;
    if (period == 'AM' && hour == 12) hour = 0;
    return hour * 60 + minute;
  }

  static String _deriveAreaFromAddress(String address) {
    final parts = address
        .split(',')
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.length >= 2) {
      return parts[parts.length - 2];
    }
    return address;
  }
}
