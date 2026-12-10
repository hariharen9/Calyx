import '../models/countdown.dart';
import '../models/focus_session.dart';
import '../models/item.dart';
import '../models/log_models.dart';
import '../models/note_page.dart';
import '../models/prefs.dart';
import '../models/routine.dart';

/// Thrown when a log would lose its last live entry (the mock keeps one).
class LastEntryError implements Exception {
  const LastEntryError();
  @override
  String toString() => 'LastEntryError';
}

abstract interface class ItemsRepo {
  Stream<List<Item>> watchAll();
  Future<void> upsert(Item item);
  Future<void> softDelete(String id);
  Future<void> restore(String id);
  Future<void> setDone(String id, bool done);
  Future<void> setSubs(String id, List<Sub> subs);
  Future<void> replaceAll(List<Item> items);
}

abstract interface class LogsRepo {
  Stream<List<LogDef>> watchDefs();
  Stream<List<LogEntry>> watchEntries();
  Stream<List<LogEntry>> watchEntriesFor(String logId);
  Future<void> upsertDef(LogDef d);
  Future<void> deleteDef(String id); // tombstones the log and all its entries
  Future<void> renameDef(String id, String name);
  Future<void> resetLog(String id); // tombstones the log and its entries
  Future<void> addEntry(LogEntry e);
  Future<void> updateEntry(LogEntry e);
  Future<void> deleteEntry(String id);

  /// Removes an entry unconditionally (Undo of a fresh add, even the only one).
  Future<void> deleteEntryForced(String id);
  Future<void> restoreDef(String id);
  Future<void> restoreEntry(String id);
  Future<void> replaceAll(List<LogDef> defs, List<LogEntry> entries);
}

abstract interface class CountdownsRepo {
  Stream<List<Countdown>> watchAll();
  Future<void> upsert(Countdown c);
  Future<void> softDelete(String id);
  Future<void> restore(String id);
  Future<void> replaceAll(List<Countdown> items);
}

abstract interface class PrefsRepo {
  Stream<Prefs> watch();
  Prefs get current;
  Future<void> update(Prefs Function(Prefs) f);

  /// Stable per-install id, used to break sync merge ties.
  String get deviceId;
}

abstract interface class FocusRepo {
  Stream<List<FocusSession>> watchAll();
  Future<void> upsert(FocusSession session);
  Future<void> softDelete(String id);
  Future<void> replaceAll(List<FocusSession> sessions);
}

abstract interface class RoutinesRepo {
  Stream<List<Routine>> watchAll();
  Future<void> upsert(Routine routine);
  Future<void> softDelete(String id);
  Future<void> bumpUsage(String id, int nowMs);
  Future<void> replaceAll(List<Routine> routines);
}

abstract interface class FoldersRepo {
  Stream<List<PageFolder>> watchAll();
  Future<void> upsert(PageFolder folder);
  Future<void> softDelete(String id);
  Future<void> restore(String id);
  Future<void> replaceAll(List<PageFolder> folders);
}

abstract interface class PagesRepo {
  Stream<List<NotePage>> watchAll();
  Future<void> upsert(NotePage page);
  Future<void> softDelete(String id);
  Future<void> restore(String id);
  Future<void> unfileFolder(String folderId);
  Future<void> replaceAll(List<NotePage> pages);
}
