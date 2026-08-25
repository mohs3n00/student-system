import 'package:drift/drift.dart';
import 'package:data/src/local/database/app_database.dart';
import 'package:data/src/local/tables/tables.dart';
import 'package:data/src/models/profile_models.dart';

part 'attendance_dao.g.dart';

/// Data Access Object for attendance records.
///
/// Attendance is append-oriented — records are never deleted, only
/// inserted or status-updated. The [clientEventId] unique constraint
/// prevents duplicate attendance from offline sync.
@DriftAccessor(tables: [LocalAttendanceTable, LocalSessionsTable])
class AttendanceDao extends DatabaseAccessor<AppDatabase>
    with _$AttendanceDaoMixin {
  AttendanceDao(super.db);

  // ── Queries ───────────────────────────────────────────────────────────────

  /// Watch all attendance for a specific session (live updates).
  Stream<List<LocalAttendanceTableData>> watchBySession(String sessionId) =>
      (select(localAttendanceTable)
            ..where((t) => t.sessionId.equals(sessionId))
            ..orderBy([(t) => OrderingTerm.asc(t.recordedAt)]))
          .watch();

  /// Get all attendance for a student within a date range.
  Future<List<LocalAttendanceTableData>> getForStudentInRange(
    String studentId, {
    required DateTime from,
    required DateTime to,
  }) =>
      (select(localAttendanceTable)
            ..where((t) =>
                t.studentId.equals(studentId) &
                t.recordedAt.isBiggerOrEqualValue(from) &
                t.recordedAt.isSmallerOrEqualValue(to))
            ..orderBy([(t) => OrderingTerm.desc(t.recordedAt)]))
          .get();

  /// Check if a student already has attendance for a session.
  Future<bool> hasAttendance(String studentId, String sessionId) async {
    final row = await (select(localAttendanceTable)
          ..where((t) =>
              t.studentId.equals(studentId) &
              t.sessionId.equals(sessionId)))
        .getSingleOrNull();
    return row != null;
  }

  /// Get pending (unsynced) attendance records for the sync queue.
  Future<List<LocalAttendanceTableData>> getPending() =>
      (select(localAttendanceTable)
            ..where((t) => t.syncedAt.isNull())
            ..orderBy([(t) => OrderingTerm.asc(t.recordedAt)]))
          .get();

  /// Count present/absent/late per student in a group for a month.
  Future<Map<String, int>> getMonthlyStats(
    String studentId,
    int year,
    int month,
  ) async {
    final from = DateTime.utc(year, month, 1);
    final to = DateTime.utc(year, month + 1, 0, 23, 59, 59);
    final records = await getForStudentInRange(
      studentId,
      from: from,
      to: to,
    );
    return {
      'present': records.where((r) => r.status == 'present').length,
      'absent': records.where((r) => r.status == 'absent').length,
      'late': records.where((r) => r.status == 'late').length,
      'excused': records.where((r) => r.status == 'excused').length,
      'total': records.length,
    };
  }

  Future<AttendanceStats> getAttendanceStats(String studentId) async {
    final records = await (select(localAttendanceTable)
          ..where((t) => t.studentId.equals(studentId)))
        .get();
        
    int present = 0, absent = 0, late = 0;
    for (final r in records) {
      if (r.status == 'present') present++;
      else if (r.status == 'absent') absent++;
      else if (r.status == 'late') late++;
    }
    
    return AttendanceStats(
      totalSessions: records.length,
      present: present,
      absent: absent,
      late: late,
    );
  }

  Future<List<RecentAttendanceDetail>> getRecentAttendance(String studentId, {int limit = 10}) async {
    final query = select(localAttendanceTable).join([
      innerJoin(localSessionsTable, localSessionsTable.id.equalsExp(localAttendanceTable.sessionId)),
      innerJoin(db.localGroupsTable, db.localGroupsTable.id.equalsExp(localAttendanceTable.groupId)),
      innerJoin(db.localCoursesTable, db.localCoursesTable.id.equalsExp(db.localGroupsTable.courseId)),
    ])
      ..where(localAttendanceTable.studentId.equals(studentId))
      ..orderBy([OrderingTerm.desc(localAttendanceTable.recordedAt)])
      ..limit(limit);

    final results = await query.get();
    return results.map((row) {
      return RecentAttendanceDetail(
        attendance: row.readTable(localAttendanceTable),
        session: row.readTable(localSessionsTable),
        groupName: row.readTable(db.localGroupsTable).name,
        courseName: row.readTable(db.localCoursesTable).name,
      );
    }).toList();
  }

  /// Count attendance for today (for dashboard).
  Future<int> countTodayAttendance(String organizationId) async {
    final now = DateTime.now();
    // Assuming attendance_date is stored as 'YYYY-MM-DD' or comparable format.
    // However, it's a DateTime column. We can filter by recordedAt.
    final todayStart = DateTime(now.year, now.month, now.day);
    final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59);

    final count = localAttendanceTable.id.count();
    final query = selectOnly(localAttendanceTable).join([
      innerJoin(
        localSessionsTable,
        localSessionsTable.id.equalsExp(localAttendanceTable.sessionId),
      )
    ])
      ..addColumns([count])
      ..where(localSessionsTable.organizationId.equals(organizationId) &
          localAttendanceTable.recordedAt.isBiggerOrEqualValue(todayStart) &
          localAttendanceTable.recordedAt.isSmallerOrEqualValue(todayEnd));
    final row = await query.getSingle();
    return row.read(count) ?? 0;
  }

  // ── Mutations ─────────────────────────────────────────────────────────────

  /// Insert attendance — handles both clientEventId idempotency and daily uniqueness.
  Future<void> insertAttendance(LocalAttendanceTableCompanion companion) async {
    try {
      await into(localAttendanceTable).insert(companion, mode: InsertMode.insert);
    } catch (e) {
      if (e.toString().contains('UNIQUE constraint failed: local_attendance.client_event_id')) {
        // Idempotent retry, ignore
        return;
      }
      if (e.toString().contains('UNIQUE constraint failed: local_attendance.student_id, local_attendance.attendance_date')) {
        throw Exception('duplicate_daily_attendance');
      }
      rethrow;
    }
  }

  /// Mark attendance as synced after cloud confirmation.
  Future<void> markSynced(String clientEventId) =>
      (update(localAttendanceTable)
            ..where((t) => t.clientEventId.equals(clientEventId)))
          .write(
        LocalAttendanceTableCompanion(
          syncedAt: Value(DateTime.now().toUtc()),
          updatedAt: Value(DateTime.now().toUtc()),
        ),
      );
}
