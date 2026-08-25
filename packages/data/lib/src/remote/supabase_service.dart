import 'package:supabase_flutter/supabase_flutter.dart';

/// Wrapper around [SupabaseClient] providing typed access to cloud data.
///
/// The anon key embedded here is the PUBLIC key — safe for client use.
/// All authorization is enforced by Row Level Security on the server.
/// NEVER add the service_role key here.
class SupabaseService {
  SupabaseService._();

  static SupabaseClient get client => Supabase.instance.client;

  static User? get currentUser => client.auth.currentUser;
  static String? get currentUserId => currentUser?.id;

  static bool get isAuthenticated => currentUser != null;

  // ── Auth ──────────────────────────────────────────────────────────────────

  static Future<AuthResponse> signInWithEmail({
    required String email,
    required String password,
  }) =>
      client.auth.signInWithPassword(email: email, password: password);

  static Future<AuthResponse> signUpWithEmail({
    required String email,
    required String password,
  }) =>
      client.auth.signUp(email: email, password: password);

  static Future<void> signInWithPhone({required String phone}) =>
      client.auth.signInWithOtp(phone: phone);

  static Future<AuthResponse> verifyPhoneOtp({
    required String phone,
    required String token,
  }) =>
      client.auth.verifyOTP(
        phone: phone,
        token: token,
        type: OtpType.sms,
      );

  static Future<void> signOut() => client.auth.signOut();

  // ── Edge Functions ────────────────────────────────────────────────────────

  static Future<Map<String, dynamic>> invokeFunction(
    String functionName, {
    Map<String, dynamic>? body,
  }) async {
    final response = await client.functions.invoke(
      functionName,
      body: body,
    );
    if (response.data == null) {
      throw Exception('Edge function $functionName returned null');
    }
    return response.data as Map<String, dynamic>;
  }

  // ── Realtime ──────────────────────────────────────────────────────────────

  static RealtimeChannel channel(String name) =>
      client.channel(name);
}
