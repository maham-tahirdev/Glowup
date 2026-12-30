import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/app_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/async_states.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/status_chip.dart';
import '../../data/models/resource_model.dart';
import '../../data/repositories/resource_repository.dart';

class OwnerResourcesScreen extends ConsumerWidget {
  const OwnerResourcesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final businessAsync = ref.watch(ownerBusinessProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Chairs & Rooms')),
      floatingActionButton: businessAsync.valueOrNull == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _openEditor(
                context,
                bizId: businessAsync.valueOrNull!.id,
              ),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add Chair / Room'),
            ),
      body: businessAsync.when(
        loading: () => const LoadingStateView(itemCount: 3),
        error: (_, _) => ErrorStateView(
          message: 'Could not load business.',
          onRetry: () => ref.invalidate(ownerBusinessProvider),
        ),
        data: (business) {
          if (business == null) {
            return const EmptyStateView(
              icon: Icons.storefront_outlined,
              title: 'No salon found',
              message: 'Complete salon setup first.',
            );
          }

          final resAsync = ref.watch(ownerResourcesProvider(business.id));
          return resAsync.when(
            loading: () => const LoadingStateView(itemCount: 3),
            error: (err, _) {
              final isOffline =
                  err is FirebaseException && err.code == 'unavailable';
              return isOffline
                  ? OfflineStateView(
                      onRetry: () =>
                          ref.invalidate(ownerResourcesProvider(business.id)),
                    )
                  : ErrorStateView(
                      message: 'Could not load chairs & rooms.',
                      onRetry: () =>
                          ref.invalidate(ownerResourcesProvider(business.id)),
                    );
            },
            data: (resources) {
              if (resources.isEmpty) {
                return EmptyStateView(
                  icon: Icons.chair_alt_outlined,
                  title: 'No chairs or rooms yet',
                  message:
                      'Add chairs or private rooms to enable appointment slot booking.',
                  actionLabel: 'Add Chair / Room',
                  onAction: () => _openEditor(context, bizId: business.id),
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                itemCount: resources.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final res = resources[index];
                  final isRoom = res.type == 'room';
                  return AppCard(
                    onTap: () => _openEditor(
                      context,
                      bizId: business.id,
                      existing: res,
                    ),
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: (isRoom ? AppColors.purple : AppColors.teal)
                              .withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          isRoom
                              ? Icons.meeting_room_outlined
                              : Icons.chair_alt_rounded,
                          color: isRoom ? AppColors.purple : AppColors.teal,
                        ),
                      ),
                      title: Text(res.name),
                      subtitle: Row(
                        children: [
                          StatusChip(
                            label: isRoom ? 'Room' : 'Chair',
                            tone: StatusTone.neutral,
                          ),
                          const SizedBox(width: 8),
                          StatusChip(
                            label: res.isActive ? 'Active' : 'Inactive',
                            tone: res.isActive
                                ? StatusTone.success
                                : StatusTone.neutral,
                          ),
                        ],
                      ),
                      trailing: Switch(
                        value: res.isActive,
                        onChanged: (v) => ref
                            .read(resourceRepositoryProvider)
                            .toggleResourceActive(
                              bizId: business.id,
                              resourceId: res.id,
                              isActive: v,
                            ),
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  void _openEditor(
    BuildContext context, {
    required String bizId,
    ResourceModel? existing,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ResourceEditorSheet(bizId: bizId, existing: existing),
    );
  }
}

class _ResourceEditorSheet extends ConsumerStatefulWidget {
  const _ResourceEditorSheet({required this.bizId, this.existing});

  final String bizId;
  final ResourceModel? existing;

  @override
  ConsumerState<_ResourceEditorSheet> createState() =>
      _ResourceEditorSheetState();
}

class _ResourceEditorSheetState extends ConsumerState<_ResourceEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late String _type;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.name ?? '');
    _type = widget.existing?.type ?? 'chair';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(resourceRepositoryProvider).saveResource(
        bizId: widget.bizId,
        resourceId: widget.existing?.id,
        name: _nameCtrl.text,
        type: _type,
        isActive: widget.existing?.isActive ?? true,
      );
      if (mounted) Navigator.pop(context);
    } on FirebaseException catch (e) {
      if (mounted) setState(() => _error = e.message ?? 'Could not save.');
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
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.existing == null
                  ? 'Add Chair / Room'
                  : 'Edit Chair / Room',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            if (_error != null) ...[
              Text(_error!, style: const TextStyle(color: AppColors.error)),
              const SizedBox(height: 8),
            ],
            TextFormField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Name',
                hintText: 'Chair 1 or Bridal Suite',
              ),
              validator: (v) => AppValidators.requiredField(v, label: 'Name'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'Type'),
              items: const [
                DropdownMenuItem(value: 'chair', child: Text('Chair')),
                DropdownMenuItem(value: 'room', child: Text('Room')),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _type = v);
              },
            ),
            const SizedBox(height: 18),
            PrimaryButton(
              label: 'Save',
              isLoading: _saving,
              onPressed: _saving ? null : _save,
            ),
          ],
        ),
      ),
    );
  }
}
