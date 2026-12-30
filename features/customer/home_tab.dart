import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/app_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/location_service.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/async_states.dart';
import '../../core/widgets/notification_bell_button.dart';
import '../../core/widgets/salon_avatar.dart';
import '../../core/widgets/verify_email_prompt.dart';
import '../../data/models/business_model.dart';
import '../../data/models/salon_model.dart';
import '../../data/repositories/salon_repository.dart';
import '../../data/repositories/service_repository.dart';
import 'salon_card.dart';

class CustomerHomeTab extends ConsumerStatefulWidget {
  const CustomerHomeTab({super.key});

  @override
  ConsumerState<CustomerHomeTab> createState() => _CustomerHomeTabState();
}

class _CustomerHomeTabState extends ConsumerState<CustomerHomeTab> {
  String _selectedCategory = 'All';
  static const _categories = ['All', "Men's", "Women's", 'Unisex'];

  bool _matchesCategory(SalonModel salon) {
    return switch (_selectedCategory) {
      "Men's" => salon.category == BusinessCategory.men,
      "Women's" => salon.category == BusinessCategory.women,
      'Unisex' => salon.category == BusinessCategory.unisex,
      _ => true,
    };
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(currentUserProfileProvider).valueOrNull;
    final uid = ref.watch(authStateProvider).valueOrNull?.uid;
    final firstName =
        (profile?.name.isNotEmpty == true ? profile!.name : 'Guest')
            .split(' ')
            .first;

    final salonsAsync = ref.watch(approvedSalonsProvider);
    final servicesMap =
        ref.watch(approvedServicesIndexProvider).valueOrNull ?? const {};
    final favorites =
        ref.watch(favoriteSalonIdsProvider).valueOrNull ?? const <String>{};
    final activeBooking = ref.watch(activeBookingBannerProvider).valueOrNull;
    final loc = ref.watch(locationProvider);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Assalam-o-Alaikum, $firstName',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text(
              loc.hasLocation
                  ? 'Nearby salons · Location active'
                  : 'Lahore · Enable location for distances',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          const NotificationBellButton(),
          if (!loc.hasLocation)
            IconButton(
              onPressed: loc.isLoading
                  ? null
                  : () => ref.read(locationProvider.notifier).requestLocation(),
              icon: const Icon(Icons.my_location_rounded),
              tooltip: 'Enable location',
            ),
        ],
      ),
      body: salonsAsync.when(
        loading: () => const LoadingStateView(itemCount: 4),
        error: (err, _) {
          final isOffline =
              err is FirebaseException && err.code == 'unavailable';
          if (isOffline) {
            return OfflineStateView(
              onRetry: () => ref.invalidate(approvedSalonsProvider),
            );
          }
          return ErrorStateView(
            message: 'Could not load salons right now.',
            onRetry: () => ref.invalidate(approvedSalonsProvider),
          );
        },
        data: (salons) {
          if (salons.isEmpty) {
            return const EmptyStateView(
              icon: Icons.storefront_outlined,
              title: 'No salons available yet',
              message: 'Approved salons in your area will appear here soon.',
            );
          }

          final filtered = salons.where(_matchesCategory).toList();

          // Sort Nearby by real distance if location is available
          final nearby = List<SalonModel>.from(filtered);
          if (loc.hasLocation) {
            nearby.sort((a, b) {
              final da = a.distanceKmFrom(loc.lat, loc.lng) ?? 9999;
              final db = b.distanceKmFrom(loc.lat, loc.lng) ?? 9999;
              return da.compareTo(db);
            });
          }

          // Top Rated section sorted by real ratingAvg then ratingCount
          final topRated = List<SalonModel>.from(filtered)
            ..sort((a, b) {
              final cmp = b.ratingAvg.compareTo(a.ratingAvg);
              if (cmp != 0) return cmp;
              return b.ratingCount.compareTo(a.ratingCount);
            });

          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(approvedSalonsProvider);
              await ref.read(locationProvider.notifier).refreshIfPermitted();
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                InkWell(
                  onTap: () => context.go('/customer/search'),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    height: 52,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.search_rounded),
                        const SizedBox(width: 10),
                        Text(
                          'Search salons, haircuts, facials...',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ),
                if (activeBooking != null) ...[
                  const SizedBox(height: 16),
                  _ActiveBookingCard(booking: activeBooking),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  height: 44,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _categories.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final cat = _categories[index];
                      return ChoiceChip(
                        label: Text(cat),
                        selected: _selectedCategory == cat,
                        onSelected: (_) =>
                            setState(() => _selectedCategory = cat),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Top Rated',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 160,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: topRated.take(5).length,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (context, index) {
                      final salon = topRated[index];
                      final ratingText = salon.ratingCount > 0
                          ? '${salon.ratingAvg.toStringAsFixed(1)} (${salon.ratingCount})'
                          : 'New';
                      return SizedBox(
                        width: 210,
                        child: AppCard(
                          onTap: () =>
                              context.push('/customer/salon/${salon.id}'),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  SalonAvatar(name: salon.name, size: 44),
                                  const Spacer(),
                                  const Icon(
                                    Icons.star_rounded,
                                    size: 16,
                                    color: AppColors.gold,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    ratingText,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.labelMedium,
                                  ),
                                ],
                              ),
                              const Spacer(),
                              Text(
                                salon.name,
                                style: Theme.of(context).textTheme.titleSmall,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${salon.subtype} · ${salon.area}',
                                style: Theme.of(context).textTheme.bodySmall,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      loc.hasLocation ? 'Nearby Salons' : 'Salons in Lahore',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    TextButton(
                      onPressed: () => context.go('/customer/search'),
                      child: const Text('View All'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (nearby.isEmpty)
                  EmptyStateView(
                    icon: Icons.filter_list_off_rounded,
                    title: 'No salons in this category',
                    message: 'Try selecting All to view every approved salon.',
                    actionLabel: 'Show All',
                    onAction: () => setState(() => _selectedCategory = 'All'),
                  )
                else
                  ...nearby.map((salon) {
                    final svcList = servicesMap[salon.id];
                    final minPrice = (svcList != null && svcList.isNotEmpty)
                        ? svcList
                              .map((s) => s.price)
                              .reduce((a, b) => a < b ? a : b)
                        : null;
                    final isFav = favorites.contains(salon.id);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: SalonCard(
                        salon: salon,
                        distanceKm: salon.distanceKmFrom(loc.lat, loc.lng),
                        startingPrice: minPrice,
                        isFavorite: isFav,
                        onTap: () =>
                            context.push('/customer/salon/${salon.id}'),
                        onToggleFavorite: uid == null
                            ? null
                            : () async {
                                final ok = await requireVerifiedCustomerEmail(
                                  context,
                                  ref,
                                  actionLabel: 'save favorites',
                                );
                                if (!ok) return;
                                await ref
                                    .read(salonRepositoryProvider)
                                    .toggleFavorite(
                                      uid: uid,
                                      salon: salon,
                                      currentlyFavorite: isFav,
                                    );
                              },
                      ),
                    );
                  }),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ActiveBookingCard extends StatelessWidget {
  const _ActiveBookingCard({required this.booking});

  final ActiveBookingBanner booking;

  @override
  Widget build(BuildContext context) {
    final when = booking.start != null
        ? '${AppFormatters.shortDate(booking.start!)} · ${AppFormatters.time(booking.start!)}'
        : booking.status;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: AppColors.brandGradient,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.white.withValues(alpha: 0.18),
              border: Border.all(color: AppColors.gold, width: 2),
            ),
            child: const Icon(
              Icons.event_available_rounded,
              color: AppColors.white,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  booking.serviceSummary,
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(color: AppColors.white),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  when,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.white.withValues(alpha: 0.9),
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => context.push('/customer/booking/${booking.id}'),
            child: const Text(
              'View',
              style: TextStyle(color: AppColors.gold),
            ),
          ),
        ],
      ),
    );
  }
}
