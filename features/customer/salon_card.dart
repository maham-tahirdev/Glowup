import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../core/config/cloudinary_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/salon_avatar.dart';
import '../../core/widgets/status_chip.dart';
import '../../data/models/salon_model.dart';

/// Reusable salon discovery card with real rating, open status, and distance/area.
class SalonCard extends StatelessWidget {
  const SalonCard({
    super.key,
    required this.salon,
    required this.onTap,
    this.distanceKm,
    this.startingPrice,
    this.isFavorite = false,
    this.onToggleFavorite,
  });

  final SalonModel salon;
  final VoidCallback onTap;
  final double? distanceKm;
  final int? startingPrice;
  final bool isFavorite;
  final VoidCallback? onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    final openNow = salon.isOpenAt(DateTime.now());
    final ratingText = salon.ratingCount > 0
        ? '${salon.ratingAvg.toStringAsFixed(1)} (${salon.ratingCount})'
        : 'New';
    final locationLabel = distanceKm != null
        ? '${distanceKm!.toStringAsFixed(1)} km · ${salon.area}'
        : salon.area;

    return AppCard(
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SalonThumb(name: salon.name, coverUrl: salon.coverUrl),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        salon.name,
                        style: Theme.of(context).textTheme.titleMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const Icon(
                      Icons.star_rounded,
                      size: 16,
                      color: AppColors.gold,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      ratingText,
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  '${salon.subtype.isNotEmpty ? salon.subtype : salon.category.label} · $locationLabel',
                  style: Theme.of(context).textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (startingPrice != null)
                      StatusChip(
                        label: 'From ${AppFormatters.pkr(startingPrice!)}',
                        tone: StatusTone.brand,
                      ),
                    if (openNow != null)
                      StatusChip(
                        label: openNow ? 'Open' : 'Closed',
                        tone: openNow ? StatusTone.success : StatusTone.neutral,
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (onToggleFavorite != null)
            IconButton(
              onPressed: onToggleFavorite,
              icon: Icon(
                isFavorite
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                color: isFavorite ? AppColors.pink : null,
              ),
              tooltip: isFavorite ? 'Remove favorite' : 'Add favorite',
            ),
        ],
      ),
    );
  }
}

class _SalonThumb extends StatelessWidget {
  const _SalonThumb({required this.name, required this.coverUrl});

  final String name;
  final String? coverUrl;

  @override
  Widget build(BuildContext context) {
    if (coverUrl != null && coverUrl!.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: CachedNetworkImage(
          imageUrl: CloudinaryConfig.optimizedUrl(coverUrl!, width: 400),
          width: 64,
          height: 64,
          fit: BoxFit.cover,
          placeholder: (_, _) => SalonAvatar(name: name, size: 64),
          errorWidget: (_, _, _) => SalonAvatar(name: name, size: 64),
          errorListener: (e) =>
              debugPrint('SalonCard image load failed ($coverUrl): $e'),
        ),
      );
    }
    return SalonAvatar(name: name, size: 64);
  }
}
