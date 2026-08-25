import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Supported application roles.
enum UserRole {
  parent,
  teacher,
  admin;

  static UserRole? fromString(String? role) {
    if (role == null) return null;
    switch (role.toLowerCase()) {
      case 'parent':
        return UserRole.parent;
      case 'teacher':
        return UserRole.teacher;
      case 'admin':
        return UserRole.admin;
      default:
        return null;
    }
  }

  String get value => name;
}

/// Lifecycle status of the application authentication and boot gate.
enum AuthBootstrapStatus {
  initializing,
  unauthenticated,
  authenticated,
  error,
}

/// Immutable state representing the authoritative boot and authentication status.
class AuthBootstrapState {
  final AuthBootstrapStatus status;
  final String? role; // 'parent', 'teacher', 'admin'
  final String? userId;
  final String? displayName;
  final String? organizationId;
  final String? errorMessage;

  const AuthBootstrapState({
    required this.status,
    this.role,
    this.userId,
    this.displayName,
    this.organizationId,
    this.errorMessage,
  });

  const AuthBootstrapState.initializing()
      : status = AuthBootstrapStatus.initializing,
        role = null,
        userId = null,
        displayName = null,
        organizationId = null,
        errorMessage = null;

  const AuthBootstrapState.unauthenticated()
      : status = AuthBootstrapStatus.unauthenticated,
        role = null,
        userId = null,
        displayName = null,
        organizationId = null,
        errorMessage = null;

  const AuthBootstrapState.authenticated({
    required this.role,
    required this.userId,
    this.displayName,
    this.organizationId,
  })  : status = AuthBootstrapStatus.authenticated,
        errorMessage = null;

  const AuthBootstrapState.error(this.errorMessage)
      : status = AuthBootstrapStatus.error,
        role = null,
        userId = null,
        displayName = null,
        organizationId = null;

  bool get isInitializing => status == AuthBootstrapStatus.initializing;
  bool get isAuthenticated => status == AuthBootstrapStatus.authenticated;
  bool get isUnauthenticated => status == AuthBootstrapStatus.unauthenticated;
  bool get isError => status == AuthBootstrapStatus.error;

  @override
  String toString() => 'AuthBootstrapState(status: $status, role: $role, userId: $userId)';
}

/// Centralized state machine for app boot, session restoration, and role resolution.
class AuthBootstrapNotifier extends Notifier<AuthBootstrapState> {
  StreamSubscription<AuthState>? _authSubscription;

  @override
  AuthBootstrapState build() {
    _init();
    ref.onDispose(() {
      _authSubscription?.cancel();
    });
    return const AuthBootstrapState.initializing();
  }

  void _logDiagnostic(String message) {
    // Diagnostic logging without any sensitive credentials or tokens
    // ignore: avoid_print
    print('[AUTH_DIAGNOSTIC] $message');
  }

