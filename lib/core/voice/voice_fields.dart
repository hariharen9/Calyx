part of 'voice_engine.dart';

const Map<String, String> _priLabels = <String, String>{'high': 'High priority', 'med': 'Medium priority', 'low': 'Low priority'};

/// "high priority" / "urgent" / "make it high" → priority, removed from text.
({String? pri, String rest}) extractPriority(String text) {
  var s = text;
  String? pri;
  final patterns = <RegExp, String Function(String)>{
    RegExp(r'\b(?:(?:high|medium|med|low|normal|urgent)\s+(?:priority|importance))\b'): (m) => m,
    RegExp(r'\bpriority\s+(high|medium|med|low|normal|urgent)\b'): (m) => m,
    RegExp(r'\b(make|set)\s+(?:it\s+)?(high|medium|med|low|normal|urgent)(?:\s+priority)?\b'): (m) => m,
    RegExp(r'\b(urgent|asap|important|critical)\b'): (m) => m,
    RegExp(r'\b(whenever|someday)\b'): (m) => 'low',
  };
  for (final entry in patterns.entries) {
    final m = entry.key.firstMatch(s);
    if (m == null) continue;
    final matched = entry.value(m[0]!).toLowerCase();
    final value = parsePriorityWord(matched);
    if (value == null) continue;
    pri ??= value;
    s = _remove(s, m.start, m.end);
    break;
  }
  return (pri: pri, rest: s);
}

String? parsePriorityWord(String raw) {
  final s = raw.toLowerCase();
  if (s.contains('urgent') || s.contains('high') || s.contains('important') || s.contains('critical') || s.contains('asap')) {
    return 'high';
  }
  if (s.contains('low') || s.contains('whenever') || s.contains('someday')) return 'low';
  if (s.contains('medium') || s.contains('med') || s.contains('normal')) return 'med';
  return null;
}

String priorityLabel(String? pri) => _priLabels[pri] ?? '';

/// "with sam at the cafe", "@cafe" → location, removed from text.
({String? loc, String rest}) extractLocation(String text) {
  var s = text;
  final at = RegExp(r'\s@([^\s,]+)').firstMatch(s);
  if (at != null) {
    final loc = at[1]!.trim();
    s = _remove(s, at.start, at.end);
    return (loc: loc.isEmpty ? null : _titleCase(loc), rest: s);
  }
  // "lunch with sam at the cafe tomorrow at 12": prefer the place that follows
  // a person, and never mistake a time for a place.
  final withPlace = RegExp(
    r"\bwith\s+([a-z][a-z .' -]{1,30}?)\s+(?:at|in)\s+(?:the\s+)?([a-z0-9][a-z0-9 ' -]{1,28}?)(?=\s+(?:at|on|tomorrow|today|tonight|next|this|for|from|by)\b|$)",
  ).firstMatch(s);
  if (withPlace != null && !_looksLikeTimeWord(withPlace[2]!)) {
    final place = withPlace[2]!.trim();
    if (place.split(' ').length <= 4 && !RegExp(r'^(?:home|work|noon|midnight|eod)$').hasMatch(place)) {
      s = _remove(s, withPlace.start + withPlace[0]!.indexOf(' at ', 5) + 1, withPlace.end).trim();
      return (loc: _titleCase(place), rest: s);
    }
  }
  final withAt = RegExp(r"\b(?:at|in)\s+(?:the\s+)?(?!\d)([a-z][a-z0-9 ' -]{0,27}?)(?=\s+(?:at|on|tomorrow|today|tonight|next|this|for|from|with|by)\b|$)")
      .firstMatch(s);
  if (withAt != null && !_looksLikeTimeWord(withAt[1]!)) {
    final loc = withAt[1]!.trim();
    if (loc.split(' ').length <= 4 && !RegExp(r'^(?:home|work|noon|midnight|eod)$').hasMatch(loc)) {
      s = _remove(s, withAt.start, withAt.end);
      return (loc: _titleCase(loc), rest: s);
    }
  }
  return (loc: null, rest: s);
}

bool _looksLikeTimeWord(String s) =>
    RegExp(r'\d|\b(?:noon|midnight|today|tomorrow|tonight|morning|afternoon|evening|night|monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b')
        .hasMatch(s);

String _titleCase(String s) => s
    .split(' ')
    .map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1))
    .join(' ');

/// Subtasks: with steps buy milk, call sam / 	hen buy milk and call sam.
({String command, String rest, List<String> steps}) extractSubtask(String text) {
  final withSteps = RegExp(r'\b(?:with|using)\s+(?:these\s+|the\s+)?(?:steps?|subtasks?|checklist)\s*:?\s+(.+)$').firstMatch(text);
  if (withSteps != null) {
    final body = withSteps[1]!;
    final steps = _splitList(body);
    final command = _remove(text, withSteps.start - (withSteps[0]!.length - body.length), text.length);
    return (command: command, rest: steps.isEmpty ? '' : steps.join(', '), steps: steps);
  }
  final withThen = RegExp(r'\b(?:with|then|followed by|and then)\s+(?:steps?\s+)?(.+)$').firstMatch(text);
  if (withThen != null &&
      RegExp(r'\b(?:buy|call|email|send|order|pick|book|pay|clean|write|read|check|get|prepare)\b').hasMatch(withThen[1]!)) {
    final steps = _splitList(withThen[1]!);
    final command = text.substring(0, withThen.start).trim();
    if (command.isNotEmpty && steps.isNotEmpty) return (command: command, rest: withThen[1]!, steps: steps);
  }
  return (command: text, rest: '', steps: const <String>[]);
}

