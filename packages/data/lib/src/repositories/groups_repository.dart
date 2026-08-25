import 'dart:convert';
import 'package:core/core.dart';
import 'package:data/src/local/daos/groups_dao.dart';
import 'package:data/src/local/daos/sync_queue_dao.dart';
import 'package:data/src/local/database/app_database.dart';
import 'package:data/src/local/tables/tables.dart';
import 'package:data/src/remote/supabase_service.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

class GroupsRepository {
  GroupsRepository({
    required this.db,
    required this.groupsDao,
    required this.syncQueueDao,
  });

  final AppDatabase db;
  final GroupsDao groupsDao;
  final SyncQueueDao syncQueueDao;
  static const _uuid = Uuid();

  Stream<List<Group>> watchAll(String organizationId) =>
      groupsDao.watchAll(organizationId).map(
            (rows) => rows.map(_fromRow).toList(),
          );

  Stream<List<Group>> watchByCourse(String courseId) =>
      groupsDao.watchByCourse(courseId).map(
            (rows) => rows.map(_fromRow).toList(),
          );

  Future<Group> createGroup({
    required String organizationId,
    required String courseId,
    required String teacherId,
    required String name,
    List<String> scheduleDays = const [],
    String? scheduleTime,
    int? capacity,
    double price = 0.0,
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now().toUtc();
    final daysJson = jsonEncode(scheduleDays);

    final companion = LocalGroupsTableCompanion.insert(
      id: id,
      organizationId: organizationId,
      courseId: courseId,
      teacherId: teacherId,
      name: name,
      scheduleDays: Value(daysJson),
      scheduleTime: Value(scheduleTime),
      capacity: Value(capacity),
      price: Value(price),
      isActive: const Value(true),
      createdAt: now,
      updatedAt: now,
    );

    await db.transaction(() async {
      await groupsDao.upsertGroup(companion);
      await _enqueueSync('insert', 'groups', id, {
        'id': id,
        'organization_id': organizationId,
        'course_id': courseId,
        'teacher_id': teacherId,
        'name': name,
        'schedule_days': scheduleDays,
        'schedule_time': scheduleTime,
        'capacity': capacity,
        'price': price,
        'is_active': true,
        'created_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
      });
    });

    return Group(
      id: id,
      organizationId: organizationId,
      courseId: courseId,
      teacherId: teacherId,
      name: name,
      scheduleDays: scheduleDays,
      scheduleTime: scheduleTime,
      capacity: capacity,
      price: price,
      isActive: true,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<void> updateGroup({
    required String id,
    String? name,
    List<String>? scheduleDays,
    String? scheduleTime,
    int? capacity,
    double? price,
    bool? isActive,
  }) async {
    final now = DateTime.now().toUtc();
    final companion = LocalGroupsTableCompanion(
      id: Value(id),
      name: name != null ? Value(name) : const Value.absent(),
      scheduleDays: scheduleDays != null ? Value(jsonEncode(scheduleDays)) : const Value.absent(),
      scheduleTime: scheduleTime != null ? Value(scheduleTime) : const Value.absent(),
      capacity: capacity != null ? Value(capacity) : const Value.absent(),
      price: price != null ? Value(price) : const Value.absent(),
      isActive: isActive != null ? Value(isActive) : const Value.absent(),
      updatedAt: Value(now),
    );

    final payload = <String, dynamic>{
      'id': id,
      'updated_at': now.toIso8601String(),
      if (name != null) 'name': name,
      if (scheduleDays != null) 'schedule_days': scheduleDays,
      if (scheduleTime != null) 'schedule_time': scheduleTime,
      if (capacity != null) 'capacity': capacity,
      if (price != null) 'price': price,
      if (isActive != null) 'is_active': isActive,
    };

    await db.transaction(() async {
      await groupsDao.upsertGroup(companion);
      await _enqueueSync('update', 'groups', id, payload);
    });
  }

  Future<void> deleteGroup(String id) async {
    final now = DateTime.now().toUtc();
    await db.transaction(() async {
      await groupsDao.softDeleteGroup(id);
      await _enqueueSync('update', 'groups', id, {
        'id': id,
        'deleted_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
      });
    });
  }

  Future<void> pullFromCloud(String organizationId) async {
    final watermark = await db.getSyncWatermark('groups');
    final response = await SupabaseService.client
        .from('groups')
        .select()
        .eq('organization_id', organizationId)
        .gt('updated_at', watermark.toIso8601String())
        .order('updated_at');

    if (response.isEmpty) return;

    final companions = (response as List).map((row) {
      return LocalGroupsTableCompanion.insert(
        id: row['id'] as String,
        organizationId: row['organization_id'] as String,
        courseId: row['course_id'] as String,
        teacherId: row['teacher_id'] as String,
        name: row['name'] as String,
        scheduleDays: Value(jsonEncode(row['schedule_days'] ?? [])),
        scheduleTime: Value(row['schedule_time'] as String?),
        capacity: Value(row['capacity'] as int?),
        isActive: Value(row['is_active'] as bool? ?? true),
        createdAt: DateTime.parse(row['created_at'] as String),
        updatedAt: DateTime.parse(row['updated_at'] as String),
        deletedAt: row['deleted_at'] != null ? Value(DateTime.parse(row['deleted_at'] as String)) : const Value(null),
      );
    }).toList();

    for (final companion in companions) {
      await groupsDao.upsertGroup(companion);
    }
    
    final latest = DateTime.parse((response as List).last['updated_at'] as String);
    await db.setSyncWatermark('groups', latest);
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

  Group _fromRow(LocalGroupsTableData row) {
    List<String> parsedDays = [];
    try {
      final decoded = jsonDecode(row.scheduleDays);
      if (decoded is List) {
        parsedDays = decoded.cast<String>();
      }
    } catch (_) {}

    return Group(
      id: row.id,
      organizationId: row.organizationId,
      courseId: row.courseId,
      teacherId: row.teacherId,
      name: row.name,
      scheduleDays: parsedDays,
      scheduleTime: row.scheduleTime,
      capacity: row.capacity,
      isActive: row.isActive,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      deletedAt: row.deletedAt,
    );
  }
}
