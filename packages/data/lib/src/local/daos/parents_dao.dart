import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../tables/tables.dart';

part 'parents_dao.g.dart';

@DriftAccessor(tables: [LocalParentsTable])
class ParentsDao extends DatabaseAccessor<AppDatabase> with _$ParentsDaoMixin {
  ParentsDao(super.db);

  Stream<List<LocalParentsTableData>> watchAll(String orgId) {
    return (select(localParentsTable)
          ..where((t) => t.organizationId.equals(orgId))
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm(expression: t.fullName)]))
        .watch();
  }

  Future<List<LocalParentsTableData>> searchParents(
      String orgId, String query) {
    final searchPattern = '%$query%';
    return (select(localParentsTable)
          ..where((t) => t.organizationId.equals(orgId))
          ..where((t) => t.deletedAt.isNull())
          ..where((t) => t.fullName.like(searchPattern) | t.phone.like(searchPattern)))
        .get();
  }

  Future<LocalParentsTableData?> getByPhone(String orgId, String phone) {
    return (select(localParentsTable)
          ..where((t) => t.organizationId.equals(orgId))
          ..where((t) => t.phone.equals(phone))
          ..where((t) => t.deletedAt.isNull()))
        .getSingleOrNull();
  }

  Future<void> upsertParent(LocalParentsTableCompanion parent) {
    return into(localParentsTable).insertOnConflictUpdate(parent);
  }

  Future<void> softDeleteParent(String id) {
    return (update(localParentsTable)..where((t) => t.id.equals(id)))
        .write(LocalParentsTableCompanion(
      deletedAt: Value(DateTime.now()),
    ));
  }
}
