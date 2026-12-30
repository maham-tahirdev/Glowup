import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/async_states.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/status_chip.dart';
import '../../data/repositories/appointment_repository.dart';

class BookingConfirmationScreen extends ConsumerWidget {
  const BookingConfirmationScreen({super.key, required this.appointmentId});

  final String appointmentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final aptAsync = ref.watch(appointmentDetailProvider(appointmentId));

    return Scaffold(
      appBar: AppBar(title: const Text('Booking Confirmed')),
      body: aptAsync.when(
        loading: () => const LoadingStateView(itemCount: 2),
        error: (_, _) => ErrorStateView(
          message: 'Could not load booking confirmation.',
          onRetry: () => ref.invalidate(appointmentDetailProvider(appointmentId)),
        ),
        data: (apt) {
          if (apt == null) {
            return EmptyStateView(
              icon: Icons.event_busy_rounded,
              title: 'Booking not found',
              message: 'Check My Bookings to view your appointments.',
              actionLabel: 'Go to Bookings',
              onAction: () => context.go('/customer/bookings'),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Center(
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: AppColors.green,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    color: AppColors.white,
                    size: 40,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'You are booked!',
                style: Theme.of(context).textTheme.displaySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                'Show this confirmation when you arrive at the salon.',
                style: Theme.of(context).textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 22),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          apt.bizName,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const StatusChip(
                          label: 'Confirmed',
                          tone: StatusTone.success,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      apt.servicesSummary,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${AppFormatters.shortDate(apt.start)} · ${AppFormatters.time(apt.start)}',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    Text(
                      'Specialist: ${apt.staffName} · ${AppFormatters.duration(apt.totalDurationMin)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const Divider(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Total'),
                        Text(
                          AppFormatters.pkr(apt.totalPrice),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              PrimaryButton(
                label: 'View My Bookings',
                onPressed: () => context.go('/customer/bookings'),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: () => context.go('/customer/home'),
                child: const Text('Back to Home'),
              ),
            ],
          );
        },
      ),
    );
  }
}
