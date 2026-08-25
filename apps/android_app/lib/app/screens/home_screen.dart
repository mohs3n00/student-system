import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:data/data.dart';
import 'package:ui_kit/ui_kit.dart';
import 'child_details_screen.dart';

final myChildrenProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final bootstrap = ref.watch(authBootstrapProvider);
  if (!bootstrap.isAuthenticated || bootstrap.role != 'parent') {
    return [];
  }
  final repository = ref.watch(parentAppRepositoryProvider);
  return repository.getAuthorizedChildren();
});

final selectedChildIndexProvider = StateProvider<int>((ref) => 0);

class ParentHomeScreen extends ConsumerWidget {
  const ParentHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final childrenAsync = ref.watch(myChildrenProvider);
    final selectedIndex = ref.watch(selectedChildIndexProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const HodoriLogo(
          size: 36,
          variant: LogoVariant.withTitle,
          title: 'حُضوري',
          subtitle: 'بوابة ولي الأمر',
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'تحديث البيانات',
            onPressed: () {
              ref.invalidate(myChildrenProvider);
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout_rounded),
            tooltip: 'تسجيل الخروج',
            onPressed: () async {
              final confirm = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('تسجيل الخروج'),
                  content: const Text('هل أنت متأكد من رغبتك في تسجيل الخروج من التطبيق؟'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('إلغاء'),
                    ),
                    ElevatedButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.error,
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('تسجيل الخروج'),
                    ),
                  ],
                ),
              );

              if (confirm == true) {
                await ref.read(authNotifierProvider.notifier).signOut();
              }
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: childrenAsync.when(
          loading: () => Padding(
            padding: AppSpacing.screenPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SkeletonLoader(width: 160, height: 28),
                const SizedBox(height: 16),
                const SkeletonLoader(height: 110),
                const SizedBox(height: 20),
                SkeletonLoader.dashboardMetrics(),
              ],
            ),
          ),
          error: (err, st) => ErrorState(
            message: 'تعذر تحميل بيانات الطلاب.',
            description: err.toString(),
            onRetry: () => ref.refresh(myChildrenProvider),
          ),
          data: (children) {
            if (children.isEmpty) {
              return EmptyState(
                message: 'لا يوجد طلاب مرتبطون بهذا الحساب.',
                description: 'يرجى التواصل مع إدارة المركز أو المعلم لربط حساب الطالب برقم هاتفك.',
                icon: Icons.family_restroom_rounded,
                actionLabel: 'تحديث',
                onAction: () => ref.refresh(myChildrenProvider),
              );
            }

            final safeIndex = selectedIndex < children.length ? selectedIndex : 0;
            final currentChild = children[safeIndex];
            final childId = currentChild['id'] as String;

            return RefreshIndicator(
              color: AppColors.primary,
              onRefresh: () async {
                ref.invalidate(myChildrenProvider);
                ref.invalidate(childOverviewProvider(childId));
                ref.invalidate(childAcademicProvider(childId));
                ref.invalidate(childAttendanceProvider(childId));
                ref.invalidate(childPaymentsProvider(childId));
                ref.invalidate(childSubscriptionsProvider(childId));
              },
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: AppSpacing.screenPadding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Multi-Child Selector (if more than 1)
                    if (children.length > 1) ...[
                      Text(
                        'الأبناء المسجلون',
                        style: AppTypography.caption.copyWith(color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 8),
                      ChildSelector(
                        children: children,
                        selectedIndex: safeIndex,
                        onChildSelected: (index) {
                          ref.read(selectedChildIndexProvider.notifier).state = index;
                        },
                      ),
                      const SizedBox(height: 20),
                    ],

                    // Student Primary Header Card
                    _StudentDashboardCard(
                      child: currentChild,
                      onTapDetails: () => context.push('/parent/child/$childId'),
                    ),
                    const SizedBox(height: 24),

                    // Quick Metrics & Summary Dashboard
                    _DashboardSummaries(childId: childId),
                    const SizedBox(height: 24),

                    // Navigation Category Cards
                    const SectionHeader(
                      title: 'الأقسام والتقارير',
                      subtitle: 'تفاصيل ومتابعة الطالب المباشرة',
                    ),
                    _CategoryGrid(childId: childId),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Primary student overview header card on dashboard
class _StudentDashboardCard extends StatelessWidget {
  const _StudentDashboardCard({
    required this.child,
    required this.onTapDetails,
  });

  final Map<String, dynamic> child;
  final VoidCallback onTapDetails;

  @override
  Widget build(BuildContext context) {
    final fullName = child['full_name'] as String? ?? 'اسم غير متوفر';
    final grade = child['grade'] as String? ?? 'الصف غير محدد';
    final school = child['school'] as String?;
    final status = child['status'] as String? ?? 'active';

    return Container(
      padding: const EdgeInsets.all(18.0),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.lgRadius,
        border: Border.all(color: AppColors.border, width: 1),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Avatar
              Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(
                  color: AppColors.primaryLight,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.person_rounded,
                  color: AppColors.primary,
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fullName,
                      style: AppTypography.cardTitle.copyWith(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [grade, if (school != null && school.isNotEmpty) school].join(' • '),
                      style: AppTypography.secondary.copyWith(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              StatusBadge.fromString(status),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: AppColors.border),
          const SizedBox(height: 12),
          InkWell(
            onTap: onTapDetails,
            borderRadius: AppRadius.smRadius,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'عرض الملف الكامل للطالب',
                    style: AppTypography.caption.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 14,
                    color: AppColors.primary,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dynamic summary metrics based on real database queries
class _DashboardSummaries extends ConsumerWidget {
  const _DashboardSummaries({required this.childId});
  final String childId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final attendanceAsync = ref.watch(childAttendanceProvider(childId));
    final academicAsync = ref.watch(childAcademicProvider(childId));
    final paymentsAsync = ref.watch(childPaymentsProvider(childId));

    // Calculate real attendance stats
    final (attendanceRateStr, attendanceSubtitle) = attendanceAsync.when(
      data: (records) {
        if (records.isEmpty) return ('—', 'لا توجد حصص مسجلة');
        final presentCount = records.where((r) => r['status'] == 'present').length;
        final total = records.length;
        final percentage = (presentCount / total * 100).round();
        return ('$percentage%', '$presentCount حضور من $total حصة');
      },
      loading: () => ('...', 'جاري الحساب'),
      error: (err, stack) => ('—', 'تعذر الحساب'),
    );

    // Calculate enrolled subjects count
    final (coursesCountStr, coursesSubtitle) = academicAsync.when(
      data: (enrollments) {
        if (enrollments.isEmpty) return ('0', 'لا توجد مواد مسجلة');
        final activeCount = enrollments.where((e) => e['status'] == 'active').length;
        return ('$activeCount', '$activeCount مادة دراسية نشطة');
      },
      loading: () => ('...', 'جاري التحميل'),
      error: (err, stack) => ('—', 'تعذر التحميل'),
    );

    // Calculate financial state
    final (paymentsCountStr, paymentsSubtitle) = paymentsAsync.when(
      data: (payments) {
        if (payments.isEmpty) return ('0 ج.م', 'لا توجد مدفوعات مسجلة');
        num totalPaid = 0;
        for (final p in payments) {
          totalPaid += (p['amount_paid'] as num? ?? 0);
        }
        return ('$totalPaid ج.م', 'إجمالي المسدد (${payments.length} عمليات)');
      },
      loading: () => ('...', 'جاري التحميل'),
      error: (err, stack) => ('—', 'تعذر التحميل'),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(
          title: 'ملخص المؤشرات',
          subtitle: 'نظرة سريعة على أداء وموقف الطالب',
        ),
        Row(
          children: [
            Expanded(
              child: MetricCard(
                title: 'نسبة الحضور',
                value: attendanceRateStr,
                subtitle: attendanceSubtitle,
                icon: Icons.calendar_month_rounded,
                iconColor: AppColors.primary,
                iconBackground: AppColors.primaryLight,
                onTap: () => context.push('/parent/child/$childId'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: MetricCard(
                title: 'المواد المسجلة',
                value: coursesCountStr,
                subtitle: coursesSubtitle,
                icon: Icons.menu_book_rounded,
                iconColor: AppColors.info,
                iconBackground: AppColors.infoBackground,
                onTap: () => context.push('/parent/child/$childId'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        MetricCard(
          title: 'المدفوعات والرسوم',
          value: paymentsCountStr,
          subtitle: paymentsSubtitle,
          icon: Icons.account_balance_wallet_rounded,
          iconColor: AppColors.success,
          iconBackground: AppColors.successBackground,
          onTap: () => context.push('/parent/child/$childId'),
        ),
      ],
    );
  }
}

/// Category grid with direct links to child details tabs
class _CategoryGrid extends StatelessWidget {
  const _CategoryGrid({required this.childId});
  final String childId;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _CategoryRow(
          title: 'البيانات الأساسية',
          subtitle: 'المرحلة، المدرسة، والحالة الأكاديمية',
          icon: Icons.badge_outlined,
          onTap: () => context.push('/parent/child/$childId'),
        ),
        const SizedBox(height: 8),
        _CategoryRow(
          title: 'البيانات الدراسية',
          subtitle: 'المواد، المجموعات، ومواعيد الحصص',
          icon: Icons.school_outlined,
          onTap: () => context.push('/parent/child/$childId'),
        ),
        const SizedBox(height: 8),
        _CategoryRow(
          title: 'الحضور والغياب',
          subtitle: 'سجل الحضور اليومي وتفاصيل الغياب',
          icon: Icons.event_available_outlined,
          onTap: () => context.push('/parent/child/$childId'),
        ),
        const SizedBox(height: 8),
        _CategoryRow(
          title: 'المدفوعات / الاشتراكات',
          subtitle: 'الاشتراكات الشهرية وسندات السداد',
          icon: Icons.receipt_long_outlined,
          onTap: () => context.push('/parent/child/$childId'),
        ),
      ],
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.mdRadius,
        border: Border.all(color: AppColors.border, width: 1),
      ),
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
        leading: Container(
          width: 40,
          height: 40,
          decoration: const BoxDecoration(
            color: AppColors.surfaceMuted,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: AppColors.textPrimary, size: 20),
        ),
        title: Text(title, style: AppTypography.cardTitle.copyWith(fontSize: 14)),
        subtitle: Text(
          subtitle,
          style: AppTypography.caption.copyWith(color: AppColors.textSecondary),
        ),
        trailing: const Icon(
          Icons.arrow_forward_ios_rounded,
          size: 14,
          color: AppColors.textMuted,
        ),
      ),
    );
  }
}
