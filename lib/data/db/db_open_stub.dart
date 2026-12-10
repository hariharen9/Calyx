import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

QueryExecutor openDefaultExecutor() => driftDatabase(
      name: 'calyx',
      web: DriftWebOptions(
        sqlite3Wasm: Uri.parse('sqlite3.wasm'),
        driftWorker: Uri.parse('drift_worker.js'),
      ),
    );

QueryExecutor memoryExecutor() => throw UnsupportedError('In-memory NativeDatabase is not available on web.');

QueryExecutor fileExecutor(Object file) => throw UnsupportedError('File-backed NativeDatabase is not available on web.');
