import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/app_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/async_states.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/status_chip.dart';
import '../../data/models/appointment_model.dart';
import '../../data/models/business_model.dart';
import '../../data/models/resource_model.dart';
import '../../data/models/service_model.dart';
import '../../data/models/staff_model.dart';
import '../../data/models/visit_model.dart';
import '../../data/repositories/appointment_repository.dart';
import '../../data/repositories/resource_repository.dart';
import '../../data/repositories/service_repository.dart';
import '../../data/repositories/staff_repository.dart';
import '../../data/repositories/visit_repository.dart';

class OwnerLiveBoardTab extends ConsumerWidget {
  const OwnerLiveBoardTab({super.key});

  static const _stages = [
    (key: 'waiting', label: 'Waiting', color: AppColors.gold),
    (key: 'checked_in', label: 'Arrived', color: AppColors.blue),
    (key: 'in_service', label: 'In service', color: AppColors.pink),
    (key: 'paused', label: 'Paused', color: AppColors.coral),
    (key: 'ready_for_checkout', label: 'Ready for checkout', color: AppColors.purple),
    (key: 'completed', label: 'Completed', color: AppColors.green),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final businessAsync = ref.watch(ownerBusinessProvider);

    return businessAsync.when(
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('Live Board')),
        body: const LoadingStateView(itemCount: 3),
      ),
      error: (_, _) => Scaffold(
        appBar: AppBar(title: const Text('Live Board')),
        body: ErrorStateView(
          message: 'Could not load your salon.',
          onRetry: () => ref.invalidate(ownerBusinessProvider),
        ),
      ),
      data: (business) {
        if (business == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Live Board')),
            body: const EmptyStateView(
              icon: Icons.storefront_outlined,
              title: 'No salon registered',
              message: 'Complete salon setup to use the Live Board.',
            ),
          );
        }

        final visitsAsync = ref.watch(businessVisitsProvider(business.id));
        final aptsAsync = ref.watch(businessAppointmentsProvider(business.id));
        final staffList =
            ref.watch(ownerStaffListProvider(business.id)).valueOrNull ??
            const <StaffModel>[];
        final resources =
            ref.watch(ownerResourcesProvider(business.id)).valueOrNull ??
            const <ResourceModel>[];

        final resNames = {for (final r in resources) r.id: r.name};

