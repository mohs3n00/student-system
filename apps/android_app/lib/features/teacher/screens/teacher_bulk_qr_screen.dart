import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';
import 'package:qr_flutter/qr_flutter.dart';

class TeacherBulkQRScreen extends StatelessWidget {
  final List<Map<String, dynamic>> students;

  const TeacherBulkQRScreen({super.key, required this.students});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('بطاقات QR للطلاب (${students.length})'),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              color: AppColors.surface,
              child: Row(
                children: [
                  const Icon(Icons.qr_code_2_rounded, color: AppColors.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'تم توليد ${students.length} بطاقة QR مشفرة وجاهزة للمشاركة والتسليم للطلاب وأولياء الأمور.',
                      style: AppTypography.caption.copyWith(color: AppColors.textSecondary),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),

            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.all(16),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  childAspectRatio: 0.72,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                ),
                itemCount: students.length,
                itemBuilder: (context, index) {
                  final s = students[index];
                  final name = s['full_name'] as String? ?? 'طالب';
                  final grade = s['grade'] as String? ?? '';
                  final qrToken = s['qr_token'] as String? ?? '';

                  return Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: AppRadius.mdRadius,
                      border: Border.all(color: AppColors.border),
                      boxShadow: AppShadows.card,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          name,
                          style: AppTypography.cardTitle.copyWith(fontSize: 13),
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          grade,
                          style: AppTypography.caption.copyWith(color: AppColors.primary, fontSize: 11, fontWeight: FontWeight.w600),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 8),

                        Expanded(
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: AppRadius.smRadius,
                                border: Border.all(color: AppColors.border),
                              ),
                              child: QrImageView(
                                data: qrToken,
                                version: QrVersions.auto,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),

                        Text(
                          'منظومة حُضوري',
                          style: AppTypography.caption.copyWith(color: AppColors.textMuted, fontSize: 9),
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
    );
  }
}
