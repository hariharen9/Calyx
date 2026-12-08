/// Natural-language parser — a port of the mock's `parseNL()`.
///
/// The mock's regexes are unanchored and consumed left to right; this port
/// keeps that order. JavaScript matches alternatives as written and matches a
/// short weekday/month token inside its long form ('tue' matches 'Tuesday'),
/// so every pattern keeps the mock's exact spelling. Every pattern is inlined
/// literally (no runtime string concatenation) so the same compiled bytecode
/// runs everywhere.
library;

import '../../data/models/item.dart';
import '../recurrence/recurrence.dart';
import '../time/date_utils.dart';

class ParsedNL {
  const ParsedNL({
    this.type,
    this.title = '',
    this.date,
    this.start,
    this.end,
    this.repeat,
    this.pri,
    this.valid = false,
    this.pure = false,
  });

  final ItemType? type;
  final String title;
  final String? date;
  final String? start;
  final String? end;
  final Repeat? repeat;
  final String? pri;
  final bool valid;
  final bool pure;
}

const String kWdr =
    r'(monday|mon|tuesday|tues|tue|wednesday|wed|thursday|thurs|thu|friday|fri|saturday|sat|sunday|sun)';
const String kMr =
    r'(january|jan|february|feb|march|mar|april|apr|may|june|jun|july|jul|august|aug|september|sept|sep|october|oct|november|nov|december|dec)';

/// ASCII-only `toLowerCase` for the a–z range (mirrors JS on ASCII input).
String asciiLower(String s) => s.replaceAllMapped(RegExp('[A-Z]'), (m) => String.fromCharCode(m[0]!.codeUnitAt(0) + 32));

int wdIdx(String s) => const <String>['sun', 'mon', 'tue', 'wed', 'thu', 'fri', 'sat'].indexOf(s.substring(0, 3).toLowerCase());

int moIdx(String s) => kMonthShort.indexWhere((m) => m.toLowerCase() == s.substring(0, 3).toLowerCase());

String nextWd(int idx, String from, {bool inclusive = false}) {
  var d = pd(from);
  if (!inclusive) d = addD(d, 1);
  while (d.weekday % 7 != idx) {
    d = addD(d, 1);
  }
  return ymd(d);
}

String to24(String h, String? m, String? ap) {
  var hh = int.parse(h);
  final mm = m == null ? 0 : int.parse(m);
  if (ap != null) {
    final a = asciiLower(ap);
    if (a == 'pm' && hh < 12) hh += 12;
    if (a == 'am' && hh == 12) hh = 0;
  }
  return hm(hh * 60 + mm);
}

String addMonthsKey(String k, int n) {
  final d = pd(k);
  return ymd(DateTime(d.year, d.month + n, d.day));
}

class _Cursor {
  _Cursor(this.t);

  String t;

  /// First match of an ASCII case-insensitive pattern, consumed from `t`.
  bool eat(String pattern, void Function(RegExpMatch m) fn) {
    final m = RegExp(pattern, caseSensitive: false).firstMatch(t);
    if (m == null) return false;
    t = '${t.substring(0, m.start)} ${t.substring(m.end)}';
    fn(m);
    return true;
  }
}

