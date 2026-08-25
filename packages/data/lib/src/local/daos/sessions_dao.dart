import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../tables/tables.dart';

part 'sessions_dao.g.dart';

@DriftAccessor(tables: [LocalSessionsTable])
class SessionsDao extends DatabaseAccessor<AppDatabase> with _$SessionsDaoMixin {
  SessionsDao(super.db);

  Stream<List<LocalSessionsTableData>> watchAll(String orgId) {
    return (select(localSessionsTable)
          ..where((t) => t.organizationId.equals(orgId))
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm(expression: t.sessionDate, mode: OrderingMode.desc)]))
        .watch();
  }

  Future<void> upsertSession(LocalSessionsTableCompanion session) {
    return into(localSessionsTable).insertOnConflictUpdate(session);
  }

  Future<void> softDeleteSession(String id) {
    return (update(localSessionsTable)..where((t) => t.id.equals(id)))
        .write(LocalSessionsTableCompanion(
      deletedAt: Value(DateTime.now()),
    ));
  }
}
