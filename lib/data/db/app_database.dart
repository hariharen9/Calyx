import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';

import 'tables.dart';

part 'app_database.g.dart';

/// The app's SQLite database. Schema version 1; every row carries the sync
/// columns and is filtered through tombstones by the repositories.
///
/// `shareAcrossIsolates` is enabled so the background notification handlers
/// (Snooze / Done, Phase 4) can open the same file safely.
@DriftDatabase(tables: <Type>[Items, LogDefs, LogEntries, Countdowns, FocusSessions, Routines, SyncMeta])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_open());

  /// In-memory database for tests.
  AppDatabase.memory() : super(NativeDatabase.memory());

  /// A database backed by [file]; used by the integration test to prove
  /// persistence across a restart.
  AppDatabase.onFile(File file) : super(NativeDatabase(file));

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
        },
        onUpgrade: (m, from, to) async {
          if (from < 1) {
            await m.createAll();
          } else if (from < 2) {
            await m.createTable(focusSessions);
            await m.createTable(routines);
          }
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );

  /// Clears every table (used by tests and "replace all" imports).
  Future<void> wipe() async {
    await transaction(() async {
      for (final table in allTables) {
        await delete(table).go();
      }
    });
  }
}

QueryExecutor _open() {
  return driftDatabase(
    name: 'calyx',
    native: DriftNativeOptions(
      shareAcrossIsolates: true,
      databaseDirectory: getApplicationSupportDirectory,
    ),
  );
}

/// Unused import guards for platforms without path_provider support.
Future<Directory> fallbackDir() => getApplicationSupportDirectory();
