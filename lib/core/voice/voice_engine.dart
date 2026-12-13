import 'dart:math' as math;

import '../../data/models/item.dart';
import '../../data/models/log_models.dart';
import '../nlp/parse_nl.dart';
import '../recurrence/recurrence.dart';
import '../time/date_utils.dart';
import 'voice_lexicon.dart';
import 'voice_models.dart';
import 'voice_text.dart';

/// Deterministic voice understanding. Speech-to-text produces words; this
/// engine decides what they mean, using the existing `parseNL` grammar plus
/// spoken-time normalization, fuzzy matching against the user's own logs and
/// tasks, and explicit heuristics for alarm vs reminder vs task vs log.
class VoiceEngine {
  const VoiceEngine();

  VoiceAnalysis analyze(
    String spoken, {
    required List<Item> items,
    required List<LogDef> logs,
    required DateTime now,
    VoiceIntent? forceIntent,
    String? forceLogId,
    String? forceItemId,
    bool single = false,
  }) {
    final normalized = normalizeSpoken(spoken);
    if (normalized.isEmpty) {
      return const VoiceAnalysis(spoken: '', normalized: '', error: 'I did not catch that.');
    }
    final forced = forceIntent != null || forceLogId != null || forceItemId != null;
    final pieces = forced || single ? <String>[normalized] : splitUtterances(normalized);
    final drafts = <VoiceDraft>[];
    for (final piece in pieces) {
      final draft = _analyzeOne(
        piece,
        spoken: spoken,
        items: items,
        logs: logs,
        now: now,
        forceIntent: forceIntent,
        forceLogId: forceLogId,
        forceItemId: forceItemId,
      );
      if (draft != null && draft.intent != VoiceIntent.unknown) drafts.add(draft);
    }
    if (drafts.isEmpty) {
      return VoiceAnalysis(
        spoken: spoken,
        normalized: normalized,
        error: 'I could not turn that into anything yet. Try “remind me to stretch in 20 minutes” or “log haircut”.',
      );
    }
    return VoiceAnalysis(spoken: spoken, normalized: normalized, drafts: drafts);
  }

  VoiceDraft? _analyzeOne(
    String text, {
    required String spoken,
    required List<Item> items,
    required List<LogDef> logs,
    required DateTime now,
    VoiceIntent? forceIntent,
    String? forceLogId,
    String? forceItemId,
  }) {
    final intent = forceIntent ?? _detectIntent(text, items, logs, now);
    switch (intent) {
      case VoiceIntent.cancel:
        return _simple(VoiceIntent.cancel, 'Cancel', spoken, .99, 'Cancel');
      case VoiceIntent.undo:
        return _simple(VoiceIntent.undo, 'Undo', spoken, .98, 'Undo the last change');
      case VoiceIntent.navigate:
        return _navigate(text, spoken);
      case VoiceIntent.focus:
        return _focus(text, spoken);
      case VoiceIntent.createPage:
        return _page(text, spoken);
      case VoiceIntent.completeTask:
      case VoiceIntent.reopenTask:
      case VoiceIntent.deleteItem:
        return _itemCommand(text, intent, spoken, items, now, forceItemId);
      case VoiceIntent.logEntry:
      case VoiceIntent.logCreate:
        return _log(text, spoken, logs, now, forceLogId);
      case VoiceIntent.event:
      case VoiceIntent.task:
      case VoiceIntent.reminder:
      case VoiceIntent.alarm:
      case VoiceIntent.birthday:
      case VoiceIntent.countdown:
        return _create(text, intent, spoken, logs, now);
      case VoiceIntent.unknown:
        return null;
    }
  }

  VoiceDraft _simple(VoiceIntent intent, String title, String spoken, double confidence, String reason) => VoiceDraft(
        intent: intent,
        title: title,
        confidence: confidence,
        spoken: spoken,
        reason: reason,
      );

  // -------------------------------------------------------------------------
  // Intent detection
  // -------------------------------------------------------------------------

