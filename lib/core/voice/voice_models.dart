import '../../data/models/item.dart';

/// Everything voice can do. The first six create a calendar object, the log
/// intents touch a tracker, and the rest are spoken commands.
///
/// The command intents (`completeTask` … `addSubtask`) each carry up to one
/// follow-up create in [VoiceDraft.companions], so "finish the report by friday"
/// can both complete the task and schedule the next step.
enum VoiceIntent {
  event,
  task,
  reminder,
  alarm,
  birthday,
  countdown,
  logEntry,
  logCreate,
  completeTask,
  reopenTask,
  deleteItem,
  addSubtask,
  createPage,
  focus,
  navigate,
  undo,
  cancel,
  unknown;

  bool get isCreate =>
      this == event ||
      this == task ||
      this == reminder ||
      this == alarm ||
      this == birthday ||
      this == countdown;

  bool get isLog => this == logEntry || this == logCreate;

  bool get isItemCommand => this == completeTask || this == reopenTask || this == deleteItem || this == addSubtask;

  ItemType? get itemType => switch (this) {
        VoiceIntent.event => ItemType.event,
        VoiceIntent.task => ItemType.task,
        VoiceIntent.reminder || VoiceIntent.alarm => ItemType.reminder,
        VoiceIntent.birthday => ItemType.birthday,
        _ => null,
      };

  String get label => switch (this) {
        VoiceIntent.event => 'Event',
        VoiceIntent.task => 'Task',
        VoiceIntent.reminder => 'Reminder',
        VoiceIntent.alarm => 'Alarm',
        VoiceIntent.birthday => 'Birthday',
        VoiceIntent.countdown => 'Countdown',
        VoiceIntent.logEntry => 'Log entry',
        VoiceIntent.logCreate => 'New tracker',
        VoiceIntent.completeTask => 'Complete task',
        VoiceIntent.reopenTask => 'Reopen task',
        VoiceIntent.deleteItem => 'Delete',
        VoiceIntent.addSubtask => 'Add step',
        VoiceIntent.createPage => 'Page',
        VoiceIntent.focus => 'Focus',
        VoiceIntent.navigate => 'Open',
        VoiceIntent.undo => 'Undo',
        VoiceIntent.cancel => 'Cancel',
        VoiceIntent.unknown => 'Not understood',
      };

  String get icon => switch (this) {
        VoiceIntent.event => 'cal',
        VoiceIntent.task => 'tasks',
        VoiceIntent.reminder => 'bell',
        VoiceIntent.alarm => 'bell',
        VoiceIntent.birthday => 'gift',
        VoiceIntent.countdown => 'hourglass',
        VoiceIntent.logEntry || VoiceIntent.logCreate => 'track',
        VoiceIntent.completeTask => 'check',
        VoiceIntent.reopenTask => 'undo',
        VoiceIntent.deleteItem => 'trash',
        VoiceIntent.addSubtask => 'tasks',
        VoiceIntent.createPage => 'note',
        VoiceIntent.focus => 'clock',
        VoiceIntent.navigate => 'arrow',
        VoiceIntent.undo => 'undo',
        VoiceIntent.cancel => 'x',
        VoiceIntent.unknown => 'spark',
      };
}

/// One alternative parse of the same words: a different type, a different
/// tracker, or a different item. Rendered as a one-tap chip.
class VoiceOption {
  const VoiceOption({
    required this.label,
    this.detail,
    this.intent,
    this.logId,
    this.itemId,
    this.score = 0,
  });

  final String label;
  final String? detail;

  /// Re-run understanding with this intent.
  final VoiceIntent? intent;

  /// Re-run understanding against this specific tracker.
  final String? logId;

  /// Re-run understanding against this specific item.
  final String? itemId;
  final double score;
}

/// One field shown (and edited) in the review card.
enum VoiceFieldId { type, title, date, time, priority, repeat, location, cost }

class VoiceField {
  const VoiceField({
    required this.id,
    required this.label,
    required this.value,
    this.icon,
    this.editable = true,
  });

  final VoiceFieldId id;
  final String label;

  /// Already formatted for display with the user's 12h/24h preference.
  final String value;
  final String? icon;
  final bool editable;
}

/// One understood capture or command, ready to commit.
class VoiceDraft {
  const VoiceDraft({
    required this.intent,
    this.title = '',
    this.date,
    this.start,
    this.end,
    this.allDay = false,
    this.loc,
    this.notes,
    this.pri,
    this.alert,
    this.repeat,
    this.k = 1,
    this.logId,
    this.logName,
    this.icon,
    this.logTarget,
    this.cost,
    this.targetId,
    this.targetTitle,
    this.subtask,
    this.pageTitle,
    this.navTarget,
    this.focusTitle,
    this.focusMinutes,
    this.isTimer = false,
    this.companions = const <VoiceDraft>[],
    this.fields = const <VoiceField>[],
    this.confidence = .5,
    this.spoken = '',
    this.reason = '',
    this.valid = true,
    this.options = const <VoiceOption>[],
  });

  final VoiceIntent intent;
  final String title;
  final String? date;
  final String? start;
  final String? end;
  final bool allDay;
  final String? loc;
  final String? notes;
  final String? pri;

  /// `loud` for a spoken alarm; null inherits the app preference.
  final String? alert;
  final Repeat? repeat;
  final int k;

  final String? logId;
  final String? logName;
  final String? icon;
  final int? logTarget;
  final double? cost;

  /// Item commands: the matched item and, for [VoiceIntent.addSubtask], the
  /// step text.
  final String? targetId;
  final String? targetTitle;
  final String? subtask;