ParsedNL parseNL(String raw, DateTime now) {
  final today = ymd(now);
  final c = _Cursor(' ${raw.trim()} ');

  ItemType? type;
  String? pri;
  Repeat? repeat;
  int? repWd;
  String? date;
  String? start;
  String? end;

  String mdKey(int mo, int day) {
    final y = now.year;
    var k = '$y-${pad2(mo + 1)}-${pad2(day)}';
    if (k.compareTo(today) < 0) k = '${y + 1}-${pad2(mo + 1)}-${pad2(day)}';
    return k;
  }

  // 1. Explicit type prefixes.
  c.eat(r'^\s*(task|todo|to-do)\b[:\s]*', (_) => type = ItemType.task) ||
      c.eat(r'^\s*(remind me to|remind me|reminder|remind)\b[:\s]*', (_) => type = ItemType.reminder) ||
      c.eat(r'^\s*(countdown to|countdown|count down to)\b[:\s]*', (_) => type = null) ||
      c.eat(r'^\s*(bday|birthday)\b[:\s]*', (_) => type = ItemType.birthday) ||
      c.eat(r'^\s*(event|meeting)\b[:\s]*', (_) => type = ItemType.event);

  // 2. Priority.
  c.eat(r'\s!(high|medium|med|low|h|m|l)\b', (m) {
    pri = <String, String>{'h': 'high', 'm': 'med', 'l': 'low'}[m[1]![0].toLowerCase()];
  });

  // 3. Repeat.
  c.eat(r'\bevery\s+weekdays?\b', (_) => repeat = kRepeatPresets['weekdays']) ||
      c.eat(r'\bevery\s+(\d+)\s*(day|week|month|year)s?\b', (m) {
        repeat = Repeat(unit: m[2]!.toLowerCase(), every: int.parse(m[1]!));
      }) ||
      c.eat(
        r'\bevery\s+(monday|mon|tuesday|tues|tue|wednesday|wed|thursday|thurs|thu|friday|fri|saturday|sat|sunday|sun)\b',
        (m) {
          final idx = wdIdx(m[1]!);
          repWd = idx;
          repeat = Repeat(unit: 'week', every: 1, days: <int>[idx]);
        },
      ) ||
      c.eat(r'\bevery\s+(day|week|month|year)\b', (m) {
        repeat = Repeat(unit: m[1]!.toLowerCase(), every: 1);
      }) ||
      c.eat(r'\b(daily|weekly|monthly|yearly|annually)\b', (m) {
        const map = <String, String>{
          'daily': 'day',
          'weekly': 'week',
          'monthly': 'month',
          'yearly': 'year',
          'annually': 'year',
        };
        repeat = Repeat(unit: map[m[1]!.toLowerCase()]!, every: 1);
      });

  // 4. Relative offsets.
  c.eat(r'\bin\s+(\d+)\s*(m|min|mins|minutes?|h|hr|hrs|hours?)\b', (m) {
    final n = int.parse(m[1]!);
    final mins = m[2]!.toLowerCase().startsWith('h') ? n * 60 : n;
    var tot = nowMin(now).ceil() + mins;
    var dd = today;
    if (tot >= 1440) {
      dd = addKey(today, (tot / 1440).floor());
      tot %= 1440;
    }
    date = dd;
    start = hm(tot);
  });

  c.eat(r'\bin\s+(\d+)\s*(d|days?|w|weeks?)\b', (m) {
    date = addKey(today, int.parse(m[1]!) * (m[2]!.toLowerCase().startsWith('w') ? 7 : 1));
  });

  c.eat(r'\bnext\s+(week|month)\b', (m) {
    date = m[1]!.toLowerCase().startsWith('week') ? addKey(today, 7) : addMonthsKey(today, 1);
  });

  c.eat(r'\b(\d{4})-(\d{2})-(\d{2})\b', (m) => date = m[0]);

  // 5. Ranges then single times.
  c.eat(r'\b(\d{1,2})(?::(\d{2}))?\s*(am|pm)?\s*(?:-|–|to)\s*(\d{1,2})(?::(\d{2}))?\s*(am|pm)\b', (m) {
    final a2 = m[6];
    final a1 = m[3] ?? a2;
    start = to24(m[1]!, m[2], a1);
    end = to24(m[4]!, m[5], a2);
  });

  if (start == null) {
    c.eat(r'\b(?:at\s+)?(\d{1,2}):(\d{2})\s*(am|pm)?(?!\w)', (m) => start = to24(m[1]!, m[2], m[3])) ||
        c.eat(r'\b(?:at\s+)?(\d{1,2})\s*(am|pm)\b', (m) => start = to24(m[1]!, null, m[2])) ||
        c.eat(r'\bat\s+(\d{1,2})\b(?!\s*(?:st|nd|rd|th))', (m) {
          var h = int.parse(m[1]!);
          if (h >= 1 && h <= 6) h += 12;
          start = hm(h * 60);
        }) ||
        c.eat(r'\bnoon\b', (_) => start = '12:00') ||
        c.eat(r'\bmidnight\b', (_) => start = '00:00');
  }

  c.eat(r'\b(today|tomorrow|tmrw|tmr|tonight)\b', (m) {
    final w = m[1]!.toLowerCase();
    date = w == 'today' || w == 'tonight' ? today : addKey(today, 1);
    if (w == 'tonight' && start == null) start = '20:00';
  });

  if (date == null) {
    final weekday = RegExp(
      r'\b(?:(?:on|next|this)\s+)?(monday|mon|tuesday|tues|tue|wednesday|wed|thursday|thurs|thu|friday|fri|saturday|sat|sunday|sun)\b',
      caseSensitive: false,
    ).firstMatch(c.t);
    if (weekday != null) {
      c.t = '${c.t.substring(0, weekday.start)} ${c.t.substring(weekday.end)}';
      date = nextWd(wdIdx(weekday[1]!), today);
    }
  }
  if (date == null) {
    final monthFirst = RegExp(
      r'\b(january|jan|february|feb|march|mar|april|apr|may|june|jun|july|jul|august|aug|september|sept|sep|october|oct|november|nov|december|dec)\.?\s+(\d{1,2})(?:st|nd|rd|th)?\b',
      caseSensitive: false,
    ).firstMatch(c.t);
    if (monthFirst != null) {
      c.t = '${c.t.substring(0, monthFirst.start)} ${c.t.substring(monthFirst.end)}';
      date = mdKey(moIdx(monthFirst[1]!), int.parse(monthFirst[2]!));
    } else {
      final dayFirst = RegExp(
        r'\b(\d{1,2})(?:st|nd|rd|th)?\s+(?:of\s+)?(january|jan|february|feb|march|mar|april|apr|may|june|jun|july|jul|august|aug|september|sept|sep|october|oct|november|nov|december|dec)\b',
        caseSensitive: false,
      ).firstMatch(c.t);
      if (dayFirst != null) {
        c.t = '${c.t.substring(0, dayFirst.start)} ${c.t.substring(dayFirst.end)}';
        date = mdKey(moIdx(dayFirst[2]!), int.parse(dayFirst[1]!));
      }
    }
  }
  if (repWd != null && date == null) date = nextWd(repWd!, today, inclusive: true);

  var ti = c.t.replaceAll(RegExp(r'\s+'), ' ').trim();
  for (var i = 0; i < 2; i++) {
    ti = ti
        .replaceFirst(RegExp(r'^(?:on|at|by|for|from|in|to|the|this|next)\s+', caseSensitive: false), '')
        .replaceFirst(RegExp(r'\s+(?:on|at|by|for|from|to|in|this|next|every|the)$', caseSensitive: false), '')
        .trim();
  }
  final title = ti.isNotEmpty ? ti[0].toUpperCase() + ti.substring(1) : '';
  final hasT = start != null;
  type ??= hasT ? ItemType.event : ItemType.task;

  if (type == ItemType.event) {
    date ??= today;
    start ??= '09:00';
    end ??= hm(minOf(start!) + 60);
  }
  if (type == ItemType.reminder) {
    date ??= today;
    start ??= date == today ? hm((nowMin(now) + 30).ceil() ~/ 30 * 30) : '09:00';
  }
  if (type == ItemType.birthday) {
    date ??= today;
    repeat = kRepeatPresets['yearly'];
  }
  if (type == ItemType.task) {
    start = null;
    end = null;
  }

  return ParsedNL(
    type: type,
    title: title,
    date: date,
    start: start,
    end: end,
    repeat: repeat,
    pri: pri,
    valid: title.isNotEmpty,
    pure: title.isEmpty && date != null && !hasT && repeat == null,
  );
}

ParsedNL parseQuickTask(String raw, DateTime now) => parseNL('task $raw', now);
