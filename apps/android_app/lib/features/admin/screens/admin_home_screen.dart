import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui_kit/ui_kit.dart';
import 'package:data/data.dart';
import '../providers/admin_providers.dart';
import 'admin_teachers_screen.dart';
import 'admin_create_teacher_screen.dart';
import 'admin_students_tab.dart';
import 'admin_analytics_tab.dart';
import 'admin_groups_screen.dart';
import 'admin_parents_screen.dart';

class AdminHomeScreen extends ConsumerStatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  ConsumerState<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends ConsumerState<AdminHomeScreen> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const HodoriLogo(
          size: 32,
          variant: LogoVariant.withTitle,
          title: 'حُضوري',
          subtitle: 'لوحة الإدارة المركزية',
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'تحديث',
            onPressed: () {
              ref.invalidate(adminMetricsProvider);
              ref.invalidate(adminTeachersProvider);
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
                  content: const Text('هل أنت متأكد من رغبتك في تسجيل الخروج من حساب الإدارة؟'),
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
      body: IndexedStack(
        index: _currentIndex,
        children: [
          _buildDashboardTab(context),
          const AdminTeachersScreen(),
          const AdminStudentsTab(),
          const AdminAnalyticsTab(),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.border, width: 1)),
        ),
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: (index) => setState(() => _currentIndex = index),
          backgroundColor: AppColors.surface,
          selectedItemColor: AppColors.primary,
          unselectedItemColor: AppColors.textSecondary,
          selectedLabelStyle: AppTypography.caption.copyWith(fontWeight: FontWeight.w700),
          unselectedLabelStyle: AppTypography.caption,
          type: BottomNavigationBarType.fixed,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.dashboard_rounded),
              label: 'الرئيسية',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.people_alt_rounded),
              label: 'المدرسون',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.school_rounded),
              label: 'الطلاب',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.analytics_rounded),
              label: 'الإحصائيات',
            ),
          ],
        ),
      ),
      floatingActionButton: _currentIndex == 1
          ? FloatingActionButton.extended(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AdminCreateTeacherScreen()),
                );
              },
              backgroundColor: AppColors.primary,
              icon: const Icon(Icons.person_add_rounded, color: Colors.white),
              label: Text('إضافة مدرس', style: AppTypography.button.copyWith(fontSize: 13)),
            )
          : null,
    );
  }

  Widget _buildDashboardTab(BuildContext context) {
    final metricsAsync = ref.watch(adminMetricsProvider);

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () async {
        ref.invalidate(adminMetricsProvider);
      },
      child: ListView(
        padding: AppSpacing.screenPadding,
        children: [
          // Header Welcome Card
          Container(
            padding: const EdgeInsets.all(18.0),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.primaryDark, AppColors.primary],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: AppRadius.lgRadius,
              boxShadow: AppShadows.elevated,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'مرحباً بك 👋',
                      style: AppTypography.caption.copyWith(color: Colors.white70, fontSize: 13),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: AppRadius.fullRadius,
                      ),
                      child: Text(
                        'إدارة المنظومة',
                        style: AppTypography.caption.copyWith(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 11),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'مسؤول النظام المركزي',
                  style: AppTypography.pageTitle.copyWith(color: Colors.white, fontSize: 18),
                ),
                const SizedBox(height: 6),
                Text(
                  'لوحة المتابعة التشغيلية لجميع الفصول والمدرسين والطلاب داخل المركز.',
                  style: AppTypography.secondary.copyWith(color: Colors.white.withOpacity(0.9), fontSize: 12.5),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          const SectionHeader(
            title: 'المؤشرات التشغيلية للمنظومة',
            subtitle: 'بيانات حية مباشرة من قاعدة البيانات',
          ),
          const SizedBox(height: 12),

          metricsAsync.when(
            data: (metrics) {
              return Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: MetricCard(
                          title: 'إجمالي المدرسين',
                          value: '${metrics['total_teachers'] ?? 0}',
                          subtitle: '${metrics['active_teachers'] ?? 0} نشط • ${metrics['suspended_teachers'] ?? 0} موقوف',
                          icon: Icons.groups_rounded,
                          iconColor: AppColors.primary,
                          iconBackground: AppColors.primaryLight,
                          onTap: () => setState(() => _currentIndex = 1),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: MetricCard(
                          title: 'إجمالي الطلاب',
                          value: '${metrics['total_students'] ?? 0}',
                          subtitle: '${metrics['active_students'] ?? 0} طالب نشط',
                          icon: Icons.school_rounded,
                          iconColor: AppColors.info,
                          iconBackground: AppColors.infoBackground,
                          onTap: () => setState(() => _currentIndex = 2),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: MetricCard(
                          title: 'المجموعات والكورسات',
                          value: '${metrics['total_groups'] ?? 0} / ${metrics['total_courses'] ?? 0}',
                          subtitle: '${metrics['total_groups'] ?? 0} مجموعة • ${metrics['total_courses'] ?? 0} مادة',
                          icon: Icons.menu_book_rounded,
                          iconColor: Colors.purple,
                          iconBackground: Colors.purple.withOpacity(0.1),
                          onTap: () {
                            Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) => const AdminGroupsScreen(),
                            ));
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: MetricCard(
                          title: 'أولياء الأمور',
                          value: '${metrics['total_parents'] ?? 0}',
                          subtitle: 'حسابات مسجلة',
                          icon: Icons.family_restroom_rounded,
                          iconColor: Colors.orange,
                          iconBackground: Colors.orange.withOpacity(0.1),
                          onTap: () {
                            Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) => const AdminParentsScreen(),
                            ));
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: MetricCard(
                          title: 'سجلات الحضور',
                          value: '${metrics['total_attendance'] ?? 0}',
                          subtitle: '${metrics['present_attendance'] ?? 0} حضور مسجل',
                          icon: Icons.event_available_rounded,
                          iconColor: AppColors.success,
                          iconBackground: AppColors.successBackground,
                          onTap: () => setState(() => _currentIndex = 3),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: MetricCard(
                          title: 'متوسط الطلاب/معلم',
                          value: '${metrics['students_per_teacher'] ?? 0}',
                          subtitle: 'معدل الكثافة',
                          icon: Icons.pie_chart_rounded,
                          iconColor: Colors.teal,
                          iconBackground: Colors.teal.withOpacity(0.1),
                          onTap: () => setState(() => _currentIndex = 3),
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
            loading: () => Column(
              children: const [
                SkeletonLoader(height: 100),
                SizedBox(height: 12),
                SkeletonLoader(height: 100),
              ],
            ),
            error: (err, stack) => ErrorState(
              message: 'تعذر تحميل الإحصائيات',
              description: err.toString(),
              onRetry: () => ref.refresh(adminMetricsProvider),
            ),
          ),

          const SizedBox(height: 24),
          const SectionHeader(
            title: 'إجراءات سريعة',
            subtitle: 'العمليات الأكثر استخداماً',
          ),
          const SizedBox(height: 12),

          Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: AppRadius.mdRadius,
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.primaryLight,
                    child: Icon(Icons.person_add_rounded, color: AppColors.primary),
                  ),
                  title: Text('إضافة معلم جديد', style: AppTypography.cardTitle),
                  subtitle: Text('إنشاء حساب لمعلم وتوليد بيانات الدخول', style: AppTypography.caption),
                  trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: AppColors.textMuted),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const AdminCreateTeacherScreen()),
                    );
                  },
                ),
                const Divider(height: 1, color: AppColors.border),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.infoBackground,
                    child: Icon(Icons.analytics_rounded, color: AppColors.info),
                  ),
                  title: Text('استعراض التحليلات التشغيلية', style: AppTypography.cardTitle),
                  subtitle: Text('معدلات الحضور، أداء الفصول وتوزيع الطلاب', style: AppTypography.caption),
                  trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: AppColors.textMuted),
                  onTap: () => setState(() => _currentIndex = 3),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
