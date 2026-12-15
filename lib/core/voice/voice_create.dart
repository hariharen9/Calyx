part of 'voice_engine.dart';

/// Creates: event, task, reminder, alarm, birthday, countdown, and the two log
/// intents. Every handler returns a draft whose [VoiceDraft.fields] are the
/// human-readable interpretation shown in the review card.
extension _CreateParsing on VoiceEngine {
  /// Thread-local "today" for the log helpers, set by [_log] from the testable
  /// clock so labels and back-dating never read the wall clock directly.
  static String _today = '';
  static VoiceSpan _extractedTime = const VoiceSpan();

  VoiceDraft _create(
    String text,
    VoiceIntent intent,
    String spoken,
    List<LogDef> logs,
    DateTime now,
  ) {
    final today = ymd(now);
    final explicit = _explicitTypeCue(text, intent);
    final base = stripCommandScaffolding(text);
    final withType = _stripIntentPrefixes(base, intent);
    var rest = withType.trim().isEmpty ? base : withType;
    if (rest.trim().isEmpty) rest = text;

    final priority = extractPriority(rest);
    rest = priority.rest;
    final location = intent == VoiceIntent.countdown ? (loc: null, rest: rest) : extractLocation(rest);
    rest = location.rest;

    final relFirst = intent == VoiceIntent.reminder || intent == VoiceIntent.alarm;
    final span = extractDuration(rest, now, relativeFirst: relFirst);
    final pnl = parseNL(rest, now);

    var date = pnl.date;
    var start = pnl.start;
    var end = pnl.end;
    var allDay = pnl.allDay;
    var repeat = pnl.repeat;
    final durationMin = extractForMinutes(rest).minutes;
    var defaultedTime = false;
    var missingTime = false;

    if (span.relative && span.start != null) {
      date = span.startDate ?? today;
      start = span.start;
      end = null;
    } else {
      if (start == null && span.start != null) start = span.start;
      if (end == null && span.end != null) end = span.end;
      if (span.hasRange) {
        start = span.start;
        end = span.end;
      }
    }

    final wake = hasCue(text, <String>{'wake', 'wake me', 'wake up', 'wake me up'});
    final fallbackTitle = switch (intent) {
      VoiceIntent.alarm => wake ? 'Wake up' : 'Alarm',
      VoiceIntent.birthday => 'Birthday',
      VoiceIntent.countdown => 'Countdown',
      VoiceIntent.reminder => '',
      _ => '',
    };

    String? alert;
    switch (intent) {
      case VoiceIntent.alarm:
        alert = 'loud';
        start ??= _bareAlarmTime(text);
        if (start != null) {
          final noMeridiem = !RegExp(r'\b(am|pm)\b').hasMatch(text);
          final hour = minOf(start) ~/ 60;
          if (noMeridiem && hour >= 13 && hour <= 18) {
            final bare = RegExp(r'\b(?:at|for)\s+(\d{1,2})\b').firstMatch(text);
            if (bare != null) {
              final n = int.parse(bare[1]!);
              if (n >= 1 && n <= 6) start = hm(n * 60);
            } else if (hour < 12) {
              start = hm(((hour % 12) + 12) * 60 + minOf(start) % 60);
            }
          }
        }
        if (start == null) {
          start = '07:00';
          date = addKey(today, 1);
          defaultedTime = true;
        } else {
          date ??= today;
          if (!atTime(date, start).isAfter(now) && date.compareTo(today) <= 0) date = addKey(date, 1);
        }
        end = null;
        allDay = false;
        repeat = null;
      case VoiceIntent.reminder:
        end = null;
        allDay = false;
        _extractedTime = extractDuration(text, now, relativeFirst: true);
        if (start == null) {
          final rel = _extractedTime.minutes;
          if (rel != null) {
            final d = nowMin(now).ceil() + rel;
            date = d >= 1440 ? addKey(today, d ~/ 1440) : today;
            start = hm(d % 1440);
          } else if (date != null && date != today) {
            start = '09:00';
          } else {
            // A reminder without a time is useless; ask instead of guessing.
            missingTime = true;
          }
        }
        date ??= today;
        if (!missingTime && date.compareTo(today) == 0 && start != null && !atTime(date, start).isAfter(now)) {
          if (_extractedTime.minutes == null) missingTime = true;
        }
      case VoiceIntent.event:
        date ??= today;
        if (allDay) {
          start = null;
          end = null;
        } else {
          if (start == null) {
            start = '09:00';
            defaultedTime = true;
          }
          end ??= hm(minOf(start) + (durationMin ?? 60));
          if (minOf(end) <= minOf(start)) end = hm(minOf(start) + (durationMin ?? 60));
          repeat = null;
        }
      case VoiceIntent.task:
        if (repeat == null) start = null;
        if (start != null) date ??= today;
        end = null;
        allDay = false;
      case VoiceIntent.birthday:
        date ??= today;
        allDay = true;
        start = null;
        end = null;
        repeat = kRepeatPresets['yearly'];
      case VoiceIntent.countdown:
        date ??= today;
        start = null;
        end = null;
        allDay = false;
        repeat = null;
      default:
        break;
    }

    var title = _cleanSpokenTitle(pnl.title.isEmpty ? rest : stripTimePhrases(pnl.title), fallback: fallbackTitle);
    if (intent == VoiceIntent.event && title.toLowerCase() == 'again') title = '';
    if (title.toLowerCase().startsWith('merry christmas')) title = 'Christmas';

    var confidence = explicit ? .95 : .82;
    var reason = explicit ? 'You said “${intent.label.toLowerCase()}”' : _reasonFor(intent);

    if (intent == VoiceIntent.reminder) reason = explicit ? 'You asked to be reminded' : 'A time without an action → reminder';
    if (intent == VoiceIntent.countdown && fromBirthdayCue(text)) reason = 'Birthday countdown';

    var valid = title.trim().isNotEmpty;
    if (!valid) {
      confidence = .28;
      valid = false;
      reason = switch (intent) {
        VoiceIntent.reminder => 'What should I remind you about?',
        VoiceIntent.alarm => 'What is the alarm for?',
        _ => 'I need a title for this',
      };
    }
    final missingTitle = !valid;

    if (valid && intent == VoiceIntent.reminder && missingTime) {
      confidence = math.min(confidence, .55);
      reason = 'No time heard — pick one before saving';
    }
    if (valid && intent == VoiceIntent.reminder && date != null && start != null && atTime(date, start).isBefore(now)) {
      date = addKey(date, 1);
      reason = 'That time passed — moved to tomorrow';
    }
    if (defaultedTime && intent == VoiceIntent.alarm) {
      confidence = .54;
      reason = 'No time heard — defaulted to 7:00 AM tomorrow';
    }
    if (valid && intent != VoiceIntent.task && !allDay && start == null && !missingTime && intent != VoiceIntent.countdown) {
      missingTime = true;
    }

    final logRank = _rankLogs(stripTimePhrases(text), logs);
    final options = <VoiceOption>[];
    if (logRank.best != null && logRank.bestScore >= .72) {
      options.add(VoiceOption(
        label: 'Log ${logRank.best!.name}',
        detail: 'Treat this as a tracker entry instead',
        intent: VoiceIntent.logEntry,
        logId: logRank.best!.id,
        score: logRank.bestScore,
      ));
    }
    // Offer the opposite create type as a one-tap alternative.
    final alt = switch (intent) {
      VoiceIntent.event => VoiceIntent.task,
      VoiceIntent.task => start == null && pnl.start == null ? VoiceIntent.event : VoiceIntent.reminder,
      VoiceIntent.reminder => VoiceIntent.event,
      VoiceIntent.alarm => VoiceIntent.reminder,
      VoiceIntent.countdown => VoiceIntent.event,
      _ => null,
    };
    if (alt != null && valid) {
      options.add(VoiceOption(
        label: alt.label,
        detail: 'Add it as a ${alt.label.toLowerCase()} instead',
        intent: alt,
        score: .7,
      ));
    }

    final fields = <VoiceField>[
      if (!missingTitle) VoiceField(id: VoiceFieldId.title, label: 'Title', value: title),
      VoiceField(
        id: VoiceFieldId.date,
        label: 'Date',
        value: date == null ? 'Anytime' : _fieldDay(date, today, '24h'),
        editable: intent != VoiceIntent.birthday,
      ),
      if (allDay)
        const VoiceField(id: VoiceFieldId.time, label: 'Time', value: 'All day', editable: false)
      else if (start != null && intent != VoiceIntent.countdown)
        VoiceField(
          id: VoiceFieldId.time,
          label: intent == VoiceIntent.reminder || intent == VoiceIntent.alarm || intent == VoiceIntent.task
              ? 'At'
              : 'Time',
          value: end != null && intent == VoiceIntent.event
              ? '${_fieldTime(start, '24h')} – ${_fieldTime(end, '24h')}'
              : _fieldTime(start, '24h'),
          editable: !defaultedTime,
        )
      else if (intent == VoiceIntent.task || intent == VoiceIntent.countdown)
        VoiceField(
          id: VoiceFieldId.time,
          label: 'Time',
          value: intent == VoiceIntent.countdown ? 'Counts down' : 'Anytime',
          editable: false,
        ),
      if (intent == VoiceIntent.task)
        VoiceField(
          id: VoiceFieldId.priority,
          label: 'Priority',
          value: priorityLabel(priority.pri ?? pnl.pri ?? 'med'),
          editable: true,
        ),
      if (repeat != null)
        VoiceField(id: VoiceFieldId.repeat, label: 'Repeats', value: repLabel(repeat), editable: true),
      if (location.loc != null) VoiceField(id: VoiceFieldId.location, label: 'Where', value: location.loc!, editable: true),
    ];

    return VoiceDraft(
      intent: intent,
      title: title,
      date: date,
      start: start,
      end: end,
      allDay: allDay,
      loc: location.loc,
      notes: pnl.notes,
      pri: intent == VoiceIntent.task ? (priority.pri ?? pnl.pri ?? 'med') : (priority.pri ?? pnl.pri),
      alert: alert,
      repeat: repeat,
      fields: fields,
      confidence: confidence,
      spoken: spoken,
      reason: reason,
      valid: valid && !missingTitle,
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

  bool fromBirthdayCue(String text) => RegExp(r'\bbirthday\b|\bbday\b').hasMatch(text);

  bool _explicitTypeCue(String text, VoiceIntent intent) {
    final prefixes = switch (intent) {
      VoiceIntent.task => <String>['task', 'todo', 'to do', 'to-do'],
      VoiceIntent.event => <String>['event', 'schedule', 'book'],
      VoiceIntent.reminder => <String>['remind', 'reminder', 'alert me', 'notify me', 'ping me', 'remember to'],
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
          'remind me that',
          'remind me at',
          'remind me for',
          'remind me in',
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
      VoiceIntent.birthday => <String>['birthday for', 'birthday of', 'birthday', 'bday for', 'bday', 'b-day'],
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
          'how many days until',
          'how long until',
        ],
      _ => const <String>[],
    };
    return stripPrefixes(text, prefixes);
  }

  /// "alarm for 6" leaves a bare number after the cue is removed.
  String? _bareAlarmTime(String text) {
    final m = RegExp(r'\b(?:alarm|wake(?:\s+me)?(?:\s+up)?|for|at)\s+(\d{1,2})(?::(\d{2}))?\s*$').firstMatch(text);
    if (m == null) {
      final words = RegExp(r'\b(?:alarm|wake(?:\s+me)?(?:\s+up)?|for|at)\s+((?:' + kHourWords.join('|') + r')(?:\s+(?:thirty|fifteen|forty five|ten|twenty))?)\s*$')
          .firstMatch(text);
      if (words != null) {
        final parts = words[1]!.split(' ');
        final clock = clockFromWords(parts.first, parts.length > 1 ? parts.sublist(1).join(' ') : null);
        if (clock != null) {
          final hour = int.parse(clock.split(':').first);
          return hm((hour % 12) * 60 + minOf(clock) % 60);
        }
      }
      return null;
    }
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
    final today = ymd(now);
    final cost = extractCost(stripCommandScaffolding(text));
    final dated = _logDate(cost.rest, now);
    final rank = _rankLogs(cost.rest, logs);
    final note = _logNote(cost.rest);
    _today = today;

    if (forceLogId != null) {
      for (final l in logs) {
        if (l.id == forceLogId) {
          return _logEntryDraft(l, dated, cost.cost, spoken, 1, const <VoiceOption>[], note: note);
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
      return _logEntryDraft(rank.best!, dated, cost.cost, spoken, rank.bestScore, alternatives, note: note);
    }

    final name = logNameFrom(cost.rest);
    final title = name.isEmpty ? 'New tracker' : name;
    final icon = VoiceLexicon.logIconFor(title);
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
      date: dated,
      logName: title,
      icon: icon,
      logTarget: VoiceLexicon.logTargetFor(icon),
      cost: cost.cost,
      notes: note,
      fields: <VoiceField>[
        VoiceField(id: VoiceFieldId.title, label: 'Tracker', value: title),
        VoiceField(id: VoiceFieldId.date, label: 'Logged for', value: _fieldDay(dated, today, '24h'), editable: true),
        if (cost.cost != null) VoiceField(id: VoiceFieldId.cost, label: 'Cost', value: _money(cost.cost!), editable: true),
        if (note != null) VoiceField(id: VoiceFieldId.location, label: 'Note', value: note, editable: true),
      ],
      confidence: options.isEmpty ? .68 : .6,
      spoken: spoken,
      reason: 'New tracker — I will create it and log ${dated == today ? 'today' : dayLabel(dated, today: today).toLowerCase()}',
      valid: title.isNotEmpty && title != 'New tracker',
      options: options,
    );
  }

  VoiceDraft _logEntryDraft(
    LogDef def,
    String date,
    double? cost,
    String spoken,
    double score,
    List<VoiceOption> options, {
    String? note,
  }) {
    final today = _today.isEmpty ? ymd(DateTime.now()) : _today;
    return VoiceDraft(
      intent: VoiceIntent.logEntry,
      title: def.name,
      date: date,
      logId: def.id,
      logName: def.name,
      icon: def.icon,
      cost: cost,
      notes: note,
      fields: <VoiceField>[
        VoiceField(id: VoiceFieldId.title, label: 'Tracker', value: def.name, editable: false),
        VoiceField(id: VoiceFieldId.date, label: 'Logged for', value: dayLabel(date, today: today), editable: true),
        if (cost != null) VoiceField(id: VoiceFieldId.cost, label: 'Cost', value: _money(cost), editable: true),
        if (note != null) VoiceField(id: VoiceFieldId.location, label: 'Note', value: note, editable: true),
      ],
      confidence: (.72 + .27 * score).clamp(0, .99),
      spoken: spoken,
      reason: cost == null ? 'Matched your “${def.name}” tracker' : 'Matched “${def.name}” and heard a cost',
      valid: true,
      options: options,
    );
  }

  String? _logNote(String text) {
    final m = RegExp(r'\b(?:because|since)\s+(.+)$').firstMatch(text);
    if (m != null) return _titleCase(m[1]!.trim());
    return null;
  }

  String _logDate(String text, DateTime now) {
    final today = ymd(now);
    final pnl = parseNL(text, now);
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
    if (pnl.date != null) return pnl.date!;
    final yesterday = RegExp(r'\byesterday\b').hasMatch(text);
    return yesterday ? addKey(today, -1) : today;
  }

  String _money(double value) {
    if (value == value.roundToDouble()) return '\$${value.toInt()}';
    return '\$${value.toStringAsFixed(2)}';
  }
}
