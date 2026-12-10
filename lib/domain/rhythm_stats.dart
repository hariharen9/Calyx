import '../core/time/date_utils.dart';
import '../data/models/focus_session.dart';
import '../data/models/item.dart';
import '../data/models/log_models.dart';
import 'log_stats.dart';
import 'queries.dart';

class WeekdayRhythm {
  const WeekdayRhythm({
    required this.weekday,
    required this.label,
    required this.completedTasks,
    required this.focusMinutes,
    required this.scheduledMinutes,
  });

  final int weekday; // 0=Sun..6=Sat
  final String label;
  final int completedTasks;
  final int focusMinutes;
  final int scheduledMinutes;
}

class LogSpendStat {
  const LogSpendStat({
    required this.def,
    required this.since,
    required this.onTrack,
    required this.monthCost,
    required this.yearCost,
    required this.totalEntries,
  });

  final LogDef def;
  final int since;
  final bool onTrack;
  final double monthCost;
  final double yearCost;
  final int totalEntries;
}

class RhythmStats {
  const RhythmStats({
    required this.periodDays,
    required this.completedTasks,
    required this.openTasks,
    required this.highDone,
    required this.medDone,
    required this.lowDone,
    required this.focusSessionsCount,
    required this.focusMinutes,
    required this.scheduledMinutes,
    required this.streakDays,
    required this.adherencePct,
    required this.weekdays,
    required this.logStats,
    required this.monthSpend,
    required this.yearSpend,
  });

  final int periodDays;
  final int completedTasks;
  final int openTasks;
  final int highDone;
  final int medDone;
  final int lowDone;
  final int focusSessionsCount;
  final int focusMinutes;
  final int scheduledMinutes;
  final int streakDays;
  final int adherencePct;
  final List<WeekdayRhythm> weekdays;
  final List<LogSpendStat> logStats;
  final double monthSpend;
  final double yearSpend;
}

/// Pure, deterministic on-device aggregation for Life Rhythm Insights.
RhythmStats computeRhythmStats({
  required List<Item> items,
  required List<FocusSession> focusSessions,
  required List<LogDef> logDefs,
  required List<LogEntry> logEntries,
  required String today,
  int periodDays = 7,
}) {
  final startKey = addKey(today, -(periodDays - 1));
  final todayDt = pd(today);
  final monthPrefix = '${todayDt.year}-${pad2(todayDt.month)}';
  final yearPrefix = '${todayDt.year}-';

  bool inPeriod(String? date) =>
      date != null && date.compareTo(startKey) >= 0 && date.compareTo(today) <= 0;

  final tasks = items.where((i) => i.type == ItemType.task).toList();
  final openTasks = tasks.where((t) => !t.done).length;
  final periodDoneTasks = tasks.where((t) => t.done && inPeriod(t.date ?? today)).toList();

  var highDone = 0;
  var medDone = 0;
  var lowDone = 0;
  for (final t in periodDoneTasks) {
    switch (t.pri) {
      case 'high':
        highDone++;
      case 'low':
        lowDone++;
      default:
        medDone++;
    }
  }

  final completedFocus = focusSessions
      .where((f) => f.status == FocusStatus.completed && inPeriod(f.date))
      .toList();
  final focusMinutes = completedFocus.fold<int>(
    0,
    (sum, f) => sum + (f.actualSeconds > 0 ? (f.actualSeconds / 60).round() : f.plannedMinutes),
  );

  var scheduledMinutes = 0;
  for (final it in items) {
    if (it.type == ItemType.event && !it.allDay && it.start != null && inPeriod(it.date)) {
      final s = minOf(it.start!);
      final e = minOf(endOf(it));
      if (e > s) scheduledMinutes += e - s;
    }
  }

  // Active streak: consecutive days ending today (or yesterday) with >= 1 done task or focus block.
  final activeDates = <String>{
    for (final t in tasks)
      if (t.done && t.date != null) t.date!,
    for (final f in focusSessions)
      if (f.status == FocusStatus.completed) f.date,
  };
  var streak = 0;
  var cursor = activeDates.contains(today) ? today : addKey(today, -1);
  while (activeDates.contains(cursor)) {
    streak++;
    cursor = addKey(cursor, -1);
  }

  // Weekday breakdown (Mon..Sun).
  const order = <int>[1, 2, 3, 4, 5, 6, 0];
  final wdTasks = <int, int>{for (final w in order) w: 0};
  final wdFocus = <int, int>{for (final w in order) w: 0};
  final wdSched = <int, int>{for (final w in order) w: 0};

  for (final t in periodDoneTasks) {
    final d = t.date;
    if (d != null) {
      final w = pd(d).weekday % 7;
      wdTasks[w] = (wdTasks[w] ?? 0) + 1;
    }
  }
  for (final f in completedFocus) {
    final w = pd(f.date).weekday % 7;
    final m = f.actualSeconds > 0 ? (f.actualSeconds / 60).round() : f.plannedMinutes;
    wdFocus[w] = (wdFocus[w] ?? 0) + m;
  }
  for (final it in items) {
    if (it.type == ItemType.event && !it.allDay && it.start != null && inPeriod(it.date)) {
      final s = minOf(it.start!);
      final e = minOf(endOf(it));
      if (e > s) {
        final w = pd(it.date!).weekday % 7;
        wdSched[w] = (wdSched[w] ?? 0) + (e - s);
      }
    }
  }

  final weekdays = <WeekdayRhythm>[
    for (final w in order)
      WeekdayRhythm(
        weekday: w,
        label: kDayShort[w],
        completedTasks: wdTasks[w] ?? 0,
        focusMinutes: wdFocus[w] ?? 0,
        scheduledMinutes: wdSched[w] ?? 0,
      ),
  ];

  // Days-since adherence & spend aggregation.
  final logSpendList = <LogSpendStat>[];
  var onTrackCount = 0;
  var monthSpend = 0.0;
  var yearSpend = 0.0;

  for (final d in logDefs) {
    final entries = logEntries.where((e) => e.logId == d.id).toList();
    final st = logStats(d, entries, today);
    final onTrack = st.since <= d.target;
    if (onTrack) onTrackCount++;

    final mCost = entries
        .where((e) => e.d.startsWith(monthPrefix))
        .fold<double>(0, (s, e) => s + e.cost);
    final yCost = entries
        .where((e) => e.d.startsWith(yearPrefix))
        .fold<double>(0, (s, e) => s + e.cost);
    monthSpend += mCost;
    yearSpend += yCost;

    logSpendList.add(
      LogSpendStat(
        def: d,
        since: st.since,
        onTrack: onTrack,
        monthCost: mCost,
        yearCost: yCost,
        totalEntries: entries.length,
      ),
    );
  }

  final adherencePct = logDefs.isEmpty ? 100 : ((onTrackCount / logDefs.length) * 100).round();

  return RhythmStats(
    periodDays: periodDays,
    completedTasks: periodDoneTasks.length,
    openTasks: openTasks,
    highDone: highDone,
    medDone: medDone,
    lowDone: lowDone,
    focusSessionsCount: completedFocus.length,
    focusMinutes: focusMinutes,
    scheduledMinutes: scheduledMinutes,
    streakDays: streak,
    adherencePct: adherencePct,
    weekdays: weekdays,
    logStats: logSpendList,
    monthSpend: monthSpend,
    yearSpend: yearSpend,
  );
}
