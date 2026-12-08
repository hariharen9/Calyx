import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/haptics.dart';
import '../core/theme/tokens.dart';
import '../core/theme/themes.dart';
import '../data/models/countdown.dart';
import '../data/models/item.dart';
import '../data/models/log_models.dart';
import '../data/models/prefs.dart';
import '../data/db/app_database.dart';
import '../data/repos/data_transfer.dart';
import '../data/repos/drift_repos.dart';
import '../data/repos/repos.dart';
import '../domain/log_stats.dart';
import '../domain/task_groups.dart';
import 'clock_providers.dart';

/// The SQLite database, opened by bootstrap (`AppDatabase()`) or overridden
/// with `AppDatabase.memory()` in tests.
final databaseProvider = Provider<AppDatabase>((ref) => throw StateError('database not provided'));

/// Real repositories backed by Drift; everything the UI shows flows from here.
final itemsRepoProvider = Provider<ItemsRepo>((ref) => DriftItemsRepo(ref.watch(databaseProvider)));
final logsRepoProvider = Provider<LogsRepo>((ref) => DriftLogsRepo(ref.watch(databaseProvider)));
final countdownsRepoProvider = Provider<CountdownsRepo>((ref) => DriftCountdownsRepo(ref.watch(databaseProvider)));

/// File pickers, share sheet, backup and .ics import/export.
final dataTransferProvider = Provider<DataTransfer>((ref) => DataTransfer());

/// Provided by bootstrap (`SharedPrefsRepo`) or overridden by tests.
final prefsRepoProvider = Provider<PrefsRepo>((ref) => throw StateError('prefs repo not provided'));

final itemsProvider = StreamProvider<List<Item>>((ref) => ref.watch(itemsRepoProvider).watchAll());
final logDefsProvider = StreamProvider<List<LogDef>>((ref) => ref.watch(logsRepoProvider).watchDefs());
final logEntriesProvider =
    StreamProvider<List<LogEntry>>((ref) => ref.watch(logsRepoProvider).watchEntries());
final countdownsProvider =
    StreamProvider<List<Countdown>>((ref) => ref.watch(countdownsRepoProvider).watchAll());
final prefsProvider = StreamProvider<Prefs>((ref) => ref.watch(prefsRepoProvider).watch());

List<Item> itemsOrEmpty(AsyncValue<List<Item>> v) => v.value ?? const <Item>[];
List<LogDef> defsOrEmpty(AsyncValue<List<LogDef>> v) => v.value ?? const <LogDef>[];
List<LogEntry> entriesOrEmpty(AsyncValue<List<LogEntry>> v) => v.value ?? const <LogEntry>[];
List<Countdown> countdownsOrEmpty(AsyncValue<List<Countdown>> v) => v.value ?? const <Countdown>[];

List<LogEntry> entriesForLog(List<LogEntry> all, String logId) =>
    all.where((e) => e.logId == logId).toList();

final tokensProvider = Provider<CalyxTokens>((ref) {
  final prefs = ref.watch(prefsProvider).value;
  return themeById(prefs?.theme ?? 'calm');
});

final hapticsProvider = Provider<Haptics>((ref) {
  final prefs = ref.watch(prefsProvider).value;
  return Haptics(mode: prefs?.haptics ?? HapticsMode.full);
});

final reduceMotionProvider = Provider<bool>((ref) {
  final prefs = ref.watch(prefsProvider).value;
  return prefs?.reduce ?? false;
});

final taskGroupsProvider = Provider<AsyncValue<TaskGroups>>((ref) {
  final today = ref.watch(todayProvider);
  final items = ref.watch(itemsProvider);
  return items.whenData((list) => taskGroups(list, today));
});

class LogWithStats {
  const LogWithStats(this.def, this.stats);
  final LogDef def;
  final LogStats stats;
}

/// Every log with stats computed over its live entries.
final logsWithStatsProvider = Provider<List<LogWithStats>>((ref) {
  final today = ref.watch(todayProvider);
  final defs = defsOrEmpty(ref.watch(logDefsProvider));
  final entries = entriesOrEmpty(ref.watch(logEntriesProvider));
  return defs.map((d) => LogWithStats(d, logStats(d, entriesForLog(entries, d.id), today))).toList();
});

final itemByIdProvider = Provider.family<Item?, String>((ref, id) {
  for (final i in itemsOrEmpty(ref.watch(itemsProvider))) {
    if (i.id == id) return i;
  }
  return null;
});
