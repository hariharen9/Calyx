/// Floating local date helpers ported from the mock.
///
/// All day arithmetic is done on UTC epoch-day numbers (`DateTime.utc(y, m, d)`)
/// so DST never shifts a difference. A date key is `yyyy-MM-dd`; a time key is
/// `HH:mm`.
library;

String pad2(int n) => n.toString().padLeft(2, '0');

const List<String> kMonths = <String>[
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

final List<String> kMonthShort = kMonths.map((m) => m.substring(0, 3)).toList(growable: false);

const List<String> kDays = <String>[
  'Sunday',
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
];

final List<String> kDayShort = kDays.map((d) => d.substring(0, 3)).toList(growable: false);

/// JS `Math.round` (ties toward +∞).
int jsRound(num x) => (x + 0.5).floor();

int clampInt(int v, int a, int b) => v < a ? a : (v > b ? b : v);

double clampD(double v, double a, double b) => v < a ? a : (v > b ? b : v);

/// `ymd(d)` on a local DateTime.
String ymd(DateTime d) => '${d.year}-${pad2(d.month)}-${pad2(d.day)}';

/// `pd(s)` — parse `yyyy-MM-dd` into a local DateTime at midnight.
DateTime pd(String s) {
  final parts = s.split('-').map(int.parse).toList();
  return DateTime(parts[0], parts[1], parts[2]);
}

/// UTC midnight for a date key, used for epoch-day arithmetic.
DateTime utcOf(String key) {
  final parts = key.split('-').map(int.parse).toList();
  return DateTime.utc(parts[0], parts[1], parts[2]);
}

/// `addD(d, n)` — calendar-day arithmetic on local dates.
DateTime addD(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

/// `addKey(k, n)` for date keys.
String addKey(String key, int n) {
  final u = utcOf(key).add(Duration(days: n));
  return ymd(DateTime(u.year, u.month, u.day));
}

/// `diffD(a, b)` — whole days from key `a` to key `b`, DST safe.
int diffD(String a, String b) {
  final ua = utcOf(a);
  final ub = utcOf(b);
  final ms = ub.difference(ua).inMilliseconds;
  return jsRound(ms / 864e5);
}

/// `MIN(t)`
int minOf(String t) {
  final parts = t.split(':').map(int.parse).toList();
  return parts[0] * 60 + parts[1];
}

/// `HM(m)` — minutes to `HH:mm`, wrapping into a day.
String hm(int m) {
  final h = ((m ~/ 60) % 24 + 24) % 24;
  final mm = ((m % 60) + 60) % 60;
  return '${pad2(h)}:${pad2(mm)}';
}

String keyOf(DateTime d) => ymd(d);

int dayOfWeek(String key) => utcOf(key).weekday % 7; // 0 = Sunday

int dayOfMonth(String key) => utcOf(key).day;

int monthOf(String key) => utcOf(key).month;

int yearOf(String key) => utcOf(key).year;

/// Local DateTime for `key` + `HH:mm`.
DateTime atTime(String key, String time) {
  final d = pd(key);
  final m = minOf(time);
  return DateTime(d.year, d.month, d.day, m ~/ 60, m % 60);
}

/// `nowMin()` — minutes since local midnight including seconds.
double nowMin(DateTime now) =>
    now.hour * 60 + now.minute + now.second / 60 + now.millisecond / 60000;
