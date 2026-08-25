import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui_kit/ui_kit.dart';
import 'package:data/data.dart';
import '../../../core/services/qr_export_service.dart';

class TeacherEmptyCodesScreen extends ConsumerStatefulWidget {
  const TeacherEmptyCodesScreen({super.key});

  @override
  ConsumerState<TeacherEmptyCodesScreen> createState() => _TeacherEmptyCodesScreenState();
}

class _TeacherEmptyCodesScreenState extends ConsumerState<TeacherEmptyCodesScreen> {
  final _ctrl = TextEditingController(text: '10');
  bool _isLoading = true;
  bool _isActionLoading = false;
  String? _errorMsg;
  int _currentCount = 0;

  @override
  void initState() {
    super.initState();
    _loadCount();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _loadCount() async {
    try {
      final count = await ref.read(teacherRepositoryProvider).getEmptyStudentsCount();
      if (mounted) {
        setState(() {
          _currentCount = count;
          _isLoading = false;
          _errorMsg = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMsg = e.toString().replaceAll('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _generateBulkQR(List<Map<String, dynamic>> students) async {
    final scaffoldMsg = ScaffoldMessenger.of(context);
    scaffoldMsg.showSnackBar(
      const SnackBar(
        content: Row(
          children: [
            SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
            SizedBox(width: 12),
            Expanded(child: Text('جاري حفظ الرموز كصور في المعرض...')),
          ],
        ),
        duration: Duration(days: 1),
      ),
    );

    try {
      await QRExportService.exportStudentsQRCodesToGallery(students);
      scaffoldMsg.hideCurrentSnackBar();
      if (mounted) {
        scaffoldMsg.showSnackBar(
          const SnackBar(content: Text('تم حفظ وتصدير الأكواد الفارغة في المعرض بنجاح!'), backgroundColor: AppColors.success),
        );
      }
    } catch (e) {
      scaffoldMsg.hideCurrentSnackBar();
      if (mounted) {
        scaffoldMsg.showSnackBar(
          SnackBar(content: Text('حدث خطأ أثناء التصدير: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('الأكواد الفارغة'),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: AppRadius.mdRadius,
                    ),
                    child: Column(
                      children: [
                        Text('الأكواد الفارغة المتاحة', style: AppTypography.sectionTitle),
                        const SizedBox(height: 8),
                        Text('$_currentCount', style: AppTypography.display.copyWith(color: AppColors.primary)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (_errorMsg != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: AppRadius.smRadius),
                      child: Text(_errorMsg!, style: const TextStyle(color: AppColors.error, fontSize: 13)),
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (_currentCount > 0) ...[
                    ElevatedButton.icon(
                      onPressed: _isActionLoading ? null : () async {
                        setState(() => _isActionLoading = true);
                        try {
                          final repo = ref.read(teacherRepositoryProvider);
                          final students = await repo.getEmptyStudents();
                          if (mounted) {
                            await _generateBulkQR(students);
                            setState(() => _isActionLoading = false);
                          }
                        } catch (e) {
                          setState(() {
                            _errorMsg = e.toString().replaceAll('Exception: ', '');
                            _isActionLoading = false;
                          });
                        }
                      },
                      icon: const Icon(Icons.download_rounded),
                      label: const Text('تصدير الأكواد الحالية كصور (بدون بيانات)'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.successBackground,
                        foregroundColor: AppColors.success,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        elevation: 0,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: _isActionLoading ? null : () async {
                        final confirm = await showDialog<bool>(
                          context: context,
                          builder: (_) => AlertDialog(
                            title: const Text('حذف الأكواد الفارغة'),
                            content: const Text('هل أنت متأكد أنك تريد مسح جميع الأكواد الفارغة؟ لا يمكن التراجع عن هذا الإجراء.'),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
                              TextButton(onPressed: () => Navigator.pop(context, true), style: TextButton.styleFrom(foregroundColor: AppColors.error), child: const Text('حذف')),
                            ],
                          ),
                        );
                        if (confirm != true) return;

                        setState(() => _isActionLoading = true);
                        try {
                          final repo = ref.read(teacherRepositoryProvider);
                          await repo.deleteAllEmptyStudents();
                          setState(() {
                            _currentCount = 0;
                            _isActionLoading = false;
                            _errorMsg = null;
                          });
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم تفريغ الأكواد بنجاح')));
                          }
                        } catch (e) {
                          setState(() {
                            _errorMsg = e.toString().replaceAll('Exception: ', '');
                            _isActionLoading = false;
                          });
                        }
                      },
                      icon: const Icon(Icons.delete_sweep_rounded),
                      label: const Text('حذف الأكواد لتوفير المساحة'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red.shade50,
                        foregroundColor: AppColors.error,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        elevation: 0,
                      ),
                    ),
                    const SizedBox(height: 32),
                    const Divider(),
                    const SizedBox(height: 32),
                  ],
                  
                  Text('توليد أكواد جديدة:', style: AppTypography.pageTitle),
                  const SizedBox(height: 4),
                  Text('سيتم حفظ الأكواد الجديدة ويمكنك تصديرها وطباعتها وتوزيعها لاحقاً لربطها بالطلاب.', style: AppTypography.caption),
                  const SizedBox(height: 16),
                  
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _ctrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'العدد (بحد أقصى 200)',
                            border: OutlineInputBorder(),
                            contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _isActionLoading ? null : () async {
                      final count = int.tryParse(_ctrl.text.trim()) ?? 0;
                      if (count <= 0 || count > 200) {
                        setState(() => _errorMsg = 'الرجاء إدخال رقم صحيح بين 1 و 200');
                        return;
                      }
                      setState(() {
                        _isActionLoading = true;
                        _errorMsg = null;
                      });
                      try {
                        final repo = ref.read(teacherRepositoryProvider);
                        final students = await repo.generateEmptyStudents(count);
                        if (mounted) {
                          await _generateBulkQR(students);
                          setState(() => _isActionLoading = false);
                          _loadCount(); // refresh count
                        }
                      } catch (e) {
                        setState(() {
                          _errorMsg = e.toString().replaceAll('Exception: ', '');
                          _isActionLoading = false;
                        });
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary, 
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16)
                    ),
                    child: _isActionLoading 
                        ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Text('توليد وتصدير الآن', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),
    );
  }
}
