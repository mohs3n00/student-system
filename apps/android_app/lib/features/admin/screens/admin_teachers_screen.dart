import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui_kit/ui_kit.dart';
import 'package:data/data.dart';
import '../providers/admin_providers.dart';
import 'package:intl/intl.dart';

class AdminTeachersScreen extends ConsumerStatefulWidget {
  const AdminTeachersScreen({super.key});

  @override
  ConsumerState<AdminTeachersScreen> createState() => _AdminTeachersScreenState();
}

class _AdminTeachersScreenState extends ConsumerState<AdminTeachersScreen> {
  final _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showTeacherDetails(Map<String, dynamic> teacher) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _TeacherDetailsBottomSheet(teacher: teacher),
    );
  }

  Future<void> _toggleTeacherStatus(BuildContext context, String profileId, String teacherName, bool currentStatus) async {
    final actionName = currentStatus ? 'إيقاف حساب' : 'تنشيط حساب';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('$actionName $teacherName'),
        content: Text(
          currentStatus
              ? 'هل أنت متأكد من رغبتك في إيقاف حساب هذا المعلم؟ لن يتمكن من تسجيل الدخول حتى تتم إعادة التنشيط، مع الحفاظ الكامل على كافة سجلات الحصص والطلاب.'
              : 'هل ترغب في إعادة تنشيط حساب هذا المعلم وتمكينه من الدخول مجدداً؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: currentStatus ? AppColors.error : AppColors.success,
              foregroundColor: Colors.white,
            ),
            child: Text(currentStatus ? 'إيقاف' : 'تنشيط'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      final repo = ref.read(adminRepositoryProvider);
      await repo.manageTeacher(
        action: currentStatus ? 'disable' : 'enable',
        profileId: profileId,
      );

      ref.invalidate(adminTeachersProvider);
      ref.invalidate(adminMetricsProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(currentStatus ? 'تم إيقاف حساب المعلم بنجاح.' : 'تم تنشيط حساب المعلم بنجاح.'),
            backgroundColor: currentStatus ? AppColors.error : AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('حدث خطأ: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final teachersAsync = ref.watch(adminTeachersProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: TextField(
                controller: _searchController,
                onChanged: (val) => setState(() => _searchQuery = val.trim().toLowerCase()),
                decoration: InputDecoration(
                  hintText: 'بحث باسم المعلم، التخصص، أو الهاتف...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                ),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                color: AppColors.primary,
                onRefresh: () => ref.refresh(adminTeachersProvider.future),
                child: teachersAsync.when(
                  data: (teachers) {
                    final filtered = teachers.where((t) {
                      if (_searchQuery.isEmpty) return true;
                      final name = (t['full_name'] as String? ?? '').toLowerCase();
                      final specialty = (t['specialty'] as String? ?? '').toLowerCase();
                      final phone = (t['phone'] as String? ?? '').toLowerCase();
                      return name.contains(_searchQuery) || specialty.contains(_searchQuery) || phone.contains(_searchQuery);
                    }).toList();

                    if (filtered.isEmpty) {
                      return EmptyState(
                        icon: Icons.people_outline,
                        message: _searchQuery.isEmpty ? 'لا يوجد معلمون مسجلون حالياً' : 'لا توجد نتائج بحث مطابقة',
                        description: _searchQuery.isEmpty ? 'اضغط على زر الإضافة بالأسفل لإنشاء حساب معلم جديد.' : 'تأكد من كتابة الاسم أو التخصص بشكل صحيح.',
                      );
                    }

                    return ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final t = filtered[index];
                        final isActive = t['is_active'] == true;
                        final name = t['full_name'] as String? ?? 'بدون اسم';
                        final phone = t['phone'] as String? ?? '-';
                        final specialty = t['specialty'] as String? ?? 'عام';
                        final studentCount = t['student_count'] as int? ?? 0;
                        final groupCount = t['group_count'] as int? ?? 0;
                        final courseCount = t['course_count'] as int? ?? 0;
                        final profileId = t['profile_id'] as String;

                        final dateStr = t['created_at'] != null
                            ? DateFormat('yyyy-MM-dd').format(DateTime.parse(t['created_at']))
                            : '';

                        return Container(
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: AppRadius.mdRadius,
                            border: Border.all(color: AppColors.border),
                            boxShadow: AppShadows.card,
                          ),
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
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
                                              Text(name, style: AppTypography.cardTitle.copyWith(fontSize: 16), maxLines: 1, overflow: TextOverflow.ellipsis),
                                              const SizedBox(height: 2),
                                              Text('التخصص: $specialty', style: AppTypography.caption.copyWith(color: AppColors.textSecondary)),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  StatusBadge(
                                    type: isActive ? StatusType.active : StatusType.inactive,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),

                              Container(
                                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                                decoration: BoxDecoration(
                                  color: AppColors.background,
                                  borderRadius: AppRadius.smRadius,
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                                  children: [
                                    _StatMini(label: 'إجمالي الطلاب', value: '$studentCount'),
                                    Container(width: 1, height: 24, color: AppColors.border),
                                    _StatMini(label: 'المجموعات', value: '$groupCount'),
                                    Container(width: 1, height: 24, color: AppColors.border),
                                    _StatMini(label: 'المواد', value: '$courseCount'),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),

                              Row(
                                children: [
                                  const Icon(Icons.phone_outlined, size: 16, color: AppColors.textMuted),
                                  const SizedBox(width: 6),
                                  Text(phone, style: AppTypography.caption.copyWith(color: AppColors.textSecondary)),
                                  const Spacer(),
                                  Text('تاريخ الإضافة: $dateStr', style: AppTypography.caption.copyWith(color: AppColors.textMuted)),
                                ],
                              ),

                              const Divider(height: 20, color: AppColors.border),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  OutlinedButton.icon(
                                    onPressed: () => _showTeacherDetails(t),
                                    icon: const Icon(Icons.people_outline_rounded, size: 16),
                                    label: const Text('عرض الطلاب'),
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                      minimumSize: Size.zero,
                                      textStyle: AppTypography.button.copyWith(fontSize: 12),
                                    ),
                                  ),
                                  TextButton.icon(
                                    onPressed: () => _toggleTeacherStatus(context, profileId, name, isActive),
                                    icon: Icon(isActive ? Icons.pause_circle_outline_rounded : Icons.play_circle_outline_rounded, size: 18),
                                    label: Text(isActive ? 'إيقاف المدرس' : 'تنشيط المدرس'),
                                    style: TextButton.styleFrom(
                                      foregroundColor: isActive ? AppColors.error : AppColors.success,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                  loading: () => ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: 4,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (_, __) => const SkeletonLoader(height: 130),
                  ),
                  error: (err, stack) => ErrorState(
                    message: 'تعذر تحميل بيانات المدرسين',
                    description: err.toString(),
                    onRetry: () => ref.refresh(adminTeachersProvider),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatMini extends StatelessWidget {
  final String label;
  final String value;

  const _StatMini({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value, style: AppTypography.sectionTitle.copyWith(color: AppColors.primary, fontSize: 16)),
        const SizedBox(height: 2),
        Text(label, style: AppTypography.caption.copyWith(color: AppColors.textSecondary, fontSize: 11)),
      ],
    );
  }
}

class _TeacherDetailsBottomSheet extends ConsumerWidget {
  final Map<String, dynamic> teacher;

  const _TeacherDetailsBottomSheet({required this.teacher});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final teacherId = teacher['id'] as String;
    final teacherName = teacher['full_name'] as String? ?? teacher['display_name'] ?? 'معلم';
    final repo = ref.watch(adminRepositoryProvider);

    return Container(
      padding: const EdgeInsets.all(20),
      height: MediaQuery.of(context).size.height * 0.8,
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
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('طلاب المعلم: $teacherName', style: AppTypography.pageTitle.copyWith(fontSize: 16)),
                  const SizedBox(height: 2),
                  Text('قائمة الطلاب المقيدين في مجموعات هذا المعلم', style: AppTypography.caption.copyWith(color: AppColors.textSecondary)),
                ],
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 12),

          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: repo.getTeacherStudents(teacherId),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  return ErrorState(
                    message: 'تعذر تحميل قائمة طلاب المعلم',
                    description: snapshot.error.toString(),
                  );
                }

                final students = snapshot.data ?? [];
                if (students.isEmpty) {
                  return const EmptyState(
                    icon: Icons.school_outlined,
                    message: 'لا يوجد طلاب مسجلون لهذا المعلم حتى الآن',
                    description: 'سيظهر الطلاب المسجلون في مجموعاته هنا تلقائياً.',
                  );
                }

                return ListView.separated(
                  itemCount: students.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final s = students[index];
                    final name = s['full_name'] as String? ?? 'طالب';
                    final grade = s['grade'] as String? ?? 'الصف غير محدد';
                    final groupName = s['group_name'] as String? ?? '-';
                    final phone = s['phone'] as String? ?? '-';

                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: AppRadius.mdRadius,
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          const CircleAvatar(
                            radius: 18,
                            backgroundColor: AppColors.primaryLight,
                            child: Icon(Icons.person_outline_rounded, color: AppColors.primary, size: 20),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(name, style: AppTypography.cardTitle.copyWith(fontSize: 14)),
                                const SizedBox(height: 2),
                                Text(
                                  '$grade • مجموعة: $groupName',
                                  style: AppTypography.caption.copyWith(color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          Text('هاتف: $phone', style: AppTypography.caption.copyWith(color: AppColors.textMuted, fontSize: 11)),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
