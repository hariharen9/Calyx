import 'dart:math' as math;

import 'voice_lexicon.dart';

// ---------------------------------------------------------------------------
// Normalization
// ---------------------------------------------------------------------------

const Map<String, String> _contractions = <String, String>{
  "i'm": 'i am',
  "i've": 'i have',
  "i'll": 'i will',
  "i'd": 'i would',
  "don't": 'do not',
  "doesn't": 'does not',
  "didn't": 'did not',
  "can't": 'cannot',
  'cannot': 'cannot',
  "won't": 'will not',
  "wouldn't": 'would not',
  "couldn't": 'could not',
  "shouldn't": 'should not',
  "isn't": 'is not',
  "aren't": 'are not',
  "wasn't": 'was not',
  "weren't": 'were not',
  "it's": 'it is',
  "that's": 'that is',
  "there's": 'there is',
  "let's": 'let us',
  "we're": 'we are',
  "they're": 'they are',
  "you're": 'you are',
  "he's": 'he is',
  "she's": 'she is',
  "what's": 'what is',
  "where's": 'where is',
};

/// Lowercases, strips punctuation that speech recognizers sprinkle in, removes
/// wake words and filler, and turns spoken times/numbers into digits so the
/// existing `parseNL` grammar can consume them.
String normalizeSpoken(String raw) {
  var s = raw.trim().toLowerCase();
  s = s.replaceAll('\u2019', "'").replaceAll('\u2018', "'");
  // Protect decimal points and clock colons from punctuation cleanup.
  s = s.replaceAllMapped(RegExp(r'(\d)\.(\d)'), (m) => '${m[1]}\u0001${m[2]}');
  s = s.replaceAllMapped(RegExp(r'(\d):(\d)'), (m) => '${m[1]}\u0002${m[2]}');
  s = s.replaceAll(RegExp(r'[.,;:!?()\[\]{}"“”…]'), ' ');
  s = s.replaceAll('\u0001', '.').replaceAll('\u0002', ':');
  s = s.replaceAll(RegExp(r'\s+'), ' ').trim();

  for (final entry in _contractions.entries) {
    s = s.replaceAll(RegExp(r'\b' + RegExp.escape(entry.key) + r'\b'), entry.value);
  }

  s = s.replaceAll(RegExp(r'\bthank you\b'), ' ');
  s = _stripFillers(s);
  s = _stripWakeWords(s);
  s = _stripFillers(s);
  s = _quarterAndHalf(s);
  s = _oclock(s);
  s = _convertNumberWords(s);
  s = _units(s);
  s = _periodOfDay(s);
  s = s.replaceAll(RegExp(r'\ba\s+m\b'), 'am');
  s = s.replaceAll(RegExp(r'\bp\s+m\b'), 'pm');
  s = _resolveCorrections(s);
  s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  return s;
}

/// Resolves natural self-corrections like "dentist at 4pm no wait 5pm" or
/// "call sam tomorrow actually friday" or "pay rent scratch that buy milk".
String _resolveCorrections(String input) {
  var s = input;
  for (final pivot in const <String>['scratch that', 'forget that', 'never mind that']) {
    final idx = s.lastIndexOf(pivot);
    if (idx >= 0) {
      final after = s.substring(idx + pivot.length).trim();
      if (after.isNotEmpty) s = after;
    }
  }

  final pivotRe = RegExp(r'\b(?:no wait|wait no|actually|i mean|make that|or rather)\b');
  for (var pass = 0; pass < 2; pass++) {
    final m = pivotRe.firstMatch(s);
    if (m == null) break;
    final left = s.substring(0, m.start).trim();
    final right = s.substring(m.end).trim();
    if (right.isEmpty) {
      s = left;
      continue;
    }
    if (left.isEmpty) {
      s = right;
      continue;
    }

    final timeOnly = RegExp(
      r'^(?:at\s+)?(?:\d{1,2}(?::\d{2})?\s*(?:am|pm)?|noon|midnight)$|^in\s+\d+\s*(?:m|min|mins|minute|minutes|h|hr|hrs|hour|hours)$',
    );
    final dayOnly = RegExp(
      r'^(?:today|tonight|tomorrow|tmrw|yesterday|(?:this|next)\s+(?:week|weekend|monday|tuesday|wednesday|thursday|friday|saturday|sunday)|monday|tuesday|wednesday|thursday|friday|saturday|sunday)$',
    );

    if (timeOnly.hasMatch(right)) {
      final cleanRight = right.startsWith('at ') || right.startsWith('in ') ? right : 'at $right';
      final leftTimeRe = RegExp(
        r'(?:\bat\s+\d{1,2}(?::\d{2})?\s*(?:am|pm)?\b|\bin\s+\d+\s*(?:m|min|mins|minute|minutes|h|hr|hrs|hour|hours)\b|\b\d{1,2}:\d{2}\s*(?:am|pm)?\b|\b\d{1,2}\s*(?:am|pm)\b)(?!.*(?:\bat\s+\d|\bin\s+\d|\d:\d|\d\s*(?:am|pm)))',
      );
      if (leftTimeRe.hasMatch(left)) {
        s = left.replaceFirst(leftTimeRe, cleanRight);
      } else {
        s = '$left $cleanRight';
      }
      continue;
    }

    if (dayOnly.hasMatch(right)) {
      final leftDayRe = RegExp(
        r'\b(?:today|tonight|tomorrow|tmrw|yesterday|(?:this|next)\s+(?:week|weekend|monday|tuesday|wednesday|thursday|friday|saturday|sunday)|monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b(?!.*\b(?:today|tonight|tomorrow|tmrw|yesterday|(?:this|next)\s+\w+|monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b)',
      );
      if (leftDayRe.hasMatch(left)) {
        s = left.replaceFirst(leftDayRe, right);
      } else {
        s = '$left $right';
      }
      continue;
    }

    s = '$left $right';
  }
  return s;
}

