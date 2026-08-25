import 'dart:convert';
import 'package:core/core.dart';
import 'package:data/src/local/daos/enrollments_dao.dart';
import 'package:data/src/local/daos/sync_queue_dao.dart';
import 'package:data/src/local/database/app_database.dart';
import 'package:data/src/local/tables/tables.dart';
import 'package:data/src/models/profile_models.dart';
import 'package:data/src/remote/supabase_service.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

class EnrollmentsRepository {
  EnrollmentsRepository({
    required this.db,
    required this.enrollmentsDao,
    required this.syncQueueDao,
  });

  final AppDatabase db;
  final EnrollmentsDao enrollmentsDao;
  final SyncQueueDao syncQueueDao;
  static const _uuid = Uuid();

  Stream<List<Enrollment>> watchByStudent(String studentId) =>
      enrollmentsDao.watchByStudent(studentId).map(
            (rows) => rows.map(_fromRow).toList(),
          );

  Future<Enrollment> createEnrollment({
    required String organizationId,
    required String studentId,
    required String courseId,
    required String groupId,
    required String teacherId,
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now().toUtc();

    final companion = LocalEnrollmentsTableCompanion.insert(
      id: id,
      organizationId: organizationId,
      studentId: studentId,
      courseId: courseId,
      groupId: groupId,
      teacherId: teacherId,
      status: const Value('active'),
      enrolledAt: now,
      createdAt: now,
      updatedAt: now,
    );

    await db.transaction(() async {
      await enrollmentsDao.upsertEnrollment(companion);
      await _enqueueSync('insert', 'enrollments', id, {
        'id': id,
        'organization_id': organizationId,
        'student_id': studentId,
        'course_id': courseId,
        'group_id': groupId,
        'teacher_id': teacherId,
        'status': 'active',
        'enrolled_at': now.toIso8601String(),
        'created_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
      });
    });

    return Enrollment(
      id: id,
      organizationId: organizationId,
      studentId: studentId,
      courseId: courseId,
      groupId: groupId,
      teacherId: teacherId,
      status: EnrollmentStatus.active,
      enrolledAt: now,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<void> updateEnrollment({
    required String id,
    EnrollmentStatus? status,
  }) async {
    final now = DateTime.now().toUtc();
    final companion = LocalEnrollmentsTableCompanion(
      id: Value(id),
      status: status != null ? Value(status.name) : const Value.absent(),
      updatedAt: Value(now),
    );

    final payload = <String, dynamic>{
      'id': id,
      'updated_at': now.toIso8601String(),
      if (status != null) 'status': status.name,
    };

    await db.transaction(() async {
      await enrollmentsDao.upsertEnrollment(companion);
      await _enqueueSync('update', 'enrollments', id, payload);
    });
  }

  Future<void> deleteEnrollment(String id) async {
    final now = DateTime.now().toUtc();
    await db.transaction(() async {
      await enrollmentsDao.softDeleteEnrollment(id);
      await _enqueueSync('update', 'enrollments', id, {
        'id': id,
        'deleted_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
      });
    });
  }

  Future<void> pullFromCloud(String organizationId) async {
    final watermark = await db.getSyncWatermark('enrollments');
    final response = await SupabaseService.client
        .from('enrollments')
        .select()
        .eq('organization_id', organizationId)
        .gt('updated_at', watermark.toIso8601String())
        .order('updated_at');

    if (response.isEmpty) return;

    final companions = (response as List).map((row) {
      return LocalEnrollmentsTableCompanion.insert(
        id: row['id'] as String,
        organizationId: row['organization_id'] as String,
        studentId: row['student_id'] as String,
        courseId: row['course_id'] as String,
        groupId: row['group_id'] as String,
        teacherId: row['teacher_id'] as String,
        status: Value(row['status'] as String? ?? 'active'),
        enrolledAt: DateTime.parse(row['enrolled_at'] as String),
        createdAt: DateTime.parse(row['created_at'] as String),
        updatedAt: DateTime.parse(row['updated_at'] as String),
        deletedAt: row['deleted_at'] != null ? Value(DateTime.parse(row['deleted_at'] as String)) : const Value(null),
      );
    }).toList();

    for (final companion in companions) {
      await enrollmentsDao.upsertEnrollment(companion);
    }
    
    final latest = DateTime.parse((response as List).last['updated_at'] as String);
    await db.setSyncWatermark('enrollments', latest);
  }

  Future<List<StudentEnrollmentDetail>> getStudentEnrollmentsDetails(String studentId) {
    return enrollmentsDao.getStudentEnrollmentsDetails(studentId);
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

  Enrollment _fromRow(LocalEnrollmentsTableData row) => Enrollment(
        id: row.id,
        organizationId: row.organizationId,
        studentId: row.studentId,
        courseId: row.courseId,
        groupId: row.groupId,
        teacherId: row.teacherId,
        status: EnrollmentStatus.values.byName(row.status),
        enrolledAt: row.enrolledAt,
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
        deletedAt: row.deletedAt,
      );
}
