import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/app_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/local_reminder_service.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/async_states.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/salon_avatar.dart';
import '../../core/widgets/verify_email_prompt.dart';
import '../../data/models/appointment_model.dart';
import '../../data/models/salon_model.dart';
import '../../data/models/service_model.dart';
import '../../data/models/staff_model.dart';
import '../../data/repositories/appointment_repository.dart';
import '../../data/repositories/availability_repository.dart';
import '../../data/repositories/notification_repository.dart';
import '../../data/repositories/salon_repository.dart';
import '../../data/repositories/service_repository.dart';

class BookingFlowScreen extends ConsumerStatefulWidget {
  const BookingFlowScreen({
    super.key,
    required this.bizId,
    this.rescheduleAppointment,
  });

  final String bizId;
  final AppointmentModel? rescheduleAppointment;

  @override
  ConsumerState<BookingFlowScreen> createState() => _BookingFlowScreenState();
}

class _BookingFlowScreenState extends ConsumerState<BookingFlowScreen> {
  int _step = 0;
  final Set<String> _selectedServiceIds = {};
  String? _selectedStaffId; // null = Any available
  DateTime _selectedDate = _today();
  AvailabilitySlot? _selectedSlot;

  bool _loadingSlots = false;
  String? _slotError;
  bool _slotOffline = false;
  List<AvailabilitySlot> _slots = const [];
  bool _submitting = false;
  String? _submitError;

  bool get _isReschedule => widget.rescheduleAppointment != null;

  static DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  @override
  void initState() {
    super.initState();
    if (_isReschedule) {
      _step = 1; // Skip service selection when rescheduling
      _selectedStaffId = widget.rescheduleAppointment!.staffId;
    }
  }

  Future<void> _loadSlots(SalonModel salon, int totalDuration) async {
    setState(() {
      _loadingSlots = true;
      _slotError = null;
      _slotOffline = false;
      _selectedSlot = null;
    });

    try {
      final slots = await ref
          .read(availabilityRepositoryProvider)
          .getAvailableSlots(
            salon: salon,
            date: _selectedDate,
            totalDurationMin: totalDuration,
            preferredStaffId: _selectedStaffId,
            excludeAppointmentId: widget.rescheduleAppointment?.id,
          );
      if (!mounted) return;
      setState(() => _slots = slots);
    } on FirebaseException catch (e) {
      if (!mounted) return;
      setState(() {
        _slotOffline = e.code == 'unavailable';
        _slotError = _slotOffline
            ? 'You are offline. Connect to load live slots.'
            : (e.message ?? 'Could not load available slots.');
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _slotError = 'Could not load available slots.');
    } finally {
      if (mounted) setState(() => _loadingSlots = false);
    }
  }

  Future<void> _confirm(
    SalonModel salon,
    List<ServiceModel> selectedServices,
  ) async {
    final slot = _selectedSlot;
    final uid = ref.read(authStateProvider).valueOrNull?.uid;
    if (slot == null || uid == null) return;

    final ok = await requireVerifiedCustomerEmail(
      context,
      ref,
      actionLabel: 'book an appointment',
    );
    if (!ok || !mounted) return;

    setState(() {
      _submitting = true;
      _submitError = null;
    });

    try {
      final repo = ref.read(appointmentRepositoryProvider);
      if (_isReschedule) {
        final existing = widget.rescheduleAppointment!;
        await repo.rescheduleAppointment(
          existing: existing,
          newSlot: slot,
        );
        await ref.read(notificationRepositoryProvider).createNotification(
          targetUid: uid,
          title: 'Appointment Rescheduled',
          message:
              '${salon.name} moved to ${AppFormatters.shortDate(slot.start)} at ${AppFormatters.time(slot.start)}.',
          type: 'booking_rescheduled',
          relatedId: existing.id,
        );
        final reminder = ref.read(localReminderServiceProvider);
        await reminder.cancelBookingReminder(existing.id);
        await reminder.scheduleBookingReminder(
          appointmentId: existing.id,
          salonName: salon.name,
          servicesSummary: existing.servicesSummary,
          appointmentStart: slot.start,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Appointment rescheduled.')),
        );
        context.pop();
      } else {
        final profile = ref.read(currentUserProfileProvider).valueOrNull;
        final aptId = await repo.createAppointment(
          salon: salon,
          customerId: uid,
          services: selectedServices,
          slot: slot,
          customerName: profile?.name ?? '',
          customerPhone: profile?.phone ?? '',
        );
        final summary = selectedServices.map((s) => s.name).join(', ');
        await ref.read(notificationRepositoryProvider).createNotification(
          targetUid: uid,
          title: 'Booking Confirmed',
          message:
              '${salon.name} · ${AppFormatters.shortDate(slot.start)} at ${AppFormatters.time(slot.start)}.',
          type: 'booking_confirmed',
          relatedId: aptId,
        );
        await ref.read(localReminderServiceProvider).scheduleBookingReminder(
          appointmentId: aptId,
          salonName: salon.name,
          servicesSummary: summary,
          appointmentStart: slot.start,
        );
        if (!mounted) return;
        context.pushReplacement('/customer/booking/confirm/$aptId');
      }
    } on BookingConflictException catch (e) {
      if (!mounted) return;
      setState(() => _submitError = e.message);
      await _loadSlots(
        salon,
        _isReschedule
            ? widget.rescheduleAppointment!.totalDurationMin
            : selectedServices.fold<int>(0, (s, e) => s + e.durationMin),
      );
    } on FirebaseException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitError = e.code == 'unavailable'
            ? 'You are offline. Check your connection and try again.'
            : (e.message ?? 'Could not confirm booking.');
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _submitError = 'Could not confirm booking.');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final salonAsync = ref.watch(salonDetailProvider(widget.bizId));
    final servicesAsync = ref.watch(salonServicesProvider(widget.bizId));
    final staffAsync = ref.watch(salonStaffProvider(widget.bizId));

    return salonAsync.when(
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('Book Appointment')),
        body: const LoadingStateView(itemCount: 3),
      ),
      error: (_, _) => Scaffold(
        appBar: AppBar(title: const Text('Book Appointment')),
        body: ErrorStateView(
          message: 'Could not load salon details.',
          onRetry: () => ref.invalidate(salonDetailProvider(widget.bizId)),
        ),
      ),
      data: (salon) {
        if (salon == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Book Appointment')),
            body: EmptyStateView(
              icon: Icons.storefront_outlined,
              title: 'Salon unavailable',
              message: 'This salon is not available for booking.',
              actionLabel: 'Back',
              onAction: () => context.pop(),
            ),
          );
        }

