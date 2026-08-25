import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:data/data.dart';

final adminMetricsProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final repository = ref.watch(adminRepositoryProvider);
  return repository.getDashboardStats();
});

final adminTeachersProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final repository = ref.watch(adminRepositoryProvider);
  return repository.getTeachersWithStats();
});

final adminGroupsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final repository = ref.watch(adminRepositoryProvider);
  return repository.getGroupsList();
});

final adminParentsProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final repository = ref.watch(adminRepositoryProvider);
  return repository.getParentsList();
});
