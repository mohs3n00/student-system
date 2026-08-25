/// Error types for the Student Management System.
///
/// All application errors derive from [AppException], enabling
/// consistent error handling throughout the UI and sync layers.
library;

sealed class AppException implements Exception {
  const AppException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => '$runtimeType: $message${cause != null ? ' (cause: $cause)' : ''}';
}

// ── Network ──────────────────────────────────────────────────────────────────

class NetworkException extends AppException {
  const NetworkException(super.message, {super.cause});
}

class TimeoutException extends AppException {
  const TimeoutException(super.message, {super.cause});
}

// ── Authentication ────────────────────────────────────────────────────────────

class AuthException extends AppException {
  const AuthException(super.message, {super.cause});
}

class UnauthorizedException extends AppException {
  const UnauthorizedException(super.message, {super.cause});
}

class SessionExpiredException extends AppException {
  const SessionExpiredException([super.message = 'Session expired. Please log in again.']);
}

// ── Data ──────────────────────────────────────────────────────────────────────

class DatabaseException extends AppException {
  const DatabaseException(super.message, {super.cause});
}

class NotFoundException extends AppException {
  const NotFoundException(super.message, {super.cause});
}

class DuplicateException extends AppException {
  const DuplicateException(super.message, {super.cause});
}

class ValidationException extends AppException {
  const ValidationException(super.message, {this.fieldErrors = const {}});

  final Map<String, String> fieldErrors;

  @override
  String toString() =>
      'ValidationException: $message. Fields: $fieldErrors';
}

// ── Sync ──────────────────────────────────────────────────────────────────────

class SyncException extends AppException {
  const SyncException(super.message, {super.cause});
}

class SyncConflictException extends AppException {
  const SyncConflictException(super.message, {super.cause, this.recordId});

  final String? recordId;
}

// ── License ───────────────────────────────────────────────────────────────────

class LicenseException extends AppException {
  const LicenseException(super.message, {super.cause, this.licenseStatus});

  final String? licenseStatus;
}

class LicenseExpiredException extends LicenseException {
  const LicenseExpiredException()
      : super('License has expired. Renew your subscription to continue.', licenseStatus: 'expired');
}

class LicenseNotFoundException extends LicenseException {
  const LicenseNotFoundException()
      : super('License key not found. Please activate your license.', licenseStatus: 'not_found');
}

// ── Attendance ────────────────────────────────────────────────────────────────

class AttendanceException extends AppException {
  const AttendanceException(super.message, {super.cause});
}

class QrTokenExpiredException extends AttendanceException {
  const QrTokenExpiredException()
      : super('QR code has expired. Please scan the current code on screen.');
}

class AlreadyAttendedException extends AttendanceException {
  const AlreadyAttendedException()
      : super('Attendance already recorded for this session.');
}

class NotEnrolledException extends AttendanceException {
  const NotEnrolledException()
      : super('Student is not enrolled in this course/group.');
}
