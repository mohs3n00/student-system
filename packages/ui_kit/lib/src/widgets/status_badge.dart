import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_typography.dart';

enum StatusType {
  present,
  absent,
  paid,
  due,
  overdue,
  active,
  inactive,
  noData,
}

/// Unified StatusBadge with icon, color, label, and clean border tint.
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.type,
    this.customLabel,
  });

  final StatusType type;
  final String? customLabel;

  /// Factory helper to build from arbitrary string status safely
  factory StatusBadge.fromString(String? rawStatus) {
    if (rawStatus == null) return const StatusBadge(type: StatusType.noData);
    final s = rawStatus.toLowerCase().trim();
    if (s == 'present' || s == 'حاضر') return const StatusBadge(type: StatusType.present);
    if (s == 'absent' || s == 'غائب') return const StatusBadge(type: StatusType.absent);
    if (s == 'paid' || s == 'مدفوع') return const StatusBadge(type: StatusType.paid);
    if (s == 'due' || s == 'مستحق') return const StatusBadge(type: StatusType.due);
    if (s == 'overdue' || s == 'متأخر') return const StatusBadge(type: StatusType.overdue);
    if (s == 'active' || s == 'نشط' || s == 'مستمر') return const StatusBadge(type: StatusType.active);
    if (s == 'inactive' || s == 'غير نشط' || s == 'متوقف') return const StatusBadge(type: StatusType.inactive);
    return StatusBadge(type: StatusType.noData, customLabel: rawStatus);
  }

  @override
  Widget build(BuildContext context) {
    final (label, icon, bg, border, fg) = switch (type) {
      StatusType.present => (
          customLabel ?? 'حاضر',
          Icons.check_circle_rounded,
          AppColors.successBackground,
          AppColors.successBorder,
          AppColors.successText,
        ),
      StatusType.absent => (
          customLabel ?? 'غائب',
          Icons.cancel_rounded,
          AppColors.errorBackground,
          AppColors.errorBorder,
          AppColors.errorText,
        ),
      StatusType.paid => (
          customLabel ?? 'مدفوع',
          Icons.check_circle_outline_rounded,
          AppColors.successBackground,
          AppColors.successBorder,
          AppColors.successText,
        ),
      StatusType.due => (
          customLabel ?? 'مستحق',
          Icons.schedule_rounded,
          AppColors.warningBackground,
          AppColors.warningBorder,
          AppColors.warningText,
        ),
      StatusType.overdue => (
          customLabel ?? 'متأخر',
          Icons.error_outline_rounded,
          AppColors.errorBackground,
          AppColors.errorBorder,
          AppColors.errorText,
        ),
      StatusType.active => (
          customLabel ?? 'نشط',
          Icons.fiber_manual_record_rounded,
          AppColors.successBackground,
          AppColors.successBorder,
          AppColors.successText,
        ),
      StatusType.inactive => (
          customLabel ?? 'غير نشط',
          Icons.pause_circle_outline_rounded,
          AppColors.surfaceMuted,
          AppColors.border,
          AppColors.textSecondary,
        ),
      StatusType.noData => (
          customLabel ?? 'غير محدد',
          Icons.help_outline_rounded,
          AppColors.surfaceMuted,
          AppColors.border,
          AppColors.textMuted,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 4.0),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadius.fullRadius,
        border: Border.all(color: border, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, size: 14.0, color: fg),
          const SizedBox(width: 5.0),
          Text(
            label,
            style: AppTypography.badge.copyWith(color: fg),
          ),
        ],
      ),
    );
  }
}
