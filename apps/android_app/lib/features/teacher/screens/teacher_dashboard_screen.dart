import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui_kit/ui_kit.dart';
import 'package:data/data.dart';
import 'teacher_students_screen.dart';
import 'teacher_courses_groups_screen.dart';
import 'teacher_scanner_screen.dart';
import 'teacher_payments_screen.dart';
import 'teacher_fees_screen.dart';
import 'teacher_empty_codes_screen.dart';

final teacherDashboardStatsProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final repo = ref.watch(teacherRepositoryProvider);
  return repo.getDashboardStats();
});

class TeacherDashboardScreen extends ConsumerStatefulWidget {
  const TeacherDashboardScreen({super.key});

  @override
  ConsumerState<TeacherDashboardScreen> createState() => _TeacherDashboardScreenState();
}

class _TeacherDashboardScreenState extends ConsumerState<TeacherDashboardScreen> {
  int _currentIndex = 0;
  DateTime? _lastBackPressTime;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, dynamic result) async {
        if (didPop) return;

        if (_currentIndex != 0) {
          setState(() {
            _currentIndex = 0;
          });
          return;
        }

        final now = DateTime.now();
        if (_lastBackPressTime == null || now.difference(_lastBackPressTime!) > const Duration(seconds: 2)) {
          _lastBackPressTime = now;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('اضغط مرة أخرى للخروج من التطبيق', textAlign: TextAlign.center),
              duration: Duration(seconds: 2),
            ),
          );
          return;
        }

        SystemNavigator.pop();
      },
      child: Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        titleSpacing: 12,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const HodoriLogo(size: 28, variant: LogoVariant.markOnly),
            const SizedBox(width: 8),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('حُضوري', style: AppTypography.pageTitle.copyWith(fontSize: 16, height: 1.1)),
                  Text(
                    _getAppBarSubtitle(),
                    style: AppTypography.caption.copyWith(color: AppColors.textSecondary, fontSize: 11),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.qr_code_2_rounded, size: 20),
            tooltip: 'توليد وإدارة الأكواد الفارغة',
            padding: const EdgeInsets.all(8),
            constraints: const BoxConstraints(),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const TeacherEmptyCodesScreen()),
              );
            },
          ),
          const SizedBox(width: 4),
          IconButton(
            icon: const Icon(Icons.tune_rounded, size: 20),
            tooltip: 'المصروفات',
            padding: const EdgeInsets.all(8),
            constraints: const BoxConstraints(),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const TeacherFeesScreen()),
              );
            },
          ),
          const SizedBox(width: 4),
          IconButton(
            icon: const Icon(Icons.refresh_rounded, size: 20),
            tooltip: 'تحديث',
            padding: const EdgeInsets.all(8),
            constraints: const BoxConstraints(),
            onPressed: () {
              ref.invalidate(teacherDashboardStatsProvider);
              ref.invalidate(teacherGroupsProvider);
              ref.invalidate(teacherStudentsListProvider);
            },
          ),
          const SizedBox(width: 4),
          IconButton(
            icon: const Icon(Icons.logout_rounded, size: 20),
            tooltip: 'خروج',
            padding: const EdgeInsets.all(8),
            constraints: const BoxConstraints(),
            onPressed: () async {
              final confirm = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('تسجيل الخروج'),
                  content: const Text('هل أنت متأكد من رغبتك في تسجيل الخروج من حساب المعلم؟'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
                    ElevatedButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white),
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
      body: _buildCurrentTab(),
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
          selectedLabelStyle: AppTypography.caption.copyWith(fontWeight: FontWeight.w700, fontSize: 11),
          unselectedLabelStyle: AppTypography.caption.copyWith(fontSize: 10.5),
          type: BottomNavigationBarType.fixed,
          items: const [
            BottomNavigationBarItem(icon: Icon(Icons.dashboard_rounded), label: 'الرئيسية'),
            BottomNavigationBarItem(icon: Icon(Icons.school_rounded), label: 'الطلاب'),
            BottomNavigationBarItem(icon: Icon(Icons.groups_rounded), label: 'المجموعات'),
            BottomNavigationBarItem(icon: Icon(Icons.qr_code_scanner_rounded), label: 'الحضور'),
            BottomNavigationBarItem(icon: Icon(Icons.payment_rounded), label: 'المدفوعات'),
          ],
        ),
      ),
    ),
    );
  }

  Widget _buildCurrentTab() {
    switch (_currentIndex) {
      case 0:
        return _buildDashboardTab(context);
      case 1:
        return const TeacherStudentsScreen();
      case 2:
        return const TeacherCoursesGroupsScreen();
      case 3:
        return const TeacherScannerScreen();
      case 4:
        return const TeacherPaymentsScreen();
      default:
        return _buildDashboardTab(context);
    }
  }

  String _getAppBarSubtitle() {
    switch (_currentIndex) {
      case 0: return 'لوحة المعلم';
      case 1: return 'إدارة الطلاب';
      case 2: return 'المجموعات الدراسية';
      case 3: return 'ماسح الحضور (QR)';
      case 4: return 'تحصيل الاشتراكات';
      default: return 'المعلم';
    }
  }

  Widget _buildDashboardTab(BuildContext context) {
    final statsAsync = ref.watch(teacherDashboardStatsProvider);
    final profileAsync = ref.watch(currentUserProfileProvider);

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () async => ref.refresh(teacherDashboardStatsProvider.future),
      child: ListView(
        padding: AppSpacing.screenPadding,
        children: [
          // Welcome Header
          profileAsync.when(
            data: (p) {
              final name = p?['full_name'] ?? 'معلم حُضوري';
              return Container(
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
                        Expanded(
                          child: Text(
                            'مرحباً بك، أ/ $name 👋',
                            style: AppTypography.pageTitle.copyWith(color: Colors.white, fontSize: 17),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: AppRadius.fullRadius,
                          ),
                          child: Text('حساب نشط', style: AppTypography.caption.copyWith(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 11)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'نظام إدارة الحصص، متابعة الحضور بالـ QR، وتسجيل المدفوعات.',
                      style: AppTypography.secondary.copyWith(color: Colors.white.withValues(alpha: 0.9), fontSize: 12.5),
                    ),
                  ],
                ),
              );
            },
            loading: () => const SkeletonLoader(height: 100),
            error: (_, __) => const SizedBox.shrink(),
          ),
          const SizedBox(height: 20),

          // KPIs
          const SectionHeader(
            title: 'إحصائيات ومؤشرات الأداء',
            subtitle: 'نظرة سريعة على فصولك اليوم',
          ),
          const SizedBox(height: 12),

          statsAsync.when(
            data: (stats) {
              final totalStudents = stats['total_students'] as int? ?? 0;
              final todayAttendance = stats['today_attendance'] as int? ?? 0;
              final totalGroups = stats['total_groups'] as int? ?? 0;
              final todaySessions = stats['today_sessions'] as int? ?? 0;
              final totalRevenue = stats['total_revenue'] as num? ?? 0;

              return Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: MetricCard(
                          title: 'الطلاب المسجلون',
                          value: '$totalStudents',
                          subtitle: 'من 1100 كحد أقصى',
                          icon: Icons.school_rounded,
                          iconColor: AppColors.primary,
                          iconBackground: AppColors.primaryLight,
                          onTap: () => setState(() => _currentIndex = 1),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: MetricCard(
                          title: 'حضور اليوم',
                          value: '$todayAttendance',
                          subtitle: '$todaySessions حصص مجدولة',
                          icon: Icons.event_available_rounded,
                          iconColor: AppColors.success,
                          iconBackground: AppColors.successBackground,
                          onTap: () => setState(() => _currentIndex = 3),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: MetricCard(
                          title: 'المجموعات الدراسية',
                          value: '$totalGroups',
                          subtitle: '$totalGroups مجموعات فعالة',
                          icon: Icons.groups_rounded,
                          iconColor: AppColors.info,
                          iconBackground: AppColors.infoBackground,
                          onTap: () => setState(() => _currentIndex = 2),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: MetricCard(
                          title: 'المتحصلات والرسوم',
                          value: '$totalRevenue ج.م',
                          subtitle: 'المبالغ المسددة',
                          icon: Icons.account_balance_wallet_rounded,
                          iconColor: Colors.teal,
                          iconBackground: Colors.teal.withValues(alpha: 0.1),
                          onTap: () => setState(() => _currentIndex = 4),
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
            loading: () => Column(
              children: const [
                SkeletonLoader(height: 90),
                SizedBox(height: 10),
                SkeletonLoader(height: 90),
              ],
            ),
            error: (err, stack) => ErrorState(
              message: 'تعذر تحميل الإحصائيات',
              description: err.toString(),
              onRetry: () => ref.refresh(teacherDashboardStatsProvider),
            ),
          ),

          const SizedBox(height: 20),
          const SectionHeader(
            title: 'العمليات السريعة',
            subtitle: 'الأدوات الأكثر استخداماً للمعلم',
          ),
          const SizedBox(height: 10),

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
                    child: Icon(Icons.qr_code_scanner_rounded, color: AppColors.primary, size: 20),
                  ),
                  title: Text('مسح وتسجيل الحضور بالـ QR', style: AppTypography.cardTitle.copyWith(fontSize: 14)),
                  subtitle: Text('توجيه الكاميرا لرمز الطالب أو البحث بالاسم', style: AppTypography.caption),
                  trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: AppColors.textMuted),
                  onTap: () => setState(() => _currentIndex = 3),
                ),
                const Divider(height: 1, color: AppColors.border),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.successBackground,
                    child: Icon(Icons.payment_rounded, color: AppColors.success, size: 20),
                  ),
                  title: Text('تحصيل وتسجيل الرسوم والاشتراكات', style: AppTypography.cardTitle.copyWith(fontSize: 14)),
                  subtitle: Text('مسح كود الطالب وسداد الاشتراك الشهري', style: AppTypography.caption),
                  trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: AppColors.textMuted),
                  onTap: () => setState(() => _currentIndex = 4),
                ),
                const Divider(height: 1, color: AppColors.border),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.infoBackground,
                    child: Icon(Icons.tune_rounded, color: AppColors.info, size: 20),
                  ),
                  title: Text('إعدادات المصروفات الشهرية لكل صف', style: AppTypography.cardTitle.copyWith(fontSize: 14)),
                  subtitle: Text('تحديد وتعديل رسوم الاشتراك لكل صف دراسي', style: AppTypography.caption),
                  trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: AppColors.textMuted),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const TeacherFeesScreen()),
                    );
                  },
                ),
                const Divider(height: 1, color: AppColors.border),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.surfaceMuted,
                    child: Icon(Icons.group_add_rounded, color: AppColors.textPrimary, size: 20),
                  ),
                  title: Text('إدارة المجموعات والطلاب', style: AppTypography.cardTitle.copyWith(fontSize: 14)),
                  subtitle: Text('توزيع الطلاب على الفصول والمجموعات الدراسية', style: AppTypography.caption),
                  trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: AppColors.textMuted),
                  onTap: () => setState(() => _currentIndex = 2),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}
