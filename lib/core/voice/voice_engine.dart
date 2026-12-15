import 'dart:math' as math;

import '../../data/models/item.dart';
import '../../data/models/log_models.dart';
import '../nlp/parse_nl.dart';
import '../recurrence/recurrence.dart';
import '../time/date_utils.dart';
import '../time/formatters.dart';
import 'voice_models.dart';

part 'voice_commands.dart';
part 'voice_create.dart';
part 'voice_duration.dart';
part 'voice_fields.dart';
part 'voice_lexicon.dart';
part 'voice_numbers.dart';
part 'voice_text.dart';

/// Deterministic voice understanding. Speech-to-text produces words; this
/// engine decides what they mean. Every decision is a small scored signal so
/// the result carries an honest confidence and competing readings surface as
/// one-tap alternatives instead of being silently guessed.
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
    final words = _words(normalized);
    if (words.length <= 2 && VoiceLexicon.fillers.contains(words.firstOrNull)) {
      return const VoiceAnalysis(spoken: '', normalized: '', error: 'I did not catch that.');
    }
    final forced = forceIntent != null || forceLogId != null || forceItemId != null;
    final pieces = forced || single ? <String>[normalized] : splitUtterances(normalized);
    final drafts = <VoiceDraft>[];
    final leads = <VoiceDraft>[];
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
      if (draft == null || draft.intent == VoiceIntent.unknown) continue;
      leads.add(draft);
      drafts.add(draft);
      drafts.addAll(draft.companions);
    }
    if (leads.isEmpty) {
      return VoiceAnalysis(
        spoken: spoken,
        normalized: normalized,
        error: 'I could not turn that into anything yet. Try “remind me to stretch in 20 minutes” or “log haircut”.',
      );
    }
    return VoiceAnalysis(
      spoken: spoken,
      normalized: normalized,
      drafts: drafts,
      leads: leads,
    );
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
    final forced = forceIntent != null || forceLogId != null || forceItemId != null;
    if (forced) {
      var intent = forceIntent ?? _detectIntent(text, items, logs, now).first;
      if (forceLogId != null) intent = VoiceIntent.logEntry;
      if (forceItemId != null && !intent.isItemCommand) {
        intent = VoiceIntent.completeTask;
      }
      return _dispatch(intent, text, spoken, items, logs, now, forceLogId, forceItemId);
    }

    final ranked = _detectIntent(text, items, logs, now);
    final primary = ranked.first;
    final draft = _dispatch(primary, text, spoken, items, logs, now, null, null);
    if (draft == null) return null;
    final rivals = _rivals(ranked, text, items, logs, now);
    final options = <VoiceOption>[...rivals];
    if (draft.options.isNotEmpty) {
      // Handler-provided alternatives (trackers/items) are more specific.
      options
        ..clear()
        ..addAll(draft.options)
        ..addAll(rivals.where((r) => r.label != draft.title));
    }
    if (options.isEmpty) return draft;
    final penalty = draft.confidence >= .9 ? .03 : .04;
    final confidence = (draft.confidence - penalty * math.min(2, rivals.length)).clamp(.2, .99);
    return draft.copyWith(options: _dedupeOptions(options), confidence: confidence);
  }

  VoiceDraft? _dispatch(
    VoiceIntent intent,
    String text,
    String spoken,
    List<Item> items,
    List<LogDef> logs,
    DateTime now,
    String? forceLogId,
    String? forceItemId,
  ) {
    switch (intent) {
      case VoiceIntent.cancel:
        return _simple(VoiceIntent.cancel, 'Close', spoken, .99, 'Cancel');
      case VoiceIntent.undo:
        return _simple(VoiceIntent.undo, 'Undo', spoken, .98, 'Undo the last change');
      case VoiceIntent.navigate:
        return _navigate(text, spoken);
      case VoiceIntent.focus:
        return _focus(text, spoken, now);
      case VoiceIntent.createPage:
        return _page(text, spoken);
      case VoiceIntent.completeTask:
      case VoiceIntent.reopenTask:
      case VoiceIntent.deleteItem:
      case VoiceIntent.addSubtask:
        final subtask = _itemCommand(text, intent, spoken, items, now, forceItemId);
        if (subtask.valid && subtask.targetId != null) return subtask;
        // No matching task: turning this into a plain task is friendlier than
        // refusing, so fall through to a create with the whole phrase.
        return _create(text, VoiceIntent.task, spoken, const <LogDef>[], now);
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

  // -------------------------------------------------------------------------
  // Intent detection — every signal adds to a score, the best wins.
  // -------------------------------------------------------------------------

  /// Ranked intents for one piece of speech. The first entry is the reading
  /// with the strongest evidence; the rest are competing interpretations.
  List<VoiceIntent> _detectIntent(String text, List<Item> items, List<LogDef> logs, DateTime now) {
    final low = text.trim();
    if (low.isEmpty) return <VoiceIntent>[VoiceIntent.unknown];

    if (const <String>{
      'cancel',
      'never mind',
      'nevermind',
      'stop',
      'stop listening',
      'that is all',
      'forget it',
      'nothing',
    }.contains(low)) {
      return <VoiceIntent>[VoiceIntent.cancel];
    }
    if (low == 'undo' || low == 'undo that' || low.startsWith('undo last')) {
      return <VoiceIntent>[VoiceIntent.undo];
    }

    if (startsWithAny(low, <String>['new page', 'create page', 'create a page', 'add page', 'add a page', 'new note', 'create note', 'create a note', 'new document'])) {
      return <VoiceIntent>[VoiceIntent.createPage];
    }

    if (_isFocus(low)) return <VoiceIntent>[VoiceIntent.focus];

    final scores = <VoiceIntent, double>{};
    void add(VoiceIntent i, double s) {
      scores[i] = (scores[i] ?? 0) + s;
    }

    final pnl = parseNL(low, now);
    final fully = _commandWithoutFollowUp(low);
    final completeTarget = _commandTarget(fully, VoiceIntent.completeTask);
    final reopenTarget = _commandTarget(fully, VoiceIntent.reopenTask);
    final deleteTarget = _commandTarget(fully, VoiceIntent.deleteItem);
    final subtask = _subtaskSplit(low);

    if (_hasReopenMarker(low) && reopenTarget.isNotEmpty) {
      final ranked = _rankItems(reopenTarget, items.where((i) => i.type == ItemType.task && i.done).toList());
      if (ranked.isNotEmpty && ranked.first.score >= .6) add(VoiceIntent.reopenTask, .8 + ranked.first.score * .2);
    }

    if (_hasCompleteMarker(low) && completeTarget.isNotEmpty) {
      final ranked = _rankItems(completeTarget, items.where((i) => i.type == ItemType.task && !i.done).toList());
      if (ranked.isNotEmpty && ranked.first.score >= .6) {
        add(VoiceIntent.completeTask, .8 + ranked.first.score * .2);
      }
      if (startsWithAny(low, <String>['mark', 'check off', 'tick off', 'cross off', 'done with', 'i finished', 'i completed', 'finished', 'completed'])) {
        add(VoiceIntent.completeTask, .35);
      }
    }

    if (_hasDeleteMarker(low) && deleteTarget.isNotEmpty) {
      final ranked = _rankItems(deleteTarget, items);
      if (ranked.isNotEmpty && ranked.first.score >= .62) add(VoiceIntent.deleteItem, .8 + ranked.first.score * .2);
      if (startsWithAny(low, <String>['delete', 'remove', 'get rid of', 'throw away', 'erase'])) {
        add(VoiceIntent.deleteItem, .25);
      }
    }

    if (subtask != null && subtask.command.isNotEmpty) {
      final ranked = _rankItems(subtask.command, items.where((i) => i.type == ItemType.task && !i.done).toList());
      if (ranked.isNotEmpty && ranked.first.score >= .62) add(VoiceIntent.addSubtask, .8 + ranked.first.score * .2);
    }

    final alarm = hasCue(low, VoiceLexicon.alarmCues);
    final reminderFirst = startsWithAny(low, <String>[
      'remind',
      'set a reminder',
      'set reminder',
      'alert me',
      'notify me',
      'ping me',
      'remember to',
      'do not forget',
      'don\'t forget',
    ]);
    final reminder = hasCue(low, VoiceLexicon.reminderCues) || reminderFirst;
    if (alarm) {
      add(VoiceIntent.alarm, reminderFirst && !_startsWithAny(low, <String>['alarm', 'set an alarm', 'set alarm', 'wake']) ? .2 : .9);
    }
    if (reminderFirst) {
      add(VoiceIntent.reminder, .9);
    } else if (reminder) {
      add(VoiceIntent.reminder, .45);
    }

    if (hasCue(low, VoiceLexicon.countdownCues) || _startsWithAny(low, <String>['countdown', 'count down'])) {
      add(VoiceIntent.countdown, .9);
    }
    final birthday = hasCue(low, <String>{'birthday', 'bday', 'b-day'});
    if (birthday) add(VoiceIntent.birthday, .85);

    if (startsWithAny(low, <String>['task to', 'task for', 'task ', 'todo ', 'to do ', 'to-do '])) {
      add(VoiceIntent.task, .85);
    }
    if (startsWithAny(low, <String>['event to', 'event for', 'event '])) add(VoiceIntent.event, .85);

    final explicitLog = _startsWithAny(low, <String>['log ', 'logged ', 'track ', 'tracked ', 'record ', 'recorded ']);
    final logRank = _rankLogs(low, logs);
    final logVerb = hasCue(low, VoiceLexicon.logVerbs);
    final pastTense = _startsWithAny(low, <String>['i just', 'just ', 'i ', 'we ']) && logVerb;

    if (explicitLog) add(VoiceIntent.logEntry, .85);
    if (logVerb && logRank.best != null && logRank.bestScore >= .55) add(VoiceIntent.logEntry, .45 + logRank.bestScore * .4);
    if (pastTense && logRank.best != null && logRank.bestScore >= .5) add(VoiceIntent.logEntry, .3);
    if (!explicitLog &&
        !logVerb &&
        logRank.best != null &&
        logRank.bestScore >= .85 &&
        pnl.start == null &&
        (pnl.date == null || pnl.date!.compareTo(ymd(now)) <= 0) &&
        _shortPhrase(low)) {
      add(VoiceIntent.logEntry, .7);
    }
    if (logVerb && _shortPhrase(low) && !explicitLog) add(VoiceIntent.logCreate, .4);

    final navTarget = VoiceLexicon.navigationTarget(low);
    if (navTarget != null && hasCue(low, VoiceLexicon.navigationCues)) add(VoiceIntent.navigate, .9);

    final eventNouns = hasCue(low, VoiceLexicon.eventNouns);
    final eventStart = _startsWithAny(low, VoiceLexicon.eventStarts.toList());
    final scheduleCue = _startsWithAny(low, <String>['schedule ', 'book ', 'set up ', 'put on my calendar ', 'add to my calendar ']);
    final taskWrapper = _startsWithAny(low, <String>[
      'i need to ',
      'i have to ',
      'i got to ',
      'i gotta ',
      'gotta ',
      'do not forget to ',
      'make sure i ',
      'make sure to ',
      'i should ',
      'i must ',
      'i want to ',
    ]);
    final taskVerbs = hasCue(low, VoiceLexicon.taskVerbs);
    final firstWord = low.split(' ').first;
    final actionStart = VoiceLexicon.taskVerbs.contains(firstWord) || VoiceLexicon.taskVerbs.any((v) => low.startsWith('$v '));

    if (scheduleCue && !_produceVerbIn(low)) add(VoiceIntent.event, .6);
    if (eventNouns) add(VoiceIntent.event, .45);
    if (eventStart && pnl.start != null) add(VoiceIntent.event, .3);
    if (taskWrapper) add(VoiceIntent.task, .6);
    if (taskWrapper && pnl.start != null && pnl.repeat == null) add(VoiceIntent.reminder, .45);
    if (actionStart && !_startsWithAny(low, <String>['start ', 'begin '])) add(VoiceIntent.task, .4);
    if (taskVerbs && (pnl.date != null && pnl.start == null || pnl.repeat != null)) add(VoiceIntent.task, .45);
    if (pnl.repeat != null && !birthday && !eventNouns && !reminderFirst && !alarm) {
      add(VoiceIntent.task, .65);
    }
    if (pnl.allDay) add(VoiceIntent.event, .4);
    if (pnl.start != null) add(VoiceIntent.event, .3);
    if (pnl.start != null && !eventNouns && !actionStart) add(VoiceIntent.reminder, .45);
    // A bare action with a clock time ("call mom at 5") is a timed reminder.
    final hasForDuration = RegExp(r'\bfor\s+(?:an?\s+)?' + kAmountRegex.pattern).hasMatch(low);
    if (pnl.start != null && actionStart && pnl.repeat == null && !hasForDuration) {
      add(VoiceIntent.reminder, .6);
    } else if (pnl.start != null && actionStart && !hasForDuration) {
      add(VoiceIntent.reminder, .3);
    }
    if (pnl.date != null && !eventNouns && !actionStart) add(VoiceIntent.task, .25);
    if (pnl.start == null && pnl.date == null && pnl.repeat != null) add(VoiceIntent.task, .2);
    final duration = extractDuration(low, now);
    if (duration.hasRange) add(VoiceIntent.event, .55);

    // Ensure every create intent is at least considered, then pick the best.
    for (final i in <VoiceIntent>[VoiceIntent.event, VoiceIntent.task, VoiceIntent.reminder]) {
      scores.putIfAbsent(i, () => 0);
    }
    // A structurally explicit command ("add a step X to Y") outranks a weak,
    // time-only guess from leftover words.
    if (subtask != null && subtask.command.isNotEmpty && (scores[VoiceIntent.addSubtask] ?? 0) >= .8) {
      return <VoiceIntent>[
        VoiceIntent.addSubtask,
        ...scores.keys.where((k) => k != VoiceIntent.addSubtask),
      ];
    }
    final ranked = scores.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final nonCreate = ranked.where((e) => !e.key.isCreate).toList();
    if (nonCreate.isNotEmpty && nonCreate.first.value >= .8 && nonCreate.first.value > (ranked.first.value)) {
      return <VoiceIntent>[nonCreate.first.key, ...ranked.where((e) => e.key != nonCreate.first.key).map((e) => e.key)];
    }
    return ranked.map((e) => e.key).toList();
  }

  /// Builds the alternate interpretations shown as chips under the card.
  List<VoiceOption> _rivals(
    List<VoiceIntent> ranked,
    String text,
    List<Item> items,
    List<LogDef> logs,
    DateTime now,
  ) {
    if (ranked.isEmpty) return const <VoiceOption>[];
    final top = ranked.first;
    final out = <VoiceOption>[];
    void consider(VoiceIntent intent, String label, String detail) {
      if (intent == top) return;
      if (out.any((o) => o.intent == intent)) return;
      // Only offer a rival that actually produces a valid draft.
      final draft = _dispatchSafely(intent, text, items, logs, now);
      if (draft == null || !draft.valid) return;
      out.add(VoiceOption(label: label, detail: detail, intent: intent, score: .7));
    }

    for (final intent in ranked.skip(1).take(2)) {
      if (intent.isCreate || intent.isLog) {
        consider(intent, intent.label, 'Make it a ${intent.label.toLowerCase()}');
      }
    }
    final logRank = _rankLogs(text, logs);
    if (out.length < 2 && logRank.best != null && logRank.bestScore >= .62 && !top.isLog) {
      out.add(VoiceOption(
        label: 'Log ${logRank.best!.name}',
        detail: 'Add a tracker entry instead',
        intent: VoiceIntent.logEntry,
        logId: logRank.best!.id,
        score: logRank.bestScore,
      ));
    }
    if (out.length < 2 && top.isLog && logRank.all.isNotEmpty) {
      for (final alt in logRank.all.skip(1).where((r) => r.score >= .55).take(1)) {
        out.add(VoiceOption(
          label: alt.def.name,
          detail: 'Log this instead',
          intent: VoiceIntent.logEntry,
          logId: alt.def.id,
          score: alt.score,
        ));
      }
    }
    return out.take(3).toList();
  }

  VoiceDraft? _dispatchSafely(VoiceIntent intent, String text, List<Item> items, List<LogDef> logs, DateTime now) {
    try {
      return _dispatch(intent, text, text, items, logs, now, null, null);
    } on Object {
      return null;
    }
  }

  List<VoiceOption> _dedupeOptions(List<VoiceOption> options) {
    final seen = <String>{};
    final out = <VoiceOption>[];
    for (final o in options) {
      final key = '${o.intent}|${o.logId}|${o.itemId}|${o.label}';
      if (seen.add(key)) out.add(o);
    }
    return out.take(4).toList();
  }

  // -------------------------------------------------------------------------
  // Shared helpers
  // -------------------------------------------------------------------------

  VoiceDraft _simple(VoiceIntent intent, String title, String spoken, double confidence, String reason) => VoiceDraft(
        intent: intent,
        title: title,
        fields: <VoiceField>[VoiceField(id: VoiceFieldId.title, label: 'Action', value: title.toLowerCase(), editable: false)],
        confidence: confidence,
        spoken: spoken,
        reason: reason,
      );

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

  bool _startsWithAny(String text, List<String> phrases) => startsWithAny(text, phrases);

  bool startsWithAny(String text, List<String> phrases) {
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
      'set done',
      'set as done',
      'finished',
      'completed',
      'got it done',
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

  bool _hasDeleteMarker(String text) => hasCue(text, VoiceLexicon.deleteCues) || hasCue(text, VoiceLexicon.cancelCues);

  bool _isFocus(String text) {
    if (!RegExp(r'\b(focus|pomodoro|deep work|timer)\b').hasMatch(text)) return false;
    final timer = RegExp(r'\b(?:set\s+(?:a\s+)?)?(?:a\s+)?timer\b|\bcountdown timer\b').hasMatch(text) &&
        !RegExp(r'\b(?:focus|pomodoro|deep work)\b').hasMatch(text);
    if (timer) return true;
    return _startsWithAny(text, <String>[
      'focus',
      'start focus',
      'start a focus',
      'start a',
      'pomodoro',
      'deep work',
      'start deep work',
      'begin focus',
      'begin a focus',
    ]);
  }

  List<String> _words(String text) => text.split(' ').where((w) => w.isNotEmpty).toList();

  // -------------------------------------------------------------------------
  // Ranking
  // -------------------------------------------------------------------------

  ({LogDef? best, double bestScore, List<({LogDef def, double score})> all}) _rankLogs(
    String text,
    List<LogDef> logs,
  ) {
    if (logs.isEmpty) return (best: null, bestScore: 0, all: const <({LogDef def, double score})>[]);
    final key = matchKey(text);
    final derived = logNameFrom(stripCommandScaffolding(text));
    final all = <({LogDef def, double score})>[];
    for (final def in logs) {
      final defKey = matchKey(def.name);
      var score = math.max(similarity(text, def.name), similarity(derived, def.name));
      if (defKey.isNotEmpty && key.contains(defKey)) score = math.max(score, .98);
      // "watered the plants" → tracker "Water plants".
      final words = defKey.split(' ');
      if (words.length > 1 && words.every((w) => RegExp(r'\b' + RegExp.escape(w) + r'\b').hasMatch(key))) {
        score = math.max(score, .9);
      }
      all.add((def: def, score: score));
    }
    all.sort((a, b) => b.score.compareTo(a.score));
    return (best: all.first.def, bestScore: all.first.score, all: all);
  }

  List<({Item item, double score})> _rankItems(String phrase, List<Item> candidates) {
    final all = <({Item item, double score})>[];
    final key = matchKey(phrase);
    if (key.isEmpty) return all;
    for (final item in candidates) {
      var score = similarity(phrase, item.title);
      final itemKey = matchKey(item.title);
      if (itemKey == key) score = 1;
      if (semanticMatch(itemKey, key)) score = math.max(score, .92);
      if (score > .35) all.add((item: item, score: score));
    }
    all.sort((a, b) {
      if ((a.score - b.score).abs() < .001) {
        // Shorter titles are usually the intended, more specific match.
        return a.item.title.length.compareTo(b.item.title.length);
      }
      return b.score.compareTo(a.score);
    });
    return all;
  }

  // -------------------------------------------------------------------------
  // Formatting helpers shared by the create/command parsers
  // -------------------------------------------------------------------------

  String _fieldTime(String? t, String hour) => t == null ? '' : fmtT(t, hour: hour);

  String _fieldDay(String? k, String today, String hour) {
    if (k == null) return '';
    final d = diffD(today, k).abs();
    final label = dayLabel(k, today: today);
    if (d > 7) return '$label ${pd(k).year == pd(today).year ? '' : pd(k).year}'.trim();
    return label;
  }
}

/// Token-set comparison that tolerates word order and a missing object:
/// "rent pay" matches "pay rent", "dishes do" matches "do the dishes".
bool semanticMatch(String itemKey, String phraseKey) {
  if (itemKey.isEmpty || phraseKey.isEmpty) return false;
  final iw = itemKey.split(' ').toSet();
  final pw = phraseKey.split(' ').toSet();
  if (pw.length < 2 || iw.length < 2) return false;
  var overlap = 0;
  for (final w in pw) {
    if (iw.contains(w)) overlap++;
  }
  final ratio = overlap / pw.length;
  return ratio >= .7 && overlap > 0;
}
