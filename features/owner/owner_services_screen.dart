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
import '../../data/models/business_model.dart';
import '../../data/models/service_model.dart';
import '../../data/repositories/service_repository.dart';

class _QuickServicePreset {
  const _QuickServicePreset(this.name, this.category, this.price, this.durationMin);
  final String name;
  final String category;
  final int price;
  final int durationMin;
}

class OwnerServicesScreen extends ConsumerWidget {
  const OwnerServicesScreen({super.key});

  static const _mensPresets = [
    _QuickServicePreset('Haircut', 'Hair', 1200, 30),
    _QuickServicePreset('Beard Trim', 'Beard', 600, 20),
    _QuickServicePreset('Shave', 'Beard', 700, 25),
    _QuickServicePreset('Hair Wash', 'Hair', 400, 15),
    _QuickServicePreset('Facial', 'Facial & Skin', 2000, 45),
  ];

  static const _womensPresets = [
    _QuickServicePreset('Haircut', 'Hair', 2000, 45),
    _QuickServicePreset('Blow Dry', 'Hair', 1500, 35),
    _QuickServicePreset('Facial', 'Facial & Skin', 3500, 60),
    _QuickServicePreset('Hair Color', 'Color & Treatment', 6000, 90),
    _QuickServicePreset('Threading', 'Facial & Skin', 400, 15),
    _QuickServicePreset('Manicure', 'Nails & Spa', 1500, 40),
  ];

  static const _unisexPresets = [
    _QuickServicePreset('Haircut', 'Hair', 1600, 40),
    _QuickServicePreset('Beard Trim', 'Beard', 600, 20),
    _QuickServicePreset('Blow Dry', 'Hair', 1500, 35),
    _QuickServicePreset('Facial', 'Facial & Skin', 3000, 50),
    _QuickServicePreset('Hair Color', 'Color & Treatment', 5500, 85),
    _QuickServicePreset('Manicure', 'Nails & Spa', 1500, 40),
  ];

