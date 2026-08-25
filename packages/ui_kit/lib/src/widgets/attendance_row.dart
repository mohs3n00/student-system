import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_typography.dart';
import 'status_badge.dart';

/// Structured attendance record row for chronological attendance history.
class AttendanceRow extends StatelessWidget {
  const AttendanceRow({
    super.key,
    required this.dateStr,
    required this.status,
    this.courseName,
    this.groupName,
    this.timeStr,
  });

  final String dateStr;
  final String status;
  final String? courseName;
  final String? groupName;
  final String? timeStr;

  @override
  Widget build(BuildContext context) {
    final isPresent = status.toLowerCase() == 'present' || status == 'حاضر';

    return Container(
      margin: const EdgeInsets.only(bottom: 8.0),
      padding: const EdgeInsets.all(12.0),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.mdRadius,
        border: Border.all(color: AppColors.border, width: 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: isPresent ? AppColors.successBackground : AppColors.errorBackground,
              shape: BoxShape.circle,
            ),
            child: Icon(
              isPresent ? Icons.check_rounded : Icons.close_rounded,
              color: isPresent ? AppColors.success : AppColors.error,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  courseName ?? 'حصة دراسية',
                  style: AppTypography.cardTitle.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    dateStr,
                    if (groupName != null && groupName!.isNotEmpty) groupName,
                    if (timeStr != null && timeStr!.isNotEmpty) timeStr,
                  ].join(' • '),
                  style: AppTypography.caption.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          StatusBadge.fromString(status),
        ],
      ),
    );
  }
}