  VoiceIntent _detectIntent(String text, List<Item> items, List<LogDef> logs, DateTime now) {
    final low = text.trim();
    if (low.isEmpty) return VoiceIntent.unknown;

    if (const <String>{
      'cancel',
      'never mind',
      'nevermind',
      'stop',
      'stop listening',
      'that is all',
      'forget it',
    }.contains(low)) {
      return VoiceIntent.cancel;
    }
    if (low == 'undo' || low == 'undo that' || low.startsWith('undo last')) return VoiceIntent.undo;

    if (_startsWithAny(low, <String>[
      'new page',
      'create page',
      'create a page',
      'add page',
      'add a page',
      'new note',
      'create note',
      'create a note',
      'new document',
    ])) {
      return VoiceIntent.createPage;
    }

    if (_isFocus(low)) return VoiceIntent.focus;

    final deleteTarget = _commandTarget(low, VoiceIntent.deleteItem);
    final completeTarget = _commandTarget(low, VoiceIntent.completeTask);
    final reopenTarget = _commandTarget(low, VoiceIntent.reopenTask);

    if (_hasReopenMarker(low)) {
      final ranked = _rankItems(reopenTarget, items.where((i) => i.type == ItemType.task && i.done).toList());
      if (ranked.isNotEmpty && ranked.first.score >= .6) return VoiceIntent.reopenTask;
      if (_startsWithAny(low, <String>['reopen', 'uncheck', 'uncomplete', 'mark not done', 'mark as not done'])) {
        return VoiceIntent.reopenTask;
      }
    }

    if (_hasCompleteMarker(low)) {
      final ranked = _rankItems(completeTarget, items.where((i) => i.type == ItemType.task && !i.done).toList());
      if (ranked.isNotEmpty && ranked.first.score >= .6) return VoiceIntent.completeTask;
      if (_startsWithAny(low, <String>[
        'mark',
        'check off',
        'tick off',
        'cross off',
        'done with',
        'i finished',
        'i completed',
        'i did',
      ])) {
        return VoiceIntent.completeTask;
      }
    }

    if (_hasDeleteMarker(low)) {
      final ranked = _rankItems(deleteTarget, items);
      if (ranked.isNotEmpty && ranked.first.score >= .62) return VoiceIntent.deleteItem;
      if (_startsWithAny(low, <String>['delete', 'remove', 'get rid of', 'throw away', 'erase'])) {
        return VoiceIntent.deleteItem;
      }
      // "cancel subscription" without a match is more likely a task to create.
    }

    final alarm = hasCue(low, VoiceLexicon.alarmCues);
    final reminder = hasCue(low, VoiceLexicon.reminderCues);
    if (alarm && !reminder) return VoiceIntent.alarm;
    if (reminder) return VoiceIntent.reminder;

    if (hasCue(low, VoiceLexicon.countdownCues)) return VoiceIntent.countdown;
    if (hasCue(low, VoiceLexicon.birthdayCues)) return VoiceIntent.birthday;

    if (_startsWithAny(low, <String>['task to', 'task for', 'task ', 'todo ', 'to do ', 'to-do '])) {
      return VoiceIntent.task;
    }
    if (_startsWithAny(low, <String>['event to', 'event for', 'event '])) return VoiceIntent.event;

    final explicitLog = _startsWithAny(low, <String>['log ', 'logged ', 'track ', 'tracked ', 'record ', 'recorded ']);
    final logRank = _rankLogs(low, logs);
    final logVerb = hasCue(low, VoiceLexicon.logVerbs);
    final pnl = parseNL(low, now);

    if (explicitLog) return VoiceIntent.logEntry;
    if (logVerb && logRank.best != null && logRank.bestScore >= .5) return VoiceIntent.logEntry;
    if (logRank.best != null && logRank.bestScore >= .85 && pnl.start == null &&
        (pnl.date == null || pnl.date!.compareTo(ymd(now)) <= 0)) {
      return VoiceIntent.logEntry;
    }
    if (logVerb && _shortPhrase(low)) return VoiceIntent.logCreate;

    final navTarget = VoiceLexicon.navigationTarget(low);
    if (navTarget != null && hasCue(low, VoiceLexicon.navigationCues)) return VoiceIntent.navigate;

    final eventNouns = hasCue(low, VoiceLexicon.eventNouns);
    final scheduleCue = _startsWithAny(low, <String>[
      'schedule ',
      'book ',
      'set up ',
      'put on my calendar ',
      'add to my calendar ',
    ]);
    final taskWrapper = _startsWithAny(low, <String>[
      'i need to ',
      'i have to ',
      'i got to ',
      'i gotta ',
      'gotta ',
      'do not forget to ',
      'make sure i ',
      'make sure to ',
    ]);
    final taskVerbs = hasCue(low, VoiceLexicon.taskVerbs);
    if (scheduleCue && !_produceVerbIn(low)) return VoiceIntent.event;
    if (eventNouns && !_produceVerbIn(low)) return VoiceIntent.event;
    if (taskWrapper) {
      return pnl.start != null && !pnl.allDay ? VoiceIntent.reminder : VoiceIntent.task;
    }
    if (taskVerbs) {
      return pnl.start != null && !pnl.allDay ? VoiceIntent.reminder : VoiceIntent.task;
    }
    if (eventNouns) return VoiceIntent.event;
    if (pnl.allDay) return VoiceIntent.event;
    if (pnl.start != null) return VoiceIntent.reminder;
    return VoiceIntent.task;
  }

