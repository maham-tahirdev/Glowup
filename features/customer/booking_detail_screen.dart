import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/local_reminder_service.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/async_states.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/status_chip.dart';
import '../../core/widgets/verify_email_prompt.dart';
import '../../data/models/appointment_model.dart';
import '../../data/repositories/appointment_repository.dart';
import '../../data/repositories/notification_repository.dart';
import '../../data/repositories/review_repository.dart';

class BookingDetailScreen extends ConsumerStatefulWidget {
  const BookingDetailScreen({super.key, required this.appointmentId});

  final String appointmentId;

  @override
  ConsumerState<BookingDetailScreen> createState() =>
      _BookingDetailScreenState();
}

class _BookingDetailScreenState extends ConsumerState<BookingDetailScreen> {
  bool _busy = false;

  Future<void> _cancel(AppointmentModel apt) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Appointment?'),
        content: const Text(
          'This will release your reserved time slot. Are you sure you want to cancel?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Cancel Booking'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _busy = true);
    try {
      await ref.read(appointmentRepositoryProvider).cancelAppointment(apt);
      await ref.read(localReminderServiceProvider).cancelBookingReminder(apt.id);
      await ref.read(notificationRepositoryProvider).createNotification(
        targetUid: apt.customerId,
        title: 'Booking Cancelled',
        message:
            'Your appointment at ${apt.bizName} on ${AppFormatters.shortDate(apt.start)} was cancelled.',
        type: 'booking_cancelled',
        relatedId: apt.id,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Appointment cancelled.')),
      );
    } on FirebaseException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message ?? 'Could not cancel booking.')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _checkIn(AppointmentModel apt) async {
    final ok = await requireVerifiedCustomerEmail(
      context,
      ref,
      actionLabel: 'check in',
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(appointmentRepositoryProvider).checkInAppointment(apt);
      await ref.read(notificationRepositoryProvider).createNotification(
        targetUid: apt.customerId,
        title: 'Checked In',
        message: 'You are in the live queue at ${apt.bizName}.',
        type: 'visit_arrived',
        relatedId: apt.id,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Checked in! View your live queue position in Bookings.'),
        ),
      );
    } on FirebaseException catch (e) {
      debugPrint('Check-in failed [${e.code}]: ${e.message}');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.message ?? 'Could not check in (${e.code}).',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final aptAsync = ref.watch(appointmentDetailProvider(widget.appointmentId));

    return Scaffold(
      appBar: AppBar(title: const Text('Booking Details')),
      body: aptAsync.when(
        loading: () => const LoadingStateView(itemCount: 2),
        error: (err, _) {
          final isOffline =
              err is FirebaseException && err.code == 'unavailable';
          return isOffline
              ? OfflineStateView(
                  onRetry: () => ref.invalidate(
                    appointmentDetailProvider(widget.appointmentId),
                  ),
                )
              : ErrorStateView(
                  message: 'Could not load booking details.',
                  onRetry: () => ref.invalidate(
                    appointmentDetailProvider(widget.appointmentId),
                  ),
                );
        },
        data: (apt) {
          if (apt == null) {
            return const EmptyStateView(
              icon: Icons.event_busy_rounded,
              title: 'Booking not found',
              message: 'This appointment may have been removed.',
            );
          }

          final now = DateTime.now();
          final canCancel = apt.canCancelAt(now);
          final isTodayConfirmed =
              apt.status == 'confirmed' && apt.isSameDay(now);

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            apt.bizName,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        StatusChip(
                          label: _statusLabel(apt.status),
                          tone: _statusTone(apt.status),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${AppFormatters.shortDate(apt.start)} · ${AppFormatters.time(apt.start)} – ${AppFormatters.time(apt.end)}',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Specialist: ${apt.staffName}',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const Divider(height: 24),
                    ...apt.services.map(
                      (s) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${s.name} (${AppFormatters.duration(s.durationMin)})',
                            ),
                            Text(AppFormatters.pkr(s.price)),
                          ],
                        ),
                      ),
                    ),
                    const Divider(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Total (${AppFormatters.duration(apt.totalDurationMin)})',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        Text(
                          AppFormatters.pkr(apt.totalPrice),
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(color: AppColors.pink),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (isTodayConfirmed) ...[
                PrimaryButton(
                  label: "I've Arrived (Check In)",
                  icon: Icons.how_to_reg_rounded,
                  isLoading: _busy,
                  onPressed: _busy ? null : () => _checkIn(apt),
                ),
                const SizedBox(height: 12),
              ],
              if (apt.status == 'confirmed') ...[
                OutlinedButton.icon(
                  onPressed: _busy || !canCancel
                      ? null
                      : () => context.push(
                          '/customer/salon/${apt.bizId}/book',
                          extra: apt,
                        ),
                  icon: const Icon(Icons.edit_calendar_outlined),
                  label: const Text('Reschedule'),
                ),
                const SizedBox(height: 10),
                TextButton.icon(
                  onPressed: _busy || !canCancel ? null : () => _cancel(apt),
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('Cancel Appointment'),
                ),
                if (!canCancel)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Cancellation and rescheduling close 2 hours before the appointment.',
                      style: Theme.of(context).textTheme.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                  ),
              ],
              if (apt.status == 'completed') ...[
                _CompletedReviewSection(appointmentId: apt.id),
              ],
            ],
          );
        },
      ),
    );
  }

  static String _statusLabel(String status) {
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

  static StatusTone _statusTone(String status) {
    return switch (status) {
      'confirmed' || 'completed' => StatusTone.success,
      'checked_in' || 'in_service' => StatusTone.brand,
      'waiting' || 'paused' => StatusTone.warning,
      'cancelled' => StatusTone.error,
      _ => StatusTone.neutral,
    };
  }
}

class _CompletedReviewSection extends ConsumerWidget {
  const _CompletedReviewSection({required this.appointmentId});

  final String appointmentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reviewAsync = ref.watch(appointmentReviewProvider(appointmentId));

    return reviewAsync.when(
      loading: () => const SizedBox(
        height: 80,
        child: LoadingStateView(itemCount: 1),
      ),
      error: (_, _) => ErrorStateView(
        message: 'Could not check review status.',
        onRetry: () => ref.invalidate(appointmentReviewProvider(appointmentId)),
      ),
      data: (review) {
        if (review == null) {
          return PrimaryButton(
            label: 'Write Review',
            icon: Icons.star_outline_rounded,
            onPressed: () async {
              final ok = await requireVerifiedCustomerEmail(
                context,
                ref,
                actionLabel: 'write a review',
              );
              if (!ok || !context.mounted) return;
              context.push('/customer/booking/$appointmentId/review');
            },
          );
        }

        return AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Your Review',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const StatusChip(
                    label: 'Verified',
                    tone: StatusTone.success,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: List.generate(
                  5,
                  (i) => Icon(
                    i < review.rating
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                    size: 18,
                    color: AppColors.gold,
                  ),
                ),
              ),
              if (review.text.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(review.text),
              ],
            ],
          ),
        );
      },
    );
  }
}