String _stripWakeWords(String input) {
  var s = input;
  for (var pass = 0; pass < 3; pass++) {
    var changed = false;
    for (final w in VoiceLexicon.wakeWords) {
      if (s == w) return '';
      if (s.startsWith('$w ')) {
        s = s.substring(w.length).trim();
        changed = true;
        break;
      }
    }
    if (!changed) break;
  }
  return s;
}

String _stripFillers(String s) {
  final out = <String>[];
  for (final token in s.split(' ')) {
    if (token.isEmpty) continue;
    if (VoiceLexicon.fillers.contains(token)) continue;
    out.add(token);
  }
  return out.join(' ');
}

const Set<String> _minuteWords = <String>{
  'oh',
  'zero',
  'five',
  'ten',
  'fifteen',
  'twenty',
  'twentyfive',
  'thirty',
  'thirtyfive',
  'forty',
  'fortyfive',
  'fifty',
  'fiftyfive',
};

String? _spellHour(String raw) {
  final n = int.tryParse(raw);
  if (n != null && n >= 1 && n <= 12) return '$n';
  const hours = <String>[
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
    'twelve',
  ];
  final idx = hours.indexOf(raw);
  return idx < 0 ? null : '${idx + 1}';
}

String _quarterAndHalf(String s) {
  const hourPattern = r'(\d{1,2}|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve)';
  s = s.replaceAllMapped(RegExp(r'\b(quarter|half)\s+(past|to)\s+' + hourPattern + r'\b'), (m) {
    final hour = int.tryParse(_spellHour(m[3]!) ?? '');
    if (hour == null) return m[0]!;
    if (m[2] == 'to') {
      final h = hour == 1 ? 12 : hour - 1;
      return '$h:${m[1] == 'quarter' ? '45' : '30'}';
    }
    return '$hour:${m[1] == 'quarter' ? '15' : '30'}';
  });
  return s;
}

String _oclock(String s) {
  return s.replaceAllMapped(
    RegExp(r"\b(\d{1,2}|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve)\s+o'?clock\b"),
    (m) => _spellHour(m[1]!) ?? m[0]!,
  );
}

const Map<String, int> _ones = <String, int>{
  'zero': 0,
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
  'fifty': 50,
  'sixty': 60,
  'seventy': 70,
  'eighty': 80,
  'ninety': 90,
};

bool _isNumberWord(String w) => _ones.containsKey(w) || _tens.containsKey(w) || w == 'hundred' || w == 'thousand';

