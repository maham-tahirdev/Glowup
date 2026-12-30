import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/app_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/accent_tile.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/salon_avatar.dart';
import '../../data/repositories/auth_repository.dart';

class StaffProfileTab extends ConsumerWidget {
  const StaffProfileTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentUserProfileProvider).valueOrNull;
    final business = ref.watch(staffBusinessProvider).valueOrNull;
    final staffMember = ref.watch(currentStaffMemberProvider);

    final displayName = profile?.name.isNotEmpty == true
        ? profile!.name
        : 'Salon Staff';
    final roleTitle = staffMember?.role ?? 'Stylist';
    final bizLabel = business != null ? ' · ${business.name}' : '';
    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;

    return Scaffold(
      appBar: AppBar(title: const Text('Staff Profile')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppCard(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: SalonAvatar(name: displayName, size: 54),
              title: Text(displayName),
              subtitle: Text('$roleTitle$bizLabel'),
            ),
          ),
          const SizedBox(height: 16),
          StatCard(
            label: 'Commission This Month',
            value: AppFormatters.pkr(0),
            icon: Icons.payments_outlined,
            accentColor: AppColors.green,
          ),
          const SizedBox(height: 16),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: _TintedIcon(
                    icon: Icons.event_available_outlined,
                    color: AppColors.teal,
                  ),
                  title: const Text('Availability Request'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {},
                ),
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