        final allServices = servicesAsync.valueOrNull ?? const <ServiceModel>[];
        final selectedServices = allServices
            .where((s) => _selectedServiceIds.contains(s.id))
            .toList();
        final staff = staffAsync.valueOrNull ?? const <StaffModel>[];

        final totalDuration = _isReschedule
            ? widget.rescheduleAppointment!.totalDurationMin
            : selectedServices.fold<int>(0, (s, e) => s + e.durationMin);
        final totalPrice = _isReschedule
            ? widget.rescheduleAppointment!.totalPrice
            : selectedServices.fold<int>(0, (s, e) => s + e.price);

        return Scaffold(
          appBar: AppBar(
            title: Text(
              _isReschedule ? 'Reschedule' : salon.name,
            ),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () {
                if (_step > (_isReschedule ? 1 : 0)) {
                  setState(() => _step--);
                } else {
                  context.pop();
                }
              },
            ),
          ),
          body: switch (_step) {
            0 => _ServiceStep(
              servicesAsync: servicesAsync,
              selectedIds: _selectedServiceIds,
              onToggle: (id) {
                setState(() {
                  if (_selectedServiceIds.contains(id)) {
                    _selectedServiceIds.remove(id);
                  } else {
                    _selectedServiceIds.add(id);
                  }
                });
              },
              totalPrice: totalPrice,
              totalDuration: totalDuration,
              onNext: selectedServices.isEmpty
                  ? null
                  : () => setState(() => _step = 1),
            ),
            1 => _StaffStep(
              staffAsync: staffAsync,
              selectedStaffId: _selectedStaffId,
              onSelect: (id) => setState(() => _selectedStaffId = id),
              onNext: () {
                setState(() => _step = 2);
                _loadSlots(salon, totalDuration);
              },
            ),
            2 => _DateSlotStep(
              selectedDate: _selectedDate,
              selectedSlot: _selectedSlot,
              slots: _slots,
              isLoading: _loadingSlots,
              error: _slotError,
              isOffline: _slotOffline,
              onRetry: () => _loadSlots(salon, totalDuration),
              onDateSelected: (d) {
                setState(() => _selectedDate = d);
                _loadSlots(salon, totalDuration);
              },
              onSlotSelected: (slot) => setState(() => _selectedSlot = slot),
              onNext: _selectedSlot == null
                  ? null
                  : () => setState(() => _step = 3),
            ),
            _ => _ReviewStep(
              salon: salon,
              services: selectedServices,
              rescheduleApt: widget.rescheduleAppointment,
              slot: _selectedSlot!,
              totalPrice: totalPrice,
              totalDuration: totalDuration,
              staffList: staff,
              submitting: _submitting,
              error: _submitError,
              onConfirm: () => _confirm(salon, selectedServices),
            ),
          },
        );
      },
    );
  }
}

