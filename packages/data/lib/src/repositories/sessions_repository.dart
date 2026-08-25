import 'dart:convert';
import 'package:core/core.dart';
import 'package:data/src/local/daos/sessions_dao.dart';
import 'package:data/src/local/daos/attendance_dao.dart';
import 'package:data/src/local/daos/sync_queue_dao.dart';
import 'package:data/src/local/database/app_database.dart';
import 'package:data/src/local/tables/tables.dart';
import 'package:data/src/models/profile_models.dart';
import 'package:data/src/remote/supabase_service.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

class SessionsRepository {
  SessionsRepository({
    required this.db,
    required this.sessionsDao,
    required this.attendanceDao,
    required this.syncQueueDao,
  });

  final AppDatabase db;
  final SessionsDao sessionsDao;
  final AttendanceDao attendanceDao;
  final SyncQueueDao syncQueueDao;
  static const _uuid = Uuid();

  Stream<List<Session>> watchAll(String organizationId) =>
      sessionsDao.watchAll(organizationId).map(
            (rows) => rows.map(_fromRow).toList(),
          );

  Future<Session?> getById(String id) async {
    final row = await (db.select(db.localSessionsTable)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    if (row == null) return null;
    return _fromRow(row);
  }

  Future<AttendanceStats> getAttendanceStats(String studentId) {
    return attendanceDao.getAttendanceStats(studentId);
  }

  Future<List<RecentAttendanceDetail>> getRecentAttendance(String studentId) {
    return attendanceDao.getRecentAttendance(studentId, limit: 10);
  }

  Future<int> countTodayAttendance(String organizationId) {
    return attendanceDao.countTodayAttendance(organizationId);
  }

  Future<void> markAttendance({
    required String studentId,
    required String sessionId,
    required String organizationId,
    required String groupId,
    required String teacherId,
    required DateTime attendanceDate,
  }) async {
    final id = _uuid.v4();
    final clientEventId = _uuid.v4();
    final now = DateTime.now().toUtc();
    final dateOnly = DateTime.utc(attendanceDate.year, attendanceDate.month, attendanceDate.day);

    final companion = LocalAttendanceTableCompanion.insert(
      id: id,
      organizationId: organizationId,
      studentId: studentId,
      sessionId: sessionId,
      groupId: groupId,
      teacherId: teacherId,
      status: 'present',
      attendanceDate: dateOnly,
      recordedAt: now,
      clientEventId: clientEventId,
      createdAt: now,
      updatedAt: now,
    );

    final payload = <String, dynamic>{
      'id': id,
      'student_id': studentId,
      'session_id': sessionId,
      'group_id': groupId,
      'teacher_id': teacherId,
      'status': 'present',
      'attendance_date': attendanceDate.toUtc().toIso8601String().split('T').first,
      'recorded_at': now.toIso8601String(),
      'client_event_id': clientEventId,
      'created_at': now.toIso8601String(),
      'updated_at': now.toIso8601String(),
    };

    await db.transaction(() async {
      await attendanceDao.insertAttendance(companion);
      await _enqueueSync('insert', 'attendance', id, payload);
    });
  }

  Future<Session> createSession({
    required String organizationId,
    required String groupId,
    required String courseId,
    required String teacherId,
    required DateTime sessionDate,
    required DateTime startTime,
    DateTime? endTime,
    String? notes,
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now().toUtc();

    final companion = LocalSessionsTableCompanion.insert(
      id: id,
      organizationId: organizationId,
      groupId: groupId,
      courseId: courseId,
      teacherId: teacherId,
      sessionDate: sessionDate.toUtc(),
      startTime: startTime.toUtc(),
      endTime: Value(endTime?.toUtc()),
      status: const Value('scheduled'),
      notes: Value(notes),
      createdAt: now,
      updatedAt: now,
    );

    await db.transaction(() async {
      await sessionsDao.upsertSession(companion);
      await _enqueueSync('insert', 'sessions', id, {
        'id': id,
        'organization_id': organizationId,
        'group_id': groupId,
        'course_id': courseId,
        'teacher_id': teacherId,
        'session_date': sessionDate.toUtc().toIso8601String(),
        'start_time': startTime.toUtc().toIso8601String(),
        'end_time': endTime?.toUtc().toIso8601String(),
        'status': 'scheduled',
        'notes': notes,
        'created_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
      });
    });

    return Session(
      id: id,
      organizationId: organizationId,
      groupId: groupId,
      courseId: courseId,
      teacherId: teacherId,
      sessionDate: sessionDate,
      startTime: startTime,
      endTime: endTime,
      status: SessionStatus.scheduled,
      notes: notes,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<void> updateSession({
    required String id,
    SessionStatus? status,
    DateTime? endTime,
    String? notes,
  }) async {
    final now = DateTime.now().toUtc();
    final companion = LocalSessionsTableCompanion(
      id: Value(id),
      status: status != null ? Value(status.name) : const Value.absent(),
      endTime: endTime != null ? Value(endTime.toUtc()) : const Value.absent(),
      notes: notes != null ? Value(notes) : const Value.absent(),
      updatedAt: Value(now),
    );

    final payload = <String, dynamic>{
      'id': id,
      'updated_at': now.toIso8601String(),
      if (status != null) 'status': status.name,
      if (endTime != null) 'end_time': endTime.toUtc().toIso8601String(),
      if (notes != null) 'notes': notes,
    };

    await db.transaction(() async {
      await sessionsDao.upsertSession(companion);
      await _enqueueSync('update', 'sessions', id, payload);
    });
  }

  Future<void> deleteSession(String id) async {
    final now = DateTime.now().toUtc();
    await db.transaction(() async {
      await sessionsDao.softDeleteSession(id);
      await _enqueueSync('update', 'sessions', id, {
        'id': id,
        'deleted_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
      });
    });
  }

  Future<void> pullFromCloud(String organizationId) async {
    final watermark = await db.getSyncWatermark('sessions');
    final response = await SupabaseService.client
        .from('sessions')
        .select()
        .eq('organization_id', organizationId)
        .gt('updated_at', watermark.toIso8601String())
        .order('updated_at');

    if (response.isEmpty) return;

    final companions = (response as List).map((row) {
      return LocalSessionsTableCompanion.insert(
        id: row['id'] as String,
        organizationId: row['organization_id'] as String,
        groupId: row['group_id'] as String,
        courseId: row['course_id'] as String,
        teacherId: row['teacher_id'] as String,
        sessionDate: DateTime.parse(row['session_date'] as String),
        startTime: DateTime.parse(row['start_time'] as String),
        endTime: row['end_time'] != null ? Value(DateTime.parse(row['end_time'] as String)) : const Value(null),
        status: Value(row['status'] as String? ?? 'scheduled'),
        notes: Value(row['notes'] as String?),
        createdAt: DateTime.parse(row['created_at'] as String),
        updatedAt: DateTime.parse(row['updated_at'] as String),
        deletedAt: row['deleted_at'] != null ? Value(DateTime.parse(row['deleted_at'] as String)) : const Value(null),
      );
    }).toList();

    for (final companion in companions) {
      await sessionsDao.upsertSession(companion);
    }
    
    final latest = DateTime.parse((response as List).last['updated_at'] as String);
    await db.setSyncWatermark('sessions', latest);
  }

  Future<void> _enqueueSync(String operation, String tableName, String recordId, Map<String, dynamic> payload) async {
    final clientEventId = _uuid.v4();
    await syncQueueDao.enqueue(
      LocalSyncQueueTableCompanion.insert(
        id: _uuid.v4(),
        clientEventId: clientEventId,
        tableName_: tableName,
        operation: operation,
        recordId: recordId,
        payload: jsonEncode(payload),
        createdAt: DateTime.now().toUtc(),
      ),
    );
  }

  Session _fromRow(LocalSessionsTableData row) => Session(
        id: row.id,
        organizationId: row.organizationId,
        groupId: row.groupId,
        courseId: row.courseId,
        teacherId: row.teacherId,
        sessionDate: row.sessionDate,
        startTime: row.startTime,
        endTime: row.endTime,
        status: SessionStatus.values.byName(row.status),
        notes: row.notes,
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
        deletedAt: row.deletedAt,
      );
}
