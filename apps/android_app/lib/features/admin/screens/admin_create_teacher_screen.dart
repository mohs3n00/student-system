import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:data/data.dart';
import 'package:ui_kit/ui_kit.dart';
import '../providers/admin_providers.dart';

class AdminCreateTeacherScreen extends ConsumerStatefulWidget {
  const AdminCreateTeacherScreen({super.key});

  @override
  ConsumerState<AdminCreateTeacherScreen> createState() => _AdminCreateTeacherScreenState();
}

class _AdminCreateTeacherScreenState extends ConsumerState<AdminCreateTeacherScreen> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _specialtyController = TextEditingController();
  
  String? _generatedPassword;
  bool _isLoading = false;
  String? _error;
  bool _isSuccess = false;
  
  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _specialtyController.dispose();
    super.dispose();
  }
  
  String _generateSecurePassword() {
    final random = Random.secure();
    const chars = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789!@#\$%^&*';
    return List.generate(12, (index) => chars[random.nextInt(chars.length)]).join();
  }

  Future<void> _createTeacher() async {
    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();
    final specialty = _specialtyController.text.trim();
    
    if (name.isEmpty || phone.isEmpty) {
      setState(() => _error = 'الرجاء إدخال الاسم ورقم الهاتف.');
      return;
    }
    
    setState(() {
      _isLoading = true;
      _error = null;
      _generatedPassword = _generateSecurePassword();
    });
    
    try {
      final repo = ref.read(adminRepositoryProvider);
      await repo.provisionTeacher(
        name: name,
        phone: phone,
        specialty: specialty.isNotEmpty ? specialty : null,
        password: _generatedPassword!,
      );
      
      ref.invalidate(adminTeachersProvider);
      ref.invalidate(adminMetricsProvider);
      
      if (mounted) {
        setState(() => _isSuccess = true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'حدث خطأ: ${e.toString().replaceAll('Exception: ', '')}';
          _generatedPassword = null;
        });
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _copyToClipboard(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('تم نسخ $label بنجاح.'),
        backgroundColor: AppColors.success,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('إضافة مدرس جديد'),
        centerTitle: true,
      ),
      body: _isSuccess ? _buildSuccessView() : _buildFormView(),
    );
  }

  Widget _buildFormView() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('بيانات المعلم', style: AppTypography.cardTitle),
          const SizedBox(height: 16),
          
          TextField(
            controller: _nameController,
            decoration: const InputDecoration(
              labelText: 'الاسم رباعي *',
              prefixIcon: Icon(Icons.person_outline),
            ),
          ),
          const SizedBox(height: 16),
          
          TextField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(
              labelText: 'رقم الهاتف *',
              hintText: '01xxxxxxxxx',
              prefixIcon: Icon(Icons.phone_outlined),
            ),
          ),
          const SizedBox(height: 16),
          
          TextField(
            controller: _specialtyController,
            decoration: const InputDecoration(
              labelText: 'التخصص الدراسي (اختياري)',
              hintText: 'مثال: رياضيات، فيزياء',
              prefixIcon: Icon(Icons.school_outlined),
            ),
          ),
          const SizedBox(height: 20),
          
          if (_error != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.errorBackground,
                borderRadius: AppRadius.smRadius,
              ),
              child: Text(_error!, style: const TextStyle(color: AppColors.error, fontSize: 13)),
            ),
            const SizedBox(height: 20),
          ],
          
          PrimaryButton(
            label: 'إضافة وتوليد كلمة المرور',
            icon: Icons.person_add_rounded,
            isLoading: _isLoading,
            onPressed: _createTeacher,
          ),
        ],
      ),
    );
  }

  Widget _buildSuccessView() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.check_circle_rounded, color: AppColors.success, size: 64),
            const SizedBox(height: 16),
            Text('تم إنشاء حساب المعلم بنجاح', style: AppTypography.pageTitle),
            const SizedBox(height: 8),
            Text(
              'احفظ بيانات الدخول أدناه؛ لن يتم عرض كلمة المرور مرة أخرى.',
              style: AppTypography.caption.copyWith(color: AppColors.textSecondary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                border: Border.all(color: AppColors.border),
                borderRadius: AppRadius.mdRadius,
                boxShadow: AppShadows.card,
              ),
              child: Column(
                children: [
                  InfoRow(icon: Icons.phone_outlined, label: 'رقم الهاتف', value: _phoneController.text),
                  const Divider(height: 16),
                  InfoRow(icon: Icons.lock_outline_rounded, label: 'كلمة المرور', value: _generatedPassword ?? ''),
                ],
              ),
            ),
            const SizedBox(height: 24),
            
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _copyToClipboard(_generatedPassword ?? '', 'كلمة المرور'),
                    icon: const Icon(Icons.copy_rounded, size: 16),
                    label: const Text('نسخ كلمة المرور'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _copyToClipboard('رقم الهاتف: ${_phoneController.text}\nكلمة المرور: $_generatedPassword', 'بيانات الدخول'),
                    icon: const Icon(Icons.copy_all_rounded, size: 16),
                    label: const Text('نسخ الكل'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            PrimaryButton(
              label: 'العودة لقائمة المعلمين',
              onPressed: () => Navigator.of(context).pop(),
            )
          ],
        ),
      ),
    );
  }
}
