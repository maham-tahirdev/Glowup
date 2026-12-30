import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/app_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/accent_tile.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/async_states.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/status_chip.dart';
import '../../data/models/visit_model.dart';
import '../../data/repositories/visit_repository.dart';

class StaffHomeTab extends ConsumerWidget {
  const StaffHomeTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentUserProfileProvider).valueOrNull;
    final businessAsync = ref.watch(staffBusinessProvider);
    final staffMember = ref.watch(currentStaffMemberProvider);

    final firstName =
        (profile?.name.isNotEmpty == true ? profile!.name : 'Stylist')
            .split(' ')
            .first;

    final bizId = profile?.bizId;
    final visits = (bizId != null && bizId.isNotEmpty)
        ? (ref.watch(businessVisitsProvider(bizId)).valueOrNull ??
              const <VisitModel>[])
        : const <VisitModel>[];

    final now = DateTime.now();
    final myToday = visits.where((v) {
      final matchesStaff =
          v.staffId == profile?.uid ||
          (staffMember != null && v.staffId == staffMember.id);
      return matchesStaff && v.isSameDay(now);
    }).toList();

    final completedToday = myToday.where((v) => v.stage == 'completed').length;
    final remainingToday = myToday
        .where((v) => v.stage != 'completed')
        .toList();
    final nextVisit = remainingToday.isNotEmpty ? remainingToday.first : null;

    final bizName = businessAsync.valueOrNull?.name ?? 'Your Salon';
    const weekdayKeys = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];
    final todayKey = weekdayKeys[(now.weekday - 1).clamp(0, 6)];
    final shiftText = staffMember?.shifts[todayKey] ??
        staffMember?.shifts['monFri'] ??
        'Shift not set';

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Hello, $firstName',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text(
              '$bizName · $shiftText',
              style: Theme.of(context).textTheme.bodySmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: StatusChip(
              label: staffMember?.isActive == false ? 'Inactive' : 'On Duty',
              tone: staffMember?.isActive == false
                  ? StatusTone.neutral
                  : StatusTone.success,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (nextVisit == null)
            const AppCard(
              child: EmptyStateView(
                icon: Icons.event_available_outlined,
                title: 'No upcoming guest right now',
                message: 'Assigned visits for today will appear here.',
              ),
            )
          else
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Next Customer',
                        style: Theme.of(
                          context,
                        ).textTheme.titleSmall?.copyWith(color: AppColors.pink),
                      ),
                      StatusChip(
                        label: nextVisit.stage,
                        tone: StatusTone.brand,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    nextVisit.customerName.isNotEmpty
                        ? nextVisit.customerName
                        : 'Salon Guest',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${nextVisit.servicesSummary}'
                    '${nextVisit.resourceName.isNotEmpty ? ' · ${nextVisit.resourceName}' : ''}'
                    ' · ${AppFormatters.duration(nextVisit.durationMin)}',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 16),
                  PrimaryButton(
                    label: 'Open My Visits',
                    onPressed: () => context.go('/staff/visits'),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: StatCard(
                  label: 'Completed Today',
                  value: '$completedToday visits',
                  icon: Icons.check_circle_outline_rounded,
                  accentColor: AppColors.green,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: StatCard(
                  label: 'Remaining',
                  value: '${remainingToday.length} visits',
                  icon: Icons.hourglass_bottom_rounded,
                  accentColor: AppColors.blue,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