        return Scaffold(
          appBar: AppBar(title: const Text('Live Board')),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (_) => _WalkInSheet(business: business),
            ),
            icon: const Icon(Icons.person_add_alt_1_rounded),
            label: const Text('Walk-in'),
          ),
          body: visitsAsync.when(
            loading: () => const LoadingStateView(itemCount: 3),
            error: (err, _) {
              final isOffline =
                  err is FirebaseException && err.code == 'unavailable';
              return isOffline
                  ? OfflineStateView(
                      onRetry: () =>
                          ref.invalidate(businessVisitsProvider(business.id)),
                    )
                  : ErrorStateView(
                      message: 'Could not load live board.',
                      onRetry: () =>
                          ref.invalidate(businessVisitsProvider(business.id)),
                    );
            },
            data: (visits) {
              final now = DateTime.now();
              final todayVisits = visits
                  .where((v) => v.isSameDay(now))
                  .toList();
              final visitAptIds = todayVisits
                  .map((v) => v.appointmentId)
                  .toSet();

              // Include today's confirmed app bookings not yet checked in as Waiting cards
              final todayConfirmedApts = (aptsAsync.valueOrNull ??
                      const <AppointmentModel>[])
                  .where(
                    (a) =>
                        a.isSameDay(now) &&
                        a.status == 'confirmed' &&
                        !visitAptIds.contains(a.id),
                  )
                  .toList();

              return ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                itemCount: _stages.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, stageIdx) {
                  final stage = _stages[stageIdx];
                  final stageVisits = todayVisits
                      .where((v) => v.stage == stage.key)
                      .toList();
                  final waitingApts = stage.key == 'waiting'
                      ? todayConfirmedApts
                      : const <AppointmentModel>[];
                  final totalCount = stageVisits.length + waitingApts.length;

                  return SizedBox(
                    width: 280,
                    child: AppCard(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 10,
                                    height: 10,
                                    decoration: BoxDecoration(
                                      color: stage.color,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    stage.label,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleSmall,
                                  ),
                                ],
                              ),
                              StatusChip(label: '$totalCount'),
                            ],
                          ),
                          const SizedBox(height: 10),
                          const Divider(),
                          const SizedBox(height: 10),
                          Expanded(
                            child: totalCount == 0
                                ? Center(
                                    child: Text(
                                      'No guests',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodySmall,
                                    ),
                                  )
                                : ListView(
                                    children: [
                                      ...waitingApts.map(
                                        (apt) => Padding(
                                          padding: const EdgeInsets.only(
                                            bottom: 10,
                                          ),
                                          child: _ConfirmedAptCard(
                                            apt: apt,
                                            resourceName:
                                                resNames[apt.resourceId] ?? '',
                                            onCheckIn: () async {
                                              try {
                                                await ref
                                                    .read(
                                                      visitRepositoryProvider,
                                                    )
                                                    .checkInAppointment(
                                                      apt,
                                                      resourceName:
                                                          resNames[apt
                                                              .resourceId] ??
                                                          '',
                                                    );
                                              } on FirebaseException catch (e) {
                                                if (context.mounted) {
                                                  ScaffoldMessenger.of(
                                                    context,
                                                  ).showSnackBar(
                                                    SnackBar(
                                                      content: Text(
                                                        e.message ??
                                                            'Could not check in.',
                                                      ),
                                                    ),
                                                  );
                                                }
                                              }
                                            },
                                          ),
                                        ),
                                      ),
                                      ...stageVisits.map(
                                        (visit) => Padding(
                                          padding: const EdgeInsets.only(
                                            bottom: 10,
                                          ),
                                          child: _VisitCard(
                                            visit: visit,
                                            resourceName:
                                                visit.resourceName.isNotEmpty
                                                ? visit.resourceName
                                                : (resNames[visit.resourceId] ??
                                                      ''),
                                            staffUsesApp: business.staffUsesApp,
                                            onAssign: visit.stage == 'completed'
                                                ? null
                                                : () => showModalBottomSheet<void>(
                                                    context: context,
                                                    isScrollControlled: true,
                                                    builder: (_) => _AssignSheet(
                                                      visit: visit,
                                                      staffList: staffList
                                                          .where(
                                                            (s) => s.isActive,
                                                          )
                                                          .toList(),
                                                      resources: resources
                                                          .where(
                                                            (r) => r.isActive,
                                                          )
                                                          .toList(),
                                                      activeVisits: todayVisits,
                                                    ),
                                                  ),
                                            onTransition: (nextStage) async {
                                              final actorId =
                                                  ref
                                                      .read(
                                                        currentUserProfileProvider,
                                                      )
                                                      .valueOrNull
                                                      ?.uid ??
                                                  business.ownerId;
                                              try {
                                                await ref
                                                    .read(
                                                      visitRepositoryProvider,
                                                    )
                                                    .transitionStage(
                                                      visit: visit,
                                                      newStage: nextStage,
                                                      actorId: actorId,
                                                      actorRole: 'owner',
                                                    );
                                              } on FirebaseException catch (e) {
                                                if (context.mounted) {
                                                  ScaffoldMessenger.of(
                                                    context,
                                                  ).showSnackBar(
                                                    SnackBar(
                                                      content: Text(
                                                        e.message ??
                                                            'Could not update stage.',
                                                      ),
                                                    ),
                                                  );
                                                }
                                              }
                                            },
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        );
      },
    );
  }
}

class _ConfirmedAptCard extends StatelessWidget {
  const _ConfirmedAptCard({
    required this.apt,
    required this.resourceName,
    required this.onCheckIn,
  });

  final AppointmentModel apt;
  final String resourceName;
  final VoidCallback onCheckIn;

  @override
  Widget build(BuildContext context) {
    final guest = apt.customerName.isNotEmpty ? apt.customerName : 'App Guest';
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  guest,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              const StatusChip(label: 'Booked', tone: StatusTone.neutral),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            apt.servicesSummary,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 2),
          Text(
            '${apt.staffName}${resourceName.isNotEmpty ? ' · $resourceName' : ''} · ${AppFormatters.time(apt.start)}',
            style: Theme.of(context).textTheme.labelSmall,
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: (apt.source == 'phone' || apt.source == 'walkin')
                ? FilledButton.tonal(
                    onPressed: onCheckIn,
                    child: const Text('Check in'),
                  )
                : const StatusChip(
                    label: 'Awaiting arrival',
                    tone: StatusTone.neutral,
                  ),
          ),
        ],
      ),
    );
  }
}

class _VisitCard extends StatelessWidget {
  const _VisitCard({
    required this.visit,
    required this.resourceName,
    required this.staffUsesApp,
    required this.onAssign,
    required this.onTransition,
  });

  final VisitModel visit;
  final String resourceName;
  final bool staffUsesApp;
  final VoidCallback? onAssign;
  final ValueChanged<String> onTransition;