  final String? pageTitle;
  final String? navTarget;
  final String? focusTitle;
  final int? focusMinutes;

  /// Focus started as a countdown ("5 minute timer") rather than a session.
  final bool isTimer;

  /// Extra creates that belong to this command ("... then email sam").
  final List<VoiceDraft> companions;

  /// The interpreted details, in display order, formatted for the UI.
  final List<VoiceField> fields;

  final double confidence;
  final String spoken;

  /// Short, human-readable why-this-was-understood line.
  final String reason;
  final bool valid;
  final List<VoiceOption> options;

  bool get isLoud => alert == 'loud';

  /// Creates and log commands are the ones the review card can edit inline.
  bool get isEditable => intent.isCreate || intent == VoiceIntent.logEntry || intent == VoiceIntent.logCreate;

  /// Whether a one-tap auto-add is safe: a plain create with no unknown
  /// details, strong signal, and no competing interpretation.
  bool get confident {
    if (!valid || !intent.isCreate) return false;
    // Reminders are never auto-added: a wrong time is the most costly mistake.
    if (intent == VoiceIntent.reminder) return false;
    if (intent == VoiceIntent.task && (date == null || date!.isEmpty)) return false;
    if (confidence < .7) return false;
    return companions.isEmpty;
  }

  VoiceDraft copyWith({
    VoiceIntent? intent,
    String? title,
    Object? date = _keep,
    Object? start = _keep,
    Object? end = _keep,
    bool? allDay,
    Object? loc = _keep,
    Object? notes = _keep,
    Object? pri = _keep,
    Object? alert = _keep,
    Object? repeat = _keep,
    int? k,
    Object? logId = _keep,
    Object? logName = _keep,
    Object? icon = _keep,
    Object? logTarget = _keep,
    Object? cost = _keep,
    Object? targetId = _keep,
    Object? targetTitle = _keep,
    Object? subtask = _keep,
    Object? pageTitle = _keep,
    Object? navTarget = _keep,
    Object? focusTitle = _keep,
    Object? focusMinutes = _keep,
    bool? isTimer,
    List<VoiceDraft>? companions,
    List<VoiceField>? fields,
    double? confidence,
    String? spoken,
    String? reason,
    bool? valid,
    List<VoiceOption>? options,
  }) =>
      VoiceDraft(
        intent: intent ?? this.intent,
        title: title ?? this.title,
        date: identical(date, _keep) ? this.date : date as String?,
        start: identical(start, _keep) ? this.start : start as String?,
        end: identical(end, _keep) ? this.end : end as String?,
        allDay: allDay ?? this.allDay,
        loc: identical(loc, _keep) ? this.loc : loc as String?,
        notes: identical(notes, _keep) ? this.notes : notes as String?,
        pri: identical(pri, _keep) ? this.pri : pri as String?,
        alert: identical(alert, _keep) ? this.alert : alert as String?,
        repeat: identical(repeat, _keep) ? this.repeat : repeat as Repeat?,
        k: k ?? this.k,
        logId: identical(logId, _keep) ? this.logId : logId as String?,
        logName: identical(logName, _keep) ? this.logName : logName as String?,
        icon: identical(icon, _keep) ? this.icon : icon as String?,
        logTarget: identical(logTarget, _keep) ? this.logTarget : logTarget as int?,
        cost: identical(cost, _keep) ? this.cost : cost as double?,
        targetId: identical(targetId, _keep) ? this.targetId : targetId as String?,
        targetTitle: identical(targetTitle, _keep) ? this.targetTitle : targetTitle as String?,
        subtask: identical(subtask, _keep) ? this.subtask : subtask as String?,
        pageTitle: identical(pageTitle, _keep) ? this.pageTitle : pageTitle as String?,
        navTarget: identical(navTarget, _keep) ? this.navTarget : navTarget as String?,
        focusTitle: identical(focusTitle, _keep) ? this.focusTitle : focusTitle as String?,
        focusMinutes: identical(focusMinutes, _keep) ? this.focusMinutes : focusMinutes as int?,
        isTimer: isTimer ?? this.isTimer,
        companions: companions ?? this.companions,
        fields: fields ?? this.fields,
        confidence: confidence ?? this.confidence,
        spoken: spoken ?? this.spoken,
        reason: reason ?? this.reason,
        valid: valid ?? this.valid,
        options: options ?? this.options,
      );

  VoiceDraft withConfidence(double value, {String? reason}) =>
      copyWith(confidence: value, reason: reason);
}

const Object _keep = Object();

/// The full result for one utterance. [drafts] includes companions, flattened
/// in commit order (a command comes before the creates it schedules).
class VoiceAnalysis {
  const VoiceAnalysis({
    required this.spoken,
    required this.normalized,
    this.drafts = const <VoiceDraft>[],
    this.leads = const <VoiceDraft>[],
    this.error,
  });

  final String spoken;
  final String normalized;

  /// Every draft to commit, companions included.
  final List<VoiceDraft> drafts;

  /// The top-level cards the review shows (one per spoken thought).
  final List<VoiceDraft> leads;
  final String? error;

  bool get isEmpty => leads.isEmpty;
  bool get isMulti => leads.length > 1;
  VoiceDraft? get primary => leads.isEmpty ? null : leads.first;
  bool get needsReview => isMulti || (primary != null && !primary!.confident);

  VoiceAnalysis withDrafts(
    List<VoiceDraft> next, {
    List<VoiceDraft>? leads,
    String? error,
  }) =>
      VoiceAnalysis(
        spoken: spoken,
        normalized: normalized,
        drafts: next,
        leads: leads ?? const <VoiceDraft>[],
        error: error,
      );
}
