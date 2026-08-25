import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:data/data.dart';

class LicenseScreen extends ConsumerWidget {
  const LicenseScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final licenseAsync = ref.watch(licenseStatusProvider);

    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.lock_outline, size: 80, color: Colors.redAccent),
              const SizedBox(height: 24),
              Text(
                'تم تقييد الوصول',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 16),
              if (licenseAsync.isLoading)
                const CircularProgressIndicator()
              else ...[
                Text(
                  licenseAsync.valueOrNull?.message ?? 
                  'الرخصة غير صالحة أو انتهت فترة السماح لاستخدام التطبيق دون إنترنت.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                const SizedBox(height: 32),
                ElevatedButton.icon(
                  icon: const Icon(Icons.refresh),
                  label: const Text('إعادة المحاولة (يتطلب إنترنت)'),
                  onPressed: () async {
                    await ref.read(licenseStatusProvider.notifier).refreshStatus();
                    final status = ref.read(licenseStatusProvider).valueOrNull;
                    if (context.mounted && status != null && status.state != LicenseState.restricted) {
                      context.go('/login');
                    }
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
