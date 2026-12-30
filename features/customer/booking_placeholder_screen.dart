import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/widgets/async_states.dart';
import '../../data/repositories/salon_repository.dart';

/// Placeholder booking step opened from Salon Profile (full booking flow in Phase 5).
class BookingPlaceholderScreen extends ConsumerWidget {
  const BookingPlaceholderScreen({super.key, required this.bizId});

  final String bizId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final salon = ref.watch(salonDetailProvider(bizId)).valueOrNull;
    return Scaffold(
      appBar: AppBar(title: Text(salon?.name ?? 'Book Appointment')),
      body: EmptyStateView(
        icon: Icons.calendar_month_rounded,
        title: 'Select Service & Time Slot',
        message:
            'Real-time slot availability and atomic booking for ${salon?.name ?? 'this salon'} will be enabled in Phase 5.',
        actionLabel: 'Back to Salon',
        onAction: () => context.pop(),
      ),
    );
  }
}
