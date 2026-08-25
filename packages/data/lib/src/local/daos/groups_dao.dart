import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../tables/tables.dart';

part 'groups_dao.g.dart';

@DriftAccessor(tables: [LocalGroupsTable])
class GroupsDao extends DatabaseAccessor<AppDatabase> with _$GroupsDaoMixin {
  GroupsDao(super.db);

  Stream<List<LocalGroupsTableData>> watchByCourse(String courseId) {
    return (select(localGroupsTable)
          ..where((t) => t.courseId.equals(courseId))
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm(expression: t.name)]))
        .watch();
  }

  Stream<List<LocalGroupsTableData>> watchAll(String orgId) {
    return (select(localGroupsTable)
          ..where((t) => t.organizationId.equals(orgId))
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm(expression: t.name)]))
        .watch();
  }

  Future<void> upsertGroup(LocalGroupsTableCompanion group) {
    return into(localGroupsTable).insertOnConflictUpdate(group);
  }

  Future<void> softDeleteGroup(String id) {
    return (update(localGroupsTable)..where((t) => t.id.equals(id)))
        .write(LocalGroupsTableCompanion(
      deletedAt: Value(DateTime.now()),
    ));
  }
}
