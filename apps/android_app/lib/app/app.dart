import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:data/data.dart';
import 'package:ui_kit/ui_kit.dart';
import '../l10n/app_localizations.dart';

import 'screens/auth_gate_screen.dart';
import 'screens/login_screen.dart';
import 'screens/home_screen.dart';
import 'screens/child_details_screen.dart';
import '../features/teacher/screens/teacher_dashboard_screen.dart';
import '../features/teacher/screens/teacher_scanner_screen.dart';
import '../features/auth/screens/license_screen.dart';
import '../features/auth/screens/unauthorized_screen.dart';
import '../features/admin/screens/admin_home_screen.dart';

class RouterNotifier extends ChangeNotifier {
  RouterNotifier(this.ref) {
    ref.listen(authBootstrapProvider, (prev, next) {
      notifyListeners();
    });
  }
  final Ref ref;
}

final routerProvider = Provider<GoRouter>((ref) {
  final notifier = RouterNotifier(ref);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: notifier,
    redirect: (context, state) {
      final authState = ref.read(authBootstrapProvider);
      final loc = state.matchedLocation;

      // 1. Initializing State -> Keep user on neutral AuthGateScreen
      if (authState.isInitializing) {
        return loc == '/' ? null : '/';
      }

      // 2. Unauthenticated State / Permanent error -> Redirect to Login
      if (authState.isUnauthenticated) {
        return loc == '/login' ? null : '/login';
      }

      // 3. Error State during bootstrap -> Stay on AuthGateScreen to display error & retry
      if (authState.isError) {
        return loc == '/' ? null : '/';
      }

      // 4. Authenticated State -> Strictly enforce Role Routing
      if (authState.isAuthenticated) {
        final role = authState.role;

        // ADMIN: Route strictly to /admin/**. Never access parent or teacher screens.
        if (role == 'admin') {
          if (!loc.startsWith('/admin')) {
            return '/admin';
          }
          return null;
        }

        // TEACHER: Route strictly to /teacher/**. (Verify license status if restricted)
        if (role == 'teacher') {
          final licenseAsync = ref.watch(licenseStatusProvider);
          if (licenseAsync.hasValue) {
            final licenseState = licenseAsync.value!.state;
            if (licenseState == LicenseState.restricted && loc != '/license') {
              return '/license';
            }
          }
          if (!loc.startsWith('/teacher') && loc != '/license') {
            return '/teacher';
          }
          return null;
        }

        // PARENT: Route strictly to /parent/**. Never access admin or teacher screens.
        if (role == 'parent') {
          if (!loc.startsWith('/parent')) {
            return '/parent';
          }
          return null;
        }

        // Unknown role fallback
        return '/login';
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const AuthGateScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/parent',
        builder: (context, state) => const ParentHomeScreen(),
      ),
      GoRoute(
        path: '/parent/child/:id',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return ChildDetailsScreen(childId: id);
        },
      ),
      GoRoute(
        path: '/teacher',
        builder: (context, state) => const TeacherDashboardScreen(),
      ),
      GoRoute(
        path: '/teacher/scanner',
        builder: (context, state) => const TeacherScannerScreen(),
      ),
      GoRoute(
        path: '/admin',
        builder: (context, state) => const AdminHomeScreen(),
      ),
      GoRoute(
        path: '/license',
        builder: (context, state) => const LicenseScreen(),
      ),
      GoRoute(
        path: '/unauthorized',
        builder: (context, state) => const UnauthorizedScreen(),
      ),
    ],
  );
});

class AndroidApp extends ConsumerWidget {
  const AndroidApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: 'حُضوري — النظام الشامل',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      routerConfig: router,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('ar'),
    );
  }
}
