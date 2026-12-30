import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../app/app_state.dart';
import '../../core/config/cloudinary_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/location_service.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/async_states.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/salon_avatar.dart';
import '../../core/widgets/status_chip.dart';
import '../../core/widgets/verify_email_prompt.dart';
import '../../data/models/salon_model.dart';
import '../../data/models/service_model.dart';
import '../../data/repositories/message_repository.dart';
import '../../data/repositories/review_repository.dart';
import '../../data/repositories/salon_repository.dart';
import '../../data/repositories/service_repository.dart';

class SalonProfileScreen extends ConsumerWidget {
  const SalonProfileScreen({super.key, required this.bizId});

  final String bizId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final salonAsync = ref.watch(salonDetailProvider(bizId));
    final favorites =
        ref.watch(favoriteSalonIdsProvider).valueOrNull ?? const <String>{};
    final uid = ref.watch(authStateProvider).valueOrNull?.uid;
    final loc = ref.watch(locationProvider);

    return salonAsync.when(
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('Salon')),
        body: const LoadingStateView(itemCount: 4),
      ),
      error: (err, _) {
        final isOffline = err is FirebaseException && err.code == 'unavailable';
        return Scaffold(
          appBar: AppBar(title: const Text('Salon')),
          body: isOffline
              ? OfflineStateView(
                  onRetry: () => ref.invalidate(salonDetailProvider(bizId)),
                )
              : ErrorStateView(
                  message: 'Could not load salon profile.',
                  onRetry: () => ref.invalidate(salonDetailProvider(bizId)),
                ),
        );
      },
      data: (salon) {
        if (salon == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Salon')),
            body: EmptyStateView(
              icon: Icons.storefront_outlined,
              title: 'Salon unavailable',
              message: 'This salon listing is not currently available.',
              actionLabel: 'Back',
              onAction: () => context.pop(),
            ),
          );
        }

        final isFav = favorites.contains(salon.id);
        final openNow = salon.isOpenAt(DateTime.now());
        final distanceKm = salon.distanceKmFrom(loc.lat, loc.lng);
        final ratingText = salon.ratingCount > 0
            ? '${salon.ratingAvg.toStringAsFixed(1)} (${salon.ratingCount} reviews)'
            : 'No reviews yet';

        return Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 200,
                pinned: true,
                actions: [
                  IconButton(
                    onPressed: uid == null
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
                    icon: Icon(
                      isFav
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: isFav ? AppColors.pink : AppColors.white,
                    ),
                    tooltip: 'Favorite',
                  ),
                  IconButton(
                    onPressed: () => SharePlus.instance.share(
                      ShareParams(
                        text:
                            'Check out ${salon.name} (${salon.area}) on GlowUp!',
                      ),
                    ),
                    icon: const Icon(Icons.share_rounded, color: AppColors.white),
                    tooltip: 'Share',
                  ),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  background: _CoverBanner(salon: salon),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                sliver: SliverList.list(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                salon.name,
                                style: Theme.of(context).textTheme.displaySmall,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${salon.category.label} · ${salon.subtype} · ${salon.area}',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                        if (openNow != null)
                          StatusChip(
                            label: openNow ? 'Open Now' : 'Closed',
                            tone: openNow
                                ? StatusTone.success
                                : StatusTone.neutral,
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 12,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              size: 18,
                              color: AppColors.gold,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              ratingText,
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                          ],
                        ),
                        if (distanceKm != null)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.near_me_outlined,
                                size: 16,
                                color: AppColors.teal,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '${distanceKm.toStringAsFixed(1)} km away',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    PrimaryButton(
                      label: 'Book Appointment',
                      icon: Icons.calendar_today_rounded,
                      onPressed: () async {
                        final ok = await requireVerifiedCustomerEmail(
                          context,
                          ref,
                          actionLabel: 'book an appointment',
                        );
                        if (!ok || !context.mounted) return;
                        context.push('/customer/salon/${salon.id}/book');
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _ActionChipButton(
                          icon: Icons.directions_outlined,
                          label: 'Directions',
                          color: AppColors.blue,
                          onTap: () => _launchDirections(context, salon),
                        ),
                        _ActionChipButton(
                          icon: Icons.call_outlined,
                          label: 'Call',
                          color: AppColors.green,
                          onTap: () => _launchCall(context, salon.phone),
                        ),
                        _ActionChipButton(
                          icon: Icons.chat_bubble_outline_rounded,
                          label: 'Message',
                          color: AppColors.teal,
                          onTap: () async {
                            final ok = await requireVerifiedCustomerEmail(
                              context,
                              ref,
                              actionLabel: 'message this salon',
                            );
                            if (!ok || !context.mounted) return;
                            final customerId =
                                ref.read(authStateProvider).valueOrNull?.uid;
                            if (customerId == null) return;
                            final customerName =
                                ref
                                    .read(currentUserProfileProvider)
                                    .valueOrNull
                                    ?.name ??
                                'Customer';
                            try {
                              final conv = await ref
                                  .read(messageRepositoryProvider)
                                  .openOrCreateConversation(
                                    customerId: customerId,
                                    customerName: customerName,
                                    businessId: salon.id,
                                    businessName: salon.name,
                                  );
                              if (!context.mounted) return;
                              context.push('/customer/messages/${conv.id}');
                            } catch (e) {
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Could not open chat: $e',
                                  ),
                                ),
                              );
                            }
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Gallery',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 8),
                    if (salon.gallery.isEmpty)
                      const AppCard(
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            Icons.photo_library_outlined,
                            color: AppColors.purple,
                          ),
                          title: Text('Salon Photos'),
                          subtitle: Text(
                            'Gallery photos will appear here once uploaded.',
                          ),
                        ),
                      )
                    else
                      SizedBox(
                        height: 110,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: salon.gallery.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 10),
                          itemBuilder: (_, i) => ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: CachedNetworkImage(
                              imageUrl: CloudinaryConfig.optimizedUrl(
                                salon.gallery[i],
                                width: 400,
                              ),
                              width: 140,
                              height: 110,
                              fit: BoxFit.cover,
                              placeholder: (_, _) =>
                                  SalonAvatar(name: salon.name, size: 110),
                              errorWidget: (_, _, _) =>
                                  SalonAvatar(name: salon.name, size: 110),
                              errorListener: (e) => debugPrint(
                                'Gallery image load failed (${salon.gallery[i]}): $e',
                              ),
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 22),
                    Text(
                      'Services',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 8),
                    _ServicesSection(bizId: salon.id),
                    const SizedBox(height: 22),
                    Text(
                      'Team',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 8),
                    _StaffSection(bizId: salon.id),
                    const SizedBox(height: 22),
                    Text(
                      'Reviews',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 8),
                    _ReviewsSection(bizId: salon.id),
                    const SizedBox(height: 22),
                    AppCard(
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: [
                          ExpansionTile(
                            leading: const Icon(
                              Icons.access_time_rounded,
                              color: AppColors.teal,
                            ),
                            title: const Text('Opening Hours & Location'),
                            children: [
                              ListTile(
                                title: const Text('Address'),
                                subtitle: Text(salon.address),
                              ),
                              ListTile(
                                title: const Text('Mon – Fri'),
                                trailing: Text(salon.hours['monFri'] ?? '—'),
                              ),
                              ListTile(
                                title: const Text('Sat – Sun'),
                                trailing: Text(salon.hours['satSun'] ?? '—'),
                              ),
                            ],
                          ),
                          if (salon.policies.isNotEmpty) ...[
                            const Divider(),
                            ExpansionTile(
                              leading: const Icon(
                                Icons.policy_outlined,
                                color: AppColors.gold,
                              ),
                              title: const Text('Salon Policies'),
                              children: [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    0,
                                    16,
                                    16,
                                  ),
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(salon.policies),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _launchDirections(BuildContext context, SalonModel salon) async {
    final query = (salon.lat != null && salon.lng != null)
        ? '${salon.lat},${salon.lng}'
        : Uri.encodeComponent(salon.address);
    final uri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=$query',
    );
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
        context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open maps on this device.')),
      );
    }
  }

  Future<void> _launchCall(BuildContext context, String phone) async {
    final sanitized = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    final uri = Uri.parse('tel:$sanitized');
    if (!await launchUrl(uri) && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Phone: $phone')),
      );
    }
  }
}

