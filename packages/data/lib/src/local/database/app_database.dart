import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:data/src/local/tables/tables.dart';
import 'package:data/src/local/daos/attendance_dao.dart';
import 'package:data/src/local/daos/courses_dao.dart';
import 'package:data/src/local/daos/enrollments_dao.dart';
import 'package:data/src/local/daos/groups_dao.dart';
import 'package:data/src/local/daos/parents_dao.dart';
import 'package:data/src/local/daos/payments_dao.dart';
import 'package:data/src/local/daos/sessions_dao.dart';
import 'package:data/src/local/daos/student_parents_dao.dart';
import 'package:data/src/local/daos/students_dao.dart';
import 'package:data/src/local/daos/subscriptions_dao.dart';
import 'package:data/src/local/daos/sync_queue_dao.dart';

part 'app_database.g.dart';

/// The local SQLite database powering offline-first operation.
///
/// This is the single source of truth for the Windows application.
/// All writes go through here first; the [SyncEngine] replicates to Supabase.
@DriftDatabase(
  tables: [
    LocalOrganizationsTable,
    LocalProfilesTable,
    LocalLicensesTable,
    LocalTeachersTable,
    LocalParentsTable,
    LocalStudentsTable,
    LocalStudentParentsTable,
    LocalCoursesTable,
    LocalGroupsTable,
    LocalEnrollmentsTable,
    LocalSubscriptionsTable,
    LocalPaymentsTable,
    LocalSessionsTable,
    LocalAttendanceTable,
    LocalSyncQueueTable,
    LocalSyncMetaTable,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  /// For testing: inject an in-memory database.
  AppDatabase.forTesting(super.connection);

  @override
  int get schemaVersion => 2;

  AttendanceDao get attendanceDao => AttendanceDao(this);
  CoursesDao get coursesDao => CoursesDao(this);
  EnrollmentsDao get enrollmentsDao => EnrollmentsDao(this);
  GroupsDao get groupsDao => GroupsDao(this);
  ParentsDao get parentsDao => ParentsDao(this);
  PaymentsDao get paymentsDao => PaymentsDao(this);
  SessionsDao get sessionsDao => SessionsDao(this);
  StudentParentsDao get studentParentsDao => StudentParentsDao(this);
  StudentsDao get studentsDao => StudentsDao(this);
  SubscriptionsDao get subscriptionsDao => SubscriptionsDao(this);
  SyncQueueDao get syncQueueDao => SyncQueueDao(this);

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _seedSyncMeta();
        },
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.addColumn(localStudentsTable, localStudentsTable.stage);
            await m.addColumn(localStudentsTable, localStudentsTable.track);
            await m.addColumn(localStudentsTable, localStudentsTable.academicYear);
          }
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
          await customStatement('PRAGMA journal_mode = WAL');
          await customStatement('PRAGMA synchronous = NORMAL');
        },
      );

  /// Initialize watermark entries for all syncable tables.
  Future<void> _seedSyncMeta() async {
    const tables = [
      'students',
      'parents',
      'courses',
      'groups',
      'enrollments',
      'subscriptions',
      'payments',
      'sessions',
      'attendance',
    ];
    for (final table in tables) {
      await into(localSyncMetaTable).insertOnConflictUpdate(
        LocalSyncMetaTableCompanion.insert(
          key: 'last_sync_$table',
          value: '1970-01-01T00:00:00.000Z',
        ),
      );
    }
  }

  /// Convenience: get current sync watermark for a table.
  Future<DateTime> getSyncWatermark(String tableName) async {
    final row = await (select(localSyncMetaTable)
          ..where((t) => t.key.equals('last_sync_$tableName')))
        .getSingleOrNull();
    if (row == null) return DateTime.utc(1970);
    return DateTime.parse(row.value);
  }

  /// Convenience: update sync watermark after a successful pull.
  Future<void> setSyncWatermark(String tableName, DateTime timestamp) async {
    await into(localSyncMetaTable).insertOnConflictUpdate(
      LocalSyncMetaTableCompanion.insert(
        key: 'last_sync_$tableName',
        value: timestamp.toUtc().toIso8601String(),
      ),
    );
  }
}

QueryExecutor _openConnection() {
  return driftDatabase(name: 'student_management');
}
