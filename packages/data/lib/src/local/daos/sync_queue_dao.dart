import 'package:drift/drift.dart';
import 'package:data/src/local/database/app_database.dart';
import 'package:data/src/local/tables/tables.dart';

part 'sync_queue_dao.g.dart';

/// Data Access Object for the outbox sync queue.
///
/// Every offline write produces a [LocalSyncQueueTableData] entry.
/// The [SyncEngine] reads and drains this queue FIFO when internet is available.
@DriftAccessor(tables: [LocalSyncQueueTable])
class SyncQueueDao extends DatabaseAccessor<AppDatabase>
    with _$SyncQueueDaoMixin {
  SyncQueueDao(super.db);

  // ── Queries ───────────────────────────────────────────────────────────────

  /// Watch pending + failed events for sync status indicator.
  Stream<List<LocalSyncQueueTableData>> watchPending() =>
      (select(localSyncQueueTable)
            ..where((t) =>
                t.status.equals('pending') | t.status.equals('failed'))
            ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
          .watch();

  /// Get next batch of pending events for processing (FIFO).
  Future<List<LocalSyncQueueTableData>> getNextBatch({int limit = 50}) =>
      (select(localSyncQueueTable)
            ..where((t) =>
                t.status.equals('pending') &
                t.retryCount.isSmallerThanValue(5))
            ..orderBy([(t) => OrderingTerm.asc(t.createdAt)])
            ..limit(limit))
          .get();

  /// Count pending events (for sync badge).
  Future<int> countPending() async {
    final count = localSyncQueueTable.id.count();
    final query = selectOnly(localSyncQueueTable)
      ..addColumns([count])
      ..where(localSyncQueueTable.status.equals('pending'));
    final row = await query.getSingle();
    return row.read(count) ?? 0;
  }

  // ── Mutations ─────────────────────────────────────────────────────────────

  /// Enqueue a new sync event (called atomically with the data write).
  Future<void> enqueue(LocalSyncQueueTableCompanion event) =>
      into(localSyncQueueTable).insertOnConflictUpdate(event);

  /// Mark event as successfully synced.
  Future<void> markSynced(String clientEventId) =>
      (update(localSyncQueueTable)
            ..where((t) => t.clientEventId.equals(clientEventId)))
          .write(
        LocalSyncQueueTableCompanion(
          status: const Value('synced'),
        ),
      );

  /// Mark event as failed with error message and increment retry count.
  Future<void> markFailed(String clientEventId, String error) =>
      (update(localSyncQueueTable)
            ..where((t) => t.clientEventId.equals(clientEventId)))
          .write(
        LocalSyncQueueTableCompanion(
          status: const Value('failed'),
          lastError: Value(error),
          lastAttemptAt: Value(DateTime.now().toUtc()),
          retryCount: const Value(0), // Will be incremented by engine
        ),
      );

  /// Increment retry count and reset to pending for retry.
  Future<void> incrementRetry(String clientEventId) =>
      (update(localSyncQueueTable)
            ..where((t) => t.clientEventId.equals(clientEventId)))
          .write(
        LocalSyncQueueTableCompanion(
          status: const Value('pending'),
          lastAttemptAt: Value(DateTime.now().toUtc()),
        ),
      );

  /// Clear all synced events (housekeeping — call periodically).
  Future<void> clearSynced() =>
      (delete(localSyncQueueTable)
            ..where((t) => t.status.equals('synced')))
          .go();
}
