import '../time/date_utils.dart';
import '../time/formatters.dart';
import 'parse_nl.dart';
import 'tz_table.dart';

/// Calculator / date / time-zone answer card, as returned by `tryMath()`.
class MathResult {
  const MathResult({required this.big, required this.small, this.date});

  /// `+`, `-`, `*`, `/`, `%` and parentheses, per the mock's calculator.
  final String big;
  final String small;
  final String? date;
}

/// Arithmetic evaluation for the command bar (the mock only ships the
/// date/zone cards; this keeps the calculator available without changing any
/// card, as required by PLAN.md section 3.F).
MathResult? _calc(String q) {
  if (!RegExp(r'^[\d\s()+\-*/%.]+$').hasMatch(q) || !RegExp(r'[-+*/%]').hasMatch(q)) return null;
  try {
    final value = _evaluate(q.replaceAll(' ', ''));
    if (value == null) return null;
    final big = value == value.roundToDouble() && value.abs() < 1e15
        ? value.round().toString()
        : value.toStringAsFixed(4).replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
    return MathResult(big: big, small: q);
  } on FormatException {
    return null;
  }
}

class _P {
  _P(this.s);
  final String s;
  int i = 0;

  double parse() {
    final v = expr();
    if (i != s.length) throw const FormatException('trailing');
    return v;
  }

  double expr() {
    var v = term();
    while (i < s.length && (s[i] == '+' || s[i] == '-')) {
      final op = s[i++];
      final r = term();
      v = op == '+' ? v + r : v - r;
    }
    return v;
  }

  double term() {
    var v = factor();
    while (i < s.length && (s[i] == '*' || s[i] == '/' || s[i] == '%')) {
      final op = s[i++];
      final r = factor();
      if (op == '*') {
        v *= r;
      } else if (op == '/') {
        v /= r;
      } else {
        v %= r;
      }
    }
    return v;
  }

  double factor() {
    if (s[i] == '-' || s[i] == '+') {
      final neg = s[i++] == '-';
      final v = factor();
      return neg ? -v : v;
    }
    if (s[i] == '(') {
      i++;
      final v = expr();
      if (i >= s.length || s[i] != ')') throw const FormatException('paren');
      i++;
      return v;
    }
    final start = i;
    while (i < s.length && (RegExp(r'\d').hasMatch(s[i]) || s[i] == '.')) {
      i++;
    }
    if (start == i) throw const FormatException('number');
    return double.parse(s.substring(start, i));
  }
}

double? _evaluate(String s) {
  try {
    return _P(s).parse();
  } on FormatException {
    return null;
  }
}

/// Port of `tryMath(raw)` evaluated at [now].
MathResult? tryMath(String raw, DateTime now, {String hour = '24h'}) {
  final q = raw.trim();
  final t = ymd(now);
  final calc = _calc(q);
  if (calc != null) return calc;

  var m = RegExp(r'^(?:how many\s+)?days?\s+(until|till|to|since|from)\s+(.+)$', caseSensitive: false).firstMatch(q);
  if (m != null) {
    final p = parseNL(m[2]!, now);
    if (p.date != null) {
      final n = diffD(t, p.date!);
      final since = RegExp('since|from', caseSensitive: false).hasMatch(m[1]!);
      final v = since ? -n : n;
      final abs = v.abs();
      final big = '$abs ${abs == 1 ? 'day' : 'days'}';
      String small;
      if (since) {
        small = v >= 0 ? 'since ${longDate(p.date!)}' : 'until ${longDate(p.date!)}';
      } else {
        small = v >= 0 ? 'until ${longDate(p.date!)}' : 'since ${longDate(p.date!)}';
      }
      return MathResult(big: big, small: small, date: p.date);
    }
  }

  m = RegExp(r'^(\d+)\s*(day|week|month|year)s?\s+(from|after)\s+(.+)$', caseSensitive: false).firstMatch(q);
  if (m != null) {
    final base = RegExp(r'^(today|now)$', caseSensitive: false).hasMatch(m[4]!.trim())
        ? ParsedNL(date: t)
        : parseNL(m[4]!, now);
    if (base.date != null) {
      final n = int.parse(m[1]!);
      final u = m[2]!.toLowerCase();
      final r = u == 'day'
          ? addKey(base.date!, n)
          : u == 'week'
              ? addKey(base.date!, n * 7)
              : addMonthsKey(base.date!, u == 'month' ? n : n * 12);
      return MathResult(big: longDate(r), small: '$n $u${n > 1 ? 's' : ''} from ${base.date == t ? 'today' : longDate(base.date!)}', date: r);
    }
  }

  m = RegExp(r'^(\d+)\s*(day|week|month|year)s?\s+(ago|before)(?:\s+(?:today|now))?$', caseSensitive: false).firstMatch(q);
  if (m != null) {
    final n = int.parse(m[1]!);
    final u = m[2]!.toLowerCase();
    final r = u == 'day'
        ? addKey(t, -n)
        : u == 'week'
            ? addKey(t, -n * 7)
            : addMonthsKey(t, -(u == 'month' ? n : n * 12));
    return MathResult(big: longDate(r), small: '$n $u${n > 1 ? 's' : ''} ago', date: r);
  }

  m = RegExp(
          r'^(\d{1,2})(?::(\d{2}))?\s*(am|pm)?\s*(ist|utc|gmt|est|edt|pst|pdt|cet|cest|jst|sgt|aest|aedt|gst|bst)\s+(?:in|to)\s+([a-z ]+?)\s*$',
          caseSensitive: false)
      .firstMatch(q);
  if (m != null) {
    final dst = kCityOffsets[m[5]!.toLowerCase()];
    if (dst != null) {
      final src = kTzOffsets[m[4]!.toLowerCase()]!;
      final srcTime = to24(m[1]!, m[2], m[3]);
      final tot = minOf(srcTime) - src + dst;
      final sh = (tot / 1440).floor();
      final tt = ((tot % 1440) + 1440) % 1440;
      return MathResult(
        big: fmtT(hm(tt), hour: hour),
        small: '${fmtT(srcTime, hour: hour)} ${m[4]!.toUpperCase()} is this time in ${titleCase(m[5]!)}'
            '${sh > 0 ? ' (next day)' : sh < 0 ? ' (previous day)' : ''}',
      );
    }
  }

  m = RegExp(r'^(?:time|now)\s+in\s+([a-z ]+?)\s*$', caseSensitive: false).firstMatch(q);
  if (m != null) {
    final dst = kCityOffsets[m[1]!.toLowerCase()];
    if (dst != null) {
      final tot = nowMin(now).floor() - 330 + dst;
      final sh = (tot / 1440).floor();
      final tt = ((tot % 1440) + 1440) % 1440;
      return MathResult(
        big: fmtT(hm(tt), hour: hour),
        small: 'Right now in ${titleCase(m[1]!)}${sh > 0 ? ' (tomorrow)' : sh < 0 ? ' (yesterday)' : ''}',
      );
    }
  }
  return null;
}