class _CoverBanner extends StatelessWidget {
  const _CoverBanner({required this.salon});

  final SalonModel salon;

  @override
  Widget build(BuildContext context) {
    if (salon.coverUrl != null && salon.coverUrl!.isNotEmpty) {
      return CachedNetworkImage(
        imageUrl: CloudinaryConfig.optimizedUrl(salon.coverUrl!, width: 800),
        fit: BoxFit.cover,
        placeholder: (_, _) => _GradientCover(name: salon.name),
        errorWidget: (_, _, _) => _GradientCover(name: salon.name),
        errorListener: (e) =>
            debugPrint('Cover image load failed (${salon.coverUrl}): $e'),
      );
    }
    return _GradientCover(name: salon.name);
  }
}

class _GradientCover extends StatelessWidget {
  const _GradientCover({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(gradient: AppColors.brandGradient),
      alignment: Alignment.center,
      child: SalonAvatar(name: name, size: 78, borderRadius: 24),
    );
  }
}

class _ActionChipButton extends StatelessWidget {
  const _ActionChipButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(height: 6),
            Text(label, style: Theme.of(context).textTheme.labelMedium),
          ],
        ),
      ),
    );
  }
}

class _ServicesSection extends ConsumerWidget {
  const _ServicesSection({required this.bizId});

