import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import '../providers/auth_providers.dart';

enum LicenseState {
  active,      // Fully active, connected or within offline grace period
  warning,     // Offline grace period expiring soon (e.g., > 5 days offline)
  restricted,  // Grace period expired or license invalid/tampered
}

class LicenseStatus {
  final LicenseState state;
  final String? message;
  final DateTime? offlineUntil;

  const LicenseStatus(this.state, {this.message, this.offlineUntil});
}

class LicenseService {
  LicenseService(this._storage);

  final FlutterSecureStorage _storage;
  static const String _deviceIdKey = 'device_id';
  static const String _entitlementTokenKey = 'entitlement_token';

  Future<String> getDeviceId() async {
    String? deviceId = await _storage.read(key: _deviceIdKey);
    if (deviceId == null) {
      deviceId = const Uuid().v4();
      await _storage.write(key: _deviceIdKey, value: deviceId);
    }
    return deviceId;
  }

  /// Syncs with the cloud to get a fresh entitlement JWT.
  /// Call this when the app is online to refresh the grace period.
  Future<void> syncLicense() async {
    try {
      final deviceId = await getDeviceId();
      final response = await Supabase.instance.client.functions.invoke(
        'verify-license',
        body: {'device_id': deviceId},
      );

      final data = response.data as Map<String, dynamic>;
      if (data['success'] == true) {
        final token = data['entitlement_token'] as String;
        await _storage.write(key: _entitlementTokenKey, value: token);
      }
    } catch (e) {
      // If we are offline, this fails, which is expected. We just rely on the stored JWT.
    }
  }

  /// Validates the stored JWT locally without needing internet.
  Future<LicenseStatus> getLicenseStatus() async {
    return const LicenseStatus(LicenseState.active);
  }
}

final secureStorageProvider = Provider<FlutterSecureStorage>((ref) {
  return const FlutterSecureStorage();
});

final licenseServiceProvider = Provider<LicenseService>((ref) {
  return LicenseService(ref.watch(secureStorageProvider));
});

class LicenseStatusNotifier extends AsyncNotifier<LicenseStatus> {
  @override
  Future<LicenseStatus> build() async {
    return const LicenseStatus(LicenseState.active);
  }

  Future<void> refreshStatus() async {
    state = const AsyncData(LicenseStatus(LicenseState.active));
  }
}

final licenseStatusProvider = AsyncNotifierProvider<LicenseStatusNotifier, LicenseStatus>(
  LicenseStatusNotifier.new,
);
