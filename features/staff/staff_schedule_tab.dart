import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/app_state.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/async_states.dart';
import '../../core/widgets/status_chip.dart';

class StaffScheduleTab extends ConsumerWidget {
  const StaffScheduleTab({super.key});

  static const _weekdays = [
    ('mon', 'Monday'),
    ('tue', 'Tuesday'),
    ('wed', 'Wednesday'),
    ('thu', 'Thursday'),
    ('fri', 'Friday'),
    ('sat', 'Saturday'),
    ('sun', 'Sunday'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final staffMember = ref.watch(currentStaffMemberProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('My Schedule')),
      body: staffMember == null || staffMember.shifts.isEmpty
          ? const EmptyStateView(
              icon: Icons.calendar_month_outlined,
              title: 'No shifts configured',
              message: 'Your salon owner has not published your weekly shifts yet.',
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _weekdays.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, i) {
                final (key, label) = _weekdays[i];
                final isWeekend = key == 'sat' || key == 'sun';
                final shift =
                    staffMember.shifts[key] ??
                    (isWeekend
                        ? (staffMember.shifts['satSun'] ??
                              staffMember.shifts['monFri'])
                        : (staffMember.shifts['monFri'] ??
                              staffMember.shifts['satSun'])) ??
                    'Off';
                final isOff = shift.trim().toLowerCase() == 'off';
                return AppCard(
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(label),
                    subtitle: Text('Shift: $shift'),
                    trailing: StatusChip(
                      label: isOff ? 'Day Off' : 'Scheduled',
                      tone: isOff ? StatusTone.neutral : StatusTone.success,
                    ),
                  ),
                );
              },
            ),
    );
  }
}
