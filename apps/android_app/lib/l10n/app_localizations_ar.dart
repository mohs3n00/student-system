// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'نظام إدارة الطلاب';

  @override
  String get loginTitle => 'تسجيل الدخول';

  @override
  String get loginSubtitle =>
      'أدخل بريدك الإلكتروني وكلمة المرور للوصول إلى لوحة التحكم.';

  @override
  String get emailLabel => 'البريد الإلكتروني';

  @override
  String get passwordLabel => 'كلمة المرور';

  @override
  String get loginButton => 'دخول';

  @override
  String get dashboard => 'لوحة التحكم';

  @override
  String get students => 'الطلاب';

  @override
  String get parents => 'أولياء الأمور';

  @override
  String get courses => 'الدورات';

  @override
  String get groups => 'المجموعات';

  @override
  String get attendance => 'الحضور';

  @override
  String get payments => 'المدفوعات';

  @override
  String get settings => 'الإعدادات';

  @override
  String get logout => 'تسجيل الخروج';

  @override
  String get errorGeneric => 'حدث خطأ ما';

  @override
  String get syncStatus => 'حالة المزامنة';

  @override
  String get online => 'متصل';

  @override
  String get offline => 'غير متصل';
}
