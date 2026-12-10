import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/haptics.dart';
import '../core/theme/tokens.dart';
import '../core/theme/themes.dart';
import '../core/time/date_utils.dart';
import '../data/models/countdown.dart';
import '../data/models/focus_session.dart';
import '../data/models/item.dart';
import '../data/models/log_models.dart';
import '../data/models/note_page.dart';
import '../data/models/prefs.dart';
import '../data/models/routine.dart';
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
final focusRepoProvider = Provider<FocusRepo>((ref) => DriftFocusRepo(ref.watch(databaseProvider)));
final routinesRepoProvider = Provider<RoutinesRepo>((ref) => DriftRoutinesRepo(ref.watch(databaseProvider)));
final foldersRepoProvider = Provider<FoldersRepo>((ref) => DriftFoldersRepo(ref.watch(databaseProvider)));
final pagesRepoProvider = Provider<PagesRepo>((ref) => DriftPagesRepo(ref.watch(databaseProvider)));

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
final focusSessionsProvider =
    StreamProvider<List<FocusSession>>((ref) => ref.watch(focusRepoProvider).watchAll());
final routinesProvider =
    StreamProvider<List<Routine>>((ref) => ref.watch(routinesRepoProvider).watchAll());
final foldersProvider =
    StreamProvider<List<PageFolder>>((ref) => ref.watch(foldersRepoProvider).watchAll());
final pagesProvider =
    StreamProvider<List<NotePage>>((ref) => ref.watch(pagesRepoProvider).watchAll());
final prefsProvider = StreamProvider<Prefs>((ref) => ref.watch(prefsRepoProvider).watch());

List<Item> itemsOrEmpty(AsyncValue<List<Item>> v) => v.value ?? const <Item>[];
List<LogDef> defsOrEmpty(AsyncValue<List<LogDef>> v) => v.value ?? const <LogDef>[];
List<LogEntry> entriesOrEmpty(AsyncValue<List<LogEntry>> v) => v.value ?? const <LogEntry>[];
List<Countdown> countdownsOrEmpty(AsyncValue<List<Countdown>> v) => v.value ?? const <Countdown>[];
List<FocusSession> focusOrEmpty(AsyncValue<List<FocusSession>> v) => v.value ?? const <FocusSession>[];
List<Routine> routinesOrEmpty(AsyncValue<List<Routine>> v) => v.value ?? const <Routine>[];
List<PageFolder> foldersOrEmpty(AsyncValue<List<PageFolder>> v) => v.value ?? const <PageFolder>[];
List<NotePage> pagesOrEmpty(AsyncValue<List<NotePage>> v) => v.value ?? const <NotePage>[];

final pageByIdProvider = Provider.family<NotePage?, String>((ref, id) {
  for (final p in pagesOrEmpty(ref.watch(pagesProvider))) {
    if (p.id == id) return p;
  }
  return null;
});

final pagesLinkedToItemProvider = Provider.family<List<NotePage>, String>((ref, itemId) {
  return pagesOrEmpty(ref.watch(pagesProvider))
      .where((p) => p.linkedItemId == itemId || p.blocks.any((b) => b.linkedItemId == itemId))
      .toList();
});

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
  final order = ref.watch(prefsProvider).value?.taskOrder ?? const <String>[];
  return items.whenData((list) => taskGroups(list, today, customOrder: order));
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

/// Prefix used on virtual [Countdown] entries generated from [ItemType.birthday] items.
const String birthdayCountdownPrefix = 'bday:';

/// Merges saved [countdowns] with upcoming occurrences of [ItemType.birthday] items.
List<Countdown> mergeBirthdaysIntoCountdowns(
  List<Countdown> countdowns,
  List<Item> items,
  String today,
) {
  final result = List<Countdown>.of(countdowns);
  final seenKeys = <String>{
    for (final c in countdowns) '${c.title.trim().toLowerCase()}|${c.date}',
  };
  final t = pd(today);

  for (final it in items) {
    if (it.type != ItemType.birthday || it.done || it.date == null) continue;
    final d = pd(it.date!);
    late final String nextDate;
    if (it.date!.compareTo(today) >= 0) {
      nextDate = it.date!;
    } else {
      final thisYearDim = DateTime(t.year, d.month + 1, 0).day;
      final thisYear = ymd(DateTime(t.year, d.month, math.min(d.day, thisYearDim)));
      if (thisYear.compareTo(today) >= 0) {
        nextDate = thisYear;
      } else {
        final nextYearDim = DateTime(t.year + 1, d.month + 1, 0).day;
        nextDate = ymd(DateTime(t.year + 1, d.month, math.min(d.day, nextYearDim)));
      }
    }
    final dedupeKey = '${it.title.trim().toLowerCase()}|$nextDate';
    if (seenKeys.contains(dedupeKey)) continue;
    seenKeys.add(dedupeKey);

    final nd = pd(nextDate);
    final prevYearDim = DateTime(nd.year - 1, nd.month + 1, 0).day;
    final cycleStart = ymd(DateTime(nd.year - 1, nd.month, math.min(nd.day, prevYearDim)));
    result.add(
      Countdown(
        id: '$birthdayCountdownPrefix${it.id}',
        title: it.title,
        date: nextDate,
        emoji: '🎂',
        created: cycleStart,
      ),
    );
  }
  return result;
}

/// All user countdowns plus upcoming birthdays from [itemsProvider].
final allCountdownsProvider = Provider<List<Countdown>>((ref) {
  final today = ref.watch(todayProvider);
  final countdowns = countdownsOrEmpty(ref.watch(countdownsProvider));
  final items = itemsOrEmpty(ref.watch(itemsProvider));
  return mergeBirthdaysIntoCountdowns(countdowns, items, today);
});
