import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Gradient + initial placeholder tile for salons before Cloudinary URLs exist.
class SalonAvatar extends StatelessWidget {
  const SalonAvatar({
    super.key,
    required this.name,
    this.size = 56,
    this.borderRadius = 16,
  });

  final String name;
  final double size;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : 'G';
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: AppColors.brandGradient,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: Theme.of(context).textTheme.headlineMedium?.copyWith(
          color: AppColors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
