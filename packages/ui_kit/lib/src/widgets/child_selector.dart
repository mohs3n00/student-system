import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_typography.dart';

/// Interactive child selector for switching between authorized children.
class ChildSelector extends StatelessWidget {
  const ChildSelector({
    super.key,
    required this.children,
    required this.selectedIndex,
    required this.onChildSelected,
  });

  final List<Map<String, dynamic>> children;
  final int selectedIndex;
  final ValueChanged<int> onChildSelected;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();

    // If only one child, render compact identification pill
    if (children.length == 1) {
      final child = children.first;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 8.0),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: AppRadius.fullRadius,
          border: Border.all(color: AppColors.border, width: 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: const BoxDecoration(
                color: AppColors.primaryLight,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.person_rounded, size: 14, color: AppColors.primary),
            ),
            const SizedBox(width: 8),
            Text(
              child['full_name'] ?? 'الطالب',
              style: AppTypography.cardTitle.copyWith(fontSize: 13),
            ),
            if (child['grade'] != null) ...[
              const SizedBox(width: 6),
              Text(
                '• ${child['grade']}',
                style: AppTypography.caption.copyWith(color: AppColors.textSecondary),
              ),
            ],
          ],
        ),
      );
    }

    // Multiple children: elegant horizontal selector bar
    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: children.length,
        separatorBuilder: (context, index) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final child = children[index];
          final isSelected = index == selectedIndex;

          return InkWell(
            onTap: () => onChildSelected(index),
            borderRadius: AppRadius.fullRadius,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeInOut,
              padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 8.0),
              decoration: BoxDecoration(
                color: isSelected ? AppColors.primary : AppColors.surface,
                borderRadius: AppRadius.fullRadius,
                border: Border.all(
                  color: isSelected ? AppColors.primary : AppColors.border,
                  width: 1,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.25),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : const [],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: isSelected
                          ? Colors.white.withValues(alpha: 0.2)
                          : AppColors.surfaceMuted,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.person_rounded,
                      size: 16,
                      color: isSelected ? Colors.white : AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    child['full_name'] ?? 'طالب ${index + 1}',
                    style: AppTypography.cardTitle.copyWith(
                      fontSize: 13,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                      color: isSelected ? Colors.white : AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
