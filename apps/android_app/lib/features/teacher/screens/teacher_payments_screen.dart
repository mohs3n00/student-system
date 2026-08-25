import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:ui_kit/ui_kit.dart';
import 'package:data/data.dart';
import 'package:intl/intl.dart';
import 'teacher_students_screen.dart';

@immutable
class PaymentHistoryFilter {
  final String period;
  final String grade;
  final String search;
  final String sortBy;

  const PaymentHistoryFilter({
    required this.period,
    required this.grade,
    required this.search,
    required this.sortBy,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PaymentHistoryFilter &&
          runtimeType == other.runtimeType &&
          period == other.period &&
          grade == other.grade &&
          search == other.search &&
          sortBy == other.sortBy;

  @override
  int get hashCode => Object.hash(period, grade, search, sortBy);
}

final teacherPaymentHistoryProvider = FutureProvider.family<List<Map<String, dynamic>>, PaymentHistoryFilter>((ref, filter) async {
  final repo = ref.watch(teacherRepositoryProvider);
  return repo.getPaymentHistory(
    period: filter.period,
    gradeFilter: filter.grade,
    searchQuery: filter.search,
    sortBy: filter.sortBy,
  );
});

final teacherPaymentSummaryProvider = FutureProvider.family<Map<String, dynamic>, String?>((ref, period) async {
  final repo = ref.watch(teacherRepositoryProvider);
  return repo.getPaymentSummary(period: period);
});

class _RecentPaymentScanItem {
  final String studentName;
  final String timestamp;
  final String message;
  final bool isSuccess;

  _RecentPaymentScanItem({
    required this.studentName,
    required this.timestamp,
    required this.message,
    required this.isSuccess,
  });
}

class TeacherPaymentsScreen extends ConsumerStatefulWidget {
  const TeacherPaymentsScreen({super.key});

  @override
  ConsumerState<TeacherPaymentsScreen> createState() => _TeacherPaymentsScreenState();
}

class _TeacherPaymentsScreenState extends ConsumerState<TeacherPaymentsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Scanner State
  final MobileScannerController _scannerController = MobileScannerController(
    detectionSpeed: DetectionSpeed.normal,
    facing: CameraFacing.back,
    torchEnabled: false,
  );

  bool _isProcessing = false;
  String? _lastScannedToken;
  DateTime? _lastScanTime;

  String? _feedbackMessage;
  bool _feedbackIsSuccess = true;
  Timer? _feedbackTimer;

  Map<String, dynamic>? _pendingPaymentDetails;
  bool _isConfirming = false;

  final List<_RecentPaymentScanItem> _recentScans = [];

  // Manual payment search
  final _manualSearchCtrl = TextEditingController();
  String _manualQuery = '';

  // Ledger Filter State
  String _ledgerPeriod = 'this_month';
  String _ledgerGrade = 'all';
  final _ledgerSortBy = 'newest';
  final _ledgerSearchCtrl = TextEditingController();
  String _ledgerSearchQuery = '';

  Timer? _manualSearchDebounce;
  Timer? _ledgerSearchDebounce;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _manualSearchDebounce?.cancel();
    _ledgerSearchDebounce?.cancel();
    _feedbackTimer?.cancel();
    _scannerController.dispose();
    _manualSearchCtrl.dispose();
    _ledgerSearchCtrl.dispose();
    _tabController.dispose();
    super.dispose();
  }

