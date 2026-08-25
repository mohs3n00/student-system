import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui_kit/ui_kit.dart';
import 'package:data/data.dart';

final gradeFeesProvider = FutureProvider<Map<String, num>>((ref) async {
  final repo = ref.watch(teacherRepositoryProvider);
  return repo.getGradeFees();
});

class TeacherFeesScreen extends ConsumerStatefulWidget {
  const TeacherFeesScreen({super.key});

  @override
  ConsumerState<TeacherFeesScreen> createState() => _TeacherFeesScreenState();
}

class _TeacherFeesScreenState extends ConsumerState<TeacherFeesScreen> {
  final Map<String, TextEditingController> _controllers = {};
  bool _isSaving = false;
  bool _isInitialized = false;

  @override
  void initState() {
    super.initState();
    for (final grade in TeacherRepository.predefinedGrades) {
      _controllers[grade] = TextEditingController();
    }
  }

  @override
  void dispose() {
    for (final ctrl in _controllers.values) {
      ctrl.dispose();
    }
    super.dispose();
  }

  Future<void> _saveFees() async {
    setState(() => _isSaving = true);

    try {
      final Map<String, num> fees = {};
      for (final grade in TeacherRepository.predefinedGrades) {
        final text = _controllers[grade]?.text.trim() ?? '';
        final val = num.tryParse(text) ?? 0;
        fees[grade] = val;
      }

      final repo = ref.read(teacherRepositoryProvider);
      await repo.setGradeFees(fees);

      ref.invalidate(gradeFeesProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم حفظ إعدادات المصروفات بنجاح.'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تعذر حفظ المصروفات: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final feesAsync = ref.watch(gradeFeesProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('إعدادات المصروفات الشهرية'),
        centerTitle: true,
      ),
      body: SafeArea(
        child: feesAsync.when(
          data: (fees) {
            if (!_isInitialized) {
              for (final grade in TeacherRepository.predefinedGrades) {
                final currentFee = fees[grade] ?? 0;
                _controllers[grade]?.text = currentFee > 0 ? '$currentFee' : '';
              }
              _isInitialized = true;
            }

            return SingleChildScrollView(
              padding: AppSpacing.screenPadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: AppRadius.mdRadius,
                      border: Border.all(color: AppColors.primary.withOpacity(0.2)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.info_outline_rounded, color: AppColors.primary, size: 22),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'حدد قيمة الاشتراك الشهري لكل صف دراسي. سيتم تطبيق هذه المبالغ تلقائياً عند مسح رمز الطالب للدفع.',
                            style: AppTypography.caption.copyWith(color: AppColors.primaryDark, height: 1.4),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  const SectionHeader(
                    title: 'قائمة الرسوم حسب الصف الدراسي',
                    subtitle: 'جميع المبالغ بالجنيه المصري (EGP)',
                  ),
                  const SizedBox(height: 12),

                  ...TeacherRepository.predefinedGrades.map((grade) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: AppRadius.mdRadius,
                        border: Border.all(color: AppColors.border),
                        boxShadow: AppShadows.card,
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppColors.background,
                              borderRadius: AppRadius.smRadius,
                            ),
                            child: const Icon(Icons.school_rounded, color: AppColors.primary, size: 20),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              grade,
                              style: AppTypography.cardTitle.copyWith(fontSize: 15),
                            ),
                          ),
                          const SizedBox(width: 12),
                          SizedBox(
                            width: 110,
                            child: TextField(
                              controller: _controllers[grade],
                              keyboardType: TextInputType.number,
                              textAlign: TextAlign.center,
                              decoration: InputDecoration(
                                hintText: '0',
                                suffixText: 'ج.م',
                                suffixStyle: AppTypography.caption.copyWith(color: AppColors.textSecondary),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),

                  const SizedBox(height: 24),
                  PrimaryButton(
                    label: 'حفظ إعدادات المصروفات',
                    icon: Icons.check_circle_outline_rounded,
                    isLoading: _isSaving,
                    onPressed: _saveFees,
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, stack) => ErrorState(
            message: 'تعذر تحميل الرسوم',
            description: err.toString(),
            onRetry: () => ref.refresh(gradeFeesProvider),
          ),
        ),
      ),
    );
  }
}
