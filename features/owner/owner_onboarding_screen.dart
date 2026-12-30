import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/app_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/async_states.dart';
import '../../core/widgets/primary_button.dart';
import '../../data/models/business_model.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/business_repository.dart';

class OwnerOnboardingScreen extends ConsumerStatefulWidget {
  const OwnerOnboardingScreen({super.key});

  @override
  ConsumerState<OwnerOnboardingScreen> createState() =>
      _OwnerOnboardingScreenState();
}

class _OwnerOnboardingScreenState extends ConsumerState<OwnerOnboardingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _weekdayHoursCtrl = TextEditingController(text: '10:00 AM – 10:00 PM');
  final _weekendHoursCtrl = TextEditingController(text: '11:00 AM – 10:00 PM');
  final _policiesCtrl = TextEditingController();

  BusinessCategory _category = BusinessCategory.men;
  String _subtype = "Men's Salon";
  bool _prefilled = false;
  bool _isSubmitting = false;
  String? _errorMessage;
  bool _isOffline = false;

  static const _subtypesByCategory = {
    BusinessCategory.men: ["Men's Salon", 'Barber Shop'],
    BusinessCategory.women: ["Women's Salon", 'Bridal & Beauty Studio'],
    BusinessCategory.unisex: ['Unisex Salon', 'Hair & Skin Lounge'],
  };

  @override
  void dispose() {
    _nameCtrl.dispose();
    _addressCtrl.dispose();
    _phoneCtrl.dispose();
    _weekdayHoursCtrl.dispose();
    _weekendHoursCtrl.dispose();
    _policiesCtrl.dispose();
    super.dispose();
  }

  void _prefillIfNeeded(BusinessModel? existing) {
    if (_prefilled || existing == null) return;
    _prefilled = true;
    _nameCtrl.text = existing.name;
    _addressCtrl.text = existing.address;
    _phoneCtrl.text = existing.phone;
    _weekdayHoursCtrl.text = existing.hours['monFri'] ?? '10:00 AM – 10:00 PM';
    _weekendHoursCtrl.text = existing.hours['satSun'] ?? '11:00 AM – 10:00 PM';
    _policiesCtrl.text = existing.policies;
    _category = existing.category;
    final options = _subtypesByCategory[_category]!;
    _subtype = options.contains(existing.subtype)
        ? existing.subtype
        : options.first;
  }

  Future<void> _submit(BusinessModel? existing) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final profile = ref.read(currentUserProfileProvider).valueOrNull;
    if (profile == null) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
      _isOffline = false;
    });

    final repo = ref.read(businessRepositoryProvider);
    final hours = {
      'monFri': _weekdayHoursCtrl.text.trim(),
      'satSun': _weekendHoursCtrl.text.trim(),
    };

    try {
      if (existing == null) {
        await repo.createPendingBusiness(
          ownerId: profile.uid,
          name: _nameCtrl.text,
          category: _category,
          subtype: _subtype,
          address: _addressCtrl.text,
          phone: _phoneCtrl.text,
          hours: hours,
          policies: _policiesCtrl.text,
        );
      } else {
        await repo.updateBusinessSetup(
          bizId: existing.id,
          name: _nameCtrl.text,
          category: _category,
          subtype: _subtype,
          address: _addressCtrl.text,
          phone: _phoneCtrl.text,
          hours: hours,
          policies: _policiesCtrl.text,
        );
      }
      if (!mounted) return;
      context.go('/owner/pending-approval');
    } on FirebaseException catch (e) {
      if (!mounted) return;
      setState(() {
        _isOffline = e.code == 'unavailable';
        _errorMessage = _isOffline
            ? 'You are offline. Check your connection and try again.'
            : (e.message ?? 'Could not save business details.');
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Could not save business details. Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final businessAsync = ref.watch(ownerBusinessProvider);
    final subtypes = _subtypesByCategory[_category]!;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Salon Setup'),
        actions: [
          TextButton(
            onPressed: _isSubmitting
                ? null
                : () => ref.read(authRepositoryProvider).signOut(),
            child: const Text('Sign Out'),
          ),
        ],
      ),
      body: businessAsync.when(
        loading: () => const LoadingStateView(),
        error: (err, _) => ErrorStateView(
          message: 'Could not load your salon setup.',
          onRetry: () => ref.invalidate(ownerBusinessProvider),
        ),
        data: (existing) {
          _prefillIfNeeded(existing);
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      existing == null
                          ? 'Register Your Salon'
                          : 'Business Setup',
                      style: Theme.of(context).textTheme.displayMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Your listing will be submitted with pending status for verification.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 20),
                    if (_errorMessage != null) ...[
                      AppCard(
                        color: AppColors.error.withValues(alpha: 0.1),
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            Icon(
                              _isOffline
                                  ? Icons.wifi_off_rounded
                                  : Icons.error_outline_rounded,
                              color: AppColors.error,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _errorMessage!,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: AppColors.error),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    TextFormField(
                      controller: _nameCtrl,
                      enabled: !_isSubmitting,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Salon Name',
                        hintText: 'Royal Cuts',
                        prefixIcon: Icon(Icons.storefront_outlined),
                      ),
                      validator: (v) =>
                          AppValidators.requiredField(v, label: 'Salon name'),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Category',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: BusinessCategory.values.map((cat) {
                        return ChoiceChip(
                          label: Text(cat.label),
                          selected: _category == cat,
                          onSelected: _isSubmitting
                              ? null
                              : (_) => setState(() {
                                  _category = cat;
                                  _subtype = _subtypesByCategory[cat]!.first;
                                }),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      initialValue: subtypes.contains(_subtype)
                          ? _subtype
                          : subtypes.first,
                      decoration: const InputDecoration(
                        labelText: 'Salon Type',
                        prefixIcon: Icon(Icons.category_outlined),
                      ),
                      items: subtypes
                          .map(
                            (s) => DropdownMenuItem(value: s, child: Text(s)),
                          )
                          .toList(),
                      onChanged: _isSubmitting
                          ? null
                          : (v) {
                              if (v != null) setState(() => _subtype = v);
                            },
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _addressCtrl,
                      enabled: !_isSubmitting,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Street Address & Area',
                        hintText: '42-C Main Boulevard, Gulberg III, Lahore',
                        prefixIcon: Icon(Icons.location_on_outlined),
                      ),
                      validator: (v) =>
                          AppValidators.requiredField(v, label: 'Address'),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _phoneCtrl,
                      enabled: !_isSubmitting,
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Salon Phone',
                        hintText: '0300 1234567',
                        prefixIcon: Icon(Icons.phone_outlined),
                      ),
                      validator: AppValidators.pakistanPhone,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _weekdayHoursCtrl,
                      enabled: !_isSubmitting,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Mon – Fri Hours',
                        prefixIcon: Icon(Icons.access_time_rounded),
                      ),
                      validator: (v) => AppValidators.requiredField(
                        v,
                        label: 'Weekday hours',
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _weekendHoursCtrl,
                      enabled: !_isSubmitting,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Sat – Sun Hours',
                        prefixIcon: Icon(Icons.weekend_outlined),
                      ),
                      validator: (v) => AppValidators.requiredField(
                        v,
                        label: 'Weekend hours',
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _policiesCtrl,
                      enabled: !_isSubmitting,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Booking & Cancellation Policies (Optional)',
                        hintText: 'e.g. Please arrive 10 minutes before slot.',
                      ),
                    ),
                    const SizedBox(height: 24),
                    PrimaryButton(
                      label: existing == null
                          ? 'Submit for Approval'
                          : 'Save Business Setup',
                      isLoading: _isSubmitting,
                      onPressed: () => _submit(existing),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
