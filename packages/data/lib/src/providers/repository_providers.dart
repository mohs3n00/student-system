import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:data/data.dart';
import 'database_providers.dart';
import 'sync_provider.dart';

final studentsRepositoryProvider = Provider<StudentsRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return StudentsRepository(
    db: db,
    studentsDao: db.studentsDao,
    syncQueueDao: db.syncQueueDao,
  );
});

final parentsRepositoryProvider = Provider<ParentsRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return ParentsRepository(
    db: db,
    parentsDao: db.parentsDao,
    syncQueueDao: db.syncQueueDao,
  );
});

final coursesRepositoryProvider = Provider<CoursesRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return CoursesRepository(
    db: db,
    coursesDao: db.coursesDao,
    syncQueueDao: db.syncQueueDao,
  );
});

final groupsRepositoryProvider = Provider<GroupsRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return GroupsRepository(
    db: db,
    groupsDao: db.groupsDao,
    syncQueueDao: db.syncQueueDao,
  );
});

final enrollmentsRepositoryProvider = Provider<EnrollmentsRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return EnrollmentsRepository(
    db: db,
    enrollmentsDao: db.enrollmentsDao,
    syncQueueDao: db.syncQueueDao,
  );
});

final subscriptionsRepositoryProvider = Provider<SubscriptionsRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return SubscriptionsRepository(
    db: db,
    subscriptionsDao: db.subscriptionsDao,
    syncQueueDao: db.syncQueueDao,
  );
});

final paymentsRepositoryProvider = Provider<PaymentsRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return PaymentsRepository(
    db: db,
    paymentsDao: db.paymentsDao,
    syncQueueDao: db.syncQueueDao,
  );
});

final sessionsRepositoryProvider = Provider<SessionsRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return SessionsRepository(
    db: db,
    sessionsDao: db.sessionsDao,
    attendanceDao: db.attendanceDao,
    syncQueueDao: db.syncQueueDao,
  );
});

final parentAppRepositoryProvider = Provider<ParentRepository>((ref) {
  return ParentRepository(supabase: SupabaseService.client);
});
