import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/accent_tile.dart';

class OwnerManageTab extends StatelessWidget {
  const OwnerManageTab({super.key});

  static const _tiles = [
    (
      title: 'Services',
      icon: Icons.design_services_outlined,
      color: AppColors.pink,
    ),
    (
      title: 'Staff',
      icon: Icons.badge_outlined,
      color: AppColors.purple,
    ),
    (
      title: 'Chairs & Rooms',
      icon: Icons.chair_alt_outlined,
      color: AppColors.teal,
    ),
    (
      title: 'Customers',
      icon: Icons.people_outline_rounded,
      color: AppColors.blue,
    ),
    (
      title: 'Inventory',
      icon: Icons.inventory_2_outlined,
      color: AppColors.gold,
    ),
    (
      title: 'Expenses',
      icon: Icons.receipt_long_outlined,
      color: AppColors.coral,
    ),
    (
      title: 'Payments',
      icon: Icons.payments_outlined,
      color: AppColors.green,
    ),
    (
      title: 'Reports',
      icon: Icons.bar_chart_rounded,
      color: AppColors.blue,
    ),
    (
      title: 'Reviews',
      icon: Icons.star_outline_rounded,
      color: AppColors.gold,
    ),
    (
      title: 'Messages',
      icon: Icons.chat_bubble_outline_rounded,
      color: AppColors.teal,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Manage Salon')),
      body: GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 0.94,
        ),
        itemCount: _tiles.length,
        itemBuilder: (context, index) {
          final tile = _tiles[index];
          return AccentTile(
            title: tile.title,
            icon: tile.icon,
            accentColor: tile.color,
            onTap: () {
              switch (tile.title) {
                case 'Services':
                  context.push('/owner/manage/services');
                case 'Staff':
                  context.push('/owner/manage/staff');
                case 'Chairs & Rooms':
                  context.push('/owner/manage/resources');
                case 'Messages':
                  context.push('/owner/messages');
                default:
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        '${tile.title} management unlocks in Phases 6–8.',
                      ),
                    ),
                  );
              }
            },
          );
        },
      ),
    );
  }
}
