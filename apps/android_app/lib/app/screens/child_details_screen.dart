import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:data/data.dart';
import 'package:ui_kit/ui_kit.dart';
import 'package:qr_flutter/qr_flutter.dart';

// Providers for Child Details
final childOverviewProvider = FutureProvider.family<Map<String, dynamic>, String>((ref, childId) async {
  return ref.watch(parentAppRepositoryProvider).getChildOverview(childId);
});

final childAcademicProvider = FutureProvider.family<List<Map<String, dynamic>>, String>((ref, childId) async {
  return ref.watch(parentAppRepositoryProvider).getChildAcademicData(childId);
});

final childAttendanceProvider = FutureProvider.family<List<Map<String, dynamic>>, String>((ref, childId) async {
  return ref.watch(parentAppRepositoryProvider).getChildAttendance(childId);
});

final childPaymentsProvider = FutureProvider.family<List<Map<String, dynamic>>, String>((ref, childId) async {
  return ref.watch(parentAppRepositoryProvider).getChildPayments(childId);
});

final childSubscriptionsProvider = FutureProvider.family<List<Map<String, dynamic>>, String>((ref, childId) async {
  return ref.watch(parentAppRepositoryProvider).getChildSubscriptions(childId);
});

class ChildDetailsScreen extends ConsumerStatefulWidget {
  const ChildDetailsScreen({
    super.key,
    required this.childId,
    this.initialTabIndex = 0,
  });

  final String childId;
  final int initialTabIndex;

  @override
  ConsumerState<ChildDetailsScreen> createState() => _ChildDetailsScreenState();
}

class _ChildDetailsScreenState extends ConsumerState<ChildDetailsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 2),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final overviewAsync = ref.watch(childOverviewProvider(widget.childId));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: overviewAsync.when(
          data: (student) => Text(
            student['full_name'] as String? ?? 'تفاصيل الطالب',
            style: AppTypography.pageTitle.copyWith(fontSize: 18),
          ),
          loading: () => const Text('تفاصيل الطالب'),
          error: (err, stack) => const Text('تفاصيل الطالب'),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'تحديث',
            onPressed: () {
              ref.invalidate(childOverviewProvider(widget.childId));
              ref.invalidate(childAcademicProvider(widget.childId));
              ref.invalidate(childAttendanceProvider(widget.childId));
              ref.invalidate(childPaymentsProvider(widget.childId));
              ref.invalidate(childSubscriptionsProvider(widget.childId));
            },
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Container(
            color: AppColors.surface,
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: const [
                Tab(text: 'نظرة عامة'),
                Tab(text: 'الحضور والغياب'),
                Tab(text: 'المدفوعات / الاشتراكات'),
              ],
            ),
          ),
        ),
      ),
      body: overviewAsync.when(
        loading: () => Padding(
          padding: AppSpacing.screenPadding,
          child: Column(
            children: [
              const SkeletonLoader(height: 140),
              const SizedBox(height: 16),
              SkeletonLoader.listTile(count: 3),
            ],
          ),
        ),
        error: (err, st) => ErrorState(
          message: 'تعذر تحميل بيانات الطالب.',
          description: err.toString(),
          onRetry: () => ref.refresh(childOverviewProvider(widget.childId)),
        ),
        data: (student) {
          return TabBarView(
            controller: _tabController,
            children: [
              _OverviewTab(student: student),
              _AttendanceTab(childId: widget.childId),
              _FinancialTab(childId: widget.childId),
            ],
          );
        },
      ),
    );
  }
}

// ── 1. نظرة عامة (Overview Tab) ──────────────────────────────────────────────

class _OverviewTab extends StatelessWidget {
  const _OverviewTab({required this.student});
  final Map<String, dynamic> student;

