import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/app_state.dart';
import '../../core/utils/location_service.dart';
import '../../core/widgets/async_states.dart';
import '../../data/repositories/salon_repository.dart';
import '../../data/repositories/service_repository.dart';
import 'salon_card.dart';

class FavoritesScreen extends ConsumerWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favIdsAsync = ref.watch(favoriteSalonIdsProvider);
    final salonsAsync = ref.watch(approvedSalonsProvider);
    final servicesMap =
        ref.watch(approvedServicesIndexProvider).valueOrNull ?? const {};
    final uid = ref.watch(authStateProvider).valueOrNull?.uid;
    final loc = ref.watch(locationProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Favorites')),
      body: favIdsAsync.when(
        loading: () => const LoadingStateView(itemCount: 3),
        error: (err, _) {
          final isOffline =
              err is FirebaseException && err.code == 'unavailable';
          return isOffline
              ? OfflineStateView(
                  onRetry: () => ref.invalidate(favoriteSalonIdsProvider),
                )
              : ErrorStateView(
                  message: 'Could not load favorites.',
                  onRetry: () => ref.invalidate(favoriteSalonIdsProvider),
                );
        },
        data: (favIds) {
          return salonsAsync.when(
            loading: () => const LoadingStateView(itemCount: 3),
            error: (_, _) => ErrorStateView(
              message: 'Could not load saved salons.',
              onRetry: () => ref.invalidate(approvedSalonsProvider),
            ),
            data: (salons) {
              final favSalons =
                  salons.where((s) => favIds.contains(s.id)).toList();
              if (favSalons.isEmpty) {
                return EmptyStateView(
                  icon: Icons.favorite_border_rounded,
                  title: 'No favorites yet',
                  message:
                      'Tap the heart icon on any salon to save it here for quick booking.',
                  actionLabel: 'Discover Salons',
                  onAction: () => context.go('/customer/home'),
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: favSalons.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final salon = favSalons[index];
                  final svcList = servicesMap[salon.id];
                  final minPrice = (svcList != null && svcList.isNotEmpty)
                      ? svcList
                            .map((s) => s.price)
                            .reduce((a, b) => a < b ? a : b)
                      : null;
                  return SalonCard(
                    salon: salon,
                    distanceKm: salon.distanceKmFrom(loc.lat, loc.lng),
                    startingPrice: minPrice,
                    isFavorite: true,
                    onTap: () => context.push('/customer/salon/${salon.id}'),
                    onToggleFavorite: uid == null
                        ? null
                        : () => ref
                              .read(salonRepositoryProvider)
                              .toggleFavorite(
                                uid: uid,
                                salon: salon,
                                currentlyFavorite: true,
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
}
