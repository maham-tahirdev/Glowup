import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/app_state.dart';
import '../../core/config/cloudinary_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/salon_avatar.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/business_repository.dart';
import '../auth/debug_seed_sheet.dart';

class OwnerProfileTab extends ConsumerWidget {
  const OwnerProfileTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentUserProfileProvider).valueOrNull;
    final business = ref.watch(ownerBusinessProvider).valueOrNull;
    final displayName = profile?.name.isNotEmpty == true
        ? profile!.name
        : 'Salon Owner';
    final bizName = business?.name.isNotEmpty == true
        ? business!.name
        : 'My Salon';
    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;

    return Scaffold(
      appBar: AppBar(title: const Text('Business Profile')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppCard(
            child: GestureDetector(
              onLongPress:
                  kDebugMode ? () => showDebugSeedSheet(context) : null,
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: business?.coverUrl != null &&
                        business!.coverUrl!.isNotEmpty
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: CachedNetworkImage(
                          imageUrl: CloudinaryConfig.optimizedUrl(
                            business.coverUrl!,
                            width: 400,
                          ),
                          width: 54,
                          height: 54,
                          fit: BoxFit.cover,
                          placeholder: (_, _) =>
                              SalonAvatar(name: bizName, size: 54),
                          errorWidget: (_, _, _) =>
                              SalonAvatar(name: bizName, size: 54),
                          errorListener: (e) => debugPrint(
                            'Owner cover load failed (${business.coverUrl}): $e',
                          ),
                        ),
                      )
                    : SalonAvatar(name: bizName, size: 54),
                title: Text(bizName),
                subtitle: Text('Owner: $displayName'),
                trailing: IconButton(
                  onPressed: () => context.push('/owner/profile/edit'),
                  icon: const Icon(Icons.edit_outlined),
                  tooltip: 'Edit Business Profile',
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: _TintedIcon(
                    icon: Icons.storefront_outlined,
                    color: AppColors.gold,
                  ),
                  title: const Text('Edit Business Profile & Photos'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/owner/profile/edit'),
                ),
                const Divider(),
                ExpansionTile(
                  leading: _TintedIcon(
                    icon: Icons.access_time_rounded,
                    color: AppColors.teal,
                  ),
                  title: const Text('Business Hours'),
                  children: [
                    ListTile(
                      title: const Text('Mon – Fri'),
                      trailing: Text(business?.hours['monFri'] ?? '—'),
                    ),
                    ListTile(
                      title: const Text('Sat – Sun'),
                      trailing: Text(business?.hours['satSun'] ?? '—'),
                    ),
                  ],
                ),
                const Divider(),
                ListTile(
                  leading: _TintedIcon(
                    icon: Icons.qr_code_2_rounded,
                    color: AppColors.pink,
                  ),
                  title: const Text('Salon QR & Booking Link'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {},
                ),
                const Divider(),
                ListTile(
                  leading: _TintedIcon(
                    icon: Icons.admin_panel_settings_outlined,
                    color: AppColors.blue,
                  ),
                  title: const Text('Staff Permissions'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {},
                ),
                if (business != null) ...[
                  const Divider(),
                  SwitchListTile(
                    secondary: _TintedIcon(
                      icon: Icons.phone_android_rounded,
                      color: AppColors.teal,
                    ),
                    title: const Text('Staff uses the app'),
                    subtitle: const Text(
                      'When on, staff manage Start/Pause/Complete themselves',
                    ),
                    value: business.staffUsesApp,
                    onChanged: (v) => ref
                        .read(businessRepositoryProvider)
                        .updateStaffUsesApp(bizId: business.id, staffUsesApp: v),
                  ),
                ],
                const Divider(),
                SwitchListTile(
                  secondary: _TintedIcon(
                    icon: Icons.dark_mode_outlined,
                    color: AppColors.purple,
                  ),
                  title: const Text('Dark Mode'),
                  value: isDark,
                  onChanged: (_) =>
                      ref.read(themeModeProvider.notifier).toggle(),
                ),
                const Divider(),
                ListTile(
                  leading: _TintedIcon(
                    icon: Icons.logout_rounded,
                    color: AppColors.coral,
                  ),
                  title: const Text('Sign Out'),
                  onTap: () => ref.read(authRepositoryProvider).signOut(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TintedIcon extends StatelessWidget {
  const _TintedIcon({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Icon(icon, color: color, size: 20),
    );
  }
}
