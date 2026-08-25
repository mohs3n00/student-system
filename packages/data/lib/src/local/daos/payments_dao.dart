import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../tables/tables.dart';

part 'payments_dao.g.dart';

@DriftAccessor(tables: [LocalPaymentsTable])
class PaymentsDao extends DatabaseAccessor<AppDatabase> with _$PaymentsDaoMixin {
  PaymentsDao(super.db);

  Stream<List<LocalPaymentsTableData>> watchByStudent(String studentId) {
    return (select(localPaymentsTable)
          ..where((t) => t.studentId.equals(studentId))
          ..orderBy([(t) => OrderingTerm(expression: t.paymentDate, mode: OrderingMode.desc)]))
        .watch();
  }

  Stream<List<LocalPaymentsTableData>> watchBySubscription(String subscriptionId) {
    return (select(localPaymentsTable)
          ..where((t) => t.subscriptionId.equals(subscriptionId))
          ..orderBy([(t) => OrderingTerm(expression: t.paymentDate, mode: OrderingMode.desc)]))
        .watch();
  }

  Future<void> insertPayment(LocalPaymentsTableCompanion payment) {
    return into(localPaymentsTable).insert(payment);
  }

  Future<double> sumTodayPayments(String organizationId) async {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59);

    final amountSum = localPaymentsTable.amountPaid.sum();
    final query = selectOnly(localPaymentsTable)
      ..addColumns([amountSum])
      ..where(localPaymentsTable.organizationId.equals(organizationId) &
          localPaymentsTable.paymentDate.isBiggerOrEqualValue(todayStart) &
          localPaymentsTable.paymentDate.isSmallerOrEqualValue(todayEnd));
    
    final row = await query.getSingle();
    return row.read(amountSum) ?? 0.0;
  }
}
