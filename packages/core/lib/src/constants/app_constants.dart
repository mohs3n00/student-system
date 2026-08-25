/// Global application constants for the Student Management System.
library;

class AppConstants {
  AppConstants._();

  // ── App Identity ────────────────────────────────────────────────────────
  static const String appName = 'Student Management System';
  static const String appNameAr = 'نظام إدارة الطلاب';
  static const String appVersion = '1.0.0';
  static const String appBundleId = 'com.studentms';

  // ── Sync ─────────────────────────────────────────────────────────────────
  static const int syncMaxRetries = 5;
  static const int syncInitialBackoffMs = 1000;
  static const int syncMaxBackoffMs = 60000;
  static const int syncBatchSize = 50;

  // ── QR / Attendance ───────────────────────────────────────────────────────
  static const int qrTokenTtlSeconds = 90;
  static const int qrRefreshBufferSeconds = 10; // Refresh 10s before expiry

  // ── License ───────────────────────────────────────────────────────────────
  static const int licenseOfflineGraceDays = 7;
  static const int licenseExpiryGraceDays = 30;

  // ── Pagination ────────────────────────────────────────────────────────────
  static const int defaultPageSize = 50;
  static const int maxPageSize = 200;

  // ── Local DB ──────────────────────────────────────────────────────────────
  static const String localDbName = 'student_management.db';
  static const int localDbVersion = 1;

  // ── Secure storage keys ───────────────────────────────────────────────────
  static const String storageKeyLicenseState = 'license_state';
  static const String storageKeyLicenseExpiry = 'license_expiry';
  static const String storageKeyDeviceId = 'device_id';
  static const String storageKeyLastSyncTs = 'last_sync_timestamp';
}
