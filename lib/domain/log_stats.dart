import '../core/time/date_utils.dart';
import '../data/models/log_models.dart';

/// `logStats(l)` computed over the entry list of one log.
class LogStats {
  const LogStats({
    required this.last,
    required this.since,
    required this.gaps,
    required this.avg,
    required this.next,
    required this.ratio,
    required this.c30,
    required this.c90,
    required this.all,
    required this.spent,
    required this.entries, // newest first
  });

  final String? last;
  final int since;
  final List<int> gaps; // newest gap first, as the mock builds them
  final int avg;
  final String next;
  final double ratio;
  final int c30;
  final int c90;
  final int all;
  final double spent;
  final List<LogEntry> entries;
}

LogStats logStats(LogDef l, List<LogEntry> entriesForLog, String today) {
  final occ = List<LogEntry>.of(entriesForLog)
    ..sort((a, b) => b.d.compareTo(a.d));
  final last = occ.isNotEmpty ? occ.first.d : null;
  final since = last != null ? diffD(last, today) : 0;
  final gaps = <int>[];
  for (var i = occ.length - 1; i > 0; i--) {
    gaps.add(diffD(occ[i].d, occ[i - 1].d));
  }
  final avg = gaps.isNotEmpty ? jsRound(gaps.reduce((a, b) => a + b) / gaps.length) : l.target;
  int countWithin(int n) => occ.where((o) => diffD(o.d, today) <= n).length;
  final target = l.target < 1 ? 1 : l.target;
  return LogStats(
    last: last,
    since: since,
    gaps: gaps,
    avg: avg,
    next: last != null ? addKey(last, target) : today,
    ratio: since / target,
    c30: countWithin(30),
    c90: countWithin(90),
    all: occ.length,
    spent: occ.fold<double>(0, (a, o) => a + o.cost),
    entries: occ,
  );
}

/// Completed-day ratio used by the countdown progress bar.
double countdownProgress(String created, String date, String today) {
  final total = diffD(created, date) < 1 ? 1 : diffD(created, date);
  return clampD(diffD(created, today) / total, 0, 1);
}