  bool _produceVerbIn(String text) {
    for (final verb in const <String>{
      'buy',
      'order',
      'pay',
      'pick up',
      'collect',
      'return',
      'renew',
      'fix',
      'clean',
      'wash',
      'repair',
      'send',
      'submit',
      'email',
      'text',
      'message',
      'refill',
      'restock',
    }) {
      if (RegExp(r'\b' + RegExp.escape(verb) + r'\b').hasMatch(text)) return true;
    }
    return false;
  }

  bool _startsWithAny(String text, List<String> phrases) {
    for (final p in phrases) {
      if (text == p.trim() || text.startsWith(p)) return true;
    }
    return false;
  }

  bool _shortPhrase(String text) {
    final words = text.split(' ').where((w) => w.isNotEmpty).length;
    return words <= 7;
  }

  bool _hasCompleteMarker(String text) {
    if (_startsWithAny(text, <String>[
      'mark',
      'check off',
      'tick off',
      'cross off',
      'done with',
      'i finished',
      'i completed',
      'i did',
      'set done',
      'set as done',
    ])) {
      return true;
    }
    return RegExp(r'\b(done|completed|finished)\b\s*$').hasMatch(text) && text.split(' ').length > 1;
  }

  bool _hasReopenMarker(String text) =>
      _startsWithAny(text, <String>[
        'reopen',
        'uncheck',
        'uncomplete',
        'undo done',
        'mark not done',
        'mark as not done',
        'mark unfinished',
        'set not done',
        'set as not done',
      ]) ||
      RegExp(r'\bnot done\b').hasMatch(text);

  bool _hasDeleteMarker(String text) => hasCue(text, VoiceLexicon.deleteCues);

  bool _isFocus(String text) =>
      _startsWithAny(text, <String>[
        'focus',
        'start focus',
        'start a focus',
        'pomodoro',
        'deep work',
        'start a',
      ]) &&
      (text.contains('focus') || text.contains('pomodoro') || text.contains('deep work'));

  // -------------------------------------------------------------------------
  // Ranking
  // -------------------------------------------------------------------------

  ({LogDef? best, double bestScore, List<({LogDef def, double score})> all}) _rankLogs(
    String text,
    List<LogDef> logs,
  ) {
    if (logs.isEmpty) return (best: null, bestScore: 0, all: const <({LogDef def, double score})>[]);
    final key = matchKey(text);
    final derived = logNameFrom(text);
    final all = <({LogDef def, double score})>[];
    for (final def in logs) {
      final defKey = matchKey(def.name);
      var score = math.max(similarity(text, def.name), similarity(derived, def.name));
      if (defKey.isNotEmpty && key.contains(defKey)) score = math.max(score, .98);
      all.add((def: def, score: score));
    }
    all.sort((a, b) => b.score.compareTo(a.score));
    return (best: all.first.def, bestScore: all.first.score, all: all);
  }

  List<({Item item, double score})> _rankItems(String phrase, List<Item> candidates) {
    final all = <({Item item, double score})>[];
    for (final item in candidates) {
      final score = similarity(phrase, item.title);
      if (score > .35) all.add((item: item, score: score));
    }
    all.sort((a, b) => b.score.compareTo(a.score));
    return all;
  }

