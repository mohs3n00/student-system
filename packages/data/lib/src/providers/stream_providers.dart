import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:data/data.dart';
import 'package:core/core.dart';

final studentsStreamProvider = StreamProvider.family<List<Student>, String>((ref, organizationId) {
  final repo = ref.watch(studentsRepositoryProvider);
  return repo.watchAll(organizationId);
});

final sessionsStreamProvider = StreamProvider.family<List<Session>, String>((ref, organizationId) {
  final repo = ref.watch(sessionsRepositoryProvider);
  return repo.watchAll(organizationId);
});

final coursesStreamProvider = StreamProvider.family<List<Course>, String>((ref, organizationId) {
  final repo = ref.watch(coursesRepositoryProvider);
  return repo.watchAll(organizationId);
});

final groupsStreamProvider = StreamProvider.family<List<Group>, String>((ref, organizationId) {
  final repo = ref.watch(groupsRepositoryProvider);
  return repo.watchAll(organizationId);
});

final paymentsStreamProvider = StreamProvider.family<List<Payment>, String>((ref, organizationId) {
  final repo = ref.watch(paymentsRepositoryProvider);
  return repo.watchAll(organizationId);
});
