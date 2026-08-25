import 'dart:convert';

import 'package:core/core.dart';
import 'package:data/src/local/daos/students_dao.dart';
import 'package:data/src/local/daos/sync_queue_dao.dart';
import 'package:data/src/local/database/app_database.dart';
import 'package:data/src/local/tables/tables.dart';
import 'package:data/src/models/profile_models.dart';
import 'package:data/src/remote/supabase_service.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

/// Repository for student data.
///
/// - All writes are local-first: SQLite is updated immediately.
/// - Every write produces a sync queue entry for eventual cloud sync.
/// - All reads come from the local Drift database.
/// - Pull sync (cloud → local) is handled by the SyncEngine separately.
class StudentsRepository {
  StudentsRepository({
    required this.db,
    required this.studentsDao,
    required this.syncQueueDao,
  });

  final AppDatabase db;
  final StudentsDao studentsDao;
  final SyncQueueDao syncQueueDao;

  static const _uuid = Uuid();

  // ── Reads (from local DB) ──────────────────────────────────────────────────

  Stream<List<Student>> watchAll(String organizationId) =>
      studentsDao.watchAll(organizationId).map(
            (rows) => rows.map(_fromRow).toList(),
          );

  Stream<List<Student>> watchActive(String organizationId) =>
      studentsDao.watchActive(organizationId).map(
            (rows) => rows.map(_fromRow).toList(),
          );

  Future<Student?> getById(String id) async {
    final row = await studentsDao.getById(id);
    return row == null ? null : _fromRow(row);
  }

  Future<Student?> getByQrToken(String qrToken) async {
    final row = await studentsDao.getByQrToken(qrToken);
    return row == null ? null : _fromRow(row);
  }

  Future<List<Student>> search(String organizationId, String query) async {
    final rows = await studentsDao.search(organizationId, query);
    return rows.map(_fromRow).toList();
  }

  Future<int> countActive(String organizationId) =>
      studentsDao.countActive(organizationId);

  // ── Writes (local-first, then queued for sync) ────────────────────────────