  List<_QuickServicePreset> _presetsFor(BusinessCategory category) {
    return switch (category) {
      BusinessCategory.men => _mensPresets,
      BusinessCategory.women => _womensPresets,
      BusinessCategory.unisex => _unisexPresets,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final businessAsync = ref.watch(ownerBusinessProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Services')),
      floatingActionButton: businessAsync.valueOrNull == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _showServiceEditor(
                context,
                bizId: businessAsync.valueOrNull!.id,
              ),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add Service'),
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

          final presets = _presetsFor(business.category);
          final servicesAsync = ref.watch(ownerServicesProvider(business.id));

          return servicesAsync.when(
            loading: () => const LoadingStateView(itemCount: 4),
            error: (err, _) {
              final isOffline =
                  err is FirebaseException && err.code == 'unavailable';
              return isOffline
                  ? OfflineStateView(
                      onRetry: () =>
                          ref.invalidate(ownerServicesProvider(business.id)),
                    )
                  : ErrorStateView(
                      message: 'Could not load services.',
                      onRetry: () =>
                          ref.invalidate(ownerServicesProvider(business.id)),
                    );
            },
            data: (services) {
              final existingNames = services
                  .map((s) => s.name.toLowerCase())
                  .toSet();
              final grouped = <String, List<ServiceModel>>{};
              for (final s in services) {
                grouped.putIfAbsent(s.category, () => []).add(s);
              }

              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                children: [
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Quick Add',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Tap a common service to pre-fill and customize price or duration.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: presets.map((p) {
                            final alreadyAdded = existingNames.contains(
                              p.name.toLowerCase(),
                            );
                            return ActionChip(
                              avatar: Icon(
                                alreadyAdded
                                    ? Icons.check_rounded
                                    : Icons.add_rounded,
                                size: 16,
                              ),
                              label: Text(
                                '${p.name} · ${AppFormatters.pkr(p.price)}',
                              ),
                              onPressed: () => _showServiceEditor(
                                context,
                                bizId: business.id,
                                preset: p,
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (services.isEmpty)
                    EmptyStateView(
                      icon: Icons.design_services_outlined,
                      title: 'No services yet',
                      message:
                          'Use Quick Add above or tap Add Service to create your menu.',
                      actionLabel: 'Add Service',
                      onAction: () =>
                          _showServiceEditor(context, bizId: business.id),
                    )
                  else
                    ...grouped.entries.map((entry) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: AppCard(
                          padding: EdgeInsets.zero,
                          child: ExpansionTile(
                            initiallyExpanded: true,
                            title: Text(entry.key),
                            subtitle: Text('${entry.value.length} services'),
                            children: entry.value.map((svc) {
                              return ListTile(
                                onTap: () => _showServiceEditor(
                                  context,
                                  bizId: business.id,
                                  existing: svc,
                                ),
                                title: Row(
                                  children: [
                                    Expanded(child: Text(svc.name)),
                                    if (!svc.isActive)
                                      const StatusChip(
                                        label: 'Disabled',
                                        tone: StatusTone.neutral,
                                      ),
                                  ],
                                ),
                                subtitle: Text(
                                  '${AppFormatters.pkr(svc.price)} · ${AppFormatters.duration(svc.durationMin)}',
                                ),
                                trailing: Switch(
                                  value: svc.isActive,
                                  onChanged: (v) => ref
                                      .read(serviceRepositoryProvider)
                                      .toggleServiceActive(
                                        bizId: business.id,
                                        serviceId: svc.id,
                                        isActive: v,
                                      ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      );
                    }),
                ],
              );
            },
          );
        },
      ),
    );
  }

  void _showServiceEditor(
    BuildContext context, {
    required String bizId,
    ServiceModel? existing,
    _QuickServicePreset? preset,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ServiceEditorSheet(
        bizId: bizId,
        existing: existing,
        preset: preset,
      ),
    );
  }
}

class _ServiceEditorSheet extends ConsumerStatefulWidget {
  const _ServiceEditorSheet({
    required this.bizId,
    this.existing,
    this.preset,
  });

  final String bizId;
  final ServiceModel? existing;
  final _QuickServicePreset? preset;

  @override
  ConsumerState<_ServiceEditorSheet> createState() =>
      _ServiceEditorSheetState();
}

class _ServiceEditorSheetState extends ConsumerState<_ServiceEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _categoryCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _durationCtrl;
  late final TextEditingController _materialCostCtrl;
  late final TextEditingController _commValueCtrl;
  late final TextEditingController _descCtrl;
  late String _commType;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    final p = widget.preset;
    _nameCtrl = TextEditingController(text: e?.name ?? p?.name ?? '');
    _categoryCtrl = TextEditingController(
      text: e?.category ?? p?.category ?? 'Hair',
    );
    _priceCtrl = TextEditingController(
      text: e != null
          ? '${e.price}'
          : (p != null ? '${p.price}' : ''),
    );
    _durationCtrl = TextEditingController(
      text: e != null
          ? '${e.durationMin}'
          : (p != null ? '${p.durationMin}' : '30'),
    );
    _materialCostCtrl = TextEditingController(
      text: (e != null && e.materialCost > 0) ? '${e.materialCost}' : '',
    );
    _commValueCtrl = TextEditingController(
      text: (e != null && e.commissionValue > 0) ? '${e.commissionValue}' : '',
    );
    _descCtrl = TextEditingController(text: e?.description ?? '');
    _commType = e?.commissionType ?? 'percent';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _categoryCtrl.dispose();
    _priceCtrl.dispose();
    _durationCtrl.dispose();
    _materialCostCtrl.dispose();
    _commValueCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final model = ServiceModel(
        id: widget.existing?.id ?? '',
        name: _nameCtrl.text.trim(),
        category: _categoryCtrl.text.trim(),
        price: int.parse(_priceCtrl.text.trim()),
        durationMin: int.parse(_durationCtrl.text.trim()),
        materialCost: int.tryParse(_materialCostCtrl.text.trim()) ?? 0,
        commissionType: _commType,
        commissionValue: int.tryParse(_commValueCtrl.text.trim()) ?? 0,
        description: _descCtrl.text.trim(),
        isActive: widget.existing?.isActive ?? true,
      );
      await ref.read(serviceRepositoryProvider).saveService(
        bizId: widget.bizId,
        serviceId: widget.existing?.id,
        service: model,
      );
      if (mounted) Navigator.pop(context);
    } on FirebaseException catch (e) {
      if (mounted) setState(() => _error = e.message ?? 'Could not save.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final existing = widget.existing;
    if (existing == null) return;
    setState(() => _saving = true);
    try {
      await ref.read(serviceRepositoryProvider).deleteService(
        bizId: widget.bizId,
        serviceId: existing.id,
      );
      if (mounted) Navigator.pop(context);
    } on FirebaseException catch (e) {
      if (mounted) setState(() => _error = e.message ?? 'Could not delete.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _positiveInt(String? v, String label) {
    final n = int.tryParse(v?.trim() ?? '');
    if (n == null || n <= 0) return 'Enter a valid $label';
    return null;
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
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    widget.existing == null ? 'Add Service' : 'Edit Service',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  if (widget.existing != null)
                    IconButton(
                      onPressed: _saving ? null : _delete,
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: AppColors.error,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (_error != null) ...[
                Text(
                  _error!,
                  style: const TextStyle(color: AppColors.error),
                ),
                const SizedBox(height: 8),
              ],
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(labelText: 'Service Name'),
                validator: (v) =>
                    AppValidators.requiredField(v, label: 'Service name'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _categoryCtrl,
                decoration: const InputDecoration(
                  labelText: 'Category',
                  hintText: 'Hair, Beard, Facial & Skin, Bridal & Makeup',
                ),
                validator: (v) =>
                    AppValidators.requiredField(v, label: 'Category'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _priceCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Price (PKR)',
                      ),
                      validator: (v) => _positiveInt(v, 'price'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _durationCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Duration (min)',
                      ),
                      validator: (v) => _positiveInt(v, 'duration'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text(
                  'Advanced (optional)',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                children: [
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _materialCostCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Material Cost (PKR)',
                            hintText: '0',
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _commType,
                          decoration: const InputDecoration(
                            labelText: 'Commission Type',
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'percent',
                              child: Text('Percent (%)'),
                            ),
                            DropdownMenuItem(
                              value: 'fixed',
                              child: Text('Fixed (PKR)'),
                            ),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _commType = v);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _commValueCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: _commType == 'percent'
                          ? 'Commission (%)'
                          : 'Commission (PKR)',
                      hintText: '0',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _descCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Description',
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
              const SizedBox(height: 16),
              PrimaryButton(
                label: 'Save Service',
                isLoading: _saving,
                onPressed: _saving ? null : _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
