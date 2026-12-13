/// Number words, spoken times ("four thirty", "quarter past six"), and spoken
/// durations. Speech recognizers emit both digits and words, sometimes in the
/// same sentence, so every helper here accepts either form.
part of 'voice_engine.dart';


const Map<String, int> _ones = <String, int>{
  'zero': 0,
  'oh': 0,
  'one': 1,
  'two': 2,
  'three': 3,
  'four': 4,
  'five': 5,
  'six': 6,
  'seven': 7,
  'eight': 8,
  'nine': 9,
  'ten': 10,
  'eleven': 11,
  'twelve': 12,
  'thirteen': 13,
  'fourteen': 14,
  'fifteen': 15,
  'sixteen': 16,
  'seventeen': 17,
  'eighteen': 18,
  'nineteen': 19,
};

const Map<String, int> _tens = <String, int>{
  'twenty': 20,
  'thirty': 30,
  'forty': 40,
  'fourty': 40,
  'fifty': 50,
  'sixty': 60,
  'seventy': 70,
  'eighty': 80,
  'ninety': 90,
};

/// The twelve hour names used by clock phrases.
const List<String> kHourWords = <String>[
  'twelve',
  'one',
  'two',
  'three',
  'four',
  'five',
  'six',
  'seven',
  'eight',
  'nine',
  'ten',
  'eleven',
];

bool isNumberWord(String w) =>
    _ones.containsKey(w) || _tens.containsKey(w) || w == 'hundred' || w == 'thousand';

bool isSmallNumberWord(String w) => _ones.containsKey(w) && _ones[w]! <= 12;

/// Adds a run of number words: "twenty five" → 25, "one hundred twenty" → 120.
int numberValue(List<String> words) {
  var total = 0;
  var current = 0;
  for (final w in words) {
    if (_ones.containsKey(w)) {
      current += _ones[w]!;
    } else if (_tens.containsKey(w)) {
      current += _tens[w]!;
    } else if (w == 'hundred') {
      current = (current == 0 ? 1 : current) * 100;
    } else if (w == 'thousand') {
      total += (current == 0 ? 1 : current) * 1000;
      current = 0;
    }
  }
  return total + current;
}

/// Parses a token that is either digits or a number word sequence.
int? parseNumber(String raw) {
  final t = raw.trim();
  if (t.isEmpty) return null;
  final direct = int.tryParse(t);
  if (direct != null) return direct;
  final words = t.split(' ').where((w) => w.isNotEmpty).toList();
  if (words.isNotEmpty && words.every(isNumberWord)) return numberValue(words);
  return null;
}

/// Alternatives joined for use in a regular expression, longest first so
/// "three quarters" wins over "quarter".
String alternation(Iterable<String> values) {
  final sorted = values.toList()..sort((a, b) => b.length.compareTo(a.length));
  return sorted.map(RegExp.escape).join('|');
}

/// Matches a run of number words (digits are handled separately).
String get kNumberWordPattern =>
    '(?:(?:${alternation(<String>{..._ones.keys, ..._tens.keys, 'hundred'})})(?:\\s+|\\z))+';

/// "four thirty" → "4:30"; "four oh five" → "4:05"; "nine" → "9:00".
String? clockFromWords(String hourWord, String? minutes) {
  final h = parseNumber(hourWord);
  if (h == null || h < 1 || h > 12) return null;
  final mm = minutes == null ? 0 : numberValue(minutes.split(' '));
  if (mm < 0 || mm > 59) return null;
  return '$h:${mm.toString().padLeft(2, '0')}';
}

/// "quarter past six" → "6:15"; "quarter to seven" → "6:45".
String? quarterHour(String fraction, String direction, String hourWord) {
  final hour = parseNumber(hourWord);
  if (hour == null) return null;
  final part = fraction == 'three quarters' ? 45 : (fraction == 'quarter' ? 15 : 30);
  if (direction == 'to') {
    final h = hour == 1 ? 12 : hour - 1;
    return '$h:${60 - part}';
  }
  return '$hour:${part.toString().padLeft(2, '0')}';
}

/// Applies am/pm to a clock string. Returns `HH:mm`.
String applyMeridiem(String hhmm, String? meridiem) {
  if (meridiem == null) return hhmm;
  final parts = hhmm.split(':');
  var hh = int.tryParse(parts[0]);
  final mm = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
  if (hh == null) return hhmm;
  if (meridiem == 'pm' && hh < 12) hh += 12;
  if (meridiem == 'am' && hh == 12) hh = 0;
  return '${hh.toString().padLeft(2, '0')}:${mm.toString().padLeft(2, '0')}';
}
