import 'package:flutter/material.dart';

/// Application user roles matching Firestore `users/{uid}.role`.
enum UserRole {
  customer(
    key: 'customer',
    label: 'Customer',
    subtitle: 'Discover salons, book slots & track live queues',
    icon: Icons.person_outline_rounded,
  ),
  owner(
    key: 'owner',
    label: 'Salon Owner',
    subtitle: 'Manage bookings, live board, staff & revenue',
    icon: Icons.storefront_outlined,
  ),
  staff(
    key: 'staff',
    label: 'Salon Staff',
    subtitle: 'View shifts, assigned visits & commissions',
    icon: Icons.content_cut_rounded,
  ),
  admin(
    key: 'admin',
    label: 'Admin',
    subtitle: 'Platform verification & moderation',
    icon: Icons.admin_panel_settings_outlined,
  );

  const UserRole({
    required this.key,
    required this.label,
    required this.subtitle,
    required this.icon,
  });

  final String key;
  final String label;
  final String subtitle;
  final IconData icon;

  /// Roles available for self-service sign-up / login selection.
  /// Admin can never be self-assigned.
  static List<UserRole> get selectableRoles => const [customer, owner, staff];

  static UserRole fromKey(String? key) {
    return UserRole.values.firstWhere(
      (r) => r.key == key,
      orElse: () => UserRole.customer,
    );
  }
}
