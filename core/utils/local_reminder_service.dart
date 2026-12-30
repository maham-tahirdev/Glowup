import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

final localReminderServiceProvider = Provider<LocalReminderService>((ref) {
  return LocalReminderService.instance;
});

/// Schedules 1-hour-before local booking reminders using `Asia/Karachi` timezone.
class LocalReminderService {
  LocalReminderService._();
  static final LocalReminderService instance = LocalReminderService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  static const String _channelId = 'glowup_booking_reminders';
  static const String _channelName = 'Booking Reminders';
  static const String _channelDesc =
      'Reminders 1 hour before your GlowUp salon appointments';

  Future<void> init() async {
    if (_initialized) return;
    try {
      tz_data.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation('Asia/Karachi'));

      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const initSettings = InitializationSettings(android: androidInit);
      await _plugin.initialize(settings: initSettings);
      _initialized = true;
    } catch (e) {
      debugPrint('LocalReminderService init skipped: $e');
    }
  }

  /// Requests Android 13+ notification permission gracefully.
  Future<bool> requestPermissionIfNeeded() async {
    if (!_initialized) await init();
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android == null) return true;
      final granted = await android.requestNotificationsPermission();
      return granted ?? true;
    } catch (e) {
      debugPrint('Notification permission request failed: $e');
      return false;
    }
  }

  /// Pure helper returning the reminder time (`start - 1h`) or null if < 1 hour away.
  static DateTime? computeReminderTime({
    required DateTime appointmentStart,
    required DateTime now,
  }) {
    final reminderTime = appointmentStart.subtract(const Duration(hours: 1));
    if (!reminderTime.isAfter(now)) return null;
    return reminderTime;
  }

  static int notificationIdFor(String appointmentId) =>
      appointmentId.hashCode & 0x7fffffff;

  Future<void> scheduleBookingReminder({
    required String appointmentId,
    required String salonName,
    required String servicesSummary,
    required DateTime appointmentStart,
  }) async {
    if (!_initialized) await init();
    final reminderLocal = computeReminderTime(
      appointmentStart: appointmentStart,
      now: DateTime.now(),
    );
    if (reminderLocal == null) return;

    await requestPermissionIfNeeded();

    try {
      final karachi = tz.getLocation('Asia/Karachi');
      final scheduledDate = tz.TZDateTime(
        karachi,
        reminderLocal.year,
        reminderLocal.month,
        reminderLocal.day,
        reminderLocal.hour,
        reminderLocal.minute,
      );

      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final canExact = await android?.canScheduleExactNotifications() ?? false;
      final scheduleMode = canExact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle;

      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: _channelDesc,
          importance: Importance.high,
          priority: Priority.high,
        ),
      );

      await _plugin.zonedSchedule(
        id: notificationIdFor(appointmentId),
        title: 'Upcoming appointment at $salonName',
        body: '$servicesSummary starts in 1 hour.',
        scheduledDate: scheduledDate,
        notificationDetails: details,
        androidScheduleMode: scheduleMode,
      );
    } catch (e) {
      debugPrint('Could not schedule local reminder: $e');
    }
  }

  Future<void> cancelBookingReminder(String appointmentId) async {
    if (!_initialized) await init();
    try {
      await _plugin.cancel(id: notificationIdFor(appointmentId));
    } catch (e) {
      debugPrint('Could not cancel local reminder: $e');
    }
  }
}
