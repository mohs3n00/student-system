import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui_kit/ui_kit.dart';
import 'package:data/data.dart';
import '../../../core/services/qr_export_service.dart';
import 'teacher_students_screen.dart';

final teacherGroupsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final repo = ref.watch(teacherRepositoryProvider);
  return repo.getGroups();
});

class TeacherCoursesGroupsScreen extends ConsumerStatefulWidget {
  const TeacherCoursesGroupsScreen({super.key});

  @override
  ConsumerState<TeacherCoursesGroupsScreen> createState() => _TeacherCoursesGroupsScreenState();
}

class _TeacherCoursesGroupsScreenState extends ConsumerState<TeacherCoursesGroupsScreen> {
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';

  Timer? _searchDebounce;

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _exportGroupQR(Map<String, dynamic> group) async {
    final scaffoldMsg = ScaffoldMessenger.of(context);
    scaffoldMsg.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
            const SizedBox(width: 12),
            Expanded(child: Text('جاري إنشاء أكواد QR لمجموعة ${group['name']}...')),
          ],
        ),
        duration: const Duration(days: 1),
      ),
    );

    try {
      final students = await ref.read(teacherRepositoryProvider).getStudents(groupIdFilter: group['id']);
      scaffoldMsg.hideCurrentSnackBar();
      
      if (students.isEmpty) {
        scaffoldMsg.showSnackBar(const SnackBar(content: Text('لا يوجد طلاب في هذه المجموعة')));
        return;
      }
      
      final profile = await ref.read(currentUserProfileProvider.future);
      final teacherName = profile?['full_name'] as String?;
      
      final path = await QRExportService.exportGroupQRCodes(group['name'] ?? 'Group', students, teacherName: teacherName);
      scaffoldMsg.hideCurrentSnackBar();
      scaffoldMsg.showSnackBar(SnackBar(
        content: Text('تم التصدير بنجاح!\nالمسار: $path'),
        backgroundColor: AppColors.success,
        duration: const Duration(seconds: 4),
      ));
    } catch (e) {
      scaffoldMsg.hideCurrentSnackBar();
      scaffoldMsg.showSnackBar(SnackBar(content: Text('حدث خطأ أثناء التصدير: $e')));
    }
  }

  void _openCreateGroupDialog() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CreateGroupBottomSheet(
        onSuccess: () => ref.invalidate(teacherGroupsProvider),
      ),
    );
  }

  void _openBulkEnrollDialog(Map<String, dynamic> group) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _BulkEnrollBottomSheet(
        group: group,
        onSuccess: () => ref.invalidate(teacherGroupsProvider),
      ),
    );
  }

  void _openEditGroupDialog(Map<String, dynamic> group) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CreateGroupBottomSheet(
        group: group,
        onSuccess: () => ref.invalidate(teacherGroupsProvider),
      ),
    );
  }

  Future<void> _deleteGroup(Map<String, dynamic> group) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف المجموعة'),
        content: Text('هل أنت متأكد من رغبتك في حذف مجموعة "${group['name']}"؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('حذف'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final repo = ref.read(teacherRepositoryProvider);
      await repo.deleteGroup(group['id'] as String);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم حذف المجموعة بنجاح'), backgroundColor: AppColors.success),
        );
      }
      ref.invalidate(teacherGroupsProvider);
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
    final groupsAsync = ref.watch(teacherGroupsProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openCreateGroupDialog(),
        icon: const Icon(Icons.group_add_rounded),
        label: const Text('مجموعة جديدة'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      body: Column(
      children: [
        // Header Search & Action Bar
        Container(
          color: AppColors.surface,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (val) {
                    if (_searchDebounce?.isActive ?? false) _searchDebounce!.cancel();
                    _searchDebounce = Timer(const Duration(milliseconds: 500), () {
                      if (mounted) setState(() => _searchQuery = val.trim().toLowerCase());
                    });
                  },
                  decoration: InputDecoration(
                    hintText: 'بحث باسم المجموعة...',
                    isDense: true,
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded, size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: AppColors.border),

        // Groups List
        Expanded(
          child: RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () async => ref.refresh(teacherGroupsProvider.future),
            child: groupsAsync.when(
              data: (groups) {
                var list = groups;
                if (_searchQuery.isNotEmpty) {
                  list = list.where((g) {
                    final name = (g['name'] as String? ?? '').toLowerCase();
                    return name.contains(_searchQuery);
                  }).toList();
                }

                if (list.isEmpty) {
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(24.0),
                    children: [
                      const SizedBox(height: 100),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CircleAvatar(
                            radius: 36,
                            backgroundColor: AppColors.primaryLight,
                            child: const Icon(Icons.groups_outlined, size: 36, color: AppColors.primary),
                          ),
                          const SizedBox(height: 16),
                          Text('لا توجد مجموعات دراسية حالياً', style: AppTypography.pageTitle.copyWith(fontSize: 16)),
                          const SizedBox(height: 6),
                          Text(
                            'أنشئ مجموعاتك وفصولك لتوزيع الطلاب وأخذ الحضور والغياب بسهولة.',
                            style: AppTypography.caption.copyWith(color: AppColors.textSecondary),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 20),
                          PrimaryButton(
                            label: '+ إنشاء مجموعة دراسية الآن',
                            icon: Icons.add_rounded,
                            onPressed: _openCreateGroupDialog,
                          ),
                        ],
                      ),
                      const SizedBox(height: 100),
                    ],
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final g = list[index];
                    final name = g['name'] as String? ?? 'مجموعة';
                    final capacity = g['capacity'] as int? ?? 150;
                    final enrolledCount = g['active_enrolled_count'] as int? ?? 0;
                    final isFull = enrolledCount >= capacity;

                    return Container(
                      decoration: BoxDecoration(
                        borderRadius: AppRadius.mdRadius,
                        border: Border.all(color: AppColors.border),
                        boxShadow: AppShadows.card,
                      ),
                      child: Material(
                        color: AppColors.surface,
                        borderRadius: AppRadius.mdRadius,
                        child: InkWell(
                          borderRadius: AppRadius.mdRadius,
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => TeacherStudentsScreen(
                                  initialGroupId: g['id'] as String,
                                  groupName: name,
                                ),
                              ),
                            );
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(name, style: AppTypography.cardTitle.copyWith(fontSize: 16), overflow: TextOverflow.ellipsis),
                              ),
                              PopupMenuButton<String>(
                                onSelected: (val) {
                                  if (val == 'edit') {
                                    _openEditGroupDialog(g);
                                  } else if (val == 'export_qr') {
                                    _exportGroupQR(g);
                                  } else if (val == 'delete') {
                                    _deleteGroup(g);
                                  }
                                },
                                itemBuilder: (context) => [
                                  const PopupMenuItem(
                                    value: 'edit',
                                    child: Row(
                                      children: [
                                        Icon(Icons.edit_rounded, size: 18),
                                        SizedBox(width: 8),
                                        Text('تعديل المجموعة'),
                                      ],
                                    ),
                                  ),
                                  const PopupMenuItem(
                                    value: 'export_qr',
                                    child: Row(
                                      children: [
                                        Icon(Icons.qr_code_rounded, size: 18),
                                        SizedBox(width: 8),
                                        Text('تصدير أكواد QR'),
                                      ],
                                    ),
                                  ),
                                  const PopupMenuItem(
                                    value: 'delete',
                                    child: Row(
                                      children: [
                                        Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.error),
                                        SizedBox(width: 8),
                                        Text('حذف المجموعة', style: TextStyle(color: AppColors.error)),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: isFull ? AppColors.errorBackground : AppColors.primaryLight,
                                  borderRadius: AppRadius.fullRadius,
                                ),
                                child: Text(
                                  '$enrolledCount / $capacity طالب',
                                  style: AppTypography.caption.copyWith(
                                    color: isFull ? AppColors.error : AppColors.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: capacity > 0 ? (enrolledCount / capacity).clamp(0.0, 1.0) : 0,
                              backgroundColor: AppColors.surfaceMuted,
                              valueColor: AlwaysStoppedAnimation<Color>(isFull ? AppColors.error : AppColors.primary),
                              minHeight: 6,
                            ),
                          ),
                          const SizedBox(height: 12),

                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  isFull ? 'المجموعة ممتلئة بالكامل' : 'المتبقي: ${capacity - enrolledCount} مقاعد',
                                  style: AppTypography.caption.copyWith(
                                    color: isFull ? AppColors.error : AppColors.textMuted,
                                    fontWeight: isFull ? FontWeight.w700 : FontWeight.normal,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              ElevatedButton.icon(
                                onPressed: isFull ? null : () => _openBulkEnrollDialog(g),
                                icon: const Icon(Icons.group_add_rounded, size: 16),
                                label: const Text('تسجيل طلاب بالمجموعة'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  textStyle: AppTypography.button.copyWith(fontSize: 11),
                                  minimumSize: Size.zero,
                                ),
                              ),
                            ],
                          ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
              loading: () => ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [SizedBox(height: 100), Center(child: CircularProgressIndicator())],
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
                            Text('تعذر تحميل المجموعات', style: AppTypography.pageTitle.copyWith(fontSize: 16)),
                            const SizedBox(height: 6),
                            Text(err.toString(), style: AppTypography.caption.copyWith(color: AppColors.textSecondary)),
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              onPressed: () => ref.refresh(teacherGroupsProvider),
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

class _CreateGroupBottomSheet extends ConsumerStatefulWidget {
  final VoidCallback onSuccess;
  final Map<String, dynamic>? group;

  const _CreateGroupBottomSheet({required this.onSuccess, this.group});

  @override
  ConsumerState<_CreateGroupBottomSheet> createState() => _CreateGroupBottomSheetState();
}

class _CreateGroupBottomSheetState extends ConsumerState<_CreateGroupBottomSheet> {
  final _nameCtrl = TextEditingController();
  final _capacityCtrl = TextEditingController(text: '150');
  bool _isLoading = false;
  String? _error;
  
  @override
  void initState() {
    super.initState();
    if (widget.group != null) {
      _nameCtrl.text = widget.group!['name'] as String? ?? '';
      _capacityCtrl.text = (widget.group!['capacity'] as int? ?? 150).toString();
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();

    if (name.isEmpty) {
      setState(() => _error = 'يرجى إدخال اسم المجموعة.');
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final repo = ref.read(teacherRepositoryProvider);
      if (widget.group != null) {
        await repo.updateGroup(
          groupId: widget.group!['id'] as String,
          name: name,
        );
      } else {
        await repo.createGroupDirect(
          name: name,
          capacity: 150, // Default capacity since user only wants to input name
        );
      }
      widget.onSuccess();
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(widget.group != null ? 'تم تعديل المجموعة بنجاح.' : 'تم إنشاء المجموعة بنجاح.'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      setState(() => _error = e.toString().replaceAll('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(top: 20, left: 20, right: 20, bottom: MediaQuery.of(context).viewInsets.bottom + 20),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(widget.group != null ? 'تعديل المجموعة' : 'إنشاء مجموعة جديدة', style: AppTypography.pageTitle.copyWith(fontSize: 18)),
              IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.pop(context)),
            ],
          ),
          const SizedBox(height: 16),
          if (_error != null) ...[
            Text(_error!, style: const TextStyle(color: AppColors.error)),
            const SizedBox(height: 12),
          ],

          TextField(
            controller: _nameCtrl,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'اسم المجموعة (مثال: مجموعة السبت والثلاثاء 5:00 م - تالتة ثانوي)',
              prefixIcon: Icon(Icons.group_outlined),
            ),
          ),
          const SizedBox(height: 24),

          PrimaryButton(
            label: widget.group != null ? 'حفظ التعديلات' : 'إنشاء المجموعة',
            isLoading: _isLoading,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}

class _BulkEnrollBottomSheet extends ConsumerStatefulWidget {
  final Map<String, dynamic> group;
  final VoidCallback onSuccess;

  const _BulkEnrollBottomSheet({required this.group, required this.onSuccess});

  @override
  ConsumerState<_BulkEnrollBottomSheet> createState() => _BulkEnrollBottomSheetState();
}

class _BulkEnrollBottomSheetState extends ConsumerState<_BulkEnrollBottomSheet> {
  final Set<String> _selectedStudentIds = {};
  bool _isLoading = false;
  String? _error;

  Future<void> _submit() async {
    if (_selectedStudentIds.isEmpty) {
      setState(() => _error = 'يرجى اختيار طالب واحد على الأقل.');
      return;
    }

    final groupId = widget.group['id'] as String;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final repo = ref.read(teacherRepositoryProvider);
      await repo.enrollStudentsToGroup(
        groupId: groupId,
        studentIds: _selectedStudentIds.toList(),
      );

      widget.onSuccess();
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تم تسجيل ${_selectedStudentIds.length} طلاب بالمجموعة بنجاح.'), backgroundColor: AppColors.success),
        );
      }
    } catch (e) {
      setState(() => _error = e.toString().replaceAll('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final studentsAsync = ref.watch(teacherStudentsListProvider(const TeacherStudentsFilter(status: 'active')));
    final groupName = widget.group['name'] as String? ?? 'المجموعة';
    final capacity = widget.group['capacity'] as int? ?? 150;
    final currentCount = widget.group['active_enrolled_count'] as int? ?? 0;
    final remainingCapacity = capacity - currentCount;

    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text('تسجيل طلاب — $groupName', style: AppTypography.pageTitle.copyWith(fontSize: 16), overflow: TextOverflow.ellipsis),
              ),
              IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.pop(context)),
            ],
          ),
          Text(
            'المقاعد المتبقية: $remainingCapacity مقعد • تم تحديد (${_selectedStudentIds.length}) طلاب',
            style: AppTypography.caption.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),

          if (_error != null) ...[
            Container(
              padding: const EdgeInsets.all(10),
              color: AppColors.errorBackground,
              child: Text(_error!, style: const TextStyle(color: AppColors.error, fontSize: 12)),
            ),
            const SizedBox(height: 10),
          ],

          Expanded(
            child: studentsAsync.when(
              data: (allStudents) {
                // Filter out students who are already enrolled in ANY active group
                final students = allStudents.where((s) {
                  final enrollments = s['enrollments'] as List<dynamic>? ?? [];
                  final hasActiveEnrollment = enrollments.any((e) => e['status'] == 'active');
                  return !hasActiveEnrollment;
                }).toList();

                if (students.isEmpty) {
                  return const Center(child: Text('جميع الطلاب مضافين بالفعل في مجموعات. لا يوجد طلاب متاحين.'));
                }

                return ListView.separated(
                  itemCount: students.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final s = students[index];
                    final id = s['id'] as String;
                    final name = s['full_name'] as String? ?? 'طالب';
                    final grade = s['grade'] as String? ?? '';
                    final isSelected = _selectedStudentIds.contains(id);

                    return CheckboxListTile(
                      value: isSelected,
                      title: Text(name, style: AppTypography.cardTitle.copyWith(fontSize: 14)),
                      subtitle: Text(grade, style: AppTypography.caption),
                      activeColor: AppColors.primary,
                      onChanged: (val) {
                        setState(() {
                          if (val == true) {
                            if (_selectedStudentIds.length >= remainingCapacity) {
                              _error = 'لا يمكن اختيار المزيد؛ تجاوزت السعة المتبقية بالمجموعة ($remainingCapacity مقاعد).';
                              return;
                            }
                            _selectedStudentIds.add(id);
                            _error = null;
                          } else {
                            _selectedStudentIds.remove(id);
                          }
                        });
                      },
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Error: $e')),
            ),
          ),

          const SizedBox(height: 16),
          PrimaryButton(
            label: 'تأكيد تسجيل (${_selectedStudentIds.length}) طلاب بالمجموعة',
            isLoading: _isLoading,
            onPressed: _selectedStudentIds.isNotEmpty ? _submit : null,
          ),
        ],
      ),
    );
  }
}
