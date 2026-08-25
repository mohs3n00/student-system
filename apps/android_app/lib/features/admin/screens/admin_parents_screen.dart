import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui_kit/ui_kit.dart';
import 'package:data/data.dart';
import '../providers/admin_providers.dart';

class AdminParentsScreen extends ConsumerStatefulWidget {
  const AdminParentsScreen({super.key});

  @override
  ConsumerState<AdminParentsScreen> createState() => _AdminParentsScreenState();
}

class _AdminParentsScreenState extends ConsumerState<AdminParentsScreen> {
  final _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _deleteParent(String parentId, String parentName) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف ولي الأمر'),
        content: Text('هل أنت متأكد من رغبتك في حذف حساب ولي الأمر "$parentName" نهائياً؟'),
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
            child: const Text('حذف الحساب'),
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
      await repo.deleteParent(parentId);

      if (!mounted) return;
      Navigator.pop(context); // close loading
      ref.invalidate(adminParentsProvider);
      ref.invalidate(adminMetricsProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم حذف حساب ولي الأمر بنجاح'), backgroundColor: AppColors.success),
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
    final parentsAsync = ref.watch(adminParentsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('حسابات أولياء الأمور'),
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
                  hintText: 'بحث باسم ولي الأمر أو الهاتف...',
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
                  ref.invalidate(adminParentsProvider);
                },
                child: parentsAsync.when(
                  data: (parents) {
                    final filtered = parents.where((p) {
                      if (_searchQuery.isEmpty) return true;
                      final name = (p['full_name'] as String? ?? '').toLowerCase();
                      final phone = (p['phone'] as String? ?? '').toLowerCase();
                      return name.contains(_searchQuery) || phone.contains(_searchQuery);
                    }).toList();

                    if (filtered.isEmpty) {
                      return EmptyState(
                        icon: Icons.family_restroom_rounded,
                        message: _searchQuery.isEmpty ? 'لا توجد حسابات أولياء أمور مسجلة' : 'لا توجد نتائج مطابقة',
                        description: _searchQuery.isEmpty ? 'حسابات أولياء الأمور ستظهر هنا بمجرد تسجيلهم' : 'جرب كلمات أخرى',
                      );
                    }

                    return ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final p = filtered[index];
                        final name = p['full_name'] as String? ?? 'بدون اسم';
                        final phone = p['phone'] as String? ?? 'لا يوجد رقم هاتف';
                        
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
                                  color: Colors.orange.withOpacity(0.1),
                                  borderRadius: AppRadius.smRadius,
                                ),
                                child: const Icon(Icons.family_restroom_rounded, color: Colors.orange),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(name, style: AppTypography.cardTitle),
                                    const SizedBox(height: 4),
                                    Text('رقم الهاتف: $phone', style: AppTypography.caption),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_forever_rounded, color: AppColors.error),
                                onPressed: () => _deleteParent(p['id'], name),
                                tooltip: 'حذف الحساب',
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
