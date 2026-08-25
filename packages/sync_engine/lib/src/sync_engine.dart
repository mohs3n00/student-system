import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:core/core.dart';
import 'package:data/src/local/daos/sync_queue_dao.dart';
import 'package:data/src/local/database/app_database.dart';
import 'package:data/src/remote/supabase_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The offline sync engine.
///
/// Implements the Outbox pattern:
/// - Every write creates a local DB record + a [LocalSyncQueueTableData] entry.
/// - This engine drains the queue FIFO when internet is available.
/// - Duplicate protection: server uses ON CONFLICT (client_event_id) DO NOTHING.
/// - Retry: exponential backoff up to [AppConstants.syncMaxRetries] attempts.
///
/// Usage:
/// ```dart
/// final engine = SyncEngine(db: db, dao: syncQueueDao);
/// engine.start(); // Call once at app startup
/// ```
class SyncEngine {
  SyncEngine({
    required this.db,
    required this.syncQueueDao,
    this.isSyncAllowed,
  });

  final AppDatabase db;
  final SyncQueueDao syncQueueDao;
  final FutureOr<bool> Function()? isSyncAllowed;

  bool _isRunning = false;
  bool _isSyncing = false;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  Timer? _periodicTimer;

  // ── Public API ─────────────────────────────────────────────────────────────

  void start() {
    if (_isRunning) return;
    _isRunning = true;

    // Listen for connectivity changes
    _connectivitySub = Connectivity().onConnectivityChanged.listen(
      (results) {
        final hasNetwork = results.any(
          (r) => r != ConnectivityResult.none,
        );
        if (hasNetwork) {
          _triggerSync();
        }
      },
    );

    // Also sync periodically (every 30s) in case connectivity events are missed
    _periodicTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _triggerSync(),
    );

    // Attempt an initial sync immediately
    _triggerSync();
  }

  void stop() {
    _connectivitySub?.cancel();
    _periodicTimer?.cancel();
    _isRunning = false;
  }

  /// Force an immediate sync attempt (call after coming back online).
  Future<void> syncNow() => _triggerSync();

  // ── Sync Logic ─────────────────────────────────────────────────────────────

  Future<void> _triggerSync() async {
    if (_isSyncing) return; // Prevent concurrent runs
    if (!SupabaseService.isAuthenticated) return;
    
    if (isSyncAllowed != null) {
      final allowed = await isSyncAllowed!();
      if (!allowed) return;
    }

    _isSyncing = true;
    try {
      await _drainOutbox();
    } finally {
      _isSyncing = false;
    }
  }

  /// Drain the sync queue FIFO until empty or error.
  Future<void> _drainOutbox() async {
    while (true) {
      final batch = await syncQueueDao.getNextBatch(
        limit: AppConstants.syncBatchSize,
      );
      if (batch.isEmpty) break;

      for (final event in batch) {
        final success = await _uploadEvent(event);
        if (!success) {
          // Stop processing on network failure to preserve order.
          // Business-rule failures (duplicate, validation) are skipped.
          return;
        }
      }
    }

    // Housekeeping: clear old synced events
    await syncQueueDao.clearSynced();
  }

  /// Upload a single event to Supabase.
  /// Returns true if successfully synced (or idempotently skipped).
  Future<bool> _uploadEvent(dynamic event) async {
    try {
      final payload = jsonDecode(event.payload as String) as Map<String, dynamic>;
      final tableName = event.tableName_ as String;
      final operation = event.operation as String;
      final clientEventId = event.clientEventId as String;

      // Record in server-side sync_events for idempotency
      await SupabaseService.client.from('sync_events').upsert(
        {
          'client_event_id': clientEventId,
          'table_name': tableName,
          'operation': operation,
          'record_id': event.recordId,
          'payload': payload,
        },
        onConflict: 'client_event_id', // DO NOTHING on duplicate
        ignoreDuplicates: true,
      );

      // Execute the actual data operation
      switch (operation) {
        case 'insert':
          await SupabaseService.client
              .from(tableName)
              .upsert(payload, onConflict: 'id', ignoreDuplicates: true);
        case 'update':
          await SupabaseService.client
              .from(tableName)
              .update(payload)
              .eq('id', payload['id'] as String);
        case 'delete':
          // We use soft deletes, so this is effectively an update
          await SupabaseService.client
              .from(tableName)
              .update({'deleted_at': payload['deleted_at']}).eq(
                  'id', payload['id'] as String);
      }

      await syncQueueDao.markSynced(clientEventId);
      return true;
    } on PostgrestException catch (e) {
      if (e.code == '23505') {
        // Unique constraint violation = already synced, mark done
        await syncQueueDao.markSynced(event.clientEventId as String);
        return true;
      }
      // Other DB errors: mark failed but continue
      await syncQueueDao.markFailed(
        event.clientEventId as String,
        'PostgrestException: ${e.message}',
      );
      return true; // Continue to next event for non-network errors
    } catch (e) {
      // Network errors: stop the queue
      await syncQueueDao.incrementRetry(event.clientEventId as String);
      return false;
    }
  }
}