  // -------------------------------------------------------------------------
  // Create (event / task / reminder / alarm / birthday / countdown)
  // -------------------------------------------------------------------------

  VoiceDraft _create(
    String text,
    VoiceIntent intent,
    String spoken,
    List<LogDef> logs,
    DateTime now,
  ) {
    final explicit = _explicitTypeCue(text, intent);
    var rest = _stripIntentPrefixes(text, intent);
    if (rest.trim().isEmpty) rest = text;

    final priority = _extractPriority(rest);
    rest = priority.rest;

    final pnl = parseNL(rest, now);
    final today = ymd(now);
    final wake = hasCue(text, <String>{'wake', 'wake me', 'wake up', 'wake me up'});
    final fallbackTitle = switch (intent) {
      VoiceIntent.alarm => wake ? 'Wake up' : 'Alarm',
      VoiceIntent.birthday => 'Birthday',
      VoiceIntent.countdown => 'Countdown',
      _ => '',
    };
    final title = cleanTitle(pnl.title, fallback: fallbackTitle);

    String? date = pnl.date;
    String? start = pnl.start;
    String? end = pnl.end;
    var allDay = pnl.allDay;
    String? alert;
    Repeat? repeat = pnl.repeat;
    var confidence = explicit ? .95 : .82;
    var reason = explicit ? 'You said “${intent.label.toLowerCase()}”' : _reasonFor(intent);
    var defaultedTime = false;

    switch (intent) {
      case VoiceIntent.alarm:
        alert = 'loud';
        final fixed = _fixAlarmTime(text, start, date, now);
        start = fixed.start;
        date = fixed.date;
        end = null;
        allDay = false;
        defaultedTime = fixed.defaulted;
        if (defaultedTime) {
          confidence = .54;
          reason = 'No time heard — defaulted to 7:00 AM tomorrow';
        } else {
          reason = 'Spoken alarm → loud alarm';
        }
      case VoiceIntent.reminder:
        end = null;
        allDay = false;
        start ??= date == today ? hm(((nowMin(now) + 30) ~/ 30 * 30).clamp(0, 23 * 60 + 55)) : '09:00';
        date ??= today;
        reason = explicit ? 'You asked to be reminded' : 'A time without an action → reminder';
      case VoiceIntent.event:
        date ??= today;
        if (allDay) {
          start = null;
          end = null;
        } else {
          start ??= '09:00';
          end ??= hm(minOf(start) + 60);
          if (minOf(end) <= minOf(start)) end = hm(minOf(start) + 60);
        }
        reason = explicit ? 'You said “event”' : 'Event language or a duration → calendar event';
      case VoiceIntent.task:
        date = pnl.date;
        start = null;
        end = null;
        allDay = false;
        reason = explicit ? 'You said “task”' : 'Action verb → task';
      case VoiceIntent.birthday:
        date ??= today;
        allDay = true;
        start = null;
        end = null;
        repeat = kRepeatPresets['yearly'];
        reason = 'Birthday → all-day, repeats yearly';
      case VoiceIntent.countdown:
        date ??= today;
        start = null;
        end = null;
        allDay = false;
        reason = 'Countdown to a date';
      default:
        break;
    }

    final valid = title.trim().isNotEmpty;
    if (!valid) {
      confidence = .28;
      reason = switch (intent) {
        VoiceIntent.reminder => 'What should I remind you about?',
        VoiceIntent.alarm => 'What is the alarm for?',
        _ => 'I need a title for this',
      };
    }

    final logRank = _rankLogs(text, logs);
    final options = <VoiceOption>[
      if (logRank.best != null && logRank.bestScore >= .72)
        VoiceOption(
          label: 'Log ${logRank.best!.name}',
          detail: 'Treat this as a tracker entry instead',
          intent: VoiceIntent.logEntry,
          logId: logRank.best!.id,
          score: logRank.bestScore,
        ),
    ];

    return VoiceDraft(
      intent: intent,
      title: title,
      date: date,
      start: start,
      end: end,
      allDay: allDay,
      loc: pnl.loc,
      notes: pnl.notes,
      pri: intent == VoiceIntent.task ? (priority.pri ?? pnl.pri ?? 'med') : priority.pri ?? pnl.pri,
      alert: alert,
      repeat: repeat,
      confidence: confidence,
      spoken: spoken,
      reason: reason,
      valid: valid,
      options: options,
    );
  }

