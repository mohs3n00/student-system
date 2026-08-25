import 'package:drift/drift.dart';
import 'package:data/src/local/database/app_database.dart';
import 'package:data/src/local/tables/tables.dart';
import 'package:data/src/models/profile_models.dart';

part 'students_dao.g.dart';

/// Data Access Object for students.
///
/// All student reads/writes go through this DAO.
/// Business logic lives in the Repository layer above.
@DriftAccessor(tables: [LocalStudentsTable])
class StudentsDao extends DatabaseAccessor<AppDatabase>
    with _$StudentsDaoMixin {
  StudentsDao(super.db);

  // ── Queries ───────────────────────────────────────────────────────────────

  /// Watch all non-deleted students for the given organization.
  Stream<List<LocalStudentsTableData>> watchAll(String organizationId) =>
      (select(localStudentsTable)
            ..where((t) =>
                t.organizationId.equals(organizationId) &
                t.deletedAt.isNull())
            ..orderBy([(t) => OrderingTerm.asc(t.fullName)]))
          .watch();

  /// Watch active students only.
  Stream<List<LocalStudentsTableData>> watchActive(String organizationId) =>
      (select(localStudentsTable)
            ..where((t) =>
                t.organizationId.equals(organizationId) &
                t.status.equals('active') &
                t.deletedAt.isNull())
            ..orderBy([(t) => OrderingTerm.asc(t.fullName)]))
          .watch();

  /// Get a single student by ID.
  Future<LocalStudentsTableData?> getById(String id) =>
      (select(localStudentsTable)..where((t) => t.id.equals(id)))
          .getSingleOrNull();

  /// Get a student by their QR token (for teacher-scans-student workflow).
  Future<LocalStudentsTableData?> getByQrToken(String qrToken) =>
      (select(localStudentsTable)
            ..where((t) => t.qrToken.equals(qrToken)))
          .getSingleOrNull();

  /// Get student profile overview (joins parent data).
  Future<StudentProfileOverview?> getStudentOverview(String studentId) async {
    final query = select(localStudentsTable).join([
      leftOuterJoin(
        db.localStudentParentsTable,
        db.localStudentParentsTable.studentId.equalsExp(localStudentsTable.id),
      ),
      leftOuterJoin(
        db.localParentsTable,
        db.localParentsTable.id.equalsExp(db.localStudentParentsTable.parentId),
      ),
    ])..where(localStudentsTable.id.equals(studentId));

    final result = await query.getSingleOrNull();
    if (result == null) return null;

    return StudentProfileOverview(
      student: result.readTable(localStudentsTable),
      parent: result.readTableOrNull(db.localParentsTable),
      relationship: result.readTableOrNull(db.localStudentParentsTable)?.relationship,
    );
  }

  /// Search students by name (case-insensitive prefix search).
  Future<List<LocalStudentsTableData>> search(
    String organizationId,
    String query,
  ) =>
      (select(localStudentsTable)
            ..where((t) =>
                t.organizationId.equals(organizationId) &
                t.fullName.like('%$query%') &
                t.deletedAt.isNull())
            ..orderBy([(t) => OrderingTerm.asc(t.fullName)])
            ..limit(50))
          .get();

  /// Count active students (for dashboard).
  Future<int> countActive(String organizationId) async {
    final count = localStudentsTable.id.count();
    final query = selectOnly(localStudentsTable)
      ..addColumns([count])
      ..where(localStudentsTable.organizationId.equals(organizationId) &
          localStudentsTable.status.equals('active') &
          localStudentsTable.deletedAt.isNull());
    final row = await query.getSingle();
    return row.read(count) ?? 0;
  }

  /// Find a duplicate student by full name and optional phone number.
  Future<LocalStudentsTableData?> findDuplicate(String organizationId, String fullName, String? phone) async {
    final query = select(localStudentsTable)..where((t) {
      var predicate = t.organizationId.equals(organizationId) &
          t.fullName.equals(fullName) &
          t.deletedAt.isNull();
      
      if (phone != null && phone.isNotEmpty) {
        predicate = predicate | (t.organizationId.equals(organizationId) & t.phone.equals(phone) & t.deletedAt.isNull());
      }
      return predicate;
    });
    
    return query.getSingleOrNull();
  }

  // ── Mutations ─────────────────────────────────────────────────────────────

  Future<void> upsert(LocalStudentsTableCompanion student) =>
      into(localStudentsTable).insertOnConflictUpdate(student);

  Future<void> upsertAll(List<LocalStudentsTableCompanion> students) =>
      batch((b) {
        b.insertAllOnConflictUpdate(localStudentsTable, students);
      });

  /// Soft-delete a student.
  Future<void> softDelete(String id) =>
      (update(localStudentsTable)..where((t) => t.id.equals(id))).write(
        LocalStudentsTableCompanion(
          deletedAt: Value(DateTime.now().toUtc()),
          updatedAt: Value(DateTime.now().toUtc()),
        ),
      );
}