int _numberValue(List<String> words) {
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

const Set<String> _numberUnits = <String>{
  'second',
  'seconds',
  'sec',
  'secs',
  'minute',
  'minutes',
  'min',
  'mins',
  'm',
  'hour',
  'hours',
  'hr',
  'hrs',
  'h',
  'day',
  'days',
  'week',
  'weeks',
  'month',
  'months',
  'year',
  'years',
  'dollar',
  'dollars',
  'buck',
  'bucks',
  'usd',
  'euro',
  'euros',
  'eur',
  'pound',
  'pounds',
  'gbp',
  'percent',
  'times',
};

const Set<String> _numberCues = <String>{
  'at',
  'by',
  'in',
  'for',
  'every',
  'after',
  'before',
  'spent',
  'paid',
  'cost',
  'costs',
  'costing',
  'about',
  'around',
  'until',
  'till',
  'from',
  'wake',
  'than',
};

String _convertNumberWords(String s) {
  final tokens = s.split(' ');
  final out = <String>[];
  var i = 0;
  while (i < tokens.length) {
    final token = tokens[i];
    if (!_isNumberWord(token)) {
      out.add(token);
      i++;
      continue;
    }
    var j = i;
    final seq = <String>[];
    while (j < tokens.length && _isNumberWord(tokens[j])) {
      seq.add(tokens[j]);
      j++;
    }
    final next = j < tokens.length ? tokens[j] : '';
    final prev = out.isNotEmpty ? out.last : '';

    // "four thirty" -> 4:30, "four oh five" -> 4:05.
    final first = _ones[seq.first];
    if (seq.length == 2 && first != null && first >= 1 && first <= 12 && _minuteWords.contains(seq[1])) {
      final minute = _numberValue(<String>[seq[1]]);
      out.add('$first:${minute.toString().padLeft(2, '0')}');
      i = j;
      continue;
    }
    if (seq.length == 3 &&
        first != null &&
        first >= 1 &&
        first <= 12 &&
        (seq[1] == 'oh' || seq[1] == 'zero') &&
        _ones.containsKey(seq[2]) &&
        _ones[seq[2]]! < 10) {
      out.add('$first:0${_ones[seq[2]]}');
      i = j;
      continue;
    }

    final followedByUnit = _numberUnits.contains(next) || next == 'am' || next == 'pm';
    final afterCue = _numberCues.contains(prev);
    if (followedByUnit || afterCue) {
      out.add('${_numberValue(seq)}');
    } else {
      out.addAll(seq);
    }
    i = j;
  }
  return out.join(' ');
}

String _units(String s) {
  s = s.replaceAll(RegExp(r'\bhalf an hour\b'), '30 minutes');
  s = s.replaceAll(RegExp(r'\ban hour and a half\b'), '90 minutes');
  s = s.replaceAll(RegExp(r'\bone and a half hours?\b'), '90 minutes');
  s = s.replaceAll(RegExp(r'\bquarter of an hour\b'), '15 minutes');
  s = s.replaceAll(RegExp(r'\bthree quarters of an hour\b'), '45 minutes');
  s = s.replaceAll(RegExp(r'\ban hour\b'), '60 minutes');
  s = s.replaceAll(RegExp(r'\ba couple of\b'), '2');
  s = s.replaceAll(RegExp(r'\bcouple of\b'), '2');
  s = s.replaceAll(RegExp(r'\ba few\b'), '3');
  s = s.replaceAll(RegExp(r'\bmidday\b'), 'noon');
  return s;
}

String _periodOfDay(String s) {
  s = s.replaceAllMapped(
    RegExp(r'\b(\d{1,2}(?::\d{2})?)\s+(?:in\s+the\s+|at\s+)?(morning|afternoon|evening|night)\b'),
    (m) {
      final period = m[2]!;
      final time = m[1]!;
      final suffix = period == 'morning' ? 'am' : (period == 'night' && time == '12' ? 'am' : 'pm');
      return '$time $suffix';
    },
  );
  s = s.replaceAllMapped(
    RegExp(r'\b(morning|afternoon|evening|night)\s+at\s+(\d{1,2}(?::\d{2})?)\b'),
    (m) {
      final period = m[1]!;
      final time = m[2]!;
      final suffix = period == 'morning' ? 'am' : (period == 'night' && time == '12' ? 'am' : 'pm');
      return '$time $suffix';
    },
  );
  s = s.replaceAllMapped(
    RegExp(r'\btonight\s+at\s+(\d{1,2}(?::\d{2})?)\b'),
    (m) {
      final time = m[1]!;
      final hour = int.tryParse(time.split(':').first) ?? 0;
      if (hour > 0 && hour < 12) return '$time pm';
      return time;
    },
  );
  return s;
}

// ---------------------------------------------------------------------------
// Titles, commands and costs
// ---------------------------------------------------------------------------

const Set<String> _trailingFillers = <String>{
  'please',
  'thanks',
  'thank you',
  'for me',
  'will you',
  'okay',
  'ok',
};

/// Strips request verbs and trailing politeness from a title, then capitalizes
/// it. Returns [fallback] when nothing meaningful remains.
String cleanTitle(String raw, {String fallback = ''}) {
  var s = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
  final cues = VoiceLexicon.requestVerbs.toList()..sort((a, b) => b.length.compareTo(a.length));
  for (var pass = 0; pass < 4; pass++) {
    var changed = false;
    for (final cue in cues) {
      final lower = s.toLowerCase();
      if (lower == cue) {
        s = '';
        changed = true;
        break;
      }
      if (lower.startsWith('$cue ')) {
        s = s.substring(cue.length).trim();
        changed = true;
        break;
      }
    }
    if (!changed) break;
  }
  for (final cue in _trailingFillers.toList()..sort((a, b) => b.length.compareTo(a.length))) {
    if (s.toLowerCase().endsWith(' $cue')) {
      s = s.substring(0, s.length - cue.length - 1).trim();
    }
  }
  s = s.replaceFirst(RegExp(r'^(?:to|that|about|for)\s+', caseSensitive: false), '').trim();
  s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  s = s.replaceAll(RegExp(r'^[,.;:!?]+|[,.;:!?]+$'), '').trim();
  if (s.isEmpty) return fallback;
  return s[0].toUpperCase() + s.substring(1);
}

/// Removes a phrase from the front of [text], optionally followed by "to".
String stripPrefix(String text, String phrase) {
  final lower = text.toLowerCase();
  final p = phrase.toLowerCase();
  if (lower == p) return '';
  if (lower.startsWith('$p ')) return text.substring(phrase.length).trim();
  return text;
}

String stripPrefixes(String text, Iterable<String> phrases) {
  var s = text;
  final sorted = phrases.toList()..sort((a, b) => b.length.compareTo(a.length));
  for (var pass = 0; pass < 3; pass++) {
    var changed = false;
    for (final phrase in sorted) {
      final before = s;
      s = stripPrefix(s, phrase);
      if (s != before) {
        changed = true;
        break;
      }
    }
    if (!changed) break;
  }
  return s.trim();
}

bool hasCue(String text, Set<String> cues) {
  for (final cue in cues) {
    if (RegExp(r'\b' + RegExp.escape(cue) + r'\b').hasMatch(text)) return true;
  }
  return false;
}

String? findCue(String text, Set<String> cues) {
  for (final cue in cues) {
    if (RegExp(r'\b' + RegExp.escape(cue) + r'\b').hasMatch(text)) return cue;
  }
  return null;
}

/// Pulls a cost out of a transcript. Only call this for log intents so
/// "for 25 minutes" never becomes a price.
({double? cost, String rest}) extractCost(String text) {
  final patterns = <RegExp>[
    RegExp(
      r'\b(?:cost|costs|cost me|costing|spent|paid|price was|price|was|for)\s+\$?\s*(\d+(?:\.\d+)?)\s*(?:dollars?|bucks?|usd|euros?|eur|pounds?|gbp)?\b',
    ),
    RegExp(r'\$\s*(\d+(?:\.\d+)?)'),
    RegExp(r'\b(\d+(?:\.\d+)?)\s*(?:dollars?|bucks?|usd|euros?|eur|pounds?|gbp)\b'),
  ];
  for (final pattern in patterns) {
    final match = pattern.firstMatch(text);
    if (match == null) continue;
    final after = text.substring(match.end).trimLeft();
    if (RegExp(r'^(?:seconds?|minutes?|mins?|hours?|hrs?|days?|weeks?|months?|years?)\b').hasMatch(after)) {
      continue;
    }
    final value = double.tryParse(match[1] ?? '');
    if (value == null) continue;
    final rest = text.replaceRange(match.start, match.end, ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    return (cost: value, rest: rest);
  }
  return (cost: null, rest: text);
}

/// Derives a log name from a spoken sentence such as
/// "I got a haircut today" -> "Haircut".
String logNameFrom(String text) {
  text = stripPrefixes(text, VoiceLexicon.logVerbs);
  text = stripPrefixes(text, <String>[
    'log that',
    'log',
    'track that',
    'track',
    'record that',
    'record',
    'i just',
    'i',
    'another',
  ]);
  final kept = <String>[];
  for (final token in text.split(' ')) {
    if (token.isEmpty) continue;
    if (VoiceLexicon.logStopWords.contains(token)) continue;
    if (const <String>{
      'cost',
      'costs',
      'costing',
      'spent',
      'paid',
      'dollars',
      'dollar',
      'bucks',
      'euros',
      'pounds',
      'on',
      'at',
      'to',
      'for',
      'of',
      'up',
    }.contains(token)) {
      continue;
    }
    kept.add(token);
  }
  return cleanTitle(kept.join(' '));
}

// ---------------------------------------------------------------------------
// Fuzzy matching
// ---------------------------------------------------------------------------

const Set<String> _matchStop = <String>{
  'a',
  'an',
  'the',
  'my',
  'your',
  'his',
  'her',
  'our',
  'their',
  'to',
  'for',
  'of',
  'on',
  'at',
  'in',
  'with',
  'and',
  'or',
  'i',
  'im',
  'it',
  'that',
  'this',
  'just',
  'please',
  'appointment',
  'appt',
  'visit',
  'call',
};

String matchKey(String raw) => raw
    .toLowerCase()
    .replaceAll(RegExp(r"['’]"), '')
    .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
    .split(' ')
    .where((t) => t.isNotEmpty && !_matchStop.contains(t))
    .map(_singular)
    .join(' ')
    .trim();

String _singular(String word) {
  if (word.length <= 3) return word;
  if (word.endsWith('ies') && word.length > 4) return '${word.substring(0, word.length - 3)}y';
  if (word.endsWith('ches') || word.endsWith('shes') || word.endsWith('xes') || word.endsWith('zes')) {
    return word.substring(0, word.length - 2);
  }
  if (word.endsWith('ss') || word.endsWith('us') || word.endsWith('is')) return word;
  if (word.endsWith('s')) return word.substring(0, word.length - 1);
  return word;
}

int levenshtein(String a, String b) {
  if (a == b) return 0;
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;
  var prev = List<int>.generate(b.length + 1, (i) => i);
  var curr = List<int>.filled(b.length + 1, 0);
  for (var i = 0; i < a.length; i++) {
    curr[0] = i + 1;
    for (var j = 0; j < b.length; j++) {
      final cost = a.codeUnitAt(i) == b.codeUnitAt(j) ? 0 : 1;
      final insert = curr[j] + 1;
      final delete = prev[j + 1] + 1;
      final substitute = prev[j] + cost;
      curr[j + 1] = math.min(math.min(insert, delete), substitute);
    }
    final swap = prev;
    prev = curr;
    curr = swap;
  }
  return prev[b.length];
}

/// 0..1 similarity with token overlap for word order changes and Levenshtein
/// for speech-recognition slips ("hair cut" ↔ "haircut").
double similarity(String a, String b) {
  final ka = matchKey(a);
  final kb = matchKey(b);
  if (ka.isEmpty || kb.isEmpty) return 0;
  if (ka == kb) return 1;
  if (ka.contains(kb) || kb.contains(ka)) {
    final shorter = math.min(ka.length, kb.length);
    final longer = math.max(ka.length, kb.length);
    return .85 + .15 * (shorter / longer);
  }
  final ta = ka.split(' ').toSet();
  final tb = kb.split(' ').toSet();
  var overlap = 0;
  for (final t in ta) {
    if (tb.contains(t)) overlap++;
  }
  final token = overlap / math.max(ta.length, tb.length);
  final lev = 1 - levenshtein(ka, kb) / math.max(ka.length, kb.length);
  return math.max(token, lev);
}

/// Splits a spoken utterance into multiple captures when the user explicitly
/// sequences them ("add milk and then call mom") or chains two imperatives
/// ("buy milk and pay rent").
List<String> splitUtterances(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return const <String>[];
  final explicit = RegExp(r'\b(?:and then|then|and also|also|plus|and add)\b');
  final pieces = trimmed
      .split(explicit)
      .map((p) => p.trim())
      .where((p) => p.length > 2)
      .toList();
  if (pieces.length > 1) return pieces;

  final idx = trimmed.indexOf(' and ');
  if (idx > 0) {
    final left = trimmed.substring(0, idx).trim();
    final right = trimmed.substring(idx + 5).trim();
    if (_looksImperative(left) && _looksImperative(right)) return <String>[left, right];
  }
  return <String>[trimmed];
}

const Set<String> _imperativeStarts = <String>{
  'add',
  'buy',
  'call',
  'pay',
  'send',
  'book',
  'remind',
  'log',
  'track',
  'record',
  'schedule',
  'create',
  'make',
  'set',
  'get',
  'take',
  'finish',
  'clean',
  'wash',
  'water',
  'email',
  'text',
  'submit',
  'order',
  'renew',
  'pick',
  'bring',
  'put',
  'do',
  'delete',
  'remove',
  'complete',
  'mark',
  'message',
  'fill',
  'change',
  'replace',
  'return',
  'cancel',
  'plan',
};

bool _looksImperative(String s) {
  final first = s.split(' ').first;
  return _imperativeStarts.contains(first);
}
