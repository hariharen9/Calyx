import 'date_utils.dart';

/// `fmtT(t)` — time of day respecting the 12h/24h preference.
String fmtT(String? t, {required String hour}) {
  if (t == null || t.isEmpty) return '';
  if (hour == '24h') return t;
  final m = minOf(t);
  var h = (m ~/ 60) % 24;
  final mm = m % 60;
  final ap = h >= 12 ? 'pm' : 'am';
  h = h % 12;
  if (h == 0) h = 12;
  return mm != 0 ? '$h:${pad2(mm)} $ap' : '$h $ap';
}

/// `fmtLeft(sec)` — hero readout: `1h 05m` or `05:30`.
String fmtLeft(double sec) {
  var s = sec.floor();
  if (s < 0) s = 0;
  final h = s ~/ 3600;
  final m = (s % 3600) ~/ 60;
  final ss = s % 60;
  return h != 0 ? '${h}h ${pad2(m)}m' : '${pad2(m)}:${pad2(ss)}';
}

/// `dur(min)`
String dur(num min) {
  final h = (min / 60).floor();
  final m = jsRound(min % 60);
  if (h != 0) return m != 0 ? '${h}h ${m}m' : '${h}h';
  return '${m}m';
}

/// `dayLabel(k, short)` relative to [today].
String dayLabel(String k, {required String today, bool short = false}) {
  final d = diffD(today, k);
  if (d == 0) return 'Today';
  if (d == 1) return 'Tomorrow';
  if (d == -1) return 'Yesterday';
  final x = pd(k);
  final dow = kDayShort[x.weekday % 7];
  final monthPart = (short && d.abs() <= 6) ? '' : ' ${kMonthShort[x.month - 1]}';
  return '$dow ${x.day}$monthPart';
}

/// `longDate(k)`
String longDate(String k) {
  final x = pd(k);
  return '${kDays[x.weekday % 7]}, ${x.day} ${kMonths[x.month - 1]}';
}

/// `relIn(min)` — "in 5m" / "in 1h 20m"
String relIn(num min) =>
    min < 60 ? 'in ${jsRound(min) < 1 ? 1 : jsRound(min)}m' : 'in ${dur(min)}';

/// `titleCase(s)`
String titleCase(String s) => s.replaceAllMapped(RegExp(r'\b\w'), (m) => m[0]!.toUpperCase());

/// `Number(x).toFixed(digits)` equivalent.
String toFixed(num v, int digits) => v.toStringAsFixed(digits);