  @override
  Widget build(BuildContext context) {
    final fullName = student['full_name'] as String? ?? '—';
    final status = student['status'] as String? ?? 'active';
    final grade = student['grade'] as String? ?? '—';

    final stage = student['stage'] as String?;
    final academicYear = student['academic_year'] as String?;
    final track = student['track'] as String?;
    final notes = student['notes'] as String?;
    final qrToken = student['qr_token'] as String?;

    return SingleChildScrollView(
      padding: AppSpacing.screenPadding,
      child: Column(
        children: [
          // Header Card
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20.0),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: AppRadius.lgRadius,
              border: Border.all(color: AppColors.border, width: 1),
              boxShadow: AppShadows.card,
            ),
            child: Column(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: const BoxDecoration(
                    color: AppColors.primaryLight,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.person_rounded,
                    size: 36,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  fullName,
                  style: AppTypography.pageTitle.copyWith(fontSize: 18),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                StatusBadge.fromString(status),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Structured Details Card
          Container(
            padding: const EdgeInsets.all(16.0),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: AppRadius.lgRadius,
              border: Border.all(color: AppColors.border, width: 1),
              boxShadow: AppShadows.card,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionHeader(
                  title: 'البيانات الشخصية والأكاديمية',
                  icon: Icons.info_outline_rounded,
                ),
                InfoRow(
                  label: 'الصف الدراسي',
                  value: grade,
                  icon: Icons.school_outlined,
                ),
                if (stage != null && stage.isNotEmpty)
                  InfoRow(
                    label: 'المرحلة التعليمية',
                    value: stage,
                    icon: Icons.layers_outlined,
                  ),
                if (academicYear != null && academicYear.isNotEmpty)
                  InfoRow(
                    label: 'العام الدراسي',
                    value: academicYear,
                    icon: Icons.date_range_outlined,
                  ),
                if (track != null && track.isNotEmpty)
                  InfoRow(
                    label: 'الشعبة / المسار',
                    value: track,
                    icon: Icons.alt_route_outlined,
                  ),
                if (notes != null && notes.isNotEmpty)
                  InfoRow(
                    label: 'ملاحظات المعلم',
                    value: notes,
                    icon: Icons.note_alt_outlined,
                    showDivider: false,
                  ),
              ],
            ),
          ),
          
          if (qrToken != null && qrToken.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(24.0),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: AppRadius.lgRadius,
                border: Border.all(color: AppColors.border, width: 1),
                boxShadow: AppShadows.card,
              ),
              child: Column(
                children: [
                  const SectionHeader(
                    title: 'رمز الحضور (QR)',
                    icon: Icons.qr_code_2_rounded,
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: QrImageView(
                        data: qrToken,
                        version: QrVersions.auto,
                        size: 200.0,
                        backgroundColor: Colors.white,
                        errorCorrectionLevel: QrErrorCorrectLevel.M,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'أظهر هذا الرمز للمعلم لتسجيل الحضور',
                    textAlign: TextAlign.center,
                    style: AppTypography.secondary,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}


// ── 3. الحضور والغياب (Attendance Tab) ───────────────────────────────────────

class _AttendanceTab extends ConsumerWidget {
  const _AttendanceTab({required this.childId});
  final String childId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final attendanceAsync = ref.watch(childAttendanceProvider(childId));

    return attendanceAsync.when(
      loading: () => Padding(
        padding: AppSpacing.screenPadding,
        child: Column(
          children: [
            const SkeletonLoader(height: 80),
            const SizedBox(height: 16),
            SkeletonLoader.listTile(count: 4),
          ],
        ),
      ),
      error: (err, st) => ErrorState(
        message: 'تعذر تحميل سجل الحضور.',
        description: err.toString(),
        onRetry: () => ref.refresh(childAttendanceProvider(childId)),
      ),
      data: (records) {
        if (records.isEmpty) {
          return const EmptyState(
            message: 'لا توجد سجلات حضور بعد.',
            description: 'سيظهر سجل الحضور والغياب هنا فور تسجيل المعلم للحصص.',
            icon: Icons.event_available_outlined,
          );
        }

        final presentCount = records.where((r) => r['status'] == 'present').length;
        final absentCount = records.where((r) => r['status'] == 'absent').length;
        final total = records.length;
        final percentage = total > 0 ? (presentCount / total * 100).round() : 0;

        return ListView(
          padding: AppSpacing.screenPadding,
          children: [
            // KPI Summary Header
            Container(
              padding: const EdgeInsets.all(16.0),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: AppRadius.lgRadius,
                border: Border.all(color: AppColors.border, width: 1),
                boxShadow: AppShadows.card,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'نسبة الحضور الإجمالية',
                          style: AppTypography.caption.copyWith(color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$percentage%',
                          style: AppTypography.metricLarge.copyWith(color: AppColors.primary),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    height: 40,
                    width: 1,
                    color: AppColors.border,
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(right: 16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.check_circle_rounded, size: 14, color: AppColors.success),
                              const SizedBox(width: 4),
                              Text('حضور: $presentCount', style: AppTypography.secondary.copyWith(fontSize: 12)),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              const Icon(Icons.cancel_rounded, size: 14, color: AppColors.error),
                              const SizedBox(width: 4),
                              Text('غياب: $absentCount', style: AppTypography.secondary.copyWith(fontSize: 12)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            const SectionHeader(
              title: 'سجل الحصص السابقة',
              subtitle: 'سجل الحضور مرتب زمنياً من الأحدث إلى الأقدم',
            ),

            // Chronological Attendance List
            ...records.map((record) {
              final session = record['sessions'] as Map<String, dynamic>?;
              final dateStr = session?['session_date'] ?? record['recorded_at'];
              final status = record['status'] as String? ?? 'present';

              String formattedDate = '';
              if (dateStr != null) {
                final d = DateTime.tryParse(dateStr.toString())?.toLocal();
                if (d != null) formattedDate = '${d.day}/${d.month}/${d.year}';
              }

              final courseName = session?['courses']?['name'] as String?;
              final groupName = session?['groups']?['name'] as String?;
              final startTime = session?['start_time'] as String?;

              return AttendanceRow(
                dateStr: formattedDate.isNotEmpty ? formattedDate : 'تاريخ غير محدد',
                status: status,
                courseName: courseName,
                groupName: groupName,
                timeStr: startTime,
              );
            }),
          ],
        );
      },
    );
  }
}

// ── 4. المدفوعات / الاشتراكات (Financial Tab) ────────────────────────────────

class _FinancialTab extends ConsumerWidget {
  const _FinancialTab({required this.childId});
  final String childId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subscriptionsAsync = ref.watch(childSubscriptionsProvider(childId));
    final paymentsAsync = ref.watch(childPaymentsProvider(childId));

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () async {
        ref.invalidate(childSubscriptionsProvider(childId));
        ref.invalidate(childPaymentsProvider(childId));
      },
      child: ListView(
        padding: AppSpacing.screenPadding,
        children: [
          // Subscriptions Section
          const SectionHeader(
            title: 'الاشتراكات الحالية',
            subtitle: 'باقات واشتراكات المواد المسجلة',
            icon: Icons.card_membership_rounded,
          ),
          subscriptionsAsync.when(
            loading: () => SkeletonLoader.listTile(count: 2),
            error: (err, st) => ErrorState(
              message: 'تعذر تحميل الاشتراكات.',
              description: err.toString(),
              onRetry: () => ref.refresh(childSubscriptionsProvider(childId)),
            ),
            data: (subscriptions) {
              if (subscriptions.isEmpty) {
                return Container(
                  padding: const EdgeInsets.all(16.0),
                  margin: const EdgeInsets.only(bottom: 20),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: AppRadius.mdRadius,
                    border: Border.all(color: AppColors.border, width: 1),
                  ),
                  child: Center(
                    child: Text(
                      'لا توجد اشتراكات مسجلة للطالب.',
                      style: AppTypography.caption.copyWith(color: AppColors.textSecondary),
                    ),
                  ),
                );
              }

              return Column(
                children: subscriptions.map((sub) {
                  final course = sub['courses']?['name'] as String?;
                  final group = sub['groups']?['name'] as String?;
                  final amount = sub['amount'] as num? ?? 0;
                  final status = sub['status'] as String? ?? 'active';
                  final startDate = sub['start_date'] as String?;
                  final endDate = sub['end_date'] as String?;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: AppRadius.mdRadius,
                      border: Border.all(color: AppColors.border, width: 1),
                      boxShadow: AppShadows.card,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                course ?? 'اشتراك دراسي',
                                style: AppTypography.cardTitle.copyWith(fontWeight: FontWeight.w700),
                              ),
                            ),
                            StatusBadge.fromString(status),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'المبلغ: $amount ج.م ${group != null ? "• المجموعة: $group" : ""}',
                          style: AppTypography.secondary.copyWith(fontSize: 13),
                        ),
                        if (startDate != null || endDate != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            'الفترة: ${startDate ?? ""} إلى ${endDate ?? "مستمر"}',
                            style: AppTypography.caption.copyWith(color: AppColors.textMuted),
                          ),
                        ],
                      ],
                    ),
                  );
                }).toList(),
              );
            },
          ),
          const SizedBox(height: 24),

          // Payments Section
          const SectionHeader(
            title: 'سجل المدفوعات',
            subtitle: 'جميع عمليات السداد والإيصالات المسجلة',
            icon: Icons.receipt_long_rounded,
          ),
          paymentsAsync.when(
            loading: () => SkeletonLoader.listTile(count: 3),
            error: (err, st) => ErrorState(
              message: 'تعذر تحميل سجل المدفوعات.',
              description: err.toString(),
              onRetry: () => ref.refresh(childPaymentsProvider(childId)),
            ),
            data: (payments) {
              if (payments.isEmpty) {
                return const EmptyState(
                  message: 'لا توجد مدفوعات مسجلة بعد.',
                  description: 'ستظهر جميع إيصالات السداد هنا عند تسجيل المعلم للدفعات.',
                  icon: Icons.receipt_long_outlined,
                );
              }

              return Column(
                children: payments.map((pay) {
                  final amount = pay['amount_paid'] as num? ?? 0;
                  final date = DateTime.tryParse(pay['payment_date']?.toString() ?? '')?.toLocal();
                  final dateStr = date != null ? '${dDay(date)}/${dMonth(date)}/${date.year}' : 'تاريخ غير محدد';
                  final method = pay['payment_method'] as String?;
                  final notes = pay['notes'] as String?;

                  return PaymentRow(
                    amount: amount,
                    dateStr: dateStr,
                    method: method,
                    subscriptionTitle: notes != null && notes.isNotEmpty ? notes : 'سداد رسوم دراسية',
                  );
                }).toList(),
              );
            },
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  String dDay(DateTime d) => d.day.toString().padLeft(2, '0');
  String dMonth(DateTime d) => d.month.toString().padLeft(2, '0');
}