  String _reasonFor(VoiceIntent intent) => switch (intent) {
        VoiceIntent.event => 'Calendar language → event',
        VoiceIntent.task => 'Action language → task',
        VoiceIntent.reminder => 'Time without an action → reminder',
        VoiceIntent.alarm => 'Alarm language → loud alarm',
        VoiceIntent.birthday => 'Birthday → yearly all-day',
        VoiceIntent.countdown => 'Counting down to a date',
        _ => '',
      };

  bool _explicitTypeCue(String text, VoiceIntent intent) {
    final prefixes = switch (intent) {
      VoiceIntent.task => <String>['task', 'todo', 'to do', 'to-do'],
      VoiceIntent.event => <String>['event'],
      VoiceIntent.reminder => <String>['remind', 'reminder', 'alert me', 'notify me', 'ping me'],
      VoiceIntent.alarm => <String>['alarm', 'wake me', 'wake me up', 'wake up', 'loud alarm', 'loud reminder'],
      VoiceIntent.birthday => <String>['birthday', 'bday', 'b-day'],
      VoiceIntent.countdown => <String>['countdown', 'count down', 'days until', 'days till'],
      _ => const <String>[],
    };
    return _startsWithAny(text, prefixes);
  }

  String _stripIntentPrefixes(String text, VoiceIntent intent) {
    final prefixes = switch (intent) {
      VoiceIntent.alarm => <String>[
          'set an alarm for',
          'set alarm for',
          'set an alarm to',
          'set alarm to',
          'set an alarm at',
          'set alarm at',
          'set an alarm',
          'set alarm',
          'loud alarm for',
          'loud alarm at',
          'loud alarm',
          'loud reminder for',
          'loud reminder',
          'alarm for',
          'alarm at',
          'alarm to',
          'wake me up to',
          'wake me up at',
          'wake me up for',
          'wake me up',
          'wake me at',
          'wake me for',
          'wake me to',
          'wake me',
          'wake up at',
          'wake up for',
          'wake up',
          'wake for',
          'wake',
        ],
      VoiceIntent.reminder => <String>[
          'set a reminder to',
          'set a reminder for',
          'set a reminder at',
          'set a reminder',
          'set reminder to',
          'set reminder for',
          'set reminder',
          'remind me to',
          'remind me about',
          'remind me at',
          'remind me for',
          'remind me',
          'reminder to',
          'reminder for',
          'reminder at',
          'reminder',
          'alert me to',
          'alert me about',
          'alert me',
          'notify me to',
          'notify me about',
          'notify me',
          'ping me to',
          'ping me about',
          'ping me',
          'remember to',
          'remember',
          'do not forget to',
          'do not forget',
        ],
      VoiceIntent.task => <String>['task to', 'task for', 'task', 'todo to', 'todo', 'to do', 'to-do'],
      VoiceIntent.event => <String>['event to', 'event for', 'event'],
      VoiceIntent.birthday => <String>['birthday for', 'birthday', 'bday for', 'bday', 'b-day'],
      VoiceIntent.countdown => <String>[
          'countdown to',
          'countdown for',
          'countdown',
          'count down to',
          'count down',
          'days left until',
          'days left till',
          'days until',
          'days till',
        ],
      _ => const <String>[],
    };
    return stripPrefixes(text, prefixes);
  }

