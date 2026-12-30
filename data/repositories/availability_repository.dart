import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/booked_slot_model.dart';
import '../models/resource_model.dart';
import '../models/salon_model.dart';
import '../models/staff_model.dart';

class AvailabilitySlot {
  const AvailabilitySlot({
    required this.start,
    required this.end,
    required this.staffId,
    required this.staffName,
    required this.resourceId,
  });

  final DateTime start;
  final DateTime end;
  final String staffId;
  final String staffName;
  final String resourceId;
}

final availabilityRepositoryProvider = Provider<AvailabilityRepository>((ref) {
  return AvailabilityRepository(FirebaseFirestore.instance);
});

/// Computes real available booking slots from salon hours, staff shifts,
/// chairs/rooms, and privacy-safe `businesses/{bizId}/bookedSlots` (never `appointments`).
class AvailabilityRepository {
  AvailabilityRepository(this._firestore);

  final FirebaseFirestore _firestore;

  Future<List<AvailabilitySlot>> getAvailableSlots({
    required SalonModel salon,
    required DateTime date,
    required int totalDurationMin,
    String? preferredStaffId,
    String? excludeAppointmentId,
  }) async {
    final bizRef = _firestore.collection('businesses').doc(salon.id);
    final dayStart = DateTime(date.year, date.month, date.day);
    final dayEnd = dayStart.add(const Duration(days: 1));

    final results = await Future.wait([
      bizRef.collection('staff').get(),
      bizRef.collection('resources').get(),
      bizRef
          .collection('bookedSlots')
          .where('start', isGreaterThanOrEqualTo: Timestamp.fromDate(dayStart))
          .where('start', isLessThan: Timestamp.fromDate(dayEnd))
          .get(),
    ]);

    final staffSnap = results[0];
    final resSnap = results[1];
    final slotsSnap = results[2];

    final staff = staffSnap.docs
        .map((d) => StaffModel.fromMap(d.id, d.data()))
        .where((s) => s.isActive && !s.isOnLeaveOn(date))
        .toList();
    final resources = resSnap.docs
        .map((d) => ResourceModel.fromMap(d.id, d.data()))
        .where((r) => r.isActive)
        .toList();
    final bookedSlots = slotsSnap.docs
        .map((d) => BookedSlotModel.fromMap(d.id, d.data()))
        .where(
          (b) => b.status != 'cancelled' && b.appointmentId != excludeAppointmentId,
        )
        .toList();

    return computeSlots(
      salonHours: salon.hours,
      date: date,
      now: DateTime.now(),
      totalDurationMin: totalDurationMin,
      staff: staff,
      resources: resources,
      bookedSlots: bookedSlots,
      preferredStaffId: preferredStaffId,
    );
  }

  /// Pure slot computation for testability and reuse.
  static List<AvailabilitySlot> computeSlots({
    required Map<String, String> salonHours,
    required DateTime date,
    required DateTime now,
    required int totalDurationMin,
    required List<StaffModel> staff,
    required List<ResourceModel> resources,
    required List<BookedSlotModel> bookedSlots,
    String? preferredStaffId,
  }) {
    if (totalDurationMin <= 0 || staff.isEmpty || resources.isEmpty) {
      return const [];
    }

    final isWeekend =
        date.weekday == DateTime.saturday || date.weekday == DateTime.sunday;
    final hoursStr = isWeekend
        ? (salonHours['satSun'] ?? salonHours['monFri'])
        : (salonHours['monFri'] ?? salonHours['satSun']);
    final openRange = _parseRangeMinutes(hoursStr);
    if (openRange == null) return const [];

    final candidateStaff = preferredStaffId != null
        ? staff.where((s) => s.id == preferredStaffId).toList()
        : staff;
    if (candidateStaff.isEmpty) return const [];

    final dayStart = DateTime(date.year, date.month, date.day);
    final slots = <AvailabilitySlot>[];

    for (
      var startMin = openRange.$1;
      startMin + totalDurationMin <= openRange.$2;
      startMin += 15
    ) {
      final slotStart = dayStart.add(Duration(minutes: startMin));
      final slotEnd = slotStart.add(Duration(minutes: totalDurationMin));

      // No past slots today
      if (!slotStart.isAfter(now)) continue;

      for (final member in candidateStaff) {
        if (!member.isActive || member.isOnLeaveOn(date)) continue;
        if (!_isWithinStaffShift(
          member,
          weekday: date.weekday,
          startMin: startMin,
          endMin: startMin + totalDurationMin,
        )) {
          continue;
        }

        final staffBusy = bookedSlots.any(
          (b) =>
              b.staffId == member.id &&
              b.start.isBefore(slotEnd) &&
              b.end.isAfter(slotStart),
        );
        if (staffBusy) continue;

        ResourceModel? freeResource;
        for (final res in resources) {
          final resBusy = bookedSlots.any(
            (b) =>
                b.resourceId == res.id &&
                b.start.isBefore(slotEnd) &&
                b.end.isAfter(slotStart),
          );
          if (!resBusy) {
            freeResource = res;
            break;
          }
        }
        if (freeResource == null) continue;

        slots.add(
          AvailabilitySlot(
            start: slotStart,
            end: slotEnd,
            staffId: member.id,
            staffName: member.name,
            resourceId: freeResource.id,
          ),
        );
        break;
      }
    }

    return slots;
  }

  static bool _isWithinStaffShift(
    StaffModel staff, {
    required int weekday,
    required int startMin,
    required int endMin,
  }) {
    if (staff.shifts.isEmpty) return true;
    const weekdayKeys = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];
    final dayKey = weekdayKeys[(weekday - 1).clamp(0, 6)];
    final isWeekend =
        weekday == DateTime.saturday || weekday == DateTime.sunday;
    final shiftStr =
        staff.shifts[dayKey] ??
        (isWeekend
            ? (staff.shifts['satSun'] ?? staff.shifts['monFri'])
            : (staff.shifts['monFri'] ?? staff.shifts['satSun']));
    if (shiftStr == null || shiftStr.trim().isEmpty) return true;
    if (shiftStr.trim().toLowerCase() == 'off') return false;
    final range = _parseRangeMinutes(shiftStr);
    if (range == null) return true;
    return startMin >= range.$1 && endMin <= range.$2;
  }

  static (int, int)? _parseRangeMinutes(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final parts = raw.split(RegExp(r'\s*[–-]\s*'));
    if (parts.length != 2) return null;
    final start = _parseTimeMinutes(parts[0]);
    final end = _parseTimeMinutes(parts[1]);
    if (start == null || end == null || end <= start) return null;
    return (start, end);
  }

  static int? _parseTimeMinutes(String raw) {
    final s = raw.trim();
    final amPm = RegExp(
      r'^(\d{1,2}):(\d{2})\s*(AM|PM)$',
      caseSensitive: false,
    ).firstMatch(s);
    if (amPm != null) {
      var h = int.tryParse(amPm.group(1)!);
      final m = int.tryParse(amPm.group(2)!);
      final period = amPm.group(3)!.toUpperCase();
      if (h == null || m == null) return null;
      if (period == 'PM' && h != 12) h += 12;
      if (period == 'AM' && h == 12) h = 0;
      return h * 60 + m;
    }
    final h24 = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(s);
    if (h24 != null) {
      final h = int.tryParse(h24.group(1)!);
      final m = int.tryParse(h24.group(2)!);
      if (h == null || m == null) return null;
      return h * 60 + m;
    }
    return null;
  }
}
