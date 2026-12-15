part of 'voice_engine.dart';

/// A duration or range extracted from spoken time phrases that `parseNL`
/// does not model (countdowns, timers, "from 4 to 6").
class VoiceSpan {
  const VoiceSpan({
    this.minutes,
    this.start,
    this.end,
    this.startDate,
    this.untilDayEnd = false,
    this.relative = false,
  });

  /// A countdown: "in 5 minutes".
  final int? minutes;
  final String? start;
  final String? end;

  /// Date the countdown lands on when it crosses midnight.
  final String? startDate;

  /// "until midnight" / "until end of day".
  final bool untilDayEnd;

  /// True when the start came from "in N minutes" (relative to now).
  final bool relative;

  bool get hasRange => start != null && end != null;
  bool get isEmpty => minutes == null && start == null && end == null;
}

/// A number word run or a decimal number, then a duration unit. Matches expose
/// the amount as group 1 (words or digits) and the unit as group 2.
final RegExp kAmountRegex = () {
  final words = RegExp.escape(alternation(<String>{
    'zero', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine', 'ten',
    'eleven', 'twelve', 'thirteen', 'fourteen', 'fifteen', 'sixteen', 'seventeen', 'eighteen', 'nineteen',
    'twenty', 'thirty', 'forty', 'fifty', 'sixty', 'seventy', 'eighty', 'ninety', 'hundred',
  }));
  return RegExp(
    '($words(?:\\s+$words)*|\\d+(?:\\.\\d+)?)'
    r'\s*(seconds?|secs?|minutes?|mins?|hours?|hrs?|days?|weeks?)\b',
  );
}();

final RegExp _amountUnitOnly = RegExp(r'^(?:seconds?|secs?|minutes?|mins?|hours?|hrs?|days?|weeks?)$');

int _unitMinutes(String unit) {
  final u = unit.toLowerCase();
  if (u.startsWith('s')) return 0;
  if (u.startsWith('m')) return 1;
  if (u.startsWith('h')) return 60;
  if (u.startsWith('d')) return 1440;
  return 10080;
}

/// Minutes represented by an [kAmountRegex] match, or null when it does not
/// carry a unit.
int? spanAmount(RegExpMatch m) {
  final amount = m.group(1);
  final unit = m.group(2);
  if (amount == null || unit == null || !_amountUnitOnly.hasMatch(unit)) return null;
  final value = int.tryParse(amount) ?? double.tryParse(amount)?.round() ?? parseNumber(amount);
  if (value == null) return null;
  return value * _unitMinutes(unit);
}

