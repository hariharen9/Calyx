part of 'voice_engine.dart';

/// Item commands: complete, reopen, delete, add a subtask, and the follow-up
/// creates they can schedule ("... then email sam tomorrow").
extension _CommandParsing on VoiceEngine {
  VoiceDraft _itemCommand(
    String text,
    VoiceIntent intent,
    String spoken,
    List<Item> items,
    DateTime now,
    String? forceItemId,
  ) {
    final split = intent == VoiceIntent.addSubtask ? _subtaskSplit(text) : null;
    final extra = _splitFollowUp(split?.command ?? text);
    final commandOnly = extra.command;
    final target = _commandTarget(commandOnly, intent);
    final candidates = switch (intent) {
      VoiceIntent.completeTask => items.where((i) => i.type == ItemType.task && !i.done).toList(),
      VoiceIntent.reopenTask => items.where((i) => i.type == ItemType.task && i.done).toList(),
      VoiceIntent.addSubtask => items.where((i) => i.type == ItemType.task).toList(),
      _ => items.where((i) => !i.done || i.type != ItemType.task).toList(),
    };
    final ranked = _rankItems(intent == VoiceIntent.addSubtask ? _subtaskTarget(commandOnly) : target, candidates);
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
    final ambiguous = ranked.length > 1 && ranked[0].score - ranked[1].score < .1;
    final options = ranked
        .where((r) => r.item.id != chosen?.id && r.score >= .45)
        .take(3)
        .map((r) => VoiceOption(
              label: r.item.title,
              detail: r.item.date == null ? 'Anytime' : _fieldDay(r.item.date, ymd(now), '24h'),
              intent: intent,
              itemId: r.item.id,
              score: r.score,
            ))
        .toList();

    if (chosen == null) {
      final cleaned = _cleanSpokenTitle(target, fallback: 'That item');
      return VoiceDraft(
        intent: intent,
        title: cleaned,
        targetTitle: cleaned,
        confidence: .3,
        spoken: spoken,
        reason: 'I could not find a matching ${intent == VoiceIntent.deleteItem ? 'item' : 'task'}. Try saying its name.',
        valid: false,
        options: options,
      );
    }

    final companions = <VoiceDraft>[];
    if (extra.rest.isNotEmpty) {
      final followUp = _create(
        _followUpWithContext(extra.rest, chosen),
        extra.intentHint ?? VoiceIntent.task,
        spoken,
        const <LogDef>[],
        now,
      );
      if (followUp.valid) companions.add(followUp);
    }

    final step = split?.step ?? (intent == VoiceIntent.addSubtask ? _stepFromPhrase(commandOnly) : null);
    final title = intent == VoiceIntent.addSubtask && step != null ? step : chosen.title;
    final fields = <VoiceField>[
      VoiceField(id: VoiceFieldId.title, label: intent == VoiceIntent.addSubtask ? 'New step' : 'Task', value: title),
      VoiceField(
        id: VoiceFieldId.date,
        label: 'When',
        value: chosen.date == null ? 'Anytime' : _fieldDay(chosen.date, ymd(now), '24h'),
        editable: false,
      ),
    ];
    return VoiceDraft(
      intent: intent,
      title: title,
      date: chosen.date,
      targetId: chosen.id,
      targetTitle: chosen.title,
      subtask: step,
      companions: companions,
      fields: fields,
      confidence: chosenId == forceItemId ? .97 : (ambiguous ? .55 : (.72 + .26 * score).clamp(0, .97)),
      spoken: spoken,
      reason: switch (intent) {
        VoiceIntent.deleteItem => 'Matched “${chosen.title}”',
        VoiceIntent.reopenTask => 'Matched “${chosen.title}”',
        VoiceIntent.addSubtask => 'Adding a step to “${chosen.title}”',
        _ => 'Matched “${chosen.title}”${chosen.date != null ? ' · ${chosen.date}' : ''}',
      },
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
          'finished',
          'completed',
          'set as done',
          'set done',
          'all done with',
          'got it done',
          'did that',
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
      VoiceIntent.addSubtask => <String>[
          'add a subtask to',
          'add a step to',
          'add a subtask',
          'add a step',
          'add subtask',
          'add step',
        ],
      _ => <String>['delete', 'remove', 'archive', 'get rid of', 'throw away', 'erase', 'cancel the', 'cancel my', 'cancel that', 'cancel it'],
    };
    var s = stripPrefixes(text, prefixes);
    s = stripPrefixes(s, <String>['the', 'my', 'a', 'an']);
    for (final suffix in <String>[
      'as done',
      'as complete',
      'as finished',
      'from my list',
      'off my list',
      'on my list',
      'from the list',
      'please',
      'done',
      'complete',
      'completed',
      'finished',
    ]) {
      if (s.toLowerCase().endsWith(' $suffix')) {
        s = s.substring(0, s.length - suffix.length - 1).trim();
      }
    }
    return s.trim();
  }

  String _subtaskTarget(String text) {
    final split = _subtaskSplit(text);
    if (split != null) return split.command;
    final m = RegExp(r'^(?:add|append)\s+(?:a\s+)?(.+?)\s+(?:to|on)\s+(?:the\s+)?(.+)$').firstMatch(text);
    if (m != null) return m[2]!;
    return _commandTarget(text, VoiceIntent.addSubtask);
  }

  String? _stepFromPhrase(String text) {
    final m = RegExp(r'^(?:add|append)\s+(?:a\s+)?(?:subtask|step)\s+(.+?)(?:\s+to\s+.*)?$').firstMatch(text);
    if (m != null) return cleanTitle(m[1]!);
    return null;
  }

