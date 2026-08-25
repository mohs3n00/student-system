// dart format width=80
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
import 'package:drift/drift.dart';

// ── Local Tables ─────────────────────────────────────────────────────────────
// Mirror the cloud PostgreSQL schema but only include data needed offline.
// All IDs are UUIDs (String). No auto-increment integers.

// ── Organizations ─────────────────────────────────────────────────────────────

class LocalOrganizationsTable extends Table {
  @override
  String get tableName => 'local_organizations';

  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get type => text()(); // 'individual' | 'center'
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

// ── Profiles ──────────────────────────────────────────────────────────────────

class LocalProfilesTable extends Table {
  @override
  String get tableName => 'local_profiles';

  TextColumn get id => text()();
  TextColumn get fullName => text()();
  TextColumn get phone => text().nullable()();
  TextColumn get role => text()(); // 'teacher' | 'parent' | 'admin'
  TextColumn get organizationId => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

// ── License (local cached state) ──────────────────────────────────────────────

class LocalLicensesTable extends Table {
  @override
  String get tableName => 'local_licenses';

  TextColumn get id => text()();
  TextColumn get licenseKey => text().unique()();
  TextColumn get teacherId => text().nullable()();
  TextColumn get organizationId => text().nullable()();
  TextColumn get status => text()(); // 'active' | 'grace' | 'expired' | ...
  TextColumn get plan => text()();
  IntColumn get maxStudents => integer()();
  DateTimeColumn get issuedAt => dateTime()();
  DateTimeColumn get expiresAt => dateTime()();
  DateTimeColumn get graceUntil => dateTime().nullable()();
  DateTimeColumn get activatedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

// ── Teachers ──────────────────────────────────────────────────────────────────

class LocalTeachersTable extends Table {
  @override
  String get tableName => 'local_teachers';

  TextColumn get id => text()();
  TextColumn get profileId => text()();
  TextColumn get organizationId => text()();
  TextColumn get displayName => text()();
  TextColumn get specialty => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

// ── Parents ───────────────────────────────────────────────────────────────────

class LocalParentsTable extends Table {
  @override
  String get tableName => 'local_parents';

  TextColumn get id => text()();
  TextColumn get profileId => text().nullable()();
  TextColumn get organizationId => text()();
  TextColumn get fullName => text()();
  TextColumn get phone => text()();
  TextColumn get phoneSecondary => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

// ── Students ──────────────────────────────────────────────────────────────────

class LocalStudentsTable extends Table {
  @override
  String get tableName => 'local_students';

  TextColumn get id => text()();
  TextColumn get organizationId => text()();
  TextColumn get fullName => text()();
  TextColumn get phone => text().nullable()();
  TextColumn get grade => text().nullable()();
  TextColumn get stage => text().nullable()();
  TextColumn get track => text().nullable()();
  TextColumn get academicYear => text().nullable()();
  TextColumn get school => text().nullable()();
  TextColumn get notes => text().nullable()();
  TextColumn get status => text().withDefault(const Constant('active'))();
  TextColumn get qrToken => text().unique()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

// ── Student-Parent relationships ──────────────────────────────────────────────

class LocalStudentParentsTable extends Table {
  @override
  String get tableName => 'local_student_parents';

  TextColumn get id => text()();
  TextColumn get studentId => text()();
  TextColumn get parentId => text()();
  TextColumn get relationship => text().withDefault(const Constant('parent'))();
  BoolColumn get isPrimary => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<Set<Column>> get uniqueKeys => [
        {studentId, parentId}
      ];
}

// ── Courses ───────────────────────────────────────────────────────────────────

class LocalCoursesTable extends Table {
  @override
  String get tableName => 'local_courses';

  TextColumn get id => text()();
  TextColumn get organizationId => text()();
  TextColumn get teacherId => text()();
  TextColumn get name => text()();
  TextColumn get description => text().nullable()();
  TextColumn get subject => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

// ── Groups ────────────────────────────────────────────────────────────────────

class LocalGroupsTable extends Table {
  @override
  String get tableName => 'local_groups';

  TextColumn get id => text()();
  TextColumn get organizationId => text()();
  TextColumn get courseId => text()();
  TextColumn get teacherId => text()();
  TextColumn get name => text()();
  TextColumn get scheduleDays => text().withDefault(const Constant('[]'))();
  // JSON-encoded list of day strings
  TextColumn get scheduleTime => text().nullable()(); // HH:MM
  IntColumn get capacity => integer().nullable()();
  
  // Billing Policy
  TextColumn get billingCycle => text().withDefault(const Constant('monthly'))();
  TextColumn get billingMode => text().withDefault(const Constant('advance'))();
  IntColumn get dueDay => integer().withDefault(const Constant(1))();
  IntColumn get gracePeriodDays => integer().withDefault(const Constant(3))();
  RealColumn get price => real().withDefault(const Constant(0.0))();

  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

// ── Enrollments ───────────────────────────────────────────────────────────────

class LocalEnrollmentsTable extends Table {
  @override
  String get tableName => 'local_enrollments';