class _ServiceStep extends StatelessWidget {
  const _ServiceStep({
    required this.servicesAsync,
    required this.selectedIds,
    required this.onToggle,
    required this.totalPrice,
    required this.totalDuration,
    required this.onNext,
  });

  final AsyncValue<List<ServiceModel>> servicesAsync;
  final Set<String> selectedIds;
  final ValueChanged<String> onToggle;
  final int totalPrice;
  final int totalDuration;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    return servicesAsync.when(
      loading: () => const LoadingStateView(itemCount: 4),
      error: (_, _) => const ErrorStateView(
        message: 'Could not load salon services.',
      ),
      data: (services) {
        if (services.isEmpty) {
          return const EmptyStateView(
            icon: Icons.design_services_outlined,
            title: 'No services available',
            message: 'This salon has not published services yet.',
          );
        }

        return Column(
          children: [
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: services.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, i) {
                  final s = services[i];
                  final selected = selectedIds.contains(s.id);
                  return AppCard(
                    color: selected
                        ? AppColors.pink.withValues(alpha: 0.08)
                        : null,
                    onTap: () => onToggle(s.id),
                    child: Row(
                      children: [
                        Checkbox(
                          value: selected,
                          onChanged: (_) => onToggle(s.id),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s.name,
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              Text(
                                '${s.category} · ${AppFormatters.duration(s.durationMin)}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        Text(
                          AppFormatters.pkr(s.price),
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (selectedIds.isNotEmpty) ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${selectedIds.length} selected · ${AppFormatters.duration(totalDuration)}',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          Text(
                            AppFormatters.pkr(totalPrice),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                    ],
                    PrimaryButton(
                      label: 'Choose Staff',
                      onPressed: onNext,
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _StaffStep extends StatelessWidget {
  const _StaffStep({
    required this.staffAsync,
    required this.selectedStaffId,
    required this.onSelect,
    required this.onNext,
  });

  final AsyncValue<List<StaffModel>> staffAsync;
  final String? selectedStaffId;
  final ValueChanged<String?> onSelect;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return staffAsync.when(
      loading: () => const LoadingStateView(itemCount: 3),
      error: (_, _) => const ErrorStateView(message: 'Could not load staff.'),
      data: (staff) {
        return Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    'Select Specialist',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 12),
                  AppCard(
                    color: selectedStaffId == null
                        ? AppColors.pink.withValues(alpha: 0.08)
                        : null,
                    onTap: () => onSelect(null),
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const CircleAvatar(
                        backgroundColor: AppColors.purple,
                        child: Icon(
                          Icons.people_outline_rounded,
                          color: AppColors.white,
                        ),
                      ),
                      title: const Text('Any Available Specialist'),
                      subtitle: const Text('Shows the widest choice of times'),
                      trailing: selectedStaffId == null
                          ? const Icon(
                              Icons.check_circle_rounded,
                              color: AppColors.pink,
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...staff.map((m) {
                    final selected = selectedStaffId == m.id;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: AppCard(
                        color: selected
                            ? AppColors.pink.withValues(alpha: 0.08)
                            : null,
                        onTap: () => onSelect(m.id),
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: SalonAvatar(name: m.name, size: 44),
                          title: Text(m.name),
                          subtitle: Text(m.role),
                          trailing: selected
                              ? const Icon(
                                  Icons.check_circle_rounded,
                                  color: AppColors.pink,
                                )
                              : null,
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: PrimaryButton(
                  label: 'Pick Date & Time',
                  onPressed: onNext,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _DateSlotStep extends StatelessWidget {
  const _DateSlotStep({
    required this.selectedDate,
    required this.selectedSlot,
    required this.slots,
    required this.isLoading,
    required this.error,
    required this.isOffline,
    required this.onRetry,
    required this.onDateSelected,
    required this.onSlotSelected,
    required this.onNext,
  });

  final DateTime selectedDate;
  final AvailabilitySlot? selectedSlot;
  final List<AvailabilitySlot> slots;
  final bool isLoading;
  final String? error;
  final bool isOffline;
  final VoidCallback onRetry;
  final ValueChanged<DateTime> onDateSelected;
  final ValueChanged<AvailabilitySlot> onSlotSelected;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final days = List.generate(14, (i) => today.add(Duration(days: i)));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Text(
            'Select Date',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        SizedBox(
          height: 50,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: days.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final d = days[i];
              final isSelected =
                  d.year == selectedDate.year &&
                  d.month == selectedDate.month &&
                  d.day == selectedDate.day;
              return ChoiceChip(
                label: Text(i == 0 ? 'Today' : AppFormatters.shortDate(d)),
                selected: isSelected,
                onSelected: (_) => onDateSelected(d),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(
            'Available Times',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        Expanded(
          child: isLoading
              ? const LoadingStateView(itemCount: 3)
              : error != null
              ? (isOffline
                    ? OfflineStateView(onRetry: onRetry)
                    : ErrorStateView(message: error!, onRetry: onRetry))
              : slots.isEmpty
              ? const EmptyStateView(
                  icon: Icons.event_busy_rounded,
                  title: 'No open slots',
                  message: 'Try another date or choose Any Available Specialist.',
                )
              : GridView.builder(
                  padding: const EdgeInsets.all(16),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 2.2,
                  ),
                  itemCount: slots.length,
                  itemBuilder: (context, i) {
                    final slot = slots[i];
                    final isSelected = selectedSlot?.start == slot.start;
                    return ChoiceChip(
                      label: Text(AppFormatters.time(slot.start)),
                      selected: isSelected,
                      onSelected: (_) => onSlotSelected(slot),
                    );
                  },
                ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: PrimaryButton(
              label: 'Review Summary',
              onPressed: onNext,
            ),
          ),
        ),
      ],
    );
  }
}

class _ReviewStep extends StatelessWidget {
  const _ReviewStep({
    required this.salon,
    required this.services,
    required this.rescheduleApt,
    required this.slot,
    required this.totalPrice,
    required this.totalDuration,
    required this.staffList,
    required this.submitting,
    required this.error,
    required this.onConfirm,
  });

  final SalonModel salon;
  final List<ServiceModel> services;
  final AppointmentModel? rescheduleApt;
  final AvailabilitySlot slot;
  final int totalPrice;
  final int totalDuration;
  final List<StaffModel> staffList;
  final bool submitting;
  final String? error;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Review Booking',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 12),
        if (error != null) ...[
          AppCard(
            color: AppColors.error.withValues(alpha: 0.1),
            child: Text(
              error!,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: AppColors.error),
            ),
          ),
          const SizedBox(height: 12),
        ],
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(salon.name, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                '${AppFormatters.shortDate(slot.start)} · ${AppFormatters.time(slot.start)}',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              Text(
                'Specialist: ${slot.staffName}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const Divider(height: 24),
              if (rescheduleApt != null)
                ...rescheduleApt!.services.map(
                  (s) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(s.name),
                        Text(AppFormatters.pkr(s.price)),
                      ],
                    ),
                  ),
                )
              else
                ...services.map(
                  (s) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(s.name),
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
                    'Total (${AppFormatters.duration(totalDuration)})',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  Text(
                    AppFormatters.pkr(totalPrice),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: AppColors.pink,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        AppCard(
          color: AppColors.gold.withValues(alpha: 0.1),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Policies & Cancellation',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 6),
              Text(
                salon.policies.isNotEmpty
                    ? salon.policies
                    : 'Please arrive 10 minutes before your slot.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 4),
              Text(
                'Free cancellation or reschedule up to 2 hours before start time.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        PrimaryButton(
          label: rescheduleApt != null
              ? 'Confirm Reschedule'
              : 'Confirm Booking',
          isLoading: submitting,
          onPressed: onConfirm,
        ),
      ],
    );
  }
}