  List<({String stage, String label})> _staffOverridesFor(String stage) {
    return switch (stage) {
      'checked_in' => const [(stage: 'in_service', label: 'Start service')],
      'in_service' => const [
        (stage: 'paused', label: 'Pause'),
        (stage: 'ready_for_checkout', label: 'Ready for checkout'),
        (stage: 'completed', label: 'Complete'),
      ],
      'paused' => const [
        (stage: 'in_service', label: 'Resume'),
        (stage: 'completed', label: 'Complete'),
      ],
      _ => const [],
    };
  }

  @override
  Widget build(BuildContext context) {
    final guest = visit.customerName.isNotEmpty
        ? visit.customerName
        : 'Salon Guest';
    final expected = visit.expectedEnd != null
        ? 'Est. ${AppFormatters.time(visit.expectedEnd!)}'
        : AppFormatters.duration(visit.durationMin);

    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  guest,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              if (onAssign != null)
                IconButton(
                  onPressed: onAssign,
                  icon: const Icon(Icons.swap_horiz_rounded, size: 20),
                  tooltip: 'Assign staff / chair',
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          if (visit.servicesSummary.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              visit.servicesSummary,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: 4),
          Text(
            '${visit.staffName.isNotEmpty ? visit.staffName : 'Unassigned'}'
            '${resourceName.isNotEmpty ? ' · $resourceName' : ''} · $expected',
            style: Theme.of(context).textTheme.labelSmall,
          ),
          if (visit.stage != 'completed') ...[
            const SizedBox(height: 10),
            if (visit.stage == 'waiting')
              FilledButton.tonal(
                onPressed: () => onTransition('checked_in'),
                child: const Text('Check in'),
              )
            else if (visit.stage == 'ready_for_checkout')
              FilledButton(
                onPressed: () => onTransition('completed'),
                child: const Text('Complete'),
              )
            else if (!staffUsesApp)
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _staffOverridesFor(visit.stage).map((action) {
                  if (action.stage == 'paused') {
                    return OutlinedButton(
                      onPressed: () => onTransition(action.stage),
                      child: Text(action.label),
                    );
                  }
                  return FilledButton.tonal(
                    onPressed: () => onTransition(action.stage),
                    child: Text(action.label),
                  );
                }).toList(),
              )
            else if (_staffOverridesFor(visit.stage).isNotEmpty)
              Align(
                alignment: Alignment.centerRight,
                child: PopupMenuButton<String>(
                  onSelected: onTransition,
                  itemBuilder: (_) => _staffOverridesFor(visit.stage)
                      .map(
                        (a) => PopupMenuItem<String>(
                          value: a.stage,
                          child: Text(a.label),
                        ),
                      )
                      .toList(),
                  child: Chip(
                    avatar: const Icon(Icons.more_horiz_rounded, size: 16),
                    label: Text(
                      'Do on behalf of staff',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _AssignSheet extends ConsumerStatefulWidget {
  const _AssignSheet({
    required this.visit,
    required this.staffList,
    required this.resources,
    required this.activeVisits,
  });

  final VisitModel visit;
  final List<StaffModel> staffList;
  final List<ResourceModel> resources;
  final List<VisitModel> activeVisits;

  @override
  ConsumerState<_AssignSheet> createState() => _AssignSheetState();
}

class _AssignSheetState extends ConsumerState<_AssignSheet> {
  String? _staffId;
  String? _resourceId;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _staffId = widget.staffList.any((s) => s.id == widget.visit.staffId)
        ? widget.visit.staffId
        : (widget.staffList.isNotEmpty ? widget.staffList.first.id : null);
    _resourceId = widget.resources.any((r) => r.id == widget.visit.resourceId)
        ? widget.visit.resourceId
        : (widget.resources.isNotEmpty ? widget.resources.first.id : null);
  }

  Future<void> _save() async {
    if (_staffId == null || _resourceId == null) return;
    final staff = widget.staffList.firstWhere((s) => s.id == _staffId);
    final res = widget.resources.firstWhere((r) => r.id == _resourceId);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(visitRepositoryProvider).assignStaffAndResource(
        visit: widget.visit,
        staff: staff,
        resource: res,
        activeBusinessVisits: widget.activeVisits,
      );
      if (mounted) Navigator.pop(context);
    } on BookingConflictException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } on FirebaseException catch (e) {
      if (mounted) setState(() => _error = e.message ?? 'Could not assign.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Assign Staff & Chair',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          if (_error != null) ...[
            Text(_error!, style: const TextStyle(color: AppColors.error)),
            const SizedBox(height: 10),
          ],
          DropdownButtonFormField<String>(
            initialValue: _staffId,
            decoration: const InputDecoration(labelText: 'Specialist'),
            items: widget.staffList
                .map((s) => DropdownMenuItem(value: s.id, child: Text(s.name)))
                .toList(),
            onChanged: (v) => setState(() => _staffId = v),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _resourceId,
            decoration: const InputDecoration(labelText: 'Chair / Room'),
            items: widget.resources
                .map((r) => DropdownMenuItem(value: r.id, child: Text(r.name)))
                .toList(),
            onChanged: (v) => setState(() => _resourceId = v),
          ),
          const SizedBox(height: 18),
          PrimaryButton(
            label: 'Save Assignment',
            isLoading: _saving,
            onPressed: _saving ? null : _save,
          ),
        ],
      ),
    );
  }
}

class _WalkInSheet extends ConsumerStatefulWidget {
  const _WalkInSheet({required this.business});

  final BusinessModel business;

  @override
  ConsumerState<_WalkInSheet> createState() => _WalkInSheetState();
}

class _WalkInSheetState extends ConsumerState<_WalkInSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final Set<String> _selectedServiceIds = {};
  String? _staffId;
  String? _resourceId;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit(
    List<ServiceModel> services,
    List<StaffModel> staffList,
    List<ResourceModel> resources,
  ) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final pickedServices = services
        .where((s) => _selectedServiceIds.contains(s.id))
        .toList();
    if (pickedServices.isEmpty) {
      setState(() => _error = 'Select at least one service.');
      return;
    }
    if (_staffId == null || _resourceId == null) {
      setState(() => _error = 'Select a specialist and chair/room.');
      return;
    }

    final staff = staffList.firstWhere((s) => s.id == _staffId);
    final res = resources.firstWhere((r) => r.id == _resourceId);

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await ref.read(visitRepositoryProvider).createWalkIn(
        business: widget.business,
        customerName: _nameCtrl.text,
        customerPhone: _phoneCtrl.text,
        services: pickedServices,
        staff: staff,
        resource: res,
      );
      if (mounted) Navigator.pop(context);
    } on BookingConflictException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } on FirebaseException catch (e) {
      debugPrint('Walk-in UI error [${e.code}]: ${e.message}');
      if (mounted) {
        setState(
          () => _error = e.message ?? 'Could not add walk-in (${e.code}).',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final services =
        ref.watch(salonServicesProvider(widget.business.id)).valueOrNull ??
        const <ServiceModel>[];
    final staffList =
        (ref.watch(ownerStaffListProvider(widget.business.id)).valueOrNull ??
                const <StaffModel>[])
            .where((s) => s.isActive)
            .toList();
    final resources =
        (ref.watch(ownerResourcesProvider(widget.business.id)).valueOrNull ??
                const <ResourceModel>[])
            .where((r) => r.isActive)
            .toList();

    _staffId ??= staffList.isNotEmpty ? staffList.first.id : null;
    _resourceId ??= resources.isNotEmpty ? resources.first.id : null;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (context, scrollCtrl) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: Form(
          key: _formKey,
          child: ListView(
            controller: scrollCtrl,
            children: [
              Text(
                'Add Walk-in Customer',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              if (_error != null) ...[
                Text(_error!, style: const TextStyle(color: AppColors.error)),
                const SizedBox(height: 10),
              ],
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(labelText: 'Customer Name'),
                validator: (v) =>
                    AppValidators.requiredField(v, label: 'Customer name'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone Number'),
                validator: AppValidators.pakistanPhone,
              ),
              const SizedBox(height: 16),
              Text(
                'Services',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: services.map((s) {
                  final selected = _selectedServiceIds.contains(s.id);
                  return FilterChip(
                    label: Text('${s.name} (${AppFormatters.pkr(s.price)})'),
                    selected: selected,
                    onSelected: (v) => setState(() {
                      if (v) {
                        _selectedServiceIds.add(s.id);
                      } else {
                        _selectedServiceIds.remove(s.id);
                      }
                    }),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              if (staffList.isNotEmpty)
                DropdownButtonFormField<String>(
                  initialValue: _staffId,
                  decoration: const InputDecoration(labelText: 'Specialist'),
                  items: staffList
                      .map(
                        (s) => DropdownMenuItem(value: s.id, child: Text(s.name)),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => _staffId = v),
                ),
              const SizedBox(height: 12),
              if (resources.isNotEmpty)
                DropdownButtonFormField<String>(
                  initialValue: _resourceId,
                  decoration: const InputDecoration(labelText: 'Chair / Room'),
                  items: resources
                      .map(
                        (r) => DropdownMenuItem(value: r.id, child: Text(r.name)),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => _resourceId = v),
                ),
              const SizedBox(height: 20),
              PrimaryButton(
                label: 'Add to Live Queue',
                isLoading: _saving,
                onPressed: _saving
                    ? null
                    : () => _submit(services, staffList, resources),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
