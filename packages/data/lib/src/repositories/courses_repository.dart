import 'dart:convert';
import 'package:core/core.dart';
import 'package:data/src/local/daos/courses_dao.dart';
import 'package:data/src/local/daos/sync_queue_dao.dart';
import 'package:data/src/local/database/app_database.dart';
import 'package:data/src/local/tables/tables.dart';
import 'package:data/src/remote/supabase_service.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

class CoursesRepository {
  CoursesRepository({
    required this.db,
    required this.coursesDao,
    required this.syncQueueDao,
  });

  final AppDatabase db;
  final CoursesDao coursesDao;
  final SyncQueueDao syncQueueDao;
  static const _uuid = Uuid();

  Stream<List<Course>> watchAll(String organizationId) =>
      coursesDao.watchAll(organizationId).map(
            (rows) => rows.map(_fromRow).toList(),
          );

  Future<Course> createCourse({
    required String organizationId,
    required String teacherId,
    required String name,
    String? description,
    String? subject,
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now().toUtc();

    final companion = LocalCoursesTableCompanion.insert(
      id: id,
      organizationId: organizationId,
      teacherId: teacherId,
      name: name,
      description: Value(description),
      subject: Value(subject),
      isActive: const Value(true),
      createdAt: now,
      updatedAt: now,
    );

    await db.transaction(() async {
      await coursesDao.upsertCourse(companion);
      await _enqueueSync('insert', 'courses', id, {
        'id': id,
        'organization_id': organizationId,
        'teacher_id': teacherId,
        'name': name,
        'description': description,
        'subject': subject,
        'is_active': true,
        'created_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
      });
    });

    return Course(
      id: id,
      organizationId: organizationId,
      teacherId: teacherId,
      name: name,
      description: description,
      subject: subject,
      isActive: true,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<void> updateCourse({
    required String id,
    String? name,
    String? description,
    String? subject,
    bool? isActive,
  }) async {
    final now = DateTime.now().toUtc();
    final companion = LocalCoursesTableCompanion(
      id: Value(id),
      name: name != null ? Value(name) : const Value.absent(),
      description: description != null ? Value(description) : const Value.absent(),
      subject: subject != null ? Value(subject) : const Value.absent(),
      isActive: isActive != null ? Value(isActive) : const Value.absent(),
      updatedAt: Value(now),
    );

    final payload = <String, dynamic>{
      'id': id,
      'updated_at': now.toIso8601String(),
      if (name != null) 'name': name,
      if (description != null) 'description': description,
      if (subject != null) 'subject': subject,
      if (isActive != null) 'is_active': isActive,
    };

    await db.transaction(() async {
      await coursesDao.upsertCourse(companion);
      await _enqueueSync('update', 'courses', id, payload);
    });
  }

  Future<void> deleteCourse(String id) async {
    final now = DateTime.now().toUtc();
    await db.transaction(() async {
      await coursesDao.softDeleteCourse(id);
      await _enqueueSync('update', 'courses', id, {
        'id': id,
        'deleted_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
      });
    });
  }

  Future<void> pullFromCloud(String organizationId) async {
    final watermark = await db.getSyncWatermark('courses');
    final response = await SupabaseService.client
        .from('courses')
        .select()
        .eq('organization_id', organizationId)
        .gt('updated_at', watermark.toIso8601String())
        .order('updated_at');

    if (response.isEmpty) return;

    final companions = (response as List).map((row) {
      return LocalCoursesTableCompanion.insert(
        id: row['id'] as String,
        organizationId: row['organization_id'] as String,
        teacherId: row['teacher_id'] as String,
        name: row['name'] as String,
        description: Value(row['description'] as String?),
        subject: Value(row['subject'] as String?),
        isActive: Value(row['is_active'] as bool? ?? true),
        createdAt: DateTime.parse(row['created_at'] as String),
        updatedAt: DateTime.parse(row['updated_at'] as String),
        deletedAt: row['deleted_at'] != null ? Value(DateTime.parse(row['deleted_at'] as String)) : const Value(null),
      );
    }).toList();

    for (final companion in companions) {
      await coursesDao.upsertCourse(companion);
    }
    
    final latest = DateTime.parse((response as List).last['updated_at'] as String);
    await db.setSyncWatermark('courses', latest);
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

  Course _fromRow(LocalCoursesTableData row) => Course(
        id: row.id,
        organizationId: row.organizationId,
        teacherId: row.teacherId,
        name: row.name,
        description: row.description,
        subject: row.subject,
        isActive: row.isActive,
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
        deletedAt: row.deletedAt,
      );
}
