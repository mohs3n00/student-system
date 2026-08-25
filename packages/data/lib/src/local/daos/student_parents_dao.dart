import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../tables/tables.dart';

part 'student_parents_dao.g.dart';

@DriftAccessor(tables: [LocalStudentParentsTable])
class StudentParentsDao extends DatabaseAccessor<AppDatabase> with _$StudentParentsDaoMixin {
  StudentParentsDao(super.db);

  Stream<List<LocalStudentParentsTableData>> watchByStudent(String studentId) {
    return (select(localStudentParentsTable)
          ..where((t) => t.studentId.equals(studentId)))
        .watch();
  }

  Future<void> linkParent(LocalStudentParentsTableCompanion link) {
    return into(localStudentParentsTable).insertOnConflictUpdate(link);
  }

  Future<void> unlinkParent(String id) {
    return (delete(localStudentParentsTable)..where((t) => t.id.equals(id))).go();
  }
}
