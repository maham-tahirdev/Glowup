import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/app_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/async_states.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/salon_avatar.dart';
import '../../core/widgets/status_chip.dart';
import '../../data/models/business_model.dart';
import '../../data/repositories/auth_repository.dart';

class OwnerPendingApprovalScreen extends ConsumerWidget {
  const OwnerPendingApprovalScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final businessAsync = ref.watch(ownerBusinessProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Verification Status'),
        actions: [
          TextButton(
            onPressed: () => ref.read(authRepositoryProvider).signOut(),
            child: const Text('Sign Out'),
          ),
        ],
      ),
      body: businessAsync.when(
        loading: () => const LoadingStateView(),
        error: (err, _) {
          final isOffline =
              err is FirebaseException && err.code == 'unavailable';
          if (isOffline) {
            return OfflineStateView(
              onRetry: () => ref.invalidate(ownerBusinessProvider),
            );
          }
          return ErrorStateView(
            message: 'Unable to load your salon verification status.',
            onRetry: () => ref.invalidate(ownerBusinessProvider),
          );
        },
        data: (business) {
          if (business == null) {
            return EmptyStateView(
              icon: Icons.storefront_outlined,
              title: 'No salon registered yet',
              message:
                  'Complete your salon setup so our team can verify and list your business.',
              actionLabel: 'Register Salon',
              onAction: () => context.go('/owner/onboarding'),
            );
          }

          final tone = switch (business.status) {
            BusinessStatus.approved => StatusTone.success,
            BusinessStatus.pending => StatusTone.warning,
            BusinessStatus.rejected ||
            BusinessStatus.suspended => StatusTone.error,
          };

          return ListView(
            padding: const EdgeInsets.all(24),
            children: [
              AppCard(
                color: AppColors.gold.withValues(alpha: 0.11),
                child: Column(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: AppColors.gold,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Icon(
                        Icons.hourglass_top_rounded,
                        color: AppColors.white,
                        size: 32,
                      ),
                    ),
                    const SizedBox(height: 16),
                    StatusChip(label: business.status.label, tone: tone),
                    const SizedBox(height: 12),
                    Text(
                      'Awaiting Approval',
                      style: Theme.of(context).textTheme.headlineMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Your salon profile is under review. You can still view and update your business setup below.',
                      style: Theme.of(context).textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        SalonAvatar(name: business.name, size: 52),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                business.name,
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              Text(
                                '${business.category.label} · ${business.subtype}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      leading: const Icon(Icons.location_on_outlined),
                      title: const Text('Address'),
                      subtitle: Text(business.address),
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      leading: const Icon(Icons.phone_outlined),
                      title: const Text('Phone'),
                      subtitle: Text(business.phone),
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      leading: const Icon(Icons.access_time_rounded),
                      title: const Text('Hours'),
                      subtitle: Text(
                        'Mon–Fri: ${business.hours['monFri'] ?? '—'}\nSat–Sun: ${business.hours['satSun'] ?? '—'}',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              PrimaryButton(
                label: 'View / Edit Business Setup',
                icon: Icons.edit_outlined,
                onPressed: () => context.push('/owner/onboarding'),
              ),
            ],
          );
        },
      ),
    );
  }
}
