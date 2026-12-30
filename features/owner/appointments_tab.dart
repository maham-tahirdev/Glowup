import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/app_state.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/async_states.dart';
import '../../core/widgets/status_chip.dart';
import '../../data/models/appointment_model.dart';
import '../../data/repositories/appointment_repository.dart';

class OwnerAppointmentsTab extends ConsumerStatefulWidget {
  const OwnerAppointmentsTab({super.key});

  @override
  ConsumerState<OwnerAppointmentsTab> createState() =>
      _OwnerAppointmentsTabState();
}

class _OwnerAppointmentsTabState extends ConsumerState<OwnerAppointmentsTab> {
  String _filter = 'All';
  DateTime? _selectedDate;

  static const _filters = [
    'All',
    'Confirmed',
    'Waiting',
    'Checked in',
    'In service',
    'Completed',
    'Cancelled',
  ];

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDate = DateTime(now.year, now.month, now.day);
  }

  @override
  Widget build(BuildContext context) {
    final businessAsync = ref.watch(ownerBusinessProvider);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final days = List.generate(14, (i) => today.add(Duration(days: i)));

    return Scaffold(
      appBar: AppBar(title: const Text('Appointments')),
      body: businessAsync.when(
        loading: () => const LoadingStateView(itemCount: 3),
        error: (_, _) => ErrorStateView(
          message: 'Could not load salon.',
          onRetry: () => ref.invalidate(ownerBusinessProvider),
        ),
        data: (business) {
          if (business == null) {
            return const EmptyStateView(
              icon: Icons.storefront_outlined,
              title: 'No salon registered',
              message: 'Complete salon setup to manage appointments.',
            );
          }

          final aptsAsync = ref.watch(
            businessAppointmentsProvider(business.id),
          );
          return Column(
            children: [
              SizedBox(
                height: 46,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: days.length + 1,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, i) {
                    if (i == 0) {
                      return ChoiceChip(
                        label: const Text('All Dates'),
                        selected: _selectedDate == null,
                        onSelected: (_) => setState(() => _selectedDate = null),
                      );
                    }
                    final d = days[i - 1];
                    final isSelected =
                        _selectedDate != null &&
                        _selectedDate!.year == d.year &&
                        _selectedDate!.month == d.month &&
                        _selectedDate!.day == d.day;
                    return ChoiceChip(
                      label: Text(
                        i == 1 ? 'Today' : AppFormatters.shortDate(d),
                      ),
                      selected: isSelected,
                      onSelected: (_) => setState(() => _selectedDate = d),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 44,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: _filters.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, i) {
                    final f = _filters[i];
                    return ChoiceChip(
                      label: Text(f),
                      selected: _filter == f,
                      onSelected: (_) => setState(() => _filter = f),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: aptsAsync.when(
                  loading: () => const LoadingStateView(itemCount: 3),
                  error: (err, _) {
                    final isOffline =
                        err is FirebaseException && err.code == 'unavailable';
                    return isOffline
                        ? OfflineStateView(
                            onRetry: () => ref.invalidate(
                              businessAppointmentsProvider(business.id),
                            ),
                          )
                        : ErrorStateView(
                            message: 'Could not load appointments.',
                            onRetry: () => ref.invalidate(
                              businessAppointmentsProvider(business.id),
                            ),
                          );
                  },
                  data: (appointments) {
                    final filtered = appointments.where((a) {
                      if (_selectedDate != null && !a.isSameDay(_selectedDate!)) {
                        return false;
                      }
                      return switch (_filter) {
                        'Confirmed' => a.status == 'confirmed',
                        'Waiting' => a.status == 'waiting',
                        'Checked in' => a.status == 'checked_in',
                        'In service' => a.status == 'in_service',
                        'Completed' => a.status == 'completed',
                        'Cancelled' => a.status == 'cancelled',
                        _ => true,
                      };
                    }).toList();

                    if (filtered.isEmpty) {
                      return EmptyStateView(
                        icon: Icons.event_note_outlined,
                        title: 'No appointments',
                        message: 'No appointments match this date and status.',
                      );
                    }

                    return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, i) {
                        final apt = filtered[i];
                        final guest = apt.customerName.isNotEmpty
                            ? '${apt.customerName} · '
                            : '';
                        return AppCard(
                          onTap: () => _showDetails(context, apt),
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text('$guest${apt.servicesSummary}'),
                            subtitle: Text(
                              '${AppFormatters.shortDate(apt.start)} · '
                              '${AppFormatters.time(apt.start)} · '
                              '${apt.staffName} · '
                              '${AppFormatters.pkr(apt.totalPrice)}',
                            ),
                            trailing: StatusChip(
                              label: apt.status,
                              tone: switch (apt.status) {
                                'confirmed' || 'completed' => StatusTone.success,
                                'checked_in' || 'in_service' => StatusTone.brand,
                                'waiting' || 'paused' => StatusTone.warning,
                                'cancelled' => StatusTone.error,
                                _ => StatusTone.neutral,
                              },
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showDetails(BuildContext context, AppointmentModel apt) {
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              apt.customerName.isNotEmpty ? apt.customerName : 'Appointment',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (apt.customerPhone.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(apt.customerPhone),
            ],
            const SizedBox(height: 8),
            Text(
              '${AppFormatters.shortDate(apt.start)} · ${AppFormatters.time(apt.start)} – ${AppFormatters.time(apt.end)}',
            ),
            Text('Specialist: ${apt.staffName} · Source: ${apt.source}'),
            const Divider(height: 24),
            ...apt.services.map(
              (s) => Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('${s.name} (${AppFormatters.duration(s.durationMin)})'),
                  Text(AppFormatters.pkr(s.price)),
                ],
              ),
            ),
            const Divider(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Total', style: Theme.of(context).textTheme.titleSmall),
                Text(
                  AppFormatters.pkr(apt.totalPrice),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
