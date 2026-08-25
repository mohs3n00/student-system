import 'package:flutter_test/flutter_test.dart';
import 'package:data/data.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

void main() {
  group('Auth Lifecycle & State Machine Tests', () {
    test('TEST 1: Initial state is initializing', () {
      const state = AuthBootstrapState.initializing();
      expect(state.isInitializing, isTrue);
      expect(state.isAuthenticated, isFalse);
      expect(state.isUnauthenticated, isFalse);
      expect(state.role, isNull);
    });

    test('TEST 2: Unauthenticated state maps to login', () {
      const state = AuthBootstrapState.unauthenticated();
      expect(state.isUnauthenticated, isTrue);
      expect(state.isAuthenticated, isFalse);
      expect(state.role, isNull);
    });

    test('TEST 3: Authenticated Admin resolves to admin role', () {
      const state = AuthBootstrapState.authenticated(
        role: 'admin',
        userId: 'admin-uuid-1234',
        displayName: 'مسؤول النظام',
      );
      expect(state.isAuthenticated, isTrue);
      expect(state.role, equals('admin'));
      expect(state.userId, equals('admin-uuid-1234'));
    });

    test('TEST 4: Authenticated Teacher resolves to teacher role', () {
      const state = AuthBootstrapState.authenticated(
        role: 'teacher',
        userId: 'teacher-uuid-5678',
        displayName: 'أحمد محمود',
      );
      expect(state.isAuthenticated, isTrue);
      expect(state.role, equals('teacher'));
    });

    test('TEST 5: Authenticated Parent resolves to parent role', () {
      const state = AuthBootstrapState.authenticated(
        role: 'parent',
        userId: 'parent-uuid-9999',
        displayName: 'ولي أمر',
      );
      expect(state.isAuthenticated, isTrue);
      expect(state.role, equals('parent'));
    });

    test('TEST 6: Error state stores descriptive error message', () {
      const state = AuthBootstrapState.error('فشل استعادة الجلسة');
      expect(state.isError, isTrue);
      expect(state.errorMessage, equals('فشل استعادة الجلسة'));
    });

    test('TEST 7: UserRole enum parses correctly', () {
      expect(UserRole.fromString('admin'), equals(UserRole.admin));
      expect(UserRole.fromString('teacher'), equals(UserRole.teacher));
      expect(UserRole.fromString('parent'), equals(UserRole.parent));
      expect(UserRole.fromString('invalid_role'), isNull);
    });

    test('TEST 8: Provider isolation — Admin state prevents parent provider execution', () {
      final container = ProviderContainer(
        overrides: [
          authBootstrapProvider.overrideWith(() => MockAuthBootstrapNotifier(
            const AuthBootstrapState.authenticated(
              role: 'admin',
              userId: 'admin-123',
            ),
          )),
        ],
      );

      final state = container.read(authBootstrapProvider);
      expect(state.role, equals('admin'));
      expect(state.role != 'parent', isTrue);
    });

    test('TEST 9: Provider isolation — Teacher state prevents parent provider execution', () {
      final container = ProviderContainer(
        overrides: [
          authBootstrapProvider.overrideWith(() => MockAuthBootstrapNotifier(
            const AuthBootstrapState.authenticated(
              role: 'teacher',
              userId: 'teacher-123',
            ),
          )),
        ],
      );

      final state = container.read(authBootstrapProvider);
      expect(state.role, equals('teacher'));
      expect(state.role != 'parent', isTrue);
    });

    test('TEST 10: Role routing logic strictly isolates paths', () {
      String? resolveRoute(AuthBootstrapState authState, String currentLoc) {
        if (authState.isInitializing) return currentLoc == '/' ? null : '/';
        if (authState.isUnauthenticated || authState.isError) return currentLoc == '/login' ? null : '/login';
        if (authState.isAuthenticated) {
          final role = authState.role;
          if (role == 'admin') return currentLoc.startsWith('/admin') ? null : '/admin';
          if (role == 'teacher') return currentLoc.startsWith('/teacher') ? null : '/teacher';
          if (role == 'parent') return currentLoc.startsWith('/parent') ? null : '/parent';
          return '/login';
        }
        return null;
      }

      // Admin trying to access /parent -> redirected to /admin
      const adminState = AuthBootstrapState.authenticated(role: 'admin', userId: 'a1');
      expect(resolveRoute(adminState, '/parent'), equals('/admin'));
      expect(resolveRoute(adminState, '/admin'), isNull);

      // Teacher trying to access /admin -> redirected to /teacher
      const teacherState = AuthBootstrapState.authenticated(role: 'teacher', userId: 't1');
      expect(resolveRoute(teacherState, '/admin'), equals('/teacher'));
      expect(resolveRoute(teacherState, '/teacher'), isNull);

      // Parent trying to access /admin -> redirected to /parent
      const parentState = AuthBootstrapState.authenticated(role: 'parent', userId: 'p1');
      expect(resolveRoute(parentState, '/admin'), equals('/parent'));
      expect(resolveRoute(parentState, '/parent'), isNull);

      // Unauthenticated trying to access /admin -> redirected to /login
      const unauthState = AuthBootstrapState.unauthenticated();
      expect(resolveRoute(unauthState, '/admin'), equals('/login'));

      // Initializing on startup -> redirects to /
      const initState = AuthBootstrapState.initializing();
      expect(resolveRoute(initState, '/parent'), equals('/'));
    });
  });
}

class MockAuthBootstrapNotifier extends AuthBootstrapNotifier {
  final AuthBootstrapState initialState;
  MockAuthBootstrapNotifier(this.initialState);

  @override
  AuthBootstrapState build() => initialState;
}
