import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui_kit/ui_kit.dart';
import '../providers/admin_providers.dart';

class AdminAnalyticsTab extends ConsumerWidget {
  const AdminAnalyticsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final metricsAsync = ref.watch(adminMetricsProvider);
    final teachersAsync = ref.watch(adminTeachersProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async {
            ref.invalidate(adminMetricsProvider);
            ref.invalidate(adminTeachersProvider);
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: AppSpacing.screenPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeader(
                  title: 'التحليلات والمؤشرات التشغيلية',
                  subtitle: 'متابعة أداء الفصول ونسب الحضور على مستوى المركز',
                ),
                const SizedBox(height: 16),

                // Metrics Analysis
                metricsAsync.when(
                  data: (m) {
                    final totalAttendance = m['total_attendance'] as int? ?? 0;
                    final presentAttendance = m['present_attendance'] as int? ?? 0;
                    final totalTeachers = m['total_teachers'] as int? ?? 0;
                    final activeTeachers = m['active_teachers'] as int? ?? 0;
                    final totalStudents = m['total_students'] as int? ?? 0;
                    final totalGroups = m['total_groups'] as int? ?? 0;

                    final attendanceRate = totalAttendance > 0
                        ? ((presentAttendance / totalAttendance) * 100).round()
                        : 100;

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Rates Cards
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: AppRadius.lgRadius,
                            border: Border.all(color: AppColors.border),
                            boxShadow: AppShadows.card,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('معدل الحضور العام', style: AppTypography.cardTitle),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text('$attendanceRate%', style: AppTypography.metricLarge.copyWith(color: AppColors.primary)),
                                  Text('$presentAttendance حضور من إجمالي $totalAttendance', style: AppTypography.caption),
                                ],
                              ),
                              const SizedBox(height: 8),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: totalAttendance > 0 ? (presentAttendance / totalAttendance) : 0,
                                  backgroundColor: AppColors.surfaceMuted,
                                  valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
                                  minHeight: 8,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Center Operations Summary Card
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: AppRadius.lgRadius,
                            border: Border.all(color: AppColors.border),
                            boxShadow: AppShadows.card,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('مؤشرات الكثافة التشغيلية', style: AppTypography.cardTitle),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: _MiniAnalyticsTile(
                                      label: 'نسبة المعلمين النشطين',
                                      value: '$activeTeachers / $totalTeachers',
                                      icon: Icons.groups_rounded,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: _MiniAnalyticsTile(
                                      label: 'متوسط الطلاب بالمجموعة',
                                      value: totalGroups > 0 ? (totalStudents / totalGroups).toStringAsFixed(1) : '0',
                                      icon: Icons.class_rounded,
                                      color: AppColors.info,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),

                        // Teachers Workload Breakdown
                        const SectionHeader(
                          title: 'توزيع الطلاب والمجموعات على المعلمين',
                          subtitle: 'حجم العمل الفعلي لكل معلم',
                        ),
                        const SizedBox(height: 12),

                        teachersAsync.when(
                          data: (teachers) {
                            if (teachers.isEmpty) {
                              return const EmptyState(
                                icon: Icons.person_outline,
                                message: 'لا يوجد معلمون مسجلون حالياً',
                                description: 'أضف معلماً لعرض مؤشرات الأداء الخاصة به.',
                              );
                            }

                            return Column(
                              children: teachers.map((t) {
                                final name = t['full_name'] as String? ?? t['display_name'] ?? 'معلم';
                                final studentCount = t['student_count'] as int? ?? 0;
                                final groupCount = t['group_count'] as int? ?? 0;
                                final courseCount = t['course_count'] as int? ?? 0;
                                final isActive = t['is_active'] == true;

                                return Container(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: AppColors.surface,
                                    borderRadius: AppRadius.mdRadius,
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  child: Row(
                                    children: [
                                      CircleAvatar(
                                        backgroundColor: isActive ? AppColors.primaryLight : AppColors.surfaceMuted,
                                        child: Icon(Icons.person_rounded, color: isActive ? AppColors.primary : AppColors.textMuted),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(name, style: AppTypography.cardTitle.copyWith(fontSize: 14)),
                                            const SizedBox(height: 2),
                                            Text(
                                              '$courseCount مواد • $groupCount مجموعات',
                                              style: AppTypography.caption.copyWith(color: AppColors.textSecondary),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: AppColors.primaryLight,
                                          borderRadius: AppRadius.fullRadius,
                                        ),
                                        child: Text(
                                          '$studentCount طالب',
                                          style: AppTypography.caption.copyWith(
                                            color: AppColors.primary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                            );
                          },
                          loading: () => const SkeletonLoader(height: 80),
                          error: (err, _) => Text('تعذر تحميل بيانات المعلمين: $err'),
                        ),
                      ],
                    );
                  },
                  loading: () => Column(
                    children: const [
                      SkeletonLoader(height: 120),
                      SizedBox(height: 16),
                      SkeletonLoader(height: 120),
                    ],
                  ),
                  error: (err, _) => ErrorState(
                    message: 'تعذر تحميل الإحصائيات',
                    description: err.toString(),
                    onRetry: () => ref.refresh(adminMetricsProvider),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniAnalyticsTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _MiniAnalyticsTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: AppRadius.mdRadius,
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: AppTypography.caption.copyWith(color: AppColors.textSecondary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(value, style: AppTypography.cardTitle.copyWith(fontWeight: FontWeight.w700, fontSize: 16, color: color)),
        ],
      ),
    );
  }
}
