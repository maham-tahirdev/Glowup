import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/app_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/salon_avatar.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/message_repository.dart';
import '../auth/debug_seed_sheet.dart';

class CustomerProfileTab extends ConsumerWidget {
  const CustomerProfileTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentUserProfileProvider).valueOrNull;
    final displayName = profile?.name.isNotEmpty == true
        ? profile!.name
        : 'GlowUp Guest';
    final email = profile?.email ?? '';
    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;
    final unreadMessages = ref.watch(customerUnreadMessagesCountProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppCard(
            child: GestureDetector(
              onLongPress:
                  kDebugMode ? () => showDebugSeedSheet(context) : null,
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: SalonAvatar(name: displayName, size: 54),
                title: Text(displayName),
                subtitle: Text('$email · Customer'),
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
                    icon: Icons.favorite_border_rounded,
                    color: AppColors.pink,
                  ),
                  title: const Text('Favorites'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/customer/favorites'),
                ),
                const Divider(),
                ListTile(
                  leading: _TintedIcon(
                    icon: Icons.card_giftcard_rounded,
                    color: AppColors.gold,
                  ),
                  title: const Text('Loyalty Wallet'),
                  subtitle: const Text('320 points'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {},
                ),
                const Divider(),
                ListTile(
                  leading: _TintedIcon(
                    icon: Icons.chat_bubble_outline_rounded,
                    color: AppColors.teal,
                  ),
                  title: const Text('Messages'),
                  subtitle: unreadMessages > 0
                      ? Text('$unreadMessages unread')
                      : null,
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/customer/messages'),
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