  /// Command half of an utterance, used for intent scoring.
  String _commandWithoutFollowUp(String text) {
    final extra = _splitFollowUp(text);
    return extra.rest.isEmpty ? text : extra.command;
  }

  /// "mark pay rent done then email sam tomorrow" → command + follow-up.
  ({String command, String rest, VoiceIntent? intentHint}) _splitFollowUp(String text) {
    final m = RegExp(r'\b(?:and then|then|and also|and add)\b').firstMatch(text);
    if (m == null) return (command: text, rest: '', intentHint: null);
    final left = text.substring(0, m.start).trim();
    final right = text.substring(m.end).trim();
    if (left.isEmpty || right.isEmpty) return (command: text, rest: '', intentHint: null);
    return (command: left, rest: right, intentHint: VoiceIntent.task);
  }

  /// Follow-ups inherit the completed task's day when they carry no date.
  String _followUpWithContext(String rest, Item task) {
    if (task.date == null) return rest;
    if (RegExp(r'\b(today|tomorrow|tonight|next|monday|tuesday|wednesday|thursday|friday|saturday|sunday|jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)\b')
        .hasMatch(rest)) {
      return rest;
    }
    return '$rest by ${_dayPhrase(task.date!)}';
  }

  String _dayPhrase(String key) {
    final d = pd(key);
    return '${kDayShort[d.weekday % 7]} ${d.day} ${kMonthShort[d.month - 1]}';
  }

  VoiceDraft _navigate(String text, String spoken) {
    final target = VoiceLexicon.navigationTarget(text);
    if (target == null) return _simple(VoiceIntent.unknown, '', spoken, .2, 'No destination');
    final label = VoiceLexicon.navigationLabel(target);
    return VoiceDraft(
      intent: VoiceIntent.navigate,
      title: label,
      navTarget: target,
      fields: <VoiceField>[VoiceField(id: VoiceFieldId.title, label: 'Destination', value: label, editable: false)],
      confidence: .95,
      spoken: spoken,
      reason: 'Open $label',
    );
  }

  /// Focus session or plain countdown timer ("set a 10 minute timer to stretch").
  VoiceDraft _focus(String text, String spoken, DateTime now) {
    final timer = RegExp(r'\b(?:set\s+(?:a\s+)?)?(?:a\s+)?timer\b|\bcountdown timer\b').hasMatch(text);
    final explicitFocus = RegExp(r'\b(focus|pomodoro|deep work)\b').hasMatch(text);
    final span = extractDuration(text, now);
    final minuteMatch = RegExp(r'\b(\d{1,3})\s*(?:min|mins|minute|minutes|m)\b').firstMatch(text);
    final bareMinutes = RegExp(r'\b(?:focus|pomodoro|deep work|timer)\s+(?:for\s+)?(\d{1,3})\b').firstMatch(text);
    final minutes = span.minutes ??
        extractForMinutes(text).minutes ??
        int.tryParse(minuteMatch?[1] ?? '') ??
        int.tryParse(bareMinutes?[1] ?? '');
    var rest = text
        .replaceAll(RegExp(r'\b(?:in|for)\s+\d{1,3}\s*(?:min|mins|minute|minutes|m)\b'), ' ')
        .replaceAll(RegExp(r'\b\d{1,3}\s*(?:min|mins|minute|minutes|m)\b'), ' ')
        .replaceAll(RegExp(r'\b(?:set\s+)?(?:a\s+)?timer\b'), ' ')
        .replaceAll(RegExp(r'\b(?:deep\s+)?focus\s*session\b'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    rest = stripPrefixes(rest, <String>[
      'start a focus session on',
      'start a focus session for',
      'start focus on',
      'start focus for',
      'start focus',
      'start a deep work',
      'start deep work on',
      'start deep work',
      'start a',
      'begin focus',
      'begin a focus',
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
      'timer to',
      'timer',
    ]);
    rest = stripCommandScaffolding(rest);
    rest = rest
        .replaceAll(RegExp(r'^(?:on|for|to)\s+'), '')
        .replaceAll(RegExp(r'\b\d{1,3}\b'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final isTimer = timer && !explicitFocus;
    final title = _cleanSpokenTitle(rest, fallback: isTimer ? 'Timer' : 'Deep focus');
    final mins = (minutes ?? (isTimer ? 5 : null))?.clamp(1, 180);
    return VoiceDraft(
      intent: VoiceIntent.focus,
      title: title,
      focusTitle: title,
      focusMinutes: mins,
      isTimer: isTimer,
      fields: <VoiceField>[
        VoiceField(id: VoiceFieldId.title, label: isTimer ? 'Timer' : 'Focus on', value: title),
        if (mins != null) VoiceField(id: VoiceFieldId.time, label: 'Length', value: '$mins min', editable: true),
      ],
      confidence: .92,
      spoken: spoken,
      reason: isTimer
          ? 'Countdown timer${mins == null ? '' : ' for $mins minutes'}'
          : (mins == null ? 'Start a focus session' : 'Start a $mins-minute focus session'),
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
      'new note titled',
      'new note',
      'create a note',
      'create note',
      'new document',
      'page called',
      'page',
      'note called',
      'note',
    ]);
    final title = _cleanSpokenTitle(rest, fallback: 'Untitled page');
    return VoiceDraft(
      intent: VoiceIntent.createPage,
      title: title,
      pageTitle: title,
      fields: <VoiceField>[VoiceField(id: VoiceFieldId.title, label: 'Page', value: title)],
      confidence: .9,
      spoken: spoken,
      reason: 'Create a new page',
    );
  }
}