String _remove(String text, int start, int end) =>
    text.replaceRange(start, end, ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

final RegExp _clockAmountRegex = () {
  final words = RegExp.escape(alternation(<String>{
    'zero', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine', 'ten',
    'eleven', 'twelve', 'thirteen', 'fourteen', 'fifteen', 'sixteen', 'seventeen', 'eighteen', 'nineteen',
    'twenty', 'thirty', 'forty', 'fifty', 'sixty', 'seventy', 'eighty', 'ninety', 'hundred',
  }));
  return RegExp(
    '($words(?:\\s+$words)*|\\d+(?:\\.\\d+)?)'
    r'\s*(seconds?|secs?|minutes?|mins?|hours?|hrs?)\b',
  );
}();

/// Pulls "for/in N minutes" (or bare "N minutes" at the end) out of a phrase
/// as a duration, so it does not leak into the title.
({int? minutes, String rest}) extractForMinutes(String text) {
  final re = RegExp(r'\b(?:for|in|within|after)\s+(?:an?\s+)?' + kAmountRegex.pattern);
  final m = re.firstMatch(text);
  if (m != null) {
    final mins = spanAmount(m);
    if (mins != null) return (minutes: mins, rest: _remove(text, m.start, m.end));
  }
  final bare = RegExp(r'\b' + _clockAmountRegex.pattern + r'\s*$').firstMatch(text);
  if (bare != null) {
    final mins = spanAmount(bare);
    if (mins != null) return (minutes: mins, rest: _remove(text, bare.start, bare.end));
  }
  return (minutes: null, rest: text);
}

/// All time information in one phrase: a relative countdown, a range, or a
/// single clock time. Everything that is not a time is left untouched so the
/// shared `parseNL` grammar and the title cleaner still see it.
VoiceSpan extractDuration(String text, DateTime now, {bool relativeFirst = false}) {
  final today = ymd(now);
  ({String date, String time}) shift(int minutes) {
    var tot = nowMin(now).ceil() + minutes;
    var k = today;
    if (tot >= 1440) {
      k = addKey(today, tot ~/ 1440);
      tot %= 1440;
    }
    return (date: k, time: hm(tot));
  }

  // 1. "for 20 minutes" is a length; "in 20 minutes" is a countdown.
  final forDur = RegExp(r'\bfor\s+(?:an?\s+)?' + kAmountRegex.pattern).firstMatch(text);
  if (forDur != null) {
    final mins = spanAmount(forDur);
    if (mins != null) return VoiceSpan(minutes: mins);
  }

  final rel = RegExp(r'\b(?:in|after|within)\s+(?:an?\s+)?' + kAmountRegex.pattern).firstMatch(text);
  if (rel != null) {
    final article = RegExp(r'\b(?:in|after|within)\s+an?\s').hasMatch(text.substring(rel.start, rel.end));
    final unit = rel.group(2);
    final mins = article && unit != null ? _unitMinutes(unit) : spanAmount(rel);
    if (mins != null) {
      final target = shift(mins);
      return VoiceSpan(minutes: mins, start: target.time, startDate: target.date, relative: true);
    }
  }

  // Handle dropped preposition in natural speech, e.g. "finish working 15 minutes".
  if (relativeFirst) {
    final bareRel = _clockAmountRegex.firstMatch(text);
    if (bareRel != null) {
      final mins = spanAmount(bareRel);
      if (mins != null && mins > 0) {
        final target = shift(mins);
        return VoiceSpan(minutes: mins, start: target.time, startDate: target.date, relative: true);
      }
    }
  }

  // 2. Ranges: "4 to 6 pm", "4-6pm", "between 3 and 5".
  final range = RegExp(
    r'\b(?:from|between)\s+(\d{1,2})(?::(\d{2}))?\s*(am|pm)?\s*(?:-|to|until|till|and)\s*(\d{1,2})(?::(\d{2}))?\s*(am|pm)\b',
  ).firstMatch(text);
  if (range != null) {
    final startMer = range[3] ?? range[6];
    final start = to24(range[1]!, range[2], startMer);
    final end = to24(range[4]!, range[5], range[6]);
    return VoiceSpan(start: start, end: end);
  }

  // 3. "until midnight" / "till 11".
  final until = RegExp(r'\b(?:until|till|til|by)\s+(midnight|noon|end of day|eod|(\d{1,2})(?::(\d{2}))?\s*(am|pm))\b').firstMatch(text);
  if (until != null) {
    final word = until[1]!.toLowerCase();
    late final String end;
    if (word == 'midnight') {
      end = '23:59';
    } else if (word == 'noon') {
      end = '12:00';
    } else if (word == 'end of day' || word == 'eod') {
      end = '17:00';
    } else {
      end = to24(until[2]!, until[3], until[4]);
    }
    return VoiceSpan(end: end, untilDayEnd: word == 'midnight' || word == 'end of day' || word == 'eod');
  }

  // 4. A bare clock time. With several, the one marked "at/by" wins, else the
  // first; the rest is handled by `parseNL` / the title cleaner.
  final clocks = RegExp(r'\b(?:(at|by|from)\s+)?(\d{1,2})(?::(\d{2}))?\s*(am|pm)\b').allMatches(text).toList();
  if (clocks.isNotEmpty) {
    final marked = clocks.firstWhere((m) => m[1] != null, orElse: () => clocks.first);
    return VoiceSpan(start: to24(marked[2]!, marked[3], marked[4]));
  }
  final atHour = RegExp(r'\bat\s+(\d{1,2})\b(?!\s*(?:st|nd|rd|th))').firstMatch(text);
  if (atHour != null) {
    var h = int.parse(atHour[1]!);
    if (h >= 1 && h <= 6) h += 12;
    return VoiceSpan(start: hm(h * 60));
  }
  final colon = RegExp(r'\b(\d{1,2}):(\d{2})\b').firstMatch(text);
  if (colon != null) return VoiceSpan(start: to24(colon[1]!, colon[2], null));
  if (RegExp(r'\bnoon\b').hasMatch(text)) return const VoiceSpan(start: '12:00');
  if (RegExp(r'\bmidnight\b').hasMatch(text)) return const VoiceSpan(start: '00:00');
  return const VoiceSpan();
}

/// Removes every clock/duration phrase from a title candidate.
String stripTimePhrases(String text) {
  var s = text;
  final patterns = <RegExp>[
    RegExp(r'\b(?:in|after|within|for)\s+(?:an?\s+)?' + kAmountRegex.pattern),
    RegExp(r'\b' + _clockAmountRegex.pattern),
    RegExp(r'\b(?:(?:from|between)\s+)?\d{1,2}(?::\d{2})?\s*(am|pm)?\s*(?:-|to|until|till|and)\s*\d{1,2}(?::\d{2})?\s*(am|pm)\b'),
    RegExp(r'\b(?:until|till|til|by)\s+(midnight|noon|end of day|eod|\d{1,2}(?::\d{2})?\s*(am|pm))\b'),
    RegExp(r'\b(?:at\s+)?\d{1,2}:\d{2}\s*(am|pm)?\b'),
    RegExp(r'\b(?:at|by)\s+\d{1,2}\s*(am|pm)\b'),
    RegExp(r'\b(?:at|by)\s+\d{1,2}\b(?!\s*(?:st|nd|rd|th))'),
    RegExp(r'\b\d{1,2}\s*(am|pm)\b'),
    RegExp(r'\b(?:noon|midnight|tonight|eod)\b'),
  ];
  for (final p in patterns) {
    s = s.replaceAll(p, ' ');
  }
  return s.replaceAll(RegExp(r'\s+'), ' ').trim();
}
