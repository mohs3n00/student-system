import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../tables/tables.dart';
import '../../models/profile_models.dart';

part 'subscriptions_dao.g.dart';

@DriftAccessor(tables: [LocalSubscriptionsTable])
class SubscriptionsDao extends DatabaseAccessor<AppDatabase> with _$SubscriptionsDaoMixin {
  SubscriptionsDao(super.db);

  Stream<List<LocalSubscriptionsTableData>> watchByStudent(String studentId) {
    return (select(localSubscriptionsTable)
          ..where((t) => t.studentId.equals(studentId))
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm(expression: t.startDate, mode: OrderingMode.desc)]))
        .watch();
  }

  Future<List<SubscriptionPaymentDetail>> getStudentSubscriptionsDetails(String studentId) async {
    final query = select(localSubscriptionsTable).join([
      innerJoin(db.localCoursesTable, db.localCoursesTable.id.equalsExp(localSubscriptionsTable.courseId)),
      innerJoin(db.localGroupsTable, db.localGroupsTable.id.equalsExp(localSubscriptionsTable.groupId)),
    ])
      ..where(localSubscriptionsTable.studentId.equals(studentId))
      ..where(localSubscriptionsTable.deletedAt.isNull())
      ..orderBy([OrderingTerm.desc(localSubscriptionsTable.startDate)]);

    final results = await query.get();
    
    final payments = await (select(db.localPaymentsTable)
          ..where((t) => t.studentId.equals(studentId)))
        .get();
        
    return results.map((row) {
      final sub = row.readTable(localSubscriptionsTable);
      final subPayments = payments.where((p) => p.subscriptionId == sub.id);
      final totalPaid = subPayments.fold<double>(0.0, (sum, p) => sum + p.amountPaid);
      
      return SubscriptionPaymentDetail(
        subscription: sub,
        courseName: row.readTable(db.localCoursesTable).name,
        groupName: row.readTable(db.localGroupsTable).name,
        totalPaid: totalPaid,
      );
    }).toList();
  }

  Future<void> upsertSubscription(LocalSubscriptionsTableCompanion subscription) {
    return into(localSubscriptionsTable).insertOnConflictUpdate(subscription);
  }

  Future<void> softDeleteSubscription(String id) {
    return (update(localSubscriptionsTable)..where((t) => t.id.equals(id)))
        .write(LocalSubscriptionsTableCompanion(
      deletedAt: Value(DateTime.now()),
    ));
  }

  Future<void> updateSubscriptionStatus(String id, String status) {
    return (update(localSubscriptionsTable)..where((t) => t.id.equals(id)))
        .write(LocalSubscriptionsTableCompanion(
      status: Value(status),
      updatedAt: Value(DateTime.now().toUtc()),
    ));
  }
}
