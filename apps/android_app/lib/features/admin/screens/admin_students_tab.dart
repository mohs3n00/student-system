import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui_kit/ui_kit.dart';
import 'package:data/data.dart';

final adminStudentsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final repo = ref.watch(adminRepositoryProvider);
  return repo.getStudentsList();
});

class AdminStudentsTab extends ConsumerStatefulWidget {
  const AdminStudentsTab({super.key});

  @override
  ConsumerState<AdminStudentsTab> createState() => _AdminStudentsTabState();
}

class _AdminStudentsTabState extends ConsumerState<AdminStudentsTab> {
  final _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final studentsAsync = ref.watch(adminStudentsProvider);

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
                  hintText: 'بحث باسم الطالب، الهاتف، أو الصف...',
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
                onRefresh: () => ref.refresh(adminStudentsProvider.future),
                child: studentsAsync.when(
                  data: (students) {
                    final filtered = students.where((s) {
                      if (_searchQuery.isEmpty) return true;
                      final name = (s['full_name'] as String? ?? '').toLowerCase();
                      final phone = (s['phone'] as String? ?? '').toLowerCase();
                      final grade = (s['grade'] as String? ?? '').toLowerCase();
                      return name.contains(_searchQuery) || phone.contains(_searchQuery) || grade.contains(_searchQuery);
                    }).toList();

                    if (filtered.isEmpty) {
                      return EmptyState(
                        icon: Icons.school_outlined,
                        message: _searchQuery.isEmpty ? 'لا يوجد طلاب مسجلون حالياً' : 'لا توجد نتائج مطابقة للبحث',
                        description: _searchQuery.isEmpty ? 'سيظهر الطلاب المسجلون هنا فور إضافتهم بواسطة المعلمين.' : 'حاول البحث بكلمات أخرى.',
                      );
                    }

                    return ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final s = filtered[index];
                        final name = s['full_name'] as String? ?? 'طالب بدون اسم';
                        final grade = s['grade'] as String? ?? 'الصف غير محدد';
                        final school = s['school'] as String?;
                        final phone = s['phone'] as String? ?? '-';
                        final status = s['status'] as String? ?? 'active';

                        return Container(
                          padding: const EdgeInsets.all(14.0),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: AppRadius.mdRadius,
                            border: Border.all(color: AppColors.border),
                            boxShadow: AppShadows.card,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: const BoxDecoration(
                                  color: AppColors.primaryLight,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.person_rounded, color: AppColors.primary, size: 22),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(name, style: AppTypography.cardTitle.copyWith(fontSize: 15)),
                                    const SizedBox(height: 2),
                                    Text(
                                      [grade, if (school != null && school.isNotEmpty) school].join(' • '),
                                      style: AppTypography.caption.copyWith(color: AppColors.textSecondary),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'هاتف الطالب: $phone',
                                      style: AppTypography.caption.copyWith(color: AppColors.textMuted),
                                    ),
                                  ],
                                ),
                              ),
                              StatusBadge.fromString(status),
                            ],
                          ),
                        );
                      },
                    );
                  },
                  loading: () => ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: 5,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, __) => const SkeletonLoader(height: 75),
                  ),
                  error: (err, stack) => ErrorState(
                    message: 'تعذر تحميل قائمة الطلاب',
                    description: err.toString(),
                    onRetry: () => ref.refresh(adminStudentsProvider),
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
