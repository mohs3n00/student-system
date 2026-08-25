import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../tables/tables.dart';

part 'courses_dao.g.dart';

@DriftAccessor(tables: [LocalCoursesTable])
class CoursesDao extends DatabaseAccessor<AppDatabase> with _$CoursesDaoMixin {
  CoursesDao(super.db);

  Stream<List<LocalCoursesTableData>> watchAll(String orgId) {
    return (select(localCoursesTable)
          ..where((t) => t.organizationId.equals(orgId))
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm(expression: t.name)]))
        .watch();
  }

  Future<void> upsertCourse(LocalCoursesTableCompanion course) {
    return into(localCoursesTable).insertOnConflictUpdate(course);
  }

  Future<void> softDeleteCourse(String id) {
    return (update(localCoursesTable)..where((t) => t.id.equals(id)))
        .write(LocalCoursesTableCompanion(
      deletedAt: Value(DateTime.now()),
    ));
  }
}