  TextColumn get id => text()();
  TextColumn get organizationId => text()();
  TextColumn get studentId => text()();
  TextColumn get courseId => text()();
  TextColumn get groupId => text()();
  TextColumn get teacherId => text()();
  TextColumn get status => text().withDefault(const Constant('active'))();
  
  // Custom Billing Overrides
  RealColumn get customPrice => real().nullable()();
  IntColumn get customGracePeriodDays => integer().nullable()();

  DateTimeColumn get enrolledAt => dateTime()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<Set<Column>> get uniqueKeys => [
        {studentId, groupId}
      ];
}

// ── Subscriptions ─────────────────────────────────────────────────────────────

class LocalSubscriptionsTable extends Table {
  @override
  String get tableName => 'local_subscriptions';

  TextColumn get id => text()();
  TextColumn get organizationId => text()();
  TextColumn get studentId => text()();
  TextColumn get courseId => text()();
  TextColumn get teacherId => text()();
  TextColumn get groupId => text()();
  DateTimeColumn get startDate => dateTime()();
  DateTimeColumn get endDate => dateTime()();
  RealColumn get amount => real()();
  DateTimeColumn get dueDate => dateTime().nullable()();
  DateTimeColumn get graceUntilDate => dateTime().nullable()();
  TextColumn get status => text().withDefault(const Constant('due'))(); // 'paid' | 'due' | 'grace_period' | 'overdue' | 'waived' | 'cancelled'
  TextColumn get notes => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

// ── Payments ──────────────────────────────────────────────────────────────────

class LocalPaymentsTable extends Table {
  @override
  String get tableName => 'local_payments';

  TextColumn get id => text()();
  TextColumn get organizationId => text()();
  TextColumn get subscriptionId => text()();
  TextColumn get studentId => text()();
  TextColumn get teacherId => text()();
  RealColumn get amountPaid => real()();
  DateTimeColumn get paymentDate => dateTime()();
  TextColumn get paymentMethod => text().nullable()();
  TextColumn get notes => text().nullable()();
  TextColumn get recordedBy => text().nullable()();
  TextColumn get status => text().withDefault(const Constant('valid'))(); // 'valid' | 'voided'
  TextColumn get clientEventId => text().nullable().unique()(); // Idempotency key
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

// ── Sessions ──────────────────────────────────────────────────────────────────

class LocalSessionsTable extends Table {
  @override
  String get tableName => 'local_sessions';

  TextColumn get id => text()();
  TextColumn get organizationId => text()();
  TextColumn get groupId => text()();
  TextColumn get courseId => text()();
  TextColumn get teacherId => text()();
  DateTimeColumn get sessionDate => dateTime()();
  DateTimeColumn get startTime => dateTime()();
  DateTimeColumn get endTime => dateTime().nullable()();
  TextColumn get status => text().withDefault(const Constant('scheduled'))();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

// ── Attendance ────────────────────────────────────────────────────────────────

class LocalAttendanceTable extends Table {
  @override
  String get tableName => 'local_attendance';

  TextColumn get id => text()();
  TextColumn get organizationId => text()();
  TextColumn get sessionId => text()();
  TextColumn get studentId => text()();
  TextColumn get groupId => text()();
  TextColumn get teacherId => text()();
  TextColumn get status => text()(); // 'present' | 'absent' | 'late' | 'excused'
  DateTimeColumn get attendanceDate => dateTime()();
  DateTimeColumn get recordedAt => dateTime()();
  TextColumn get recordedByDevice => text().nullable()();
  TextColumn get clientEventId => text().unique()(); // Idempotency key
  DateTimeColumn get syncedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<Set<Column>> get uniqueKeys => [
        {studentId, attendanceDate}
      ];
}

// ── Sync Queue (Outbox) ───────────────────────────────────────────────────────

class LocalSyncQueueTable extends Table {
  @override
  String get tableName => 'local_sync_queue';

  TextColumn get id => text()();
  TextColumn get clientEventId => text().unique()();
  TextColumn get tableName_ => text().named('table_name')();
  TextColumn get operation => text()(); // 'insert' | 'update' | 'delete'
  TextColumn get recordId => text()();
  TextColumn get payload => text()(); // JSON-encoded data
  IntColumn get retryCount => integer().withDefault(const Constant(0))();
  TextColumn get status => text().withDefault(const Constant('pending'))();
  // 'pending' | 'processing' | 'synced' | 'failed'
  TextColumn get lastError => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get lastAttemptAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

// ── Sync Meta (Watermarks) ────────────────────────────────────────────────────

class LocalSyncMetaTable extends Table {
  @override
  String get tableName => 'local_sync_meta';

  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}
