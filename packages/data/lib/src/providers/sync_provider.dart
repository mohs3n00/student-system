import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sync_engine/sync_engine.dart';

import 'database_providers.dart';

final syncEngineProvider = Provider<SyncEngine>((ref) {
  final db = ref.watch(appDatabaseProvider);
  
  final engine = SyncEngine(
    db: db,
    syncQueueDao: db.syncQueueDao,
  );
  
  engine.start();
  
  ref.onDispose(() {
    engine.stop();
  });
  
  return engine;
});
