import 'dart:convert';
import 'package:core/core.dart';
import 'package:data/src/local/daos/parents_dao.dart';
import 'package:data/src/local/daos/sync_queue_dao.dart';
import 'package:data/src/local/database/app_database.dart';
import 'package:data/src/local/tables/tables.dart';
import 'package:data/src/remote/supabase_service.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

class ParentsRepository {
  ParentsRepository({
    required this.db,
    required this.parentsDao,
    required this.syncQueueDao,
  });

  final AppDatabase db;
  final ParentsDao parentsDao;
  final SyncQueueDao syncQueueDao;
  static const _uuid = Uuid();

  Stream<List<Parent>> watchAll(String organizationId) =>
      parentsDao.watchAll(organizationId).map(
            (rows) => rows.map(_fromRow).toList(),
          );

  Future<Parent> createParent({
    required String organizationId,
    required String fullName,
    required String phone,
    String? phoneSecondary,
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now().toUtc();

    final companion = LocalParentsTableCompanion.insert(
      id: id,
      organizationId: organizationId,
      fullName: fullName,
      phone: phone,
      phoneSecondary: Value(phoneSecondary),
      isActive: const Value(true),
      createdAt: now,
      updatedAt: now,
    );

    await db.transaction(() async {
      await parentsDao.upsertParent(companion);
      await _enqueueSync('insert', 'parents', id, {
        'id': id,
        'organization_id': organizationId,
        'full_name': fullName,
        'phone': phone,
        'phone_secondary': phoneSecondary,
        'is_active': true,
        'created_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
      });
    });

    return Parent(
      id: id,
      organizationId: organizationId,
      fullName: fullName,
      phone: phone,
      phoneSecondary: phoneSecondary,
      isActive: true,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<void> updateParent({
    required String id,
    String? fullName,
    String? phone,
    String? phoneSecondary,
    bool? isActive,
  }) async {
    final now = DateTime.now().toUtc();
    final companion = LocalParentsTableCompanion(
      id: Value(id),
      fullName: fullName != null ? Value(fullName) : const Value.absent(),
      phone: phone != null ? Value(phone) : const Value.absent(),
      phoneSecondary: phoneSecondary != null ? Value(phoneSecondary) : const Value.absent(),
      isActive: isActive != null ? Value(isActive) : const Value.absent(),
      updatedAt: Value(now),
    );

    final payload = <String, dynamic>{
      'id': id,
      'updated_at': now.toIso8601String(),
      if (fullName != null) 'full_name': fullName,
      if (phone != null) 'phone': phone,
      if (phoneSecondary != null) 'phone_secondary': phoneSecondary,
      if (isActive != null) 'is_active': isActive,
    };

    await db.transaction(() async {
      await parentsDao.upsertParent(companion);
      await _enqueueSync('update', 'parents', id, payload);
    });
  }

  Future<void> deleteParent(String id) async {
    final now = DateTime.now().toUtc();
    await db.transaction(() async {
      await parentsDao.softDeleteParent(id);
      await _enqueueSync('update', 'parents', id, {
        'id': id,
        'deleted_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
      });
    });
  }

  Future<void> pullFromCloud(String organizationId) async {
    final watermark = await db.getSyncWatermark('parents');
    final response = await SupabaseService.client
        .from('parents')
        .select()
        .eq('organization_id', organizationId)
        .gt('updated_at', watermark.toIso8601String())
        .order('updated_at');

    if (response.isEmpty) return;

    final companions = (response as List).map((row) {
      return LocalParentsTableCompanion.insert(
        id: row['id'] as String,
        profileId: Value(row['profile_id'] as String?),
        organizationId: row['organization_id'] as String,
        fullName: row['full_name'] as String,
        phone: row['phone'] as String,
        phoneSecondary: Value(row['phone_secondary'] as String?),
        isActive: Value(row['is_active'] as bool? ?? true),
        createdAt: DateTime.parse(row['created_at'] as String),
        updatedAt: DateTime.parse(row['updated_at'] as String),
        deletedAt: row['deleted_at'] != null ? Value(DateTime.parse(row['deleted_at'] as String)) : const Value(null),
      );
    }).toList();

    for (final companion in companions) {
      await parentsDao.upsertParent(companion);
    }
    
    final latest = DateTime.parse((response as List).last['updated_at'] as String);
    await db.setSyncWatermark('parents', latest);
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

  Parent _fromRow(LocalParentsTableData row) => Parent(
        id: row.id,
        profileId: row.profileId,
        organizationId: row.organizationId,
        fullName: row.fullName,
        phone: row.phone,
        phoneSecondary: row.phoneSecondary,
        isActive: row.isActive,
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
        deletedAt: row.deletedAt,
      );
}