  void _init() {
    _logDiagnostic('APP_BOOT_START');

    // 1. Subscribe to Supabase auth events
    _authSubscription = Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      _handleAuthEvent(data.event, data.session);
    });

    // 2. Inspect restored session from Supabase persistence
    final currentSession = Supabase.instance.client.auth.currentSession;
    if (currentSession != null) {
      _logDiagnostic('SESSION_FOUND: user_id=${currentSession.user.id}');
      _resolveSession(currentSession);
    } else {
      _logDiagnostic('NO_SESSION');
      state = const AuthBootstrapState.unauthenticated();
    }
  }

  Future<void> _handleAuthEvent(AuthChangeEvent event, Session? session) async {
    _logDiagnostic('AUTH_EVENT: ${event.name}');

    switch (event) {
      case AuthChangeEvent.signedIn:
      case AuthChangeEvent.initialSession:
      case AuthChangeEvent.tokenRefreshed:
      case AuthChangeEvent.userUpdated:
        if (session != null) {
          await _resolveSession(session);
        } else {
          state = const AuthBootstrapState.unauthenticated();
        }
        break;
      case AuthChangeEvent.signedOut:
        state = const AuthBootstrapState.unauthenticated();
        break;
      case AuthChangeEvent.userDeleted:
      case AuthChangeEvent.mfaChallengeVerified:
      case AuthChangeEvent.passwordRecovery:
        break;
    }
  }

  Future<void> _resolveSession(Session session) async {
    final user = session.user;
    
    // If already authenticated with the same user ID and resolved role, preserve state
    if (state.isAuthenticated && state.userId == user.id && state.role != null) {
      _logDiagnostic('SESSION_MAINTAINED: role=${state.role}');
      return;
    }

    _logDiagnostic('PROFILE_LOAD_START: user_id=${user.id}');

    try {
      final res = await Supabase.instance.client
          .from('profiles')
          .select('id, role, full_name, phone, organization_id')
          .eq('id', user.id)
          .maybeSingle()
          .timeout(const Duration(seconds: 8));

      final metadata = user.userMetadata ?? {};
      final dbRole = res?['role'] as String?;

      String resolvedRole;
      if (dbRole != null && ['parent', 'teacher', 'admin'].contains(dbRole)) {
        resolvedRole = dbRole;
      } else if (metadata['role'] != null && ['parent', 'teacher', 'admin'].contains(metadata['role'])) {
        resolvedRole = metadata['role'] as String;
      } else if (user.email?.endsWith('.admin') == true) {
        resolvedRole = 'admin';
      } else {
        // Fallback: Check cached role first
        final cachedRole = await const FlutterSecureStorage().read(key: 'cached_user_role');
        if (cachedRole != null && ['parent', 'teacher', 'admin'].contains(cachedRole)) {
          resolvedRole = cachedRole;
        } else {
          // Ultimate Fallback: check parents and teachers tables directly
          final isParent = await Supabase.instance.client
              .from('parents')
              .select('id')
              .eq('profile_id', user.id)
              .maybeSingle();

        if (isParent != null) {
          resolvedRole = 'parent';
        } else {
          final isTeacher = await Supabase.instance.client
              .from('teachers')
              .select('id')
              .eq('profile_id', user.id)
              .maybeSingle();
          resolvedRole = isTeacher != null ? 'teacher' : 'parent';
        }
        }
      }

      _logDiagnostic('PROFILE_ROLE_RESOLVED: role=$resolvedRole');

      const storage = FlutterSecureStorage();
      await storage.write(key: 'cached_user_role', value: resolvedRole);

      state = AuthBootstrapState.authenticated(
        role: resolvedRole,
        userId: user.id,
        displayName: res?['full_name'] ?? metadata['full_name'] ?? metadata['name'] ?? (resolvedRole == 'admin' ? 'مسؤول النظام' : 'المستخدم'),
        organizationId: res?['organization_id'] ?? metadata['organization_id'],
      );
    } catch (e) {
      _logDiagnostic('PROFILE_LOAD_ERROR: $e');
      final metadata = user.userMetadata ?? {};
      final metaRole = metadata['role'] as String?;
      final cachedRole = await const FlutterSecureStorage().read(key: 'cached_user_role');
      final fallbackRole = metaRole ?? cachedRole;
      
      if (fallbackRole != null && ['parent', 'teacher', 'admin'].contains(fallbackRole)) {
        state = AuthBootstrapState.authenticated(
          role: fallbackRole,
          userId: user.id,
          displayName: metadata['full_name'] ?? (fallbackRole == 'admin' ? 'مسؤول النظام' : 'المستخدم'),
          organizationId: metadata['organization_id'],
        );
      } else {
        state = AuthBootstrapState.error('تعذر استعادة الملف الشخصي: $e');
      }
    }
  }

  Future<void> signOut() async {
    _logDiagnostic('SIGNOUT_REQUESTED');
    state = const AuthBootstrapState.unauthenticated();
    const storage = FlutterSecureStorage();
    await storage.deleteAll();
    await Supabase.instance.client.auth.signOut();
  }

  void refresh() {
    final session = Supabase.instance.client.auth.currentSession;
    if (session != null) {
      _resolveSession(session);
    } else {
      state = const AuthBootstrapState.unauthenticated();
    }
  }
}

final authBootstrapProvider = NotifierProvider<AuthBootstrapNotifier, AuthBootstrapState>(
  AuthBootstrapNotifier.new,
);

// ── Backward Compatible Riverpod Providers ───────────────────────────────────

final authStateProvider = StreamProvider<Session?>((ref) {
  return Supabase.instance.client.auth.onAuthStateChange.map(
    (event) => event.session,
  );
});

final currentUserProvider = Provider<User?>((ref) {
  return ref.watch(authStateProvider).valueOrNull?.user;
});

final currentUserIdProvider = Provider<String>((ref) {
  final authState = ref.watch(authBootstrapProvider);
  if (authState.userId != null) return authState.userId!;
  final user = ref.watch(currentUserProvider);
  if (user == null) throw StateError('Not authenticated');
  return user.id;
});

final currentUserProfileProvider = FutureProvider<Map<String, dynamic>?>((ref) async {
  final bootstrap = ref.watch(authBootstrapProvider);
  if (bootstrap.isAuthenticated) {
    return {
      'id': bootstrap.userId,
      'role': bootstrap.role,
      'display_name': bootstrap.displayName,
      'organization_id': bootstrap.organizationId,
      'force_password_change': false,
    };
  }
  return null;
});

class AuthNotifier extends AsyncNotifier<void> {
  @override
  Future<void> build() async {}

  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      await Supabase.instance.client.auth.signInWithPassword(
        email: email,
        password: password,
      );
    });
  }

  Future<void> signOut() async {
    await ref.read(authBootstrapProvider.notifier).signOut();
  }
}

final authNotifierProvider = AsyncNotifierProvider<AuthNotifier, void>(
  AuthNotifier.new,
);