  Future<Student> createStudent({
    required String organizationId,
    required String fullName,
    String? phone,
    String? grade,
    String? stage,
    String? track,
    String? academicYear,
    String? school,
    String? notes,
  }) async {
    if (phone == null || phone.isEmpty) {
      throw Exception('Parent phone number is required.');
    }

    // 1. Limit Check
    final activeCount = await countActive(organizationId);
    if (activeCount >= 1100) {
      throw Exception('MAX_STUDENTS_REACHED: You have reached the maximum limit of 1100 active students.');
    }

    // 2. Duplicate Check
    final duplicate = await studentsDao.findDuplicate(organizationId, fullName, phone);
    if (duplicate != null) {
      throw Exception('DUPLICATE_STUDENT: A student with this name and/or phone already exists.');
    }

    final id = _uuid.v4();
    final qrToken = _uuid.v4();
    final now = DateTime.now().toUtc();

    final companion = LocalStudentsTableCompanion.insert(
      id: id,
      organizationId: organizationId,
      fullName: fullName,
      phone: Value(phone),
      grade: Value(grade),
      stage: Value(stage),
      track: Value(track),
      academicYear: Value(academicYear),
      school: Value(school),
      notes: Value(notes),
      status: const Value('active'),
      qrToken: qrToken,
      createdAt: now,
      updatedAt: now,
    );

    await db.transaction(() async {
      await studentsDao.upsert(companion);
      
      // Handle Parent Linking
      var parent = await db.parentsDao.getByPhone(organizationId, phone);
      
      if (parent == null) {
        final parentId = _uuid.v4();
        await db.parentsDao.upsertParent(LocalParentsTableCompanion.insert(
          id: parentId,
          organizationId: organizationId,
          fullName: 'ولي أمر $fullName',
          phone: phone,
          createdAt: now,
          updatedAt: now,
        ));
        
        await _enqueueSync(
          operation: 'insert',
          tableName: 'parents',
          recordId: parentId,
          payload: {
            'id': parentId,
            'organization_id': organizationId,
            'full_name': 'ولي أمر $fullName',
            'phone': phone,
            'is_active': true,
            'created_at': now.toIso8601String(),
            'updated_at': now.toIso8601String(),
          },
        );
        parent = await db.parentsDao.getByPhone(organizationId, phone);
      }

      if (parent != null) {
        final linkId = _uuid.v4();
        await db.studentParentsDao.linkParent(LocalStudentParentsTableCompanion.insert(
          id: linkId,
          studentId: id,
          parentId: parent.id,
          createdAt: now,
        ));
        
        await _enqueueSync(
          operation: 'insert',
          tableName: 'student_parents',
          recordId: linkId,
          payload: {
            'id': linkId,
            'student_id': id,
            'parent_id': parent.id,
            'relationship': 'parent',
            'is_primary': true,
            'created_at': now.toIso8601String(),
          },
        );
      }

      await _enqueueSync(
        operation: 'insert',
        tableName: 'students',
        recordId: id,
        payload: {
          'id': id,
          'organization_id': organizationId,
          'full_name': fullName,
          'phone': phone,
          'grade': grade,
          'stage': stage,
          'track': track,
          'academic_year': academicYear,
          'school': school,
          'notes': notes,
          'status': 'active',
          'qr_token': qrToken,
          'created_at': now.toIso8601String(),
          'updated_at': now.toIso8601String(),
        },
      );
    });

    return Student(
      id: id,
      organizationId: organizationId,
      fullName: fullName,
      phone: phone,
      grade: grade,
      stage: stage,
      track: track,
      academicYear: academicYear,
      school: school,
      notes: notes,
      status: StudentStatus.active,
      qrToken: qrToken,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<void> updateStudent({
    required String id,
    String? fullName,
    String? phone,
    String? grade,
    String? stage,
    String? track,
    String? academicYear,
    String? school,
    String? notes,
    StudentStatus? status,
  }) async {
    final now = DateTime.now().toUtc();
    final companion = LocalStudentsTableCompanion(
      id: Value(id),
      fullName: fullName != null ? Value(fullName) : const Value.absent(),
      phone: phone != null ? Value(phone) : const Value.absent(),
      grade: grade != null ? Value(grade) : const Value.absent(),
      stage: stage != null ? Value(stage) : const Value.absent(),
      track: track != null ? Value(track) : const Value.absent(),
      academicYear: academicYear != null ? Value(academicYear) : const Value.absent(),
      school: school != null ? Value(school) : const Value.absent(),
      notes: notes != null ? Value(notes) : const Value.absent(),
      status: status != null
          ? Value(status.name)
          : const Value.absent(),
      updatedAt: Value(now),
    );

    final payload = <String, dynamic>{
      'id': id,
      'updated_at': now.toIso8601String(),
      if (fullName != null) 'full_name': fullName,
      if (phone != null) 'phone': phone,
      if (grade != null) 'grade': grade,
      if (stage != null) 'stage': stage,
      if (track != null) 'track': track,
      if (academicYear != null) 'academic_year': academicYear,
      if (school != null) 'school': school,
      if (notes != null) 'notes': notes,
      if (status != null) 'status': status.name,
    };

    await db.transaction(() async {
      await studentsDao.upsert(companion);
      await _enqueueSync(
        operation: 'update',
        tableName: 'students',
        recordId: id,
        payload: payload,
      );
    });
  }

  Future<void> deleteStudent(String id) async {
    final now = DateTime.now().toUtc();
    await db.transaction(() async {
      await updateStudent(id: id, status: StudentStatus.inactive);
    });
  }

  // ── Pull sync (cloud → local) ─────────────────────────────────────────────

  /// Fetch students updated since the watermark and upsert locally.
  Future<void> pullFromCloud(String organizationId) async {
    final watermark = await db.getSyncWatermark('students');

    final response = await SupabaseService.client
        .from('students')
        .select()
        .eq('organization_id', organizationId)
        .gt('updated_at', watermark.toIso8601String())
        .order('updated_at');

    if (response.isEmpty) return;

    final companions = (response as List).map((row) {
      return _toCompanion(row as Map<String, dynamic>);
    }).toList();

    await studentsDao.upsertAll(companions);

    // Update watermark to latest record's updated_at
    final latest = DateTime.parse(
      (response as List).last['updated_at'] as String,
    );
    await db.setSyncWatermark('students', latest);
  }

  Future<StudentProfileOverview?> getStudentOverview(String studentId) {
    return studentsDao.getStudentOverview(studentId);
  }

  // ── Sync Engine Integration ───────────────────────────────────────────────────────────────

  Future<void> _enqueueSync({
    required String operation,
    required String tableName,
    required String recordId,
    required Map<String, dynamic> payload,
  }) async {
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

  Student _fromRow(LocalStudentsTableData row) => Student(
        id: row.id,
        organizationId: row.organizationId,
        fullName: row.fullName,
        phone: row.phone,
        grade: row.grade,
        stage: row.stage,
        track: row.track,
        academicYear: row.academicYear,
        school: row.school,
        notes: row.notes,
        status: StudentStatus.values.byName(row.status),
        qrToken: row.qrToken,
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
        deletedAt: row.deletedAt,
      );

  LocalStudentsTableCompanion _toCompanion(Map<String, dynamic> row) =>
      LocalStudentsTableCompanion.insert(
        id: row['id'] as String,
        organizationId: row['organization_id'] as String,
        fullName: row['full_name'] as String,
        phone: Value(row['phone'] as String?),
        grade: Value(row['grade'] as String?),
        stage: Value(row['stage'] as String?),
        track: Value(row['track'] as String?),
        academicYear: Value(row['academic_year'] as String?),
        school: Value(row['school'] as String?),
        notes: Value(row['notes'] as String?),
        status: Value(row['status'] as String? ?? 'active'),
        qrToken: row['qr_token'] as String,
        createdAt: DateTime.parse(row['created_at'] as String),
        updatedAt: DateTime.parse(row['updated_at'] as String),
        deletedAt: row['deleted_at'] != null
            ? Value(DateTime.parse(row['deleted_at'] as String))
            : const Value(null),
      );
}
