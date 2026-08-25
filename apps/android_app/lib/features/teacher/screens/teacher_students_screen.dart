import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui_kit/ui_kit.dart';
import 'package:data/data.dart';
import 'teacher_student_profile_screen.dart';

import 'teacher_courses_groups_screen.dart';
import 'teacher_dashboard_screen.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../core/services/qr_export_service.dart';
import 'teacher_link_student_scanner.dart';
@immutable
class TeacherStudentsFilter {
  final String status;
  final String grade;
  final String group;
  final String query;

  const TeacherStudentsFilter({
    this.status = 'active',
    this.grade = 'all',
    this.group = 'all',
    this.query = '',
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TeacherStudentsFilter &&
          runtimeType == other.runtimeType &&
          status == other.status &&
          grade == other.grade &&
          group == other.group &&
          query == other.query;

  @override
  int get hashCode => Object.hash(status, grade, group, query);
}

final teacherStudentsListProvider = FutureProvider.family<List<Map<String, dynamic>>, TeacherStudentsFilter>((ref, filter) async {
  final repo = ref.watch(teacherRepositoryProvider);
  return repo.getStudents(
    statusFilter: filter.status,
    gradeFilter: filter.grade,
    groupIdFilter: filter.group,
    query: filter.query,
  );
});

class TeacherStudentsScreen extends ConsumerStatefulWidget {
  final String? initialGroupId;
  final String? groupName;

  const TeacherStudentsScreen({
    super.key,
    this.initialGroupId,
    this.groupName,
  });

  @override
  ConsumerState<TeacherStudentsScreen> createState() => _TeacherStudentsScreenState();
}

class _TeacherStudentsScreenState extends ConsumerState<TeacherStudentsScreen> {
  final _searchController = TextEditingController();
  String _searchQuery = '';
  String _statusFilter = 'active'; // 'active', 'archived', 'all'
  String _selectedGrade = 'all'; // 'all' or one of TeacherRepository.predefinedGrades

  bool _isSelectionMode = false;
  final Set<String> _selectedStudentIds = {};
  
  Timer? _searchDebounce;

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _openAddStudentDialog({String? initialGrade}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddStudentBottomSheet(
        initialGrade: initialGrade ?? (_selectedGrade != 'all' ? _selectedGrade : TeacherRepository.predefinedGrades.first),
        onSuccess: () {
          ref.invalidate(teacherStudentsListProvider);
          ref.invalidate(teacherDashboardStatsProvider);
          ref.invalidate(teacherGroupsProvider);
        },
      ),
    );
  }

  void _openAddStudentDialogWithCode(String qrToken) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddStudentBottomSheet(
        initialGrade: (_selectedGrade != 'all' ? _selectedGrade : TeacherRepository.predefinedGrades.first),
        pendingQrToken: qrToken,
        onSuccess: () {
          ref.invalidate(teacherStudentsListProvider);
          ref.invalidate(teacherDashboardStatsProvider);
          ref.invalidate(teacherGroupsProvider);
        },
      ),
    );
  }

  Future<void> _handleLinkStudentScanner() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const TeacherLinkStudentScannerScreen()),
    );
    if (result != null && result is String && mounted) {
      _openAddStudentDialogWithCode(result);
    }
  }

  void _showFabMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 24),
              decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)),
            ),
            ListTile(
              leading: const CircleAvatar(backgroundColor: AppColors.primaryLight, child: Icon(Icons.person_add_rounded, color: AppColors.primary)),
              title: Text('إضافة طالب جديد', style: AppTypography.cardTitle),
              subtitle: Text('تسجيل بيانات طالب وإنشاء رمز QR جديد له', style: AppTypography.caption),
              onTap: () {
                Navigator.pop(context);
                _openAddStudentDialog();
              },
            ),
            const Divider(),
            ListTile(
              leading: const CircleAvatar(backgroundColor: AppColors.successBackground, child: Icon(Icons.qr_code_scanner_rounded, color: AppColors.success)),
              title: Text('تعريف كود بطالب', style: AppTypography.cardTitle),
              subtitle: Text('امسح كود مطبوع مسبقاً لربطه بطالب جديد', style: AppTypography.caption),
              onTap: () {
                Navigator.pop(context);
                _handleLinkStudentScanner();
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showStudentQR(Map<String, dynamic> student) {
    final name = student['full_name'] as String? ?? 'الطالب';
    final grade = student['grade'] as String? ?? '';
    final qrToken = student['qr_token'] as String? ?? '';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(name, textAlign: TextAlign.center, style: AppTypography.cardTitle.copyWith(fontSize: 16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              grade,
              style: AppTypography.caption.copyWith(color: AppColors.primary, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: AppRadius.mdRadius,
                border: Border.all(color: AppColors.border),
              ),
              child: QrImageView(
                data: qrToken,
                version: QrVersions.auto,
                size: 200.0,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'الرمز يحتوي حصراً على كود الطالب المشفر بدون أي بيانات شخصية.',
              style: AppTypography.caption.copyWith(color: AppColors.textMuted, fontSize: 10.5),
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    );
  }

  Future<void> _generateBulkQR(List<Map<String, dynamic>> students, {bool useSelection = true}) async {
    final studentsToExport = useSelection
        ? students.where((s) => _selectedStudentIds.contains(s['id'])).toList()
        : students;
    if (studentsToExport.isEmpty) return;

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
      final profile = await ref.read(currentUserProfileProvider.future);
      final teacherName = profile?['full_name'] as String?;
      
      await QRExportService.exportStudentsQRCodesToGallery(studentsToExport, teacherName: teacherName);
      scaffoldMsg.hideCurrentSnackBar();
      scaffoldMsg.showSnackBar(
        SnackBar(
          content: Text('تم حفظ ${studentsToExport.length} كود في المعرض (Gallery) بنجاح.'),
          backgroundColor: AppColors.success,
        ),
      );
      setState(() {
        _selectedStudentIds.clear();
        _isSelectionMode = false;
      });
    } catch (e) {
      scaffoldMsg.hideCurrentSnackBar();
      scaffoldMsg.showSnackBar(
        SnackBar(
          content: Text('حدث خطأ أثناء الحفظ: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Future<void> _bulkArchive() async {
    if (_selectedStudentIds.isEmpty) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('أرشفة الطلاب المحددين'),
        content: Text('هل أنت متأكد من أرشفة ${_selectedStudentIds.length} طالب؟ ستبقى سجلاتهم التاريخية محفوظة.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white),
            child: const Text('أرشفة'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    final repo = ref.read(teacherRepositoryProvider);
    await repo.bulkArchiveStudents(_selectedStudentIds.toList());
    ref.invalidate(teacherStudentsListProvider);
    ref.invalidate(teacherDashboardStatsProvider);
    setState(() {
      _selectedStudentIds.clear();
      _isSelectionMode = false;
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تمت أرشفة الطلاب المحددين بنجاح.'), backgroundColor: AppColors.success),
      );
    }
  }

  Future<void> _bulkDelete() async {
    if (_selectedStudentIds.isEmpty) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف الطلاب المحددين'),
        content: Text('هل أنت متأكد من حذف ${_selectedStudentIds.length} طالب بشكل نهائي؟ سيتم مسح كافة سجلات الدفع والحضور المرتبطة بهم.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white),
            child: const Text('حذف نهائي'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    final repo = ref.read(teacherRepositoryProvider);
    try {
      await repo.deleteStudents(_selectedStudentIds.toList());
      
      ref.invalidate(teacherStudentsListProvider);
      ref.invalidate(teacherDashboardStatsProvider);
      setState(() {
        _selectedStudentIds.clear();
        _isSelectionMode = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم حذف الطلاب المحددين بنجاح.'), backgroundColor: AppColors.success),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('حدث خطأ أثناء الحذف: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  Future<void> _bulkAddToGroup(List<Map<String, dynamic>> groups) async {
    if (_selectedStudentIds.isEmpty || groups.isEmpty) return;

    String selectedGroup = groups.first['id'] as String;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('إضافة لمجموعة دراسية'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('اختر المجموعة لتسجيل ${_selectedStudentIds.length} طالب بها:'),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: selectedGroup,
                isExpanded: true,
                items: groups.map((g) {
                  return DropdownMenuItem(
                    value: g['id'] as String,
                    child: Text('${g['name']} (${g['active_enrolled_count'] ?? 0}/${g['capacity'] ?? 150} طالب)'),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) {
                    setDialogState(() {
                      selectedGroup = val;
                    });
                  }
                },
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
              child: const Text('إضافة للمجموعة'),
            ),
          ],
        ),
      ),
    );

    if (confirm != true || !mounted) return;

    try {
      final repo = ref.read(teacherRepositoryProvider);
      await repo.enrollStudentsToGroup(
        groupId: selectedGroup,
        studentIds: _selectedStudentIds.toList(),
      );

      ref.invalidate(teacherStudentsListProvider);
      ref.invalidate(teacherGroupsProvider);
      setState(() {
        _selectedStudentIds.clear();
        _isSelectionMode = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تسجيل الطلاب في المجموعة بنجاح.'), backgroundColor: AppColors.success),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceAll('Exception: ', '')), backgroundColor: AppColors.error),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentFilter = TeacherStudentsFilter(
      status: _statusFilter,
      grade: _selectedGrade,
      group: widget.initialGroupId ?? 'all',
      query: _searchQuery,
    );

    final studentsAsync = ref.watch(teacherStudentsListProvider(currentFilter));
    final groupsAsync = ref.watch(teacherGroupsProvider);

    return Scaffold(
      backgroundColor: widget.initialGroupId != null ? AppColors.background : Colors.transparent,
      appBar: widget.initialGroupId != null
          ? AppBar(
              title: Text(widget.groupName ?? 'طلاب المجموعة', style: AppTypography.pageTitle.copyWith(color: Colors.white)),
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            )
          : null,
      floatingActionButton: _isSelectionMode
          ? null
          : FloatingActionButton.extended(
              onPressed: _showFabMenu,
              icon: const Icon(Icons.add_rounded),
              label: const Text('إضافة طالب'),
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
            ),
      body: Column(
        children: [
        // 1. Grade Tabs Bar (Horizontal Scroll)
        Container(
          color: AppColors.surface,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _GradeTabPill(
                  label: 'جميع الصفوف',
                  isSelected: _selectedGrade == 'all',
                  onTap: () => setState(() => _selectedGrade = 'all'),
                ),
                const SizedBox(width: 6),
                ...TeacherRepository.predefinedGrades.map((g) => Padding(
                  padding: const EdgeInsets.only(left: 6.0),
                  child: _GradeTabPill(
                    label: g,
                    isSelected: _selectedGrade == g,
                    onTap: () => setState(() => _selectedGrade = g),
                  ),
                )),
              ],
            ),
          ),
        ),

        // 2. Action Header: Search & Add Student Button
        Container(
          color: AppColors.surface,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      onChanged: (val) {
                        if (_searchDebounce?.isActive ?? false) _searchDebounce!.cancel();
                        _searchDebounce = Timer(const Duration(milliseconds: 500), () {
                          if (mounted) setState(() => _searchQuery = val.trim().toLowerCase());
                        });
                      },
                      decoration: InputDecoration(
                        hintText: 'بحث بالاسم أو الهاتف...',
                        isDense: true,
                        prefixIcon: const Icon(Icons.search_rounded, size: 20),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear_rounded, size: 18),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _searchQuery = '');
                                },
                              )
                            : null,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                    ),
                  ),
                  // Add student button moved to FAB
                ],
              ),
              const SizedBox(height: 8),

              // Status & Selection Controls
              Row(
                children: [
                  _FilterChip(
                    label: 'النشطون',
                    isSelected: _statusFilter == 'active',
                    onTap: () => setState(() {
                      _statusFilter = 'active';
                      _selectedStudentIds.clear();
                    }),
                  ),
                  const SizedBox(width: 6),
                  _FilterChip(
                    label: 'المؤرشفون',
                    isSelected: _statusFilter == 'archived',
                    onTap: () => setState(() {
                      _statusFilter = 'archived';
                      _selectedStudentIds.clear();
                    }),
                  ),
                  const SizedBox(width: 6),
                  _FilterChip(
                    label: 'الكل',
                    isSelected: _statusFilter == 'all',
                    onTap: () => setState(() {
                      _statusFilter = 'all';
                      _selectedStudentIds.clear();
                    }),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: Icon(_isSelectionMode ? Icons.checklist_rounded : Icons.checklist_rtl_rounded, color: AppColors.primary, size: 22),
                    tooltip: _isSelectionMode ? 'إلغاء التحديد' : 'تحديد متعدد للعمليات الجماعية',
                    onPressed: () {
                      setState(() {
                        _isSelectionMode = !_isSelectionMode;
                        _selectedStudentIds.clear();
                      });
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: AppColors.border),

        // 3. Students List
        Expanded(
          child: RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () async => ref.refresh(teacherStudentsListProvider(currentFilter).future),
            child: studentsAsync.when(
              data: (students) {
                if (students.isEmpty) {
                  final gradeName = _selectedGrade != 'all' ? _selectedGrade : 'هذا القسم';
                  return Center(
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CircleAvatar(
                            radius: 36,
                            backgroundColor: AppColors.primaryLight,
                            child: const Icon(Icons.school_outlined, size: 36, color: AppColors.primary),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            _searchQuery.isEmpty ? 'لا يوجد طلاب مسجلون في $gradeName' : 'لا توجد نتائج مطابقة للبحث',
                            style: AppTypography.pageTitle.copyWith(fontSize: 16),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _searchQuery.isEmpty
                                ? 'اضغط على الزر أدناه لتسجيل طالب وتوليد رمز QR الخاص به فورياً.'
                                : 'تأكد من كتابة الاسم أو رقم الهاتف بشكل صحيح.',
                            style: AppTypography.caption.copyWith(color: AppColors.textSecondary),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 20),
                          PrimaryButton(
                            label: '+ إضافة طالب جديد',
                            icon: Icons.person_add_alt_1_rounded,
                            onPressed: _showFabMenu,
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return Column(
                  children: [
                    // Bulk Selection Actions Bar
                    if (_isSelectionMode)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        color: AppColors.primaryLight,
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              Checkbox(
                                value: _selectedStudentIds.length == students.length && students.isNotEmpty,
                                onChanged: (val) {
                                  setState(() {
                                    if (val == true) {
                                      _selectedStudentIds.addAll(students.map((s) => s['id'] as String));
                                    } else {
                                      _selectedStudentIds.clear();
                                    }
                                  });
                                },
                              ),
                              Text('(${_selectedStudentIds.length}/${students.length})', style: AppTypography.caption.copyWith(fontWeight: FontWeight.w700, color: AppColors.primaryDark)),
                              const SizedBox(width: 8),
                              ElevatedButton.icon(
                                onPressed: _selectedStudentIds.isNotEmpty ? () => _generateBulkQR(students) : null,
                                icon: const Icon(Icons.qr_code_2_rounded, size: 15),
                                label: const Text('طباعة رموز QR'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  textStyle: AppTypography.button.copyWith(fontSize: 11),
                                  minimumSize: Size.zero,
                                ),
                              ),
                              const SizedBox(width: 6),
                              groupsAsync.when(
                                data: (groups) => ElevatedButton.icon(
                                  onPressed: _selectedStudentIds.isNotEmpty && groups.isNotEmpty ? () => _bulkAddToGroup(groups) : null,
                                  icon: const Icon(Icons.group_add_rounded, size: 15),
                                  label: const Text('إضافة لمجموعة'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.teal,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    textStyle: AppTypography.button.copyWith(fontSize: 11),
                                    minimumSize: Size.zero,
                                  ),
                                ),
                                loading: () => const SizedBox(),
                                error: (_, __) => const SizedBox(),
                              ),
                              const SizedBox(width: 6),
                              OutlinedButton.icon(
                                onPressed: _selectedStudentIds.isNotEmpty ? _bulkArchive : null,
                                icon: const Icon(Icons.archive_outlined, size: 15),
                                label: const Text('أرشفة'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.error,
                                  side: const BorderSide(color: AppColors.error),
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  minimumSize: Size.zero,
                                  textStyle: AppTypography.button.copyWith(fontSize: 11),
                                ),
                              ),
                              const SizedBox(width: 6),
                              OutlinedButton.icon(
                                onPressed: _selectedStudentIds.isNotEmpty ? _bulkDelete : null,
                                icon: const Icon(Icons.delete_forever_rounded, size: 15),
                                label: const Text('حذف'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.error,
                                  side: const BorderSide(color: AppColors.error),
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  minimumSize: Size.zero,
                                  textStyle: AppTypography.button.copyWith(fontSize: 11),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                    Expanded(
                      child: ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        itemCount: students.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final s = students[index];
                          final id = s['id'] as String;
                          final name = s['full_name'] as String? ?? 'بدون اسم';
                          final grade = s['grade'] as String? ?? 'الصف غير محدد';
                          final school = s['school'] as String?;
                          final phone = s['parent_phone'] as String? ?? '-';
                          final status = s['status'] as String? ?? 'active';
                          final isArchived = status == 'archived';
                          final isSelected = _selectedStudentIds.contains(id);

                          return InkWell(
                            onTap: _isSelectionMode
                                ? () {
                                    setState(() {
                                      if (isSelected) {
                                        _selectedStudentIds.remove(id);
                                      } else {
                                        _selectedStudentIds.add(id);
                                      }
                                    });
                                  }
                                : () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => TeacherStudentProfileScreen(studentId: id),
                                      ),
                                    );
                                  },
                            borderRadius: AppRadius.mdRadius,
                            child: Container(
                              padding: const EdgeInsets.all(14.0),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: AppRadius.mdRadius,
                                border: Border.all(color: isSelected ? AppColors.primary : AppColors.border, width: isSelected ? 1.5 : 1),
                                boxShadow: AppShadows.card,
                              ),
                              child: Row(
                                children: [
                                  if (_isSelectionMode)
                                    Padding(
                                      padding: const EdgeInsets.only(left: 8.0),
                                      child: Checkbox(
                                        value: isSelected,
                                        onChanged: (val) {
                                          setState(() {
                                            if (val == true) {
                                              _selectedStudentIds.add(id);
                                            } else {
                                              _selectedStudentIds.remove(id);
                                            }
                                          });
                                        },
                                      ),
                                    )
                                  else
                                    CircleAvatar(
                                      backgroundColor: isArchived ? AppColors.surfaceMuted : AppColors.primaryLight,
                                      child: Icon(Icons.person_rounded, color: isArchived ? AppColors.textMuted : AppColors.primary),
                                    ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                name,
                                                style: AppTypography.cardTitle.copyWith(fontSize: 15),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            StatusBadge.fromString(status),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          [grade, if (school != null && school.isNotEmpty) school].join(' • '),
                                          style: AppTypography.caption.copyWith(color: AppColors.textSecondary),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'هاتف ولي الأمر: $phone',
                                          style: AppTypography.caption.copyWith(color: AppColors.textMuted, fontSize: 11),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (!_isSelectionMode)
                                    IconButton(
                                      icon: const Icon(Icons.qr_code_rounded, color: AppColors.primary, size: 26),
                                      tooltip: 'عرض رمز QR',
                                      onPressed: () => _showStudentQR(s),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
              loading: () => ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: 5,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, __) => const SkeletonLoader(height: 75),
              ),
              error: (err, stack) => ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  SizedBox(
                    height: 300,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(20.0),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.error_outline_rounded, size: 40, color: AppColors.error),
                            const SizedBox(height: 12),
                            Text('تعذر تحميل قائمة الطلاب', style: AppTypography.pageTitle.copyWith(fontSize: 16)),
                            const SizedBox(height: 6),
                            Text(err.toString(), style: AppTypography.caption.copyWith(color: AppColors.textSecondary), textAlign: TextAlign.center),
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              onPressed: () => ref.refresh(teacherStudentsListProvider(currentFilter)),
                              icon: const Icon(Icons.refresh_rounded),
                              label: const Text('إعادة المحاولة'),
                              style: ElevatedButton.styleFrom(minimumSize: Size.zero),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
}

class _GradeTabPill extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _GradeTabPill({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.smRadius,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : AppColors.surfaceMuted,
          borderRadius: AppRadius.smRadius,
          border: Border.all(color: isSelected ? AppColors.primary : AppColors.border),
        ),
        child: Text(
          label,
          style: AppTypography.caption.copyWith(
            color: isSelected ? Colors.white : AppColors.textPrimary,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.normal,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _FilterChip({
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
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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

class _AddStudentBottomSheet extends ConsumerStatefulWidget {
  final String initialGrade;
  final VoidCallback onSuccess;
  final String? pendingQrToken;

  const _AddStudentBottomSheet({
    required this.initialGrade,
    required this.onSuccess,
    this.pendingQrToken,
  });

  @override
  ConsumerState<_AddStudentBottomSheet> createState() => _AddStudentBottomSheetState();
}

class _AddStudentBottomSheetState extends ConsumerState<_AddStudentBottomSheet> {
  final _nameCtrl = TextEditingController();
  final _parentPhoneCtrl = TextEditingController();

  late String _selectedGrade;
  String? _selectedGroupId;

  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _selectedGrade = widget.initialGrade;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _parentPhoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit({bool addAnother = false}) async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'الرجاء إدخال اسم الطالب.');
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final repo = ref.read(teacherRepositoryProvider);
      
      if (widget.pendingQrToken != null) {
        await repo.registerStudentFromCode(
          qrToken: widget.pendingQrToken!,
          fullName: name,
          grade: _selectedGrade,
          parentPhone: _parentPhoneCtrl.text.trim().isNotEmpty ? _parentPhoneCtrl.text.trim() : null,
          initialGroupId: _selectedGroupId,
        );
      } else {
        await repo.createStudent(
          fullName: name,
          grade: _selectedGrade,
          parentPhone: _parentPhoneCtrl.text.trim().isNotEmpty ? _parentPhoneCtrl.text.trim() : null,
          initialGroupId: _selectedGroupId,
        );
      }

      widget.onSuccess();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(widget.pendingQrToken != null 
                ? '✓ تم ربط الكود وتسجيل الطالب ($name) بنجاح.'
                : '✓ تمت إضافة الطالب ($name) وتوليد رمز QR بنجاح.'),
            backgroundColor: AppColors.success,
            duration: const Duration(seconds: 2),
          ),
        );

        if (addAnother) {
          _nameCtrl.clear();
          _parentPhoneCtrl.clear();
          setState(() {
            _isLoading = false;
          });
        } else {
          Navigator.pop(context);
        }
      }
    } catch (e) {
      setState(() => _error = e.toString().replaceAll('Exception: ', ''));
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final groupsAsync = ref.watch(teacherGroupsProvider);

    return Container(
      padding: EdgeInsets.only(
        top: 20,
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(widget.pendingQrToken != null ? 'تعريف رمز لطالب' : 'إضافة طالب جديد', style: AppTypography.pageTitle.copyWith(fontSize: 18)),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 12),

            if (_error != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.errorBackground,
                  borderRadius: AppRadius.smRadius,
                ),
                child: Text(_error!, style: const TextStyle(color: AppColors.error, fontSize: 13)),
              ),
              const SizedBox(height: 12),
            ],

            // Student Name
            TextField(
              controller: _nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'اسم الطالب رباعي *', prefixIcon: Icon(Icons.person_outline)),
            ),
            const SizedBox(height: 12),

            // Grade Dropdown
            DropdownButtonFormField<String>(
              initialValue: _selectedGrade,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'الصف الدراسي الإلزامي *',
                prefixIcon: Icon(Icons.school_outlined),
              ),
              items: TeacherRepository.predefinedGrades.map((g) {
                return DropdownMenuItem(value: g, child: Text(g));
              }).toList(),
              onChanged: (val) {
                if (val != null) setState(() => _selectedGrade = val);
              },
            ),
            const SizedBox(height: 12),

            // Optional Group Assignment
            groupsAsync.when(
              data: (groups) {
                return Column(
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: _selectedGroupId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'المجموعة الدراسية (اختياري)',
                        prefixIcon: Icon(Icons.group_outlined),
                      ),
                      items: [
                        const DropdownMenuItem(value: null, child: Text('بدون مجموعة حالياً', overflow: TextOverflow.ellipsis)),
                        ...groups.map((g) => DropdownMenuItem(
                          value: g['id'] as String,
                          child: Text('${g['name']} (${g['active_enrolled_count'] ?? 0}/${g['capacity'] ?? 150} طالب)', overflow: TextOverflow.ellipsis),
                        )),
                      ],
                      onChanged: (val) => setState(() => _selectedGroupId = val),
                    ),
                    const SizedBox(height: 12),
                  ],
                );
              },
              loading: () => const SizedBox(),
              error: (_, __) => const SizedBox(),
            ),

            TextField(
              controller: _parentPhoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'هاتف ولي الأمر', prefixIcon: Icon(Icons.phone_outlined)),
            ),
            const SizedBox(height: 20),

            // Action Buttons
            PrimaryButton(
              label: widget.pendingQrToken != null ? 'حفظ وربط الرمز بالطالب' : 'حفظ وتوليد رمز QR للطالب',
              icon: Icons.qr_code_rounded,
              isLoading: _isLoading,
              onPressed: () => _submit(addAnother: false),
            ),
            if (widget.pendingQrToken == null) ...[
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _isLoading ? null : () => _submit(addAnother: true),
                  icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                  label: const Text('حفظ وإضافة طالب آخر'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.primary),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