  final String bizId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final servicesAsync = ref.watch(salonServicesProvider(bizId));
    return servicesAsync.when(
      loading: () => const SizedBox(
        height: 120,
        child: LoadingStateView(itemCount: 1),
      ),
      error: (_, _) => ErrorStateView(
        message: 'Could not load services.',
        onRetry: () => ref.invalidate(salonServicesProvider(bizId)),
      ),
      data: (services) {
        if (services.isEmpty) {
          return const AppCard(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('No services listed yet'),
            ),
          );
        }
        final grouped = <String, List<ServiceModel>>{};
        for (final s in services) {
          grouped.putIfAbsent(s.category, () => []).add(s);
        }
        return AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: grouped.entries.map((entry) {
              return ExpansionTile(
                initiallyExpanded: entry.key == grouped.keys.first,
                title: Text(entry.key),
                subtitle: Text('${entry.value.length} services'),
                children: entry.value
                    .map(
                      (s) => ListTile(
                        title: Text(s.name),
                        subtitle: Text(AppFormatters.duration(s.durationMin)),
                        trailing: Text(
                          AppFormatters.pkr(s.price),
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                    )
                    .toList(),
              );
            }).toList(),
          ),
        );
      },
    );
  }
}

class _StaffSection extends ConsumerWidget {
  const _StaffSection({required this.bizId});

  final String bizId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final staffAsync = ref.watch(salonStaffProvider(bizId));
    return staffAsync.when(
      loading: () => const SizedBox(
        height: 120,
        child: LoadingStateView(itemCount: 1),
      ),
      error: (_, _) => ErrorStateView(
        message: 'Could not load staff.',
        onRetry: () => ref.invalidate(salonStaffProvider(bizId)),
      ),
      data: (staff) {
        if (staff.isEmpty) {
          return const AppCard(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('No team members listed yet'),
            ),
          );
        }
        return AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: staff
                .map(
                  (m) => ListTile(
                    leading: m.photoUrl != null && m.photoUrl!.isNotEmpty
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: CachedNetworkImage(
                              imageUrl: CloudinaryConfig.optimizedUrl(
                                m.photoUrl!,
                                width: 400,
                              ),
                              width: 42,
                              height: 42,
                              fit: BoxFit.cover,
                              placeholder: (_, _) =>
                                  SalonAvatar(name: m.name, size: 42),
                              errorWidget: (_, _, _) =>
                                  SalonAvatar(name: m.name, size: 42),
                              errorListener: (e) => debugPrint(
                                'Staff photo load failed (${m.photoUrl}): $e',
                              ),
                            ),
                          )
                        : SalonAvatar(name: m.name, size: 42),
                    title: Text(m.name),
                    subtitle: Text(
                      m.skills.isNotEmpty
                          ? '${m.role} · ${m.skills.join(', ')}'
                          : m.role,
                    ),
                  ),
                )
                .toList(),
          ),
        );
      },
    );
  }
}

class _ReviewsSection extends ConsumerWidget {
  const _ReviewsSection({required this.bizId});

  final String bizId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reviewsAsync = ref.watch(salonReviewsProvider(bizId));
    return reviewsAsync.when(
      loading: () => const SizedBox(
        height: 120,
        child: LoadingStateView(itemCount: 1),
      ),
      error: (_, _) => ErrorStateView(
        message: 'Could not load reviews.',
        onRetry: () => ref.invalidate(salonReviewsProvider(bizId)),
      ),
      data: (reviews) {
        if (reviews.isEmpty) {
          return const AppCard(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.rate_review_outlined, color: AppColors.gold),
              title: Text('No reviews yet'),
              subtitle: Text('Verified reviews appear after completed visits.'),
            ),
          );
        }
        return Column(
          children: reviews
              .map(
                (r) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              r.customerName.isNotEmpty
                                  ? r.customerName
                                  : 'Verified Guest',
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            Row(
                              children: List.generate(
                                5,
                                (i) => Icon(
                                  i < r.rating
                                      ? Icons.star_rounded
                                      : Icons.star_border_rounded,
                                  size: 16,
                                  color: AppColors.gold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (r.text.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(r.text),
                        ],
                        if (r.ownerReply != null &&
                            r.ownerReply!.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.purple.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'Owner reply: ${r.ownerReply!}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              )
              .toList(),
        );
      },
    );
  }
}
