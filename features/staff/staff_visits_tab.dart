import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/app_state.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/async_states.dart';
import '../../core/widgets/status_chip.dart';
import '../../data/models/visit_model.dart';
import '../../data/repositories/visit_repository.dart';

class StaffVisitsTab extends ConsumerWidget {
  const StaffVisitsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentUserProfileProvider).valueOrNull;
    final staffMember = ref.watch(currentStaffMemberProvider);
    final bizId = profile?.bizId;

    if (bizId == null || bizId.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('My Visits')),
        body: const EmptyStateView(
          icon: Icons.content_cut_outlined,
          title: 'No salon assigned',
          message: 'Your staff profile is not linked to a salon yet.',
        ),
      );
    }

    final visitsAsync = ref.watch(businessVisitsProvider(bizId));

    return Scaffold(
      appBar: AppBar(title: const Text('My Visits')),
      body: visitsAsync.when(
        loading: () => const LoadingStateView(itemCount: 3),
        error: (err, _) {
          final isOffline =
              err is FirebaseException && err.code == 'unavailable';
          return isOffline
              ? OfflineStateView(
                  onRetry: () => ref.invalidate(businessVisitsProvider(bizId)),
                )
              : ErrorStateView(
                  message: 'Could not load your visits.',
                  onRetry: () => ref.invalidate(businessVisitsProvider(bizId)),
                );
        },
        data: (visits) {
          final now = DateTime.now();
          final myVisits = visits.where((v) {
            final matchesStaff =
                v.staffId == profile?.uid ||
                (staffMember != null && v.staffId == staffMember.id);
            return matchesStaff && v.isSameDay(now);
          }).toList();

          if (myVisits.isEmpty) {
            return const EmptyStateView(
              icon: Icons.content_cut_outlined,
              title: 'No visits assigned today',
              message: 'Visits assigned to you will appear here in real time.',
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: myVisits.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, i) => _StaffVisitCard(visit: myVisits[i]),
          );
        },
      ),
    );
  }
}

class _StaffVisitCard extends ConsumerWidget {
  const _StaffVisitCard({required this.visit});

  final VisitModel visit;

  Future<void> _transition(
    BuildContext context,
    WidgetRef ref,
    String stage,
  ) async {
    final actorId = ref.read(currentUserProfileProvider).valueOrNull?.uid ?? '';
    try {
      await ref.read(visitRepositoryProvider).transitionStage(
        visit: visit,
        newStage: stage,
        actorId: actorId,
        actorRole: 'staff',
      );
    } on FirebaseException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message ?? 'Could not update visit.')),
        );
      }
    }
  }

  Future<void> _editNote(BuildContext context, WidgetRef ref) async {
    final ctrl = TextEditingController(text: visit.note);
    final saved = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Visit Note'),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'Add formula, preference, or service note...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, ctrl.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved == null) return;
    try {
      await ref.read(visitRepositoryProvider).updateVisitNote(
        visitId: visit.id,
        note: saved,
      );
    } on FirebaseException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message ?? 'Could not save note.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final guest = visit.customerName.isNotEmpty
        ? visit.customerName
        : 'Salon Guest';
    final resLabel = visit.resourceName.isNotEmpty
        ? ' · ${visit.resourceName}'
        : '';

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  guest,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              StatusChip(
                label: visit.stage,
                tone: visit.stage == 'completed'
                    ? StatusTone.success
                    : StatusTone.brand,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${visit.servicesSummary}$resLabel · ${AppFormatters.duration(visit.durationMin)}',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          if (visit.note.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Note: ${visit.note}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          if (visit.stage != 'completed') ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (visit.stage == 'waiting' || visit.stage == 'checked_in')
                  FilledButton.tonal(
                    onPressed: () => _transition(context, ref, 'in_service'),
                    child: const Text('Start'),
                  ),
                if (visit.stage == 'in_service')
                  OutlinedButton(
                    onPressed: () => _transition(context, ref, 'paused'),
                    child: const Text('Pause'),
                  ),
                if (visit.stage == 'paused')
                  FilledButton.tonal(
                    onPressed: () => _transition(context, ref, 'in_service'),
                    child: const Text('Resume'),
                  ),
                if (visit.stage == 'in_service' ||
                    visit.stage == 'ready_for_checkout')
                  FilledButton(
                    onPressed: () => _transition(context, ref, 'completed'),
                    child: const Text('Complete'),
                  ),
              ],
            ),
          ],
          const Divider(height: 20),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _editNote(context, ref),
              icon: const Icon(Icons.note_alt_outlined),
              label: Text(visit.note.isEmpty ? 'Add Note' : 'Edit Note'),
            ),
          ),
        ],
      ),
    );
  }
}
