import 'dart:convert';
import 'package:core/core.dart';
import 'package:data/src/local/daos/subscriptions_dao.dart';
import 'package:data/src/local/daos/sync_queue_dao.dart';
import 'package:data/src/local/database/app_database.dart';
import 'package:data/src/local/tables/tables.dart';
import 'package:data/src/models/profile_models.dart';
import 'package:data/src/remote/supabase_service.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

class SubscriptionsRepository {
  SubscriptionsRepository({
    required this.db,
    required this.subscriptionsDao,
    required this.syncQueueDao,
  });

  final AppDatabase db;
  final SubscriptionsDao subscriptionsDao;
  final SyncQueueDao syncQueueDao;
  static const _uuid = Uuid();

  Stream<List<Subscription>> watchByStudent(String studentId) =>
      subscriptionsDao.watchByStudent(studentId).map(
            (rows) => rows.map(_fromRow).toList(),
          );

  Future<Subscription> createSubscription({
    required String organizationId,
    required String studentId,
    required String courseId,
    required String teacherId,
    required String groupId,
    required DateTime startDate,
    required DateTime endDate,
    required double amount,
    DateTime? dueDate,
    DateTime? graceUntilDate,
    String? notes,
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now().toUtc();

    final companion = LocalSubscriptionsTableCompanion.insert(
      id: id,
      organizationId: organizationId,
      studentId: studentId,
      courseId: courseId,
      teacherId: teacherId,
      groupId: groupId,
      startDate: startDate.toUtc(),
      endDate: endDate.toUtc(),
      amount: amount,
      dueDate: Value(dueDate?.toUtc()),
      graceUntilDate: Value(graceUntilDate?.toUtc()),
      status: const Value('due'),
      notes: Value(notes),
      createdAt: now,
      updatedAt: now,
    );

    await db.transaction(() async {
      await subscriptionsDao.upsertSubscription(companion);
      await _enqueueSync('insert', 'subscriptions', id, {
        'id': id,
        'organization_id': organizationId,
        'student_id': studentId,
        'course_id': courseId,
        'teacher_id': teacherId,
        'group_id': groupId,
        'start_date': startDate.toUtc().toIso8601String(),
        'end_date': endDate.toUtc().toIso8601String(),
        'amount': amount,
        if (dueDate != null) 'due_date': dueDate.toUtc().toIso8601String(),
        if (graceUntilDate != null) 'grace_until_date': graceUntilDate.toUtc().toIso8601String(),
        'status': 'due',
        'notes': notes,
        'created_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
      });
    });

    return Subscription(
      id: id,
      organizationId: organizationId,
      studentId: studentId,
      courseId: courseId,
      teacherId: teacherId,
      groupId: groupId,
      startDate: startDate,
      endDate: endDate,
      amount: amount,
      dueDate: dueDate,
      graceUntilDate: graceUntilDate,
      status: SubscriptionStatus.due,
      notes: notes,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<void> updateSubscription({
    required String id,
    SubscriptionStatus? status,
    String? notes,
  }) async {
    final now = DateTime.now().toUtc();
    final companion = LocalSubscriptionsTableCompanion(
      id: Value(id),
      status: status != null ? Value(status.name) : const Value.absent(),
      notes: notes != null ? Value(notes) : const Value.absent(),
      updatedAt: Value(now),
    );

    final payload = <String, dynamic>{
      'id': id,
      'updated_at': now.toIso8601String(),
      if (status != null) 'status': status.name,
      if (notes != null) 'notes': notes,
    };

    await db.transaction(() async {
      await subscriptionsDao.upsertSubscription(companion);
      await _enqueueSync('update', 'subscriptions', id, payload);
    });
  }

  Future<void> deleteSubscription(String id) async {
    final now = DateTime.now().toUtc();
    await db.transaction(() async {
      await subscriptionsDao.softDeleteSubscription(id);
      await _enqueueSync('update', 'subscriptions', id, {
        'id': id,
        'deleted_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
      });
    });
  }

  Future<void> pullFromCloud(String organizationId) async {
    final watermark = await db.getSyncWatermark('subscriptions');
    final response = await SupabaseService.client
        .from('subscriptions')
        .select()
        .eq('organization_id', organizationId)
        .gt('updated_at', watermark.toIso8601String())
        .order('updated_at');

    if (response.isEmpty) return;

    final companions = (response as List).map((row) {
      return LocalSubscriptionsTableCompanion.insert(
        id: row['id'] as String,
        organizationId: row['organization_id'] as String,
        studentId: row['student_id'] as String,
        courseId: row['course_id'] as String,
        teacherId: row['teacher_id'] as String,
        groupId: row['group_id'] as String,
        startDate: DateTime.parse(row['start_date'] as String),
        endDate: DateTime.parse(row['end_date'] as String),
        amount: (row['amount'] as num).toDouble(),
        dueDate: row['due_date'] != null ? Value(DateTime.parse(row['due_date'] as String)) : const Value.absent(),
        graceUntilDate: row['grace_until_date'] != null ? Value(DateTime.parse(row['grace_until_date'] as String)) : const Value.absent(),
        status: Value(row['status'] as String? ?? 'due'),
        notes: Value(row['notes'] as String?),
        createdAt: DateTime.parse(row['created_at'] as String),
        updatedAt: DateTime.parse(row['updated_at'] as String),
        deletedAt: row['deleted_at'] != null ? Value(DateTime.parse(row['deleted_at'] as String)) : const Value(null),
      );
    }).toList();

    for (final companion in companions) {
      await subscriptionsDao.upsertSubscription(companion);
    }
    
    final latest = DateTime.parse((response as List).last['updated_at'] as String);
    await db.setSyncWatermark('subscriptions', latest);
  }

  Future<List<SubscriptionPaymentDetail>> getStudentSubscriptionsDetails(String studentId) {
    return subscriptionsDao.getStudentSubscriptionsDetails(studentId);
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

  Subscription _fromRow(LocalSubscriptionsTableData row) => Subscription(
        id: row.id,
        organizationId: row.organizationId,
        studentId: row.studentId,
        courseId: row.courseId,
        teacherId: row.teacherId,
        groupId: row.groupId,
        startDate: row.startDate,
        endDate: row.endDate,
        amount: row.amount,
        dueDate: row.dueDate,
        graceUntilDate: row.graceUntilDate,
        status: SubscriptionStatus.values.firstWhere(
          (e) => e.name == row.status,
          orElse: () => SubscriptionStatus.due,
        ),
        notes: row.notes,
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
        deletedAt: row.deletedAt,
      );
}
