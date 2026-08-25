import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:ui_kit/ui_kit.dart';
import 'package:data/data.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'qr_scanner_screen.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _phoneController = TextEditingController();
  final _staffPhoneController = TextEditingController();
  final _staffPasswordController = TextEditingController();
  
  bool _isLoading = false;
  bool _isPasswordVisible = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        setState(() {
          _errorMessage = null;
        });
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _phoneController.dispose();
    _staffPhoneController.dispose();
    _staffPasswordController.dispose();
    super.dispose();
  }

  String _mapError(Object error) {
    final str = error.toString();
    if (str.contains('SocketException') || str.contains('Failed host lookup')) {
      return 'تعذر الاتصال بالخادم. يرجى التحقق من اتصالك بالإنترنت.';
    }
    if (str.contains('Invalid credentials or unauthorized') || str.contains('Invalid login credentials')) {
      return 'بيانات تسجيل الدخول غير صحيحة.';
    }
    if (str.contains('Phone and QR code are required')) {
      return 'الرجاء إدخال رقم الهاتف ومسح الرمز.';
    }
    return 'حدث خطأ أثناء تسجيل الدخول. يرجى المحاولة مرة أخرى.';
  }

  // ==========================================
  // PARENT LOGIN FLOW
  // ==========================================
  Future<void> _startQRScan() async {
    final phone = _phoneController.text.trim();
    if (phone.isEmpty) {
      setState(() => _errorMessage = 'يرجى إدخال رقم الهاتف أولاً.');
      return;
    }

    if (phone.length < 8) {
      setState(() => _errorMessage = 'يرجى إدخال رقم هاتف صحيح.');
      return;
    }

    setState(() => _errorMessage = null);

    final status = await Permission.camera.request();
    if (status.isDenied || status.isPermanentlyDenied) {
      setState(() => _errorMessage = 'تحتاج إلى السماح باستخدام الكاميرا لمسح الرمز.');
      if (status.isPermanentlyDenied) {
        openAppSettings();
      }
      return;
    }

    if (!mounted) return;
    final qrCode = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const QRScannerScreen()),
    );

    if (qrCode != null && qrCode.isNotEmpty) {
      _authenticateParent(phone, qrCode);
    }
  }

  Future<void> _authenticateParent(String phone, String qrCode) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final url = dotenv.env['SUPABASE_URL'];
      if (url == null) {
        throw Exception('Server configuration missing');
      }

      // 1. Invoke the secure parent-qr-login edge function
      final response = await Supabase.instance.client.functions.invoke(
        'parent-qr-login',
        body: {'phone': phone, 'qr_code': qrCode},
      );
      
      final data = response.data as Map<String, dynamic>?;
      if (data == null || data['error'] != null) {
        throw Exception(data?['error'] ?? 'Invalid credentials or unauthorized');
      }
      
      final sessionData = data['session'];
      if (sessionData == null || sessionData['access_token'] == null) {
        throw Exception('Invalid session data received');
      }

      // 2. Set the session on the client
      await Supabase.instance.client.auth.setSession(
        sessionData['access_token'],
      );

    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = _mapError(e));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ==========================================
  // STAFF LOGIN FLOW
  // ==========================================
  String _normalizeStaffIdentifier(String phone) {
    if (phone.contains('@')) return phone;
    if (phone.startsWith('0')) {
      return '+2$phone@hodori.app';
    }
    return '$phone@hodori.app';
  }

  Future<void> _authenticateStaff() async {
    final phone = _staffPhoneController.text.trim();
    final password = _staffPasswordController.text;

    if (phone.isEmpty || password.isEmpty) {
      setState(() => _errorMessage = 'يرجى إدخال رقم الهاتف وكلمة المرور.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final authNotifier = ref.read(authNotifierProvider.notifier);
      await authNotifier.signInWithEmail(
        email: _normalizeStaffIdentifier(phone),
        password: password,
      );
      
      final authState = ref.read(authNotifierProvider);
      if (authState.hasError) {
        throw authState.error!;
      }
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = _mapError(e));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ==========================================
  // UI BUILDERS
  // ==========================================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 24.0),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const HodoriLogo(
                    size: 72,
                    variant: LogoVariant.stacked,
                    title: 'حُضوري',
                    subtitle: 'النظام الشامل لإدارة ومتابعة الطلاب',
                  ),
                  const SizedBox(height: 28),

                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: AppRadius.lgRadius,
                      border: Border.all(color: AppColors.border, width: 1),
                      boxShadow: AppShadows.card,
                    ),
                    child: Column(
                      children: [
                        TabBar(
                          controller: _tabController,
                          labelColor: AppColors.primary,
                          unselectedLabelColor: AppColors.textSecondary,
                          indicatorColor: AppColors.primary,
                          labelStyle: AppTypography.button,
                          tabs: const [
                            Tab(text: 'ولي أمر'),
                            Tab(text: 'مدرس / إدارة'),
                          ],
                        ),
                        
                        SizedBox(
                          height: 340,
                          child: TabBarView(
                            controller: _tabController,
                            children: [
                              _buildParentTab(),
                              _buildStaffTab(),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),
                  Text(
                    'منظومة حُضوري التعليمية المتكاملة',
                    textAlign: TextAlign.center,
                    style: AppTypography.caption.copyWith(
                      color: AppColors.textMuted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildParentTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'أدخل رقم الهاتف المسجل، ثم امسح رمز الاستجابة السريعة (QR) الخاص بالطالب.',
            style: AppTypography.secondary.copyWith(
              color: AppColors.textSecondary,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),

          TextField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.left,
            enabled: !_isLoading,
            decoration: const InputDecoration(
              labelText: 'رقم الهاتف',
              hintText: '01xxxxxxxxx',
              prefixIcon: Icon(Icons.phone_outlined, size: 20),
            ),
            onSubmitted: (_) => _startQRScan(),
          ),
          const SizedBox(height: 16),

          if (_errorMessage != null) ...[
            _buildErrorBanner(),
            const SizedBox(height: 16),
          ],

          PrimaryButton(
            label: 'مسح رمز الطالب (QR)',
            icon: Icons.qr_code_scanner_rounded,
            isLoading: _isLoading,
            onPressed: _startQRScan,
          ),
        ],
      ),
    );
  }

  Widget _buildStaffTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'تسجيل الدخول للكادر التعليمي والإداري.',
            style: AppTypography.secondary.copyWith(
              color: AppColors.textSecondary,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),

          TextField(
            controller: _staffPhoneController,
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.left,
            enabled: !_isLoading,
            decoration: const InputDecoration(
              labelText: 'رقم الهاتف',
              hintText: '01xxxxxxxxx',
              prefixIcon: Icon(Icons.phone_outlined, size: 20),
            ),
          ),
          const SizedBox(height: 12),
          
          TextField(
            controller: _staffPasswordController,
            obscureText: !_isPasswordVisible,
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.left,
            enabled: !_isLoading,
            decoration: InputDecoration(
              labelText: 'كلمة المرور',
              prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
              suffixIcon: IconButton(
                icon: Icon(
                  _isPasswordVisible ? Icons.visibility_off : Icons.visibility,
                  size: 20,
                  color: AppColors.textSecondary,
                ),
                onPressed: () {
                  setState(() => _isPasswordVisible = !_isPasswordVisible);
                },
              ),
            ),
            onSubmitted: (_) => _authenticateStaff(),
          ),
          const SizedBox(height: 16),

          if (_errorMessage != null) ...[
            _buildErrorBanner(),
            const SizedBox(height: 16),
          ],

          PrimaryButton(
            label: 'تسجيل الدخول',
            isLoading: _isLoading,
            onPressed: _authenticateStaff,
          ),
        ],
      ),
    );
  }

  Widget _buildErrorBanner() {
    return Container(
      padding: const EdgeInsets.all(12.0),
      decoration: BoxDecoration(
        color: AppColors.errorBackground,
        borderRadius: AppRadius.mdRadius,
        border: Border.all(color: AppColors.errorBorder, width: 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: AppColors.error,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _errorMessage!,
              style: AppTypography.caption.copyWith(
                color: AppColors.errorText,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
