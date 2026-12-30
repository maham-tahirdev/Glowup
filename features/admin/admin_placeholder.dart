import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/app_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_card.dart';
import '../../data/repositories/auth_repository.dart';
import '../auth/debug_seed_sheet.dart';

/// Minimal Platform Admin console (full verification & moderation in Phase 9).
class AdminPlaceholderScreen extends ConsumerWidget {
  const AdminPlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentUserProfileProvider).valueOrNull;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Platform Admin'),
        actions: [
          TextButton.icon(
            onPressed: () => ref.read(authRepositoryProvider).signOut(),
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Logout'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppCard(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.purple.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.admin_panel_settings_outlined,
                  color: AppColors.purple,
                ),
              ),
              title: const Text('Overview'),
              subtitle: Text(
                profile != null && profile.email.isNotEmpty
                    ? '${profile.email} · Verification queue and moderation tools arrive in Phase 9.'
                    : 'Verification queue and moderation tools arrive in Phase 9.',
              ),
            ),
          ),
          if (kDebugMode) ...[
            const SizedBox(height: 12),
            AppCard(
              onTap: () => showDebugSeedSheet(context),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.teal.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.build_outlined,
                    color: AppColors.teal,
                  ),
                ),
                title: const Text('Developer Tools'),
                subtitle: const Text('Seed v1 Data / Remove Seed Data'),
                trailing: const Icon(Icons.chevron_right_rounded),
              ),
            ),
          ],
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: () => ref.read(authRepositoryProvider).signOut(),
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Logout'),
          ),
        ],
      ),
    );
  }
}