  ({String? pri, String rest}) _extractPriority(String text) {
    var s = text;
    String? pri;
    final p1 = RegExp(r'\b(high|medium|med|low|urgent|normal)\s+priority\b').firstMatch(s);
    final p2 = RegExp(r'\bpriority\s+(high|medium|med|low|urgent|normal)\b').firstMatch(s);
    final match = p1 ?? p2;
    if (match != null) {
      final w = match[1]!;
      pri = w == 'urgent' || w == 'high' ? 'high' : (w == 'low' ? 'low' : 'med');
      s = s.replaceRange(match.start, match.end, ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    }
    final urgent = RegExp(r'\burgent\b').firstMatch(s);
    if (urgent != null) {
      pri ??= 'high';
      s = s.replaceRange(urgent.start, urgent.end, ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    }
    return (pri: pri, rest: s);
  }

  ({String start, String date, bool defaulted}) _fixAlarmTime(
    String text,
    String? start,
    String? date,
    DateTime now,
  ) {
    start ??= _bareAlarmTime(text);
    if (start == null) {
      return (start: '07:00', date: addKey(ymd(now), 1), defaulted: true);
    }
    var s = start;
    final hasMeridiem = RegExp(r'\b(am|pm)\b').hasMatch(text);
    final hour = minOf(s) ~/ 60;
    if (!hasMeridiem && hour >= 13 && hour <= 18) {
      final bare = RegExp(r'\bat\s+(\d{1,2})\b').firstMatch(text);
      if (bare != null) {
        final n = int.parse(bare[1]!);
        if (n >= 1 && n <= 6) s = hm(n * 60);
      }
    }
    final today = ymd(now);
    var d = date ?? today;
    if (!atTime(d, s).isAfter(now) && d.compareTo(today) <= 0) d = addKey(d, 1);
    return (start: s, date: d, defaulted: false);
  }

  /// "alarm for 6" leaves a bare number after the cue is removed.
  String? _bareAlarmTime(String text) {
    final m = RegExp(r'\b(?:alarm|wake(?:\s+me)?(?:\s+up)?|for|at)\s+(\d{1,2})(?::(\d{2}))?\s*$').firstMatch(text);
    if (m == null) return null;
    final hour = int.tryParse(m[1]!);
    if (hour == null || hour < 0 || hour > 23) return null;
    final minute = int.tryParse(m[2] ?? '0') ?? 0;
    return hm(hour * 60 + minute);
  }

  // -------------------------------------------------------------------------
  // Logs
  // -------------------------------------------------------------------------

  VoiceDraft _log(
    String text,
    String spoken,
    List<LogDef> logs,
    DateTime now,
    String? forceLogId,
  ) {
    final cost = extractCost(text);
    final date = _logDate(cost.rest, now);
    final rank = _rankLogs(cost.rest, logs);

    if (forceLogId != null) {
      for (final l in logs) {
        if (l.id == forceLogId) {
          return _logEntryDraft(l, date, cost.cost, spoken, 1, const <VoiceOption>[]);
        }
      }
    }

    if (rank.best != null && rank.bestScore >= .72) {
      final alternatives = rank.all
          .where((r) => r.def.id != rank.best!.id && r.score >= .6)
          .take(3)
          .map((r) => VoiceOption(
                label: r.def.name,
                detail: 'Log this instead',
                intent: VoiceIntent.logEntry,
                logId: r.def.id,
                score: r.score,
              ))
          .toList();
      return _logEntryDraft(rank.best!, date, cost.cost, spoken, rank.bestScore, alternatives);
    }

    final name = logNameFrom(cost.rest);
    final title = name.isEmpty ? 'New log' : name;
    final icon = VoiceLexicon.logIconFor(title);
    final target = switch (icon) {
      'scissors' => 28,
      'car' => 60,
      'dumbbell' => 3,
      'drop' => 7,
      'fuel' => 14,
      'leaf' => 7,
      'pill' => 30,
      'book' => 30,
      _ => 30,
    };
    final options = rank.all
        .where((r) => r.score >= .5)
        .take(3)
        .map((r) => VoiceOption(
              label: r.def.name,
              detail: 'Match an existing tracker',
              intent: VoiceIntent.logEntry,
              logId: r.def.id,
              score: r.score,
            ))
        .toList();

    return VoiceDraft(
      intent: VoiceIntent.logCreate,
      title: title,
      date: date,
      logName: title,
      icon: icon,
      logTarget: target,
      cost: cost.cost,
      confidence: options.isEmpty ? .68 : .6,
      spoken: spoken,
      reason: 'New tracker — I will create it and log today',
      valid: true,
      options: options,
    );
  }

  VoiceDraft _logEntryDraft(
    LogDef def,
    String date,
    double? cost,
    String spoken,
    double score,
    List<VoiceOption> options,
  ) {
    return VoiceDraft(
      intent: VoiceIntent.logEntry,
      title: def.name,
      date: date,
      logId: def.id,
      logName: def.name,
      icon: def.icon,
      cost: cost,
      confidence: (.72 + .27 * score).clamp(0, .99),
      spoken: spoken,
      reason: cost == null ? 'Matched your “${def.name}” tracker' : 'Matched “${def.name}” and heard a cost',
      valid: true,
      options: options,
    );
  }

  String _logDate(String text, DateTime now) {
    final today = ymd(now);
    final pnl = parseNL(text, now);
    if (pnl.date != null) {
      if (text.contains('last week')) return addKey(today, -7);
      if (text.contains('last month')) {
        final d = pd(today);
        return ymd(DateTime(d.year, d.month - 1, d.day));
      }
      if (RegExp(r'\b(d|day|days)\s+ago\b').hasMatch(text)) {
        final m = RegExp(r'\b(\d+)\s+(?:d|day|days)\s+ago\b').firstMatch(text);
        if (m != null) return addKey(today, -int.parse(m[1]!));
      }
      if (RegExp(r'\bw\b|\bweek\b').hasMatch(text) && text.contains('ago')) {
        return addKey(today, -7);
      }
      return pnl.date!;
    }
    final yesterday = RegExp(r'\byesterday\b').hasMatch(text);
    return yesterday ? addKey(today, -1) : today;
  }

  // -------------------------------------------------------------------------
  // Task commands and other intents
  // -------------------------------------------------------------------------

  VoiceDraft _itemCommand(
    String text,
    VoiceIntent intent,
    String spoken,
    List<Item> items,
    DateTime now,
    String? forceItemId,
  ) {
    final target = _commandTarget(text, intent);
    final candidates = switch (intent) {
      VoiceIntent.completeTask => items.where((i) => i.type == ItemType.task && !i.done).toList(),
      VoiceIntent.reopenTask => items.where((i) => i.type == ItemType.task && i.done).toList(),
      _ => items,
    };
    final ranked = _rankItems(target, candidates);
    Item? chosen;
    if (forceItemId != null) {
      for (final i in items) {
        if (i.id == forceItemId) {
          chosen = i;
          break;
        }
      }
    }
    chosen ??= ranked.isNotEmpty ? ranked.first.item : null;
    final chosenId = chosen?.id;
    var score = .7;
    for (final r in ranked) {
      if (r.item.id == chosenId) {
        score = r.score;
        break;
      }
    }
    final ambiguous = ranked.length > 1 && ranked[0].score - ranked[1].score < .08;
    final options = ranked
        .where((r) => r.item.id != chosen?.id && r.score >= .45)
        .take(3)
        .map((r) => VoiceOption(
              label: r.item.title,
              detail: r.item.date ?? 'Anytime',
              intent: intent,
              itemId: r.item.id,
              score: r.score,
            ))
        .toList();

    if (chosen == null) {
      final cleaned = cleanTitle(target, fallback: 'That item');
      return VoiceDraft(
        intent: intent,
        title: cleaned,
        targetTitle: cleaned,
        confidence: .3,
        spoken: spoken,
        reason: 'I could not find a matching ${intent == VoiceIntent.deleteItem ? 'item' : 'task'}',
        valid: false,
        options: options,
      );
    }

    return VoiceDraft(
      intent: intent,
      title: chosen.title,
      date: chosen.date,
      targetId: chosen.id,
      targetTitle: chosen.title,
      confidence: ambiguous ? .55 : (.7 + .28 * score).clamp(0, .98),
      spoken: spoken,
      reason: intent == VoiceIntent.deleteItem
          ? 'Matched “${chosen.title}”'
          : 'Matched “${chosen.title}”${chosen.date != null ? ' · ${chosen.date}' : ''}',
      valid: true,
      options: options,
    );
  }

  String _commandTarget(String text, VoiceIntent intent) {
    final prefixes = switch (intent) {
      VoiceIntent.completeTask => <String>[
          'mark as done',
          'mark as complete',
          'mark as finished',
          'mark done',
          'mark complete',
          'mark finished',
          'mark',
          'check off',
          'tick off',
          'cross off',
          'done with',
          'i finished',
          'i completed',
          'i did',
          'finished',
          'completed',
          'set as done',
          'set done',
        ],
      VoiceIntent.reopenTask => <String>[
          'mark as not done',
          'mark not done',
          'mark unfinished',
          'reopen',
          'uncheck',
          'uncomplete',
          'undo done',
          'set as not done',
          'set not done',
          'mark',
        ],
      _ => <String>['delete', 'remove', 'cancel', 'get rid of', 'throw away', 'erase'],
    };
    var s = stripPrefixes(text, prefixes);
    s = stripPrefixes(s, <String>['the', 'my', 'a', 'an']);
    for (final suffix in <String>[
      'as done',
      'as complete',
      'as finished',
      'done',
      'complete',
      'completed',
      'finished',
      'from my list',
      'on my list',
      'please',
    ]) {
      if (s.toLowerCase().endsWith(' $suffix')) {
        s = s.substring(0, s.length - suffix.length - 1).trim();
      }
    }
    return s.trim();
  }

  VoiceDraft _navigate(String text, String spoken) {
    final target = VoiceLexicon.navigationTarget(text);
    if (target == null) return _simple(VoiceIntent.unknown, '', spoken, .2, 'No destination');
    final label = switch (target) {
      'home' => 'Home',
      'calendar' => 'Calendar',
      'tasks' => 'Tasks',
      'track' => 'Track',
      'pages' => 'Pages',
      'settings' => 'Settings',
      'insights' => 'Insights',
      'routines' => 'Routines',
      'briefing' => 'Morning briefing',
      'rollover' => 'Evening rollover',
      'focus' => 'Deep focus',
      _ => target,
    };
    return VoiceDraft(
      intent: VoiceIntent.navigate,
      title: label,
      navTarget: target,
      confidence: .95,
      spoken: spoken,
      reason: 'Open $label',
    );
  }

  VoiceDraft _focus(String text, String spoken) {
    final minutesMatch = RegExp(r'\b(\d{1,3})\s*(?:min|mins|minute|minutes|m)\b').firstMatch(text);
    final bareMinutes = RegExp(r'\b(?:focus|pomodoro|deep work)\s+(\d{1,3})\b').firstMatch(text);
    final minutes = int.tryParse(minutesMatch?[1] ?? bareMinutes?[1] ?? '');
    var rest = text
        .replaceAll(RegExp(r'\b(?:for\s+)?\d{1,3}\s*(?:min|mins|minute|minutes|m)\b'), ' ')
        .replaceAll(RegExp(r'\b(?:focus\s*)?(?:session|timer)\b'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    rest = stripPrefixes(rest, <String>[
      'start a focus session on',
      'start a focus session for',
      'start focus on',
      'start focus for',
      'start focus',
      'start a',
      'focus session on',
      'focus session for',
      'focus on',
      'focus for',
      'focus',
      'deep work on',
      'deep work for',
      'deep work',
      'pomodoro on',
      'pomodoro for',
      'pomodoro',
      'timer for',
      'timer',
    ]);
    if (minutes != null) rest = rest.replaceAll(RegExp(r'\b\d{1,3}\b'), ' ');
    rest = rest
        .replaceAll(RegExp(r'^on\s+'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final title = cleanTitle(rest, fallback: 'Deep focus');
    return VoiceDraft(
      intent: VoiceIntent.focus,
      title: title,
      focusTitle: title,
      focusMinutes: minutes?.clamp(5, 180),
      confidence: .9,
      spoken: spoken,
      reason: minutes == null ? 'Start a focus session' : 'Start a $minutes-minute focus session',
    );
  }

  VoiceDraft _page(String text, String spoken) {
    final rest = stripPrefixes(text, <String>[
      'new page called',
      'new page titled',
      'new page',
      'create a page called',
      'create a page',
      'create page',
      'add a page',
      'add page',
      'new note called',
      'new note',
      'create a note',
      'create note',
      'new document',
      'page called',
      'page',
      'note called',
      'note',
    ]);
    final title = cleanTitle(rest, fallback: 'Untitled page');
    return VoiceDraft(
      intent: VoiceIntent.createPage,
      title: title,
      pageTitle: title,
      confidence: .9,
      spoken: spoken,
      reason: 'Create a new page',
    );
  }
}
