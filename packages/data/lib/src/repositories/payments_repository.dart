import 'dart:convert';
import 'package:core/core.dart';
import 'package:data/src/local/daos/payments_dao.dart';
import 'package:data/src/local/daos/sync_queue_dao.dart';
import 'package:data/src/local/database/app_database.dart';
import 'package:data/src/local/tables/tables.dart';
import 'package:data/src/remote/supabase_service.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

class PaymentsRepository {
  PaymentsRepository({
    required this.db,
    required this.paymentsDao,
    required this.syncQueueDao,
  });

  final AppDatabase db;
  final PaymentsDao paymentsDao;
  final SyncQueueDao syncQueueDao;
  static const _uuid = Uuid();

  Stream<List<Payment>> watchAll(String organizationId) =>
      (db.select(db.localPaymentsTable)
            ..where((t) => t.organizationId.equals(organizationId))
            ..orderBy([
              (t) => OrderingTerm(
                  expression: t.paymentDate, mode: OrderingMode.desc)
            ]))
          .watch()
          .map((rows) => rows.map(_fromRow).toList());

  Stream<List<Payment>> watchByStudent(String studentId) =>
      paymentsDao.watchByStudent(studentId).map(
            (rows) => rows.map(_fromRow).toList(),
          );

  Stream<List<Payment>> watchBySubscription(String subscriptionId) =>
      paymentsDao.watchBySubscription(subscriptionId).map(
            (rows) => rows.map(_fromRow).toList(),
          );

  Future<double> sumTodayPayments(String organizationId) {
    return paymentsDao.sumTodayPayments(organizationId);
  }

  Future<Payment> recordPayment({
    required String organizationId,
    required String subscriptionId,
    required String studentId,
    required String teacherId,
    required double amountPaid,
    String? paymentMethod,
    String? notes,
    String? recordedBy,
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now().toUtc();

    final companion = LocalPaymentsTableCompanion.insert(
      id: id,
      organizationId: organizationId,
      subscriptionId: subscriptionId,
      studentId: studentId,
      teacherId: teacherId,
      amountPaid: amountPaid,
      paymentDate: now,
      paymentMethod: Value(paymentMethod),
      notes: Value(notes),
      recordedBy: Value(recordedBy),
      status: const Value('valid'),
      clientEventId: Value(id),
      createdAt: now,
      updatedAt: now,
    );

    await db.transaction(() async {
      await paymentsDao.insertPayment(companion);
      await _enqueueSync('insert', 'payments', id, {
        'id': id,
        'organization_id': organizationId,
        'subscription_id': subscriptionId,
        'student_id': studentId,
        'teacher_id': teacherId,
        'amount_paid': amountPaid,
        'payment_date': now.toIso8601String(),
        'payment_method': paymentMethod,
        'notes': notes,
        'recorded_by': recordedBy,
        'status': 'valid',
        'client_event_id': id,
        'created_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
      });
      
      // Update Subscription Status to Paid
      await db.subscriptionsDao.updateSubscriptionStatus(subscriptionId, 'paid');
    });

    return Payment(
      id: id,
      organizationId: organizationId,
      subscriptionId: subscriptionId,
      studentId: studentId,
      teacherId: teacherId,
      amountPaid: amountPaid,
      paymentDate: now,
      paymentMethod: paymentMethod,
      notes: notes,
      recordedBy: recordedBy,
      status: PaymentStatus.valid,
      clientEventId: id,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<void> pullFromCloud(String organizationId) async {
    final watermark = await db.getSyncWatermark('payments');
    final response = await SupabaseService.client
        .from('payments')
        .select()
        .eq('organization_id', organizationId)
        .gt('updated_at', watermark.toIso8601String())
        .order('updated_at');

    if (response.isEmpty) return;

    final companions = (response as List).map((row) {
      return LocalPaymentsTableCompanion.insert(
        id: row['id'] as String,
        organizationId: row['organization_id'] as String,
        subscriptionId: row['subscription_id'] as String,
        studentId: row['student_id'] as String,
        teacherId: row['teacher_id'] as String,
        amountPaid: (row['amount_paid'] as num).toDouble(),
        paymentDate: DateTime.parse(row['payment_date'] as String),
        paymentMethod: Value(row['payment_method'] as String?),
        notes: Value(row['notes'] as String?),
        recordedBy: Value(row['recorded_by'] as String?),
        status: Value(row['status'] as String? ?? 'valid'),
        clientEventId: Value(row['client_event_id'] as String?),
        createdAt: DateTime.parse(row['created_at'] as String),
        updatedAt: DateTime.parse(row['updated_at'] as String),
      );
    }).toList();

    for (final companion in companions) {
      // For insert-only tables, you can just insert and ignore conflicts
      await paymentsDao.insertPayment(companion); 
    }
    
    final latest = DateTime.parse((response as List).last['updated_at'] as String);
    await db.setSyncWatermark('payments', latest);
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

  Payment _fromRow(LocalPaymentsTableData row) => Payment(
        id: row.id,
        organizationId: row.organizationId,
        subscriptionId: row.subscriptionId,
        studentId: row.studentId,
        teacherId: row.teacherId,
        amountPaid: row.amountPaid,
        paymentDate: row.paymentDate,
        paymentMethod: row.paymentMethod,
        notes: row.notes,
        recordedBy: row.recordedBy,
        status: PaymentStatus.values.firstWhere(
          (e) => e.name == row.status,
          orElse: () => PaymentStatus.valid,
        ),
        clientEventId: row.clientEventId,
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
      );
}