  void _showOverlayFeedback(String message, {required bool isSuccess}) {
    _feedbackTimer?.cancel();
    setState(() {
      _feedbackMessage = message;
      _feedbackIsSuccess = isSuccess;
    });

    _feedbackTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() => _feedbackMessage = null);
      }
    });
  }

  void _addRecentScan(String studentName, String message, bool isSuccess) {
    final timeStr = DateFormat('hh:mm:ss a').format(DateTime.now());
    setState(() {
      _recentScans.insert(
        0,
        _RecentPaymentScanItem(
          studentName: studentName,
          timestamp: timeStr,
          message: message,
          isSuccess: isSuccess,
        ),
      );
      if (_recentScans.length > 10) {
        _recentScans.removeLast();
      }
    });
  }

  Future<void> _handleBarcode(BarcodeCapture capture) async {
    if (_isProcessing || _pendingPaymentDetails != null) return;

    final barcodes = capture.barcodes;
    if (barcodes.isEmpty) return;

    final code = barcodes.first.rawValue;
    if (code == null || code.trim().isEmpty) return;

    if (_lastScannedToken == code && _lastScanTime != null) {
      if (DateTime.now().difference(_lastScanTime!).inSeconds < 2) {
        return;
      }
    }

    setState(() {
      _isProcessing = true;
      _lastScannedToken = code;
      _lastScanTime = DateTime.now();
    });

    final repo = ref.read(teacherRepositoryProvider);

    try {
      final details = await repo.resolveStudentPaymentDetails(code);
      final isAlreadyPaid = details['is_already_paid'] as bool? ?? false;
      final student = details['student'] as Map<String, dynamic>;
      final studentName = student['full_name'] as String? ?? 'الطالب';
      final grade = details['grade'] as String;
      final fee = details['monthly_fee'] as num;

      if (isAlreadyPaid) {
        _showOverlayFeedback('✕ الطالب $studentName سدد اشتراك شهر ${details['month_name']} بالفعل.', isSuccess: false);
        _addRecentScan(studentName, 'تم سداد هذا الشهر مسبقاً ($grade • $fee ج.م)', false);
      } else {
        setState(() {
          _pendingPaymentDetails = details;
        });
      }
    } catch (e) {
      final err = e.toString().replaceAll('Exception: ', '');
      _showOverlayFeedback('✕ تعذر قراءة بيانات السداد: $err', isSuccess: false);
      _addRecentScan('رمز غير معروف', err, false);
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  Future<void> _processManualPayment(String studentId) async {
    if (_isProcessing || _pendingPaymentDetails != null) return;

    setState(() => _isProcessing = true);
    final repo = ref.read(teacherRepositoryProvider);

    try {
      final details = await repo.resolveStudentPaymentDetailsById(studentId);
      final isAlreadyPaid = details['is_already_paid'] as bool? ?? false;
      final student = details['student'] as Map<String, dynamic>;
      final studentName = student['full_name'] as String? ?? 'الطالب';
      final grade = details['grade'] as String;
      final fee = details['monthly_fee'] as num;

      if (isAlreadyPaid) {
        _showOverlayFeedback('✕ الطالب $studentName سدد اشتراك شهر ${details['month_name']} بالفعل.', isSuccess: false);
        _addRecentScan(studentName, 'تم سداد هذا الشهر مسبقاً ($grade • $fee ج.م)', false);
      } else {
        setState(() {
          _pendingPaymentDetails = details;
        });
      }
    } catch (e) {
      final err = e.toString().replaceAll('Exception: ', '');
      _showOverlayFeedback('✕ تعذر قراءة بيانات السداد: $err', isSuccess: false);
      _addRecentScan('عملية يدوية', err, false);
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  Future<void> _confirmPayment() async {
    if (_pendingPaymentDetails == null) return;

    setState(() => _isConfirming = true);

    final details = _pendingPaymentDetails!;
    final student = details['student'] as Map<String, dynamic>;
    final studentId = student['id'] as String;
    final studentName = student['full_name'] as String? ?? 'الطالب';
    final grade = details['grade'] as String;
    final fee = details['monthly_fee'] as num;

    final repo = ref.read(teacherRepositoryProvider);

    try {
      await repo.recordStudentMonthlyPayment(
        studentId: studentId,
        grade: grade,
        amountPaid: fee,
      );

      _showOverlayFeedback('✓ تم تسجيل الدفع بنجاح: $studentName ($fee ج.م)', isSuccess: true);
      _addRecentScan(studentName, 'سداد اشتراك $fee ج.م بنجاح', true);
      setState(() => _pendingPaymentDetails = null);

      ref.invalidate(teacherPaymentHistoryProvider);
      ref.invalidate(teacherPaymentSummaryProvider);
    } catch (e) {
      final err = e.toString().replaceAll('Exception: ', '');
      _showOverlayFeedback('✕ تعذر تسجيل الدفع: $err', isSuccess: false);
      _addRecentScan(studentName, err, false);
    } finally {
      if (mounted) {
        setState(() => _isConfirming = false);
      }
    }
  }

  void _openManualPaymentDialog() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        height: MediaQuery.of(context).size.height * 0.75,
        padding: EdgeInsets.only(
          top: 20,
          left: 16,
          right: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Consumer(
          builder: (context, ref, _) {
            final studentsAsync = ref.watch(teacherStudentsListProvider(TeacherStudentsFilter(
              status: 'active',
              query: _manualQuery,
            )));

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('تحصيل اشتراك يدوي بالاسم', style: AppTypography.pageTitle.copyWith(fontSize: 16)),
                    IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.pop(context)),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _manualSearchCtrl,
                  autofocus: true,
                  onChanged: (val) {
                    if (_manualSearchDebounce?.isActive ?? false) _manualSearchDebounce!.cancel();
                    _manualSearchDebounce = Timer(const Duration(milliseconds: 500), () {
                      if (mounted) setState(() => _manualQuery = val.trim());
                    });
                  },
                  decoration: const InputDecoration(
                    hintText: 'ابحث باسم الطالب أو الهاتف...',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                ),
                const SizedBox(height: 12),

                Expanded(
                  child: studentsAsync.when(
                    data: (students) {
                      if (students.isEmpty) {
                        return const Center(child: Text('لا توجد نتائج مطابقة.'));
                      }

                      return ListView.separated(
                        itemCount: students.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final s = students[index];
                          final name = s['full_name'] as String? ?? 'طالب';
                          final grade = s['grade'] as String? ?? '-';
                          final studentId = s['id'] as String? ?? '';

                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(name, style: AppTypography.cardTitle.copyWith(fontSize: 14)),
                            subtitle: Text('الصف: $grade', style: AppTypography.caption),
                            trailing: ElevatedButton(
                              onPressed: () {
                                Navigator.pop(context);
                                _processManualPayment(studentId);
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              ),
                              child: const Text('تسجيل سداد'),
                            ),
                          );
                        },
                      );
                    },
                    loading: () => const Center(child: CircularProgressIndicator()),
                    error: (e, _) => Center(child: Text('Error: $e')),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
      children: [
        // TabBar Header (Replaces inner AppBar to prevent double header and clipping)
        Container(
          color: AppColors.surface,
          child: TabBar(
            controller: _tabController,
            labelColor: AppColors.primary,
            unselectedLabelColor: AppColors.textSecondary,
            indicatorColor: AppColors.primary,
            tabs: const [
              Tab(icon: Icon(Icons.qr_code_scanner_rounded, size: 20), text: 'الماسح (QR)'),
              Tab(icon: Icon(Icons.receipt_long_rounded, size: 20), text: 'سجل المدفوعات'),
            ],
          ),
        ),
        const Divider(height: 1, color: AppColors.border),

        Expanded(
          child: AnimatedBuilder(
            animation: _tabController,
            builder: (context, _) {
              if (_tabController.index == 0) {
                return _buildScannerTab();
              }
              return _buildLedgerTab();
            },
          ),
        ),
      ],
    ),
  );
}

  // ─────────────────────────────────────────────────────────────
  // TAB 1: CONTINUOUS SCANNER VIEW
  // ─────────────────────────────────────────────────────────────
  Widget _buildScannerTab() {
    return Column(
      children: [
        // Top Manual Search Bar
        Container(
          color: AppColors.surface,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'الماسح نشط باستمرار', 
                  style: AppTypography.caption.copyWith(color: AppColors.textSecondary),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: _openManualPaymentDialog,
                icon: const Icon(Icons.search_rounded, size: 14),
                label: const Text('تحصيل يدوي بالاسم'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: const BorderSide(color: AppColors.primary),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  minimumSize: Size.zero,
                  textStyle: AppTypography.button.copyWith(fontSize: 11),
                ),
              ),
            ],
          ),
        ),

        // Camera View
        Expanded(
          flex: 5,
          child: Container(
            color: Colors.black,
            child: Stack(
              children: [
                MobileScanner(
                  controller: _scannerController,
                  onDetect: _handleBarcode,
                ),

              Center(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final size = constraints.maxWidth < 220 || constraints.maxHeight < 220 
                        ? (constraints.maxWidth < constraints.maxHeight ? constraints.maxWidth * 0.8 : constraints.maxHeight * 0.8)
                        : 220.0;
                    return Container(
                      width: size,
                      height: size,
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: _feedbackMessage != null
                              ? (_feedbackIsSuccess ? AppColors.success : AppColors.error)
                              : Colors.white.withValues(alpha: 0.85),
                          width: 2.5,
                        ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                  child: _isProcessing
                      ? const Center(child: CircularProgressIndicator(color: Colors.white))
                      : null,
                    );
                  },
                ),
              ),

              if (_feedbackMessage != null)
                Positioned(
                  top: 16,
                  left: 16,
                  right: 16,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: _feedbackIsSuccess ? AppColors.success : AppColors.error,
                      borderRadius: AppRadius.mdRadius,
                      boxShadow: AppShadows.elevated,
                    ),
                    child: Text(
                      _feedbackMessage!,
                      style: AppTypography.cardTitle.copyWith(color: Colors.white, fontSize: 13.5),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),

              if (_pendingPaymentDetails != null)
                Positioned(
                  bottom: 16,
                  left: 16,
                  right: 16,
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: AppRadius.lgRadius,
                      boxShadow: AppShadows.elevated,
                      border: Border.all(color: AppColors.primary, width: 1.5),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              (_pendingPaymentDetails!['student']?['full_name'] ?? 'طالب'),
                              style: AppTypography.pageTitle.copyWith(fontSize: 16),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () => setState(() => _pendingPaymentDetails = null),
                            ),
                          ],
                        ),
                        const Divider(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'اشتراك ${_pendingPaymentDetails!['month_name']} ${_pendingPaymentDetails!['year']} (${_pendingPaymentDetails!['grade']})',
                              style: AppTypography.caption.copyWith(color: AppColors.textSecondary),
                            ),
                            Text(
                              '${_pendingPaymentDetails!['monthly_fee']} ج.م',
                              style: AppTypography.metricMedium.copyWith(color: AppColors.primary),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        PrimaryButton(
                          label: 'تسجيل الدفع (${_pendingPaymentDetails!['monthly_fee']} ج.م)',
                          icon: Icons.check_circle_rounded,
                          isLoading: _isConfirming,
                          onPressed: _confirmPayment,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        ),

        // Recent Scans Mini List
        Expanded(
          flex: 4,
          child: Container(
            color: AppColors.surface,
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.receipt_long_rounded, size: 18, color: AppColors.textSecondary),
                    const SizedBox(width: 6),
                    Text('آخر عمليات السداد (${_recentScans.length})', style: AppTypography.cardTitle.copyWith(fontSize: 13)),
                    const Spacer(),
                    if (_recentScans.isNotEmpty)
                      InkWell(
                        onTap: () => setState(() => _recentScans.clear()),
                        child: Text('مسح السجل', style: AppTypography.caption.copyWith(color: AppColors.textMuted)),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                const Divider(height: 1),

                Expanded(
                  child: _recentScans.isEmpty
                      ? Center(
                          child: Text(
                            'ستظهر عمليات السداد الممسوحة هنا مباشرة.',
                            style: AppTypography.caption.copyWith(color: AppColors.textMuted),
                          ),
                        )
                      : ListView.separated(
                          itemCount: _recentScans.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final item = _recentScans[index];
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6.0),
                              child: Row(
                                children: [
                                  Icon(
                                    item.isSuccess ? Icons.check_circle_rounded : Icons.cancel_rounded,
                                    color: item.isSuccess ? AppColors.success : AppColors.error,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.studentName,
                                          style: AppTypography.cardTitle.copyWith(fontSize: 13),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        Text(
                                          item.message,
                                          style: AppTypography.caption.copyWith(
                                            color: item.isSuccess ? AppColors.textSecondary : AppColors.error,
                                            fontSize: 11,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    item.timestamp,
                                    style: AppTypography.caption.copyWith(color: AppColors.textMuted, fontSize: 10),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ─────────────────────────────────────────────────────────────
  // TAB 2: PAYMENT LEDGER & COLLECTION REGISTER
  // ─────────────────────────────────────────────────────────────
  Widget _buildLedgerTab() {
    final summaryAsync = ref.watch(teacherPaymentSummaryProvider(_ledgerPeriod));
    final historyParams = PaymentHistoryFilter(
      period: _ledgerPeriod,
      grade: _ledgerGrade,
      search: _ledgerSearchQuery,
      sortBy: _ledgerSortBy,
    );
    final historyAsync = ref.watch(teacherPaymentHistoryProvider(historyParams));

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () async {
        ref.invalidate(teacherPaymentSummaryProvider);
        ref.invalidate(teacherPaymentHistoryProvider);
      },
      child: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          // Summary KPI Header
          summaryAsync.when(
            data: (summary) {
              final totalCollected = summary['total_collected'] as num? ?? 0;
              final transCount = summary['transactions_count'] as int? ?? 0;
              final paidCount = summary['paid_students_count'] as int? ?? 0;
              final unpaidCount = summary['unpaid_students_count'] as int? ?? 0;

              return Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: MetricCard(
                          title: 'إجمالي المحصل',
                          value: '$totalCollected ج.م',
                          subtitle: 'إجمالي المبالغ المستلمة',
                          icon: Icons.account_balance_wallet_rounded,
                          iconColor: Colors.teal,
                          iconBackground: Colors.teal.withValues(alpha: 0.1),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: MetricCard(
                          title: 'عدد العمليات',
                          value: '$transCount',
                          subtitle: 'عملية دفع مسجلة',
                          icon: Icons.receipt_rounded,
                          iconColor: AppColors.primary,
                          iconBackground: AppColors.primaryLight,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: MetricCard(
                          title: 'المدفوعون',
                          value: '$paidCount طالب',
                          subtitle: 'سددوا اشتراك الفترة',
                          icon: Icons.check_circle_outline_rounded,
                          iconColor: AppColors.success,
                          iconBackground: AppColors.successBackground,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: MetricCard(
                          title: 'المتأخرون',
                          value: '$unpaidCount طالب',
                          subtitle: 'لم يسددوا بعد',
                          icon: Icons.pending_actions_rounded,
                          iconColor: Colors.orange,
                          iconBackground: Colors.orange.withValues(alpha: 0.1),
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
            loading: () => const SkeletonLoader(height: 100),
            error: (e, _) => const SizedBox(),
          ),

          const SizedBox(height: 16),

          // Filters Bar
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: AppRadius.mdRadius,
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                // Period Buttons
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _PeriodFilterChip(
                        label: 'هذا الشهر',
                        isSelected: _ledgerPeriod == 'this_month',
                        onTap: () => setState(() => _ledgerPeriod = 'this_month'),
                      ),
                      const SizedBox(width: 6),
                      _PeriodFilterChip(
                        label: 'الشهر الماضي',
                        isSelected: _ledgerPeriod == 'last_month',
                        onTap: () => setState(() => _ledgerPeriod = 'last_month'),
                      ),
                      const SizedBox(width: 6),
                      _PeriodFilterChip(
                        label: 'السنة الحالية',
                        isSelected: _ledgerPeriod == 'this_year',
                        onTap: () => setState(() => _ledgerPeriod = 'this_year'),
                      ),
                      const SizedBox(width: 6),
                      _PeriodFilterChip(
                        label: 'جميع الفترات',
                        isSelected: _ledgerPeriod == 'all',
                        onTap: () => setState(() => _ledgerPeriod = 'all'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // Grade & Search Row
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: _ledgerGrade,
                        isDense: true,
                        decoration: const InputDecoration(
                          labelText: 'الصف',
                          contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                        ),
                        items: [
                          const DropdownMenuItem(value: 'all', child: Text('جميع الصفوف')),
                          ...TeacherRepository.predefinedGrades.map((g) => DropdownMenuItem(value: g, child: Text(g))),
                        ],
                        onChanged: (val) {
                          if (val != null) setState(() => _ledgerGrade = val);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 4,
                      child: TextField(
                        controller: _ledgerSearchCtrl,
                        onChanged: (val) {
                          if (_ledgerSearchDebounce?.isActive ?? false) _ledgerSearchDebounce!.cancel();
                          _ledgerSearchDebounce = Timer(const Duration(milliseconds: 500), () {
                            if (mounted) setState(() => _ledgerSearchQuery = val);
                          });
                        },
                        decoration: const InputDecoration(
                          hintText: 'بحث باسم الطالب...',
                          isDense: true,
                          prefixIcon: Icon(Icons.search_rounded, size: 18),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Ledger Transactions List
          historyAsync.when(
            data: (payments) {
              if (payments.isEmpty) {
                return const EmptyState(
                  icon: Icons.receipt_long_outlined,
                  message: 'لا توجد سجلات مدفوعات',
                  description: 'لم يتم العثور على عمليات دفع تطابق خيارات التصفية المحددة.',
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('سجل العمليات (${payments.length})', style: AppTypography.cardTitle.copyWith(fontSize: 14)),
                  const SizedBox(height: 8),
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: payments.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final p = payments[index];
                      final student = p['students'] as Map<String, dynamic>?;
                      final studentName = student?['full_name'] ?? 'بدون اسم';
                      final grade = student?['grade'] ?? '-';
                      final amount = p['amount_paid'] as num? ?? 0;
                      final dateStr = p['payment_date'] as String?;
                      final formattedDate = dateStr != null
                          ? DateFormat('yyyy-MM-dd • hh:mm a').format(DateTime.parse(dateStr))
                          : '-';
                      final notes = p['notes'] as String? ?? 'سداد اشتراك';

                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: AppRadius.mdRadius,
                          border: Border.all(color: AppColors.border),
                          boxShadow: AppShadows.card,
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: Colors.teal.withValues(alpha: 0.1),
                              child: const Icon(Icons.check_circle_rounded, color: Colors.teal, size: 20),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(studentName, style: AppTypography.cardTitle.copyWith(fontSize: 14)),
                                  const SizedBox(height: 2),
                                  Text(
                                    '$grade • $notes',
                                    style: AppTypography.caption.copyWith(color: AppColors.textSecondary),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    formattedDate,
                                    style: AppTypography.caption.copyWith(color: AppColors.textMuted, fontSize: 10.5),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '$amount ج.م',
                              style: AppTypography.metricMedium.copyWith(color: AppColors.primary, fontSize: 16),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              );
            },
            loading: () => const SkeletonLoader(height: 120),
            error: (e, _) => Text('Error: $e'),
          ),
        ],
      ),
    );
  }
}

class _PeriodFilterChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _PeriodFilterChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.fullRadius,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : AppColors.surface,
          borderRadius: AppRadius.fullRadius,
          border: Border.all(color: isSelected ? AppColors.primary : AppColors.border),
        ),
        child: Text(
          label,
          style: AppTypography.caption.copyWith(
            color: isSelected ? Colors.white : AppColors.textSecondary,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.normal,
            fontSize: 11.5,
          ),
        ),
      ),
    );
  }
}

