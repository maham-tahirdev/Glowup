import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/app_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/accent_tile.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/async_states.dart';
import '../../core/widgets/notification_bell_button.dart';
import '../../core/widgets/status_chip.dart';
import '../../data/models/appointment_model.dart';
import '../../data/models/business_model.dart';
import '../../data/models/visit_model.dart';
import '../../data/repositories/appointment_repository.dart';
import '../../data/repositories/visit_repository.dart';

class OwnerDashboardTab extends ConsumerWidget {
  const OwnerDashboardTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final businessAsync = ref.watch(ownerBusinessProvider);

    return businessAsync.when(
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('Dashboard')),
        body: const LoadingStateView(itemCount: 3),
      ),
      error: (err, _) {
        final isOffline = err is FirebaseException && err.code == 'unavailable';
        return Scaffold(
          appBar: AppBar(title: const Text('Dashboard')),
          body: isOffline
              ? OfflineStateView(
                  onRetry: () => ref.invalidate(ownerBusinessProvider),
                )
              : ErrorStateView(
                  message: 'Could not load your salon dashboard.',
                  onRetry: () => ref.invalidate(ownerBusinessProvider),
                ),
        );
      },
      data: (business) {
        if (business == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Dashboard')),
            body: const EmptyStateView(
              icon: Icons.storefront_outlined,
              title: 'No salon registered',
              message: 'Complete your salon setup to view your dashboard.',
            ),
          );
        }

        final appointments =
            ref.watch(businessAppointmentsProvider(business.id)).valueOrNull ??
            const <AppointmentModel>[];
        final visits =
            ref.watch(businessVisitsProvider(business.id)).valueOrNull ??
            const <VisitModel>[];

        final now = DateTime.now();
        final todayAppointments = appointments
            .where((a) => a.isSameDay(now) && a.status != 'cancelled')
            .toList();
        final todayVisits = visits.where((v) => v.isSameDay(now)).toList();
        final todayWalkIns = todayAppointments
            .where((a) => a.source == 'walkin')
            .length;
        final inServiceCount = todayVisits
            .where((v) => v.stage == 'in_service')
            .length;
        final completedCount = todayVisits
            .where((v) => v.stage == 'completed')
            .length;
        final upcoming = appointments
            .where((a) => a.isUpcoming && !a.end.isBefore(now))
            .take(5)
            .toList();

        final locationText = business.area.isNotEmpty
            ? business.area
            : business.address;
        final statusTone = switch (business.status) {
          BusinessStatus.approved => StatusTone.success,
          BusinessStatus.pending => StatusTone.warning,
          BusinessStatus.rejected ||
          BusinessStatus.suspended => StatusTone.error,
        };

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  business.name,
                  style: Theme.of(context).textTheme.titleLarge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '$locationText · ${business.category.label}',
                  style: Theme.of(context).textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
            actions: [
              const NotificationBellButton(),
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: StatusChip(
                  label: business.status.label,
                  tone: statusTone,
                ),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  Expanded(
                    child: StatCard(
                      label: "Today's Bookings",
                      value: '${todayAppointments.length}',
                      icon: Icons.event_available_rounded,
                      accentColor: AppColors.pink,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: StatCard(
                      label: 'Walk-ins',
                      value: '$todayWalkIns',
                      icon: Icons.directions_walk_rounded,
                      accentColor: AppColors.teal,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: StatCard(
                      label: 'In Service',
                      value: '$inServiceCount',
                      icon: Icons.content_cut_rounded,
                      accentColor: AppColors.purple,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: StatCard(
                      label: 'Completed Today',
                      value: '$completedCount',
                      icon: Icons.check_circle_outline_rounded,
                      accentColor: AppColors.green,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                'Action Center',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 8),
              AppCard(
                color: AppColors.teal.withValues(alpha: 0.09),
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.teal,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.check_circle_outline_rounded,
                      color: AppColors.white,
                      size: 20,
                    ),
                  ),
                  title: const Text('All caught up'),
                  subtitle: const Text(
                    'Operational alerts will appear here as activity grows.',
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Upcoming Appointments',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 8),
              if (upcoming.isEmpty)
                const AppCard(
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.event_note_outlined,
                      color: AppColors.purple,
                    ),
                    title: Text('No upcoming appointments'),
                    subtitle: Text(
                      'New bookings for your salon will appear here automatically.',
                    ),
                  ),
                )
              else
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (var i = 0; i < upcoming.length; i++) ...[
                        if (i > 0) const Divider(),
                        ListTile(
                          leading: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: AppColors.blue.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.schedule_rounded,
                              color: AppColors.blue,
                              size: 20,
                            ),
                          ),
                          title: Text(upcoming[i].servicesSummary),
                          subtitle: Text(
                            '${AppFormatters.shortDate(upcoming[i].start)} · '
                            '${AppFormatters.time(upcoming[i].start)} · '
                            '${upcoming[i].staffName} · '
                            '${AppFormatters.pkr(upcoming[i].totalPrice)}',
                          ),
                          trailing: StatusChip(
                            label: upcoming[i].status,
                            tone: upcoming[i].status == 'checked_in'
                                ? StatusTone.brand
                                : StatusTone.success,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