List<String> _splitList(String body) => body
    .split(RegExp(r'\s*(?:,|\band\b|\bthen\b|\+|;)\s*'))
    .map((s) => cleanTitle(s))
    .where((s) => s.isNotEmpty && s.length > 1)
    .toList();

/// Splits `add step X to <task>` into the task phrase and the step.
({String command, String step})? _subtaskSplit(String text) {
  final m = RegExp(r'^(?:add|append)\s+(?:a\s+)?(?:subtask|step|checklist item)\s+(.+?)\s+to\s+(?:the\s+)?(.+)$').firstMatch(text);
  if (m != null) return (command: m[2]!, step: cleanTitle(m[1]!));
  final m2 = RegExp(r'^add\s+(.+?)\s+(?:as\s+a\s+)?(?:subtask|step)\s+(?:to|on)\s+(?:the\s+)?(.+)$').firstMatch(text);
  if (m2 != null) return (command: m2[2]!, step: cleanTitle(m2[1]!));
  return null;
}

/// Cleans a spoken title: removes command scaffolding, keeps the user's words.
String _cleanSpokenTitle(String raw, {String fallback = ''}) {
  var s = stripCommandScaffolding(raw);
  s = stripTimePhrases(s);
  s = s.replaceAll(RegExp(r'\b(?:please|thanks|thank you|for me|right now|asap|today|tonight|tomorrow)\b'), ' ');
  s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  s = s.replaceAll(RegExp(r'^(?:to|that|about|for|on|at|is|is a|is an)\s+'), '').trim();
  return cleanTitle(s, fallback: fallback);
}

/// Removes leading request scaffolding that never belongs in a title.
String stripCommandScaffolding(String text) {
  var s = text.trim();
  // Infinitives left before an earlier phrase: "in 5 mins to cook" → "cook".
  s = s.replaceFirst(RegExp(r'^(?:to|that|about|and then)\s+', caseSensitive: false), '');
  const prefixes = <String>[
    'hey calyx',
    'please',
    'could you',
    'can you',
    'would you',
    'will you',
    'i need you to',
    'i want you to',
    'i want to',
    'i need to',
    'i have to',
    'i got to',
    'i gotta',
    'gotta',
    'need to',
    'have to',
    'i should',
    'i must',
    'let me',
    'remind me to',
    'remind me about',
    'remind me that',
    'remind me for',
    'remind me',
    'reminder to',
    'reminder for',
    'reminder',
    'remember to',
    'remember',
    'alert me to',
    'alert me about',
    'alert me',
    'notify me to',
    'notify me about',
    'notify me',
    'ping me to',
    'ping me about',
    'ping me',
    'don\'t forget to',
    'do not forget to',
    'don\'t forget',
    'do not forget',
    'make sure to',
    'make sure i',
    'set a reminder to',
    'set a reminder for',
    'set a reminder',
    'set reminder to',
    'set reminder',
    'set an alarm for',
    'set an alarm to',
    'set an alarm at',
    'set an alarm',
    'set alarm for',
    'set alarm to',
    'set alarm at',
    'set alarm',
    'wake me up to',
    'wake me up for',
    'wake me up at',
    'wake me up',
    'wake me at',
    'wake me for',
    'wake me to',
    'wake me',
    'wake up for',
    'wake up at',
    'wake up',
    'loud alarm for',
    'loud alarm at',
    'loud alarm',
    'loud reminder for',
    'loud reminder',
    'alarm for',
    'alarm at',
    'alarm to',
    'alarm',
    'schedule a',
    'schedule an',
    'schedule',
    'book a',
    'book an',
    'book',
    'put on my calendar',
    'add to my calendar',
    'put in my calendar',
    'add a',
    'add an',
    'add',
    'create a',
    'create an',
    'create',
    'make a',
    'make an',
    'make',
    'new',
    'task to',
    'task for',
    'task',
    'todo',
    'to do',
    'to-do',
    'event to',
    'event for',
    'event',
    'countdown to',
    'countdown for',
    'countdown',
    'count down to',
    'count down',
    'days left until',
    'days left till',
    'days until',
    'days till',
    'how many days until',
    'how long until',
    'birthday for',
    'birthday of',
    'birthday',
    'bday',
    'b-day',
    'log that i',
    'log that',
    'log a',
    'log an',
    'log',
    'track that i',
    'track that',
    'track',
    'record that i',
    'record that',
    'record',
    'that i',
    'i just',
    'i',
    'we',
    'set up',
    'dont forget to',
  ];
  final sorted = prefixes.toList()..sort((a, b) => b.length.compareTo(a.length));
  for (var pass = 0; pass < 4; pass++) {
    var changed = false;
    for (final p in sorted) {
      if (s.toLowerCase() == p) return '';
      if (s.toLowerCase().startsWith('$p ')) {
        s = s.substring(p.length).trim();
        changed = true;
        break;
      }
    }
    if (!changed) break;
  }
  // A leftover creation verb in front of an event noun ("start/arrange + call
  // with sam") is scaffolding, not part of the title.
  s = s.replaceFirst(
    RegExp(r'^(?:set|schedule|book|arrange|add|create|make|put|hold|start|organize|set up)\s+(?:up\s+)?(?:an?\s+)?(?=(?:call|meeting|sync|event|appointment|dinner|lunch|party)\b)',
        caseSensitive: false),
    '',
  );
  s = s.replaceFirst(RegExp(r'^(?:start|begin|schedule|arrange|organize|hold)\s+(?:an?\s+)?(?=call\b)', caseSensitive: false), '');
  return s.trim();
}
