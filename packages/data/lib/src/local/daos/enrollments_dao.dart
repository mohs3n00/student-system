import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../tables/tables.dart';
import '../../models/profile_models.dart';

part 'enrollments_dao.g.dart';

@DriftAccessor(tables: [LocalEnrollmentsTable])
class EnrollmentsDao extends DatabaseAccessor<AppDatabase> with _$EnrollmentsDaoMixin {
  EnrollmentsDao(super.db);

  Stream<List<LocalEnrollmentsTableData>> watchByStudent(String studentId) {
    return (select(localEnrollmentsTable)
          ..where((t) => t.studentId.equals(studentId))
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm(expression: t.enrolledAt, mode: OrderingMode.desc)]))
        .watch();
  }

  Future<List<StudentEnrollmentDetail>> getStudentEnrollmentsDetails(String studentId) async {
    final query = select(localEnrollmentsTable).join([
      innerJoin(
        db.localCoursesTable,
        db.localCoursesTable.id.equalsExp(localEnrollmentsTable.courseId),
      ),
      innerJoin(
        db.localGroupsTable,
        db.localGroupsTable.id.equalsExp(localEnrollmentsTable.groupId),
      ),
    ])
      ..where(localEnrollmentsTable.studentId.equals(studentId))
      ..where(localEnrollmentsTable.deletedAt.isNull());

    final results = await query.get();
    return results.map((row) {
      return StudentEnrollmentDetail(
        enrollment: row.readTable(localEnrollmentsTable),
        course: row.readTable(db.localCoursesTable),
        group: row.readTable(db.localGroupsTable),
      );
    }).toList();
  }

  Future<void> upsertEnrollment(LocalEnrollmentsTableCompanion enrollment) {
    return into(localEnrollmentsTable).insertOnConflictUpdate(enrollment);
  }

  Future<void> softDeleteEnrollment(String id) {
    return (update(localEnrollmentsTable)..where((t) => t.id.equals(id)))
        .write(LocalEnrollmentsTableCompanion(
      deletedAt: Value(DateTime.now()),
    ));
  }
}
