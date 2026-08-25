import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui_kit/ui_kit.dart';
import 'package:data/data.dart';
import '../providers/admin_providers.dart';

class AdminGroupsScreen extends ConsumerStatefulWidget {
  const AdminGroupsScreen({super.key});

  @override
  ConsumerState<AdminGroupsScreen> createState() => _AdminGroupsScreenState();
}

class _AdminGroupsScreenState extends ConsumerState<AdminGroupsScreen> {
  final _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _deleteGroup(String groupId, String groupName) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف المجموعة'),
        content: Text('هل أنت متأكد من رغبتك في حذف المجموعة "$groupName" نهائياً؟'),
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
            child: const Text('حذف المجموعة'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    if (!mounted) return;

    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(child: CircularProgressIndicator()),
      );

      final repo = ref.read(adminRepositoryProvider);
      await repo.deleteGroup(groupId);

      if (!mounted) return;
      Navigator.pop(context); // close loading
      ref.invalidate(adminGroupsProvider);
      ref.invalidate(adminMetricsProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم حذف المجموعة بنجاح'), backgroundColor: AppColors.success),
      );
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context); // close loading
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: AppColors.error),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final groupsAsync = ref.watch(adminGroupsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('إدارة المجموعات'),
        backgroundColor: AppColors.surface,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: TextField(
                controller: _searchController,
                onChanged: (val) => setState(() => _searchQuery = val.trim().toLowerCase()),
                decoration: InputDecoration(
                  hintText: 'بحث باسم المجموعة أو المعلم...',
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
                onRefresh: () async {
                  ref.invalidate(adminGroupsProvider);
                },
                child: groupsAsync.when(
                  data: (groups) {
                    final filtered = groups.where((g) {
                      if (_searchQuery.isEmpty) return true;
                      final name = (g['name'] as String? ?? '').toLowerCase();
                      final teacher = (g['teachers']?['display_name'] as String? ?? '').toLowerCase();
                      return name.contains(_searchQuery) || teacher.contains(_searchQuery);
                    }).toList();

                    if (filtered.isEmpty) {
                      return EmptyState(
                        icon: Icons.groups_rounded,
                        message: _searchQuery.isEmpty ? 'لا توجد مجموعات مسجلة' : 'لا توجد نتائج مطابقة',
                        description: _searchQuery.isEmpty ? 'المجموعات التي ينشئها المدرسون ستظهر هنا' : 'جرب كلمات أخرى',
                      );
                    }

                    return ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final g = filtered[index];
                        final name = g['name'] as String? ?? 'مجموعة بدون اسم';
                        final teacher = g['teachers']?['display_name'] as String? ?? 'معلم غير محدد';
                        final course = g['courses']?['name'] as String? ?? 'مادة غير محددة';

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
                                width: 45,
                                height: 45,
                                decoration: BoxDecoration(
                                  color: AppColors.primaryLight,
                                  borderRadius: AppRadius.smRadius,
                                ),
                                child: const Icon(Icons.menu_book_rounded, color: AppColors.primary),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(name, style: AppTypography.cardTitle),
                                    const SizedBox(height: 4),
                                    Text('المعلم: $teacher', style: AppTypography.caption),
                                    Text('المادة: $course', style: AppTypography.caption),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_forever_rounded, color: AppColors.error),
                                onPressed: () => _deleteGroup(g['id'], name),
                                tooltip: 'حذف المجموعة',
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                  loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
                  error: (err, _) => Center(
                    child: Text('حدث خطأ أثناء جلب البيانات: $err', style: AppTypography.caption.copyWith(color: AppColors.error)),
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
