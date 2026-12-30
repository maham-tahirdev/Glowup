import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/user_role.dart';

/// Role selector used on Sign Up (never exposes admin).
class RoleSelectWidget extends StatelessWidget {
  const RoleSelectWidget({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final UserRole selected;
  final ValueChanged<UserRole> onChanged;

  @override
  Widget build(BuildContext context) {
    final roles = UserRole.selectableRoles;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Account type',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 10),
        Row(
          children: roles.map((role) {
            final isSelected = role == selected;
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: role == roles.last ? 0 : 8),
                child: InkWell(
                  onTap: () => onChanged(role),
                  borderRadius: BorderRadius.circular(16),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 8,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.pink.withValues(alpha: 0.12)
                          : Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isSelected
                            ? AppColors.pink
                            : Theme.of(context).colorScheme.outline,
                        width: isSelected ? 1.6 : 1,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          role.icon,
                          color: isSelected
                              ? AppColors.pink
                              : Theme.of(context).colorScheme.secondary,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          role.label,
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                color: isSelected ? AppColors.pink : null,
                                fontWeight: isSelected
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                              ),
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}
