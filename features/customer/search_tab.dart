import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/app_state.dart';
import '../../core/utils/location_service.dart';
import '../../core/widgets/async_states.dart';
import '../../core/widgets/verify_email_prompt.dart';
import '../../data/models/business_model.dart';
import '../../data/models/salon_model.dart';
import '../../data/models/service_model.dart';
import '../../data/repositories/salon_repository.dart';
import '../../data/repositories/service_repository.dart';
import 'salon_card.dart';

enum _SearchSort { nearest, topRated, priceLow }

enum _PriceRange { all, under1500, mid1500to4000, above4000 }

class CustomerSearchTab extends ConsumerStatefulWidget {
  const CustomerSearchTab({super.key});

  @override
  ConsumerState<CustomerSearchTab> createState() => _CustomerSearchTabState();
}

class _CustomerSearchTabState extends ConsumerState<CustomerSearchTab> {
  final _searchCtrl = TextEditingController();
  String _category = 'All';
  bool _minRating45 = false;
  bool _openNowOnly = false;
  _PriceRange _priceRange = _PriceRange.all;
  _SearchSort _sort = _SearchSort.topRated;

  static const _categories = ['All', "Men's", "Women's", 'Unisex'];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  int? _minPriceFor(
    String bizId,
    Map<String, List<ServiceModel>> servicesMap,
  ) {
    final list = servicesMap[bizId];
    if (list == null || list.isEmpty) return null;
    return list.map((s) => s.price).reduce((a, b) => a < b ? a : b);
  }

  bool _matchesCategory(SalonModel salon) {
    return switch (_category) {
      "Men's" => salon.category == BusinessCategory.men,
      "Women's" => salon.category == BusinessCategory.women,
      'Unisex' => salon.category == BusinessCategory.unisex,
      _ => true,
    };
  }

  bool _matchesPrice(int? minPrice) {
    if (_priceRange == _PriceRange.all) return true;
    if (minPrice == null) return false;
    return switch (_priceRange) {
      _PriceRange.all => true,
      _PriceRange.under1500 => minPrice < 1500,
      _PriceRange.mid1500to4000 => minPrice >= 1500 && minPrice <= 4000,
      _PriceRange.above4000 => minPrice > 4000,
    };
  }

  @override
  Widget build(BuildContext context) {
    final salonsAsync = ref.watch(approvedSalonsProvider);
    final servicesMap =
        ref.watch(approvedServicesIndexProvider).valueOrNull ?? const {};
    final favorites =
        ref.watch(favoriteSalonIdsProvider).valueOrNull ?? const <String>{};
    final uid = ref.watch(authStateProvider).valueOrNull?.uid;
    final loc = ref.watch(locationProvider);
    final query = _searchCtrl.text.trim().toLowerCase();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Search Salons'),
        actions: [
          PopupMenuButton<_SearchSort>(
            initialValue: _sort,
            icon: const Icon(Icons.sort_rounded),
            tooltip: 'Sort results',
            onSelected: (value) async {
              if (value == _SearchSort.nearest && !loc.hasLocation) {
                await ref.read(locationProvider.notifier).requestLocation();
              }
              if (mounted) setState(() => _sort = value);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: _SearchSort.nearest,
                child: Text('Sort: Nearest'),
              ),
              PopupMenuItem(
                value: _SearchSort.topRated,
                child: Text('Sort: Top Rated'),
              ),
              PopupMenuItem(
                value: _SearchSort.priceLow,
                child: Text('Sort: Price (Low to High)'),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search salon name, area, or service...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: query.isNotEmpty
                    ? IconButton(
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() {});
                        },
                        icon: const Icon(Icons.close_rounded),
                      )
                    : null,
              ),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              children: [
                ..._categories.map(
                  (c) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(c),
                      selected: _category == c,
                      onSelected: (_) => setState(() => _category = c),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: const Text('4.5+ Rated'),
                    selected: _minRating45,
                    onSelected: (v) => setState(() => _minRating45 = v),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: const Text('Open Now'),
                    selected: _openNowOnly,
                    onSelected: (v) => setState(() => _openNowOnly = v),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: const Text('Under PKR 1,500'),
                    selected: _priceRange == _PriceRange.under1500,
                    onSelected: (sel) => setState(
                      () => _priceRange = sel
                          ? _PriceRange.under1500
                          : _PriceRange.all,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: const Text('PKR 1,500–4,000'),
                    selected: _priceRange == _PriceRange.mid1500to4000,
                    onSelected: (sel) => setState(
                      () => _priceRange = sel
                          ? _PriceRange.mid1500to4000
                          : _PriceRange.all,
                    ),
                  ),
                ),
                ChoiceChip(
                  label: const Text('PKR 4,000+'),
                  selected: _priceRange == _PriceRange.above4000,
                  onSelected: (sel) => setState(
                    () => _priceRange = sel
                        ? _PriceRange.above4000
                        : _PriceRange.all,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: salonsAsync.when(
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
                  message: 'Could not search salons right now.',
                  onRetry: () => ref.invalidate(approvedSalonsProvider),
                );
              },
              data: (salons) {
                final now = DateTime.now();
                final results = salons.where((s) {
                  if (!_matchesCategory(s)) return false;
                  if (_minRating45 && s.ratingAvg < 4.5) return false;
                  if (_openNowOnly && s.isOpenAt(now) != true) return false;

                  final minPrice = _minPriceFor(s.id, servicesMap);
                  if (!_matchesPrice(minPrice)) return false;

                  if (query.isEmpty) return true;
                  final salonMatches =
                      s.name.toLowerCase().contains(query) ||
                      s.area.toLowerCase().contains(query) ||
                      s.subtype.toLowerCase().contains(query);
                  if (salonMatches) return true;

                  final services = servicesMap[s.id] ?? const <ServiceModel>[];
                  return services.any(
                    (svc) =>
                        svc.name.toLowerCase().contains(query) ||
                        svc.category.toLowerCase().contains(query),
                  );
                }).toList();

                results.sort((a, b) {
                  switch (_sort) {
                    case _SearchSort.nearest:
                      final da = a.distanceKmFrom(loc.lat, loc.lng) ?? 9999;
                      final db = b.distanceKmFrom(loc.lat, loc.lng) ?? 9999;
                      return da.compareTo(db);
                    case _SearchSort.topRated:
                      final cmp = b.ratingAvg.compareTo(a.ratingAvg);
                      return cmp != 0
                          ? cmp
                          : b.ratingCount.compareTo(a.ratingCount);
                    case _SearchSort.priceLow:
                      final pa = _minPriceFor(a.id, servicesMap) ?? 999999;
                      final pb = _minPriceFor(b.id, servicesMap) ?? 999999;
                      return pa.compareTo(pb);
                  }
                });

                if (results.isEmpty) {
                  return EmptyStateView(
                    icon: Icons.search_off_rounded,
                    title: 'No matching salons',
                    message:
                        'Try clearing a filter or searching another salon or service.',
                    actionLabel: 'Reset filters',
                    onAction: () {
                      _searchCtrl.clear();
                      setState(() {
                        _category = 'All';
                        _minRating45 = false;
                        _openNowOnly = false;
                        _priceRange = _PriceRange.all;
                      });
                    },
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: results.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final salon = results[index];
                    final isFav = favorites.contains(salon.id);
                    return SalonCard(
                      salon: salon,
                      distanceKm: salon.distanceKmFrom(loc.lat, loc.lng),
                      startingPrice: _minPriceFor(salon.id, servicesMap),
                      isFavorite: isFav,
                      onTap: () => context.push('/customer/salon/${salon.id}'),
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
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
