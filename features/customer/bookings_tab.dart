import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/async_states.dart';
import '../../core/widgets/status_chip.dart';
import '../../data/models/appointment_model.dart';
import '../../data/models/queue_entry_model.dart';
import '../../data/repositories/appointment_repository.dart';

class CustomerBookingsTab extends ConsumerWidget {
  const CustomerBookingsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appointmentsAsync = ref.watch(customerAppointmentsProvider);

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('My Bookings'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Upcoming'),
              Tab(text: 'Live Queue'),
              Tab(text: 'History'),
            ],
          ),
        ),
        body: appointmentsAsync.when(
          loading: () => const LoadingStateView(itemCount: 3),
          error: (err, _) {
            final isOffline =
                err is FirebaseException && err.code == 'unavailable';
            return isOffline
                ? OfflineStateView(
                    onRetry: () => ref.invalidate(customerAppointmentsProvider),
                  )
                : ErrorStateView(
                    message: 'Could not load your bookings.',
                    onRetry: () => ref.invalidate(customerAppointmentsProvider),
                  );
          },
          data: (appointments) {
            final upcoming = appointments.where((a) => a.isUpcoming).toList();
            final live = appointments.where((a) => a.isLiveQueue).toList();
            final history = appointments
                .where((a) => a.status == 'completed' || a.status == 'cancelled')
                .toList();

            return TabBarView(
              children: [
                _AppointmentList(
                  items: upcoming,
                  emptyIcon: Icons.calendar_today_outlined,
                  emptyTitle: 'No upcoming bookings',
                  emptyMessage:
                      'Discover a salon on Home or Search to book your next visit.',
                ),
                _LiveQueueTab(liveAppointments: live),
                _AppointmentList(
                  items: history,
                  emptyIcon: Icons.history_rounded,
                  emptyTitle: 'No past bookings',
                  emptyMessage:
                      'Completed and cancelled appointments will appear here.',
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _AppointmentList extends StatelessWidget {
  const _AppointmentList({
    required this.items,
    required this.emptyIcon,
    required this.emptyTitle,
    required this.emptyMessage,
  });

  final List<AppointmentModel> items;
  final IconData emptyIcon;
  final String emptyTitle;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return EmptyStateView(
        icon: emptyIcon,
        title: emptyTitle,
        message: emptyMessage,
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final apt = items[index];
        return AppCard(
          onTap: () => context.push('/customer/booking/${apt.id}'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      apt.bizName.isNotEmpty ? apt.bizName : 'Salon Booking',
                      style: Theme.of(context).textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  StatusChip(
                    label: _labelForStatus(apt.status),
                    tone: _toneForStatus(apt.status),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${apt.servicesSummary} · ${apt.staffName}',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${AppFormatters.shortDate(apt.start)} · ${AppFormatters.time(apt.start)}',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  Text(
                    AppFormatters.pkr(apt.totalPrice),
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  static String _labelForStatus(String status) {
    return switch (status) {
      'confirmed' => 'Confirmed',
      'waiting' => 'Waiting',
      'checked_in' => 'Checked in',
      'in_service' => 'In service',
      'paused' => 'Paused',
      'completed' => 'Completed',
      'cancelled' => 'Cancelled',
      _ => status,
    };
  }

  static StatusTone _toneForStatus(String status) {
    return switch (status) {
      'confirmed' || 'completed' => StatusTone.success,
      'checked_in' || 'in_service' => StatusTone.brand,
      'waiting' || 'paused' => StatusTone.warning,
      'cancelled' => StatusTone.error,
      _ => StatusTone.neutral,
    };
  }
}

class _LiveQueueTab extends ConsumerWidget {
  const _LiveQueueTab({required this.liveAppointments});

  final List<AppointmentModel> liveAppointments;

  static const _steps = ['Booked', 'Checked in', 'In service', 'Completed'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (liveAppointments.isEmpty) {
      return const EmptyStateView(
        icon: Icons.hourglass_empty_rounded,
        title: 'Not in a live queue',
        message:
            'Tap "I\'ve arrived" on your booking day to check in and track your live queue position.',
      );
    }

    final apt = liveAppointments.first;
    final queueAsync = ref.watch(salonQueueEntriesProvider(apt.bizId));

    return queueAsync.when(
      loading: () => const LoadingStateView(itemCount: 1),
      error: (err, _) {
        debugPrint('LiveQueue load error: $err');
        final isOffline =
            err is FirebaseException && err.code == 'unavailable';
        if (isOffline) {
          return OfflineStateView(
            onRetry: () => ref.invalidate(salonQueueEntriesProvider(apt.bizId)),
          );
        }
        final detail = err is FirebaseException
            ? '${err.code}: ${err.message ?? ''}'
            : err.toString();
        return ErrorStateView(
          message: 'Could not load live queue ($detail).',
          onRetry: () => ref.invalidate(salonQueueEntriesProvider(apt.bizId)),
        );
      },
      data: (entries) {
        final myEntry = entries.cast<QueueEntryModel?>().firstWhere(
          (e) => e?.visitId == apt.id,
          orElse: () => null,
        );

        final queue = myEntry != null
            ? AppointmentRepository.computeQueuePosition(
                myVisitId: myEntry.visitId,
                queueEntries: entries,
              )
            : null;

        final currentStage = myEntry?.stage ?? apt.status;
        final currentStepIndex = switch (currentStage) {
          'waiting' => 0,
          'checked_in' => 1,
          'in_service' || 'paused' || 'ready_for_checkout' => 2,
          'completed' => 3,
          _ => 1,
        };

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            AppCard(
              child: Column(
                children: [
                  Container(
                    width: 112,
                    height: 112,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.pink, width: 6),
                    ),
                    alignment: Alignment.center,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          queue != null ? '#${queue.position}' : 'In',
                          style: Theme.of(context).textTheme.displayMedium
                              ?.copyWith(color: AppColors.pink),
                        ),
                        Text(
                          queue != null ? 'in line' : 'queue',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    apt.bizName,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    queue != null
                        ? '${apt.servicesSummary} · Est. wait ~${queue.estimatedWaitMin} min'
                        : apt.servicesSummary,
                    style: Theme.of(context).textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  ...List.generate(_steps.length, (i) {
                    final done = i <= currentStepIndex;
                    return ListTile(
                      dense: true,
                      leading: Icon(
                        done
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        color: done
                            ? AppColors.success
                            : AppColors.textSecondary,
                      ),
                      title: Text(_steps[i]),
                    );
                  }),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
