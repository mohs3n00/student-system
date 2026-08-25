// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Student Management System';

  @override
  String get loginTitle => 'Sign In';

  @override
  String get loginSubtitle =>
      'Enter your email and password to access the dashboard.';

  @override
  String get emailLabel => 'Email';

  @override
  String get passwordLabel => 'Password';

  @override
  String get loginButton => 'Sign In';

  @override
  String get dashboard => 'Dashboard';

  @override
  String get students => 'Students';

  @override
  String get parents => 'Parents';

  @override
  String get courses => 'Courses';

  @override
  String get groups => 'Groups';

  @override
  String get attendance => 'Attendance';

  @override
  String get payments => 'Payments';

  @override
  String get settings => 'Settings';

  @override
  String get logout => 'Logout';

  @override
  String get errorGeneric => 'Something went wrong';

  @override
  String get syncStatus => 'Sync Status';

  @override
  String get online => 'Online';

  @override
  String get offline => 'Offline';
}
