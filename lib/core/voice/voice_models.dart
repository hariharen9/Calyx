import '../../data/models/item.dart';

/// Everything voice capture can do. The first six create a calendar object,
/// the log intents touch a tracker, and the rest are spoken commands.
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

  bool get isTaskCommand => this == completeTask || this == reopenTask || this == deleteItem;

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
        VoiceIntent.logCreate => 'New log',
        VoiceIntent.completeTask => 'Complete task',
        VoiceIntent.reopenTask => 'Reopen task',
        VoiceIntent.deleteItem => 'Delete',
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
        VoiceIntent.createPage => 'note',
        VoiceIntent.focus => 'clock',
        VoiceIntent.navigate => 'arrow',
        VoiceIntent.undo => 'undo',
        VoiceIntent.cancel => 'x',
        VoiceIntent.unknown => 'spark',
      };
}

/// A tappable alternate interpretation shown under the result card.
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

/// One understood capture, ready to commit.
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
    this.pageTitle,
    this.navTarget,
    this.focusTitle,
    this.focusMinutes,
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

  final String? targetId;
  final String? targetTitle;

  final String? pageTitle;
  final String? navTarget;
  final String? focusTitle;
  final int? focusMinutes;

  final double confidence;
  final String spoken;

  /// Short, human-readable why-this-was-understood line.
  final String reason;
  final bool valid;
  final List<VoiceOption> options;

  bool get isLoud => alert == 'loud';

  /// A high-confidence single capture can be added without confirmation.
  bool get confident => valid && confidence >= .78 && options.length < 2;

  VoiceDraft withConfidence(double value, {String? reason}) => VoiceDraft(
        intent: intent,
        title: title,
        date: date,
        start: start,
        end: end,
        allDay: allDay,
        loc: loc,
        notes: notes,
        pri: pri,
        alert: alert,
        repeat: repeat,
        k: k,
        logId: logId,
        logName: logName,
        icon: icon,
        logTarget: logTarget,
        cost: cost,
        targetId: targetId,
        targetTitle: targetTitle,
        pageTitle: pageTitle,
        navTarget: navTarget,
        focusTitle: focusTitle,
        focusMinutes: focusMinutes,
        confidence: value,
        spoken: spoken,
        reason: reason ?? this.reason,
        valid: valid,
        options: options,
      );
}

/// The full result for one utterance.
class VoiceAnalysis {
  const VoiceAnalysis({
    required this.spoken,
    required this.normalized,
    this.drafts = const <VoiceDraft>[],
    this.error,
  });

  final String spoken;
  final String normalized;
  final List<VoiceDraft> drafts;
  final String? error;

  bool get isEmpty => drafts.isEmpty;
  bool get isMulti => drafts.length > 1;
  VoiceDraft? get primary => drafts.isEmpty ? null : drafts.first;
  bool get needsReview => isMulti || (primary != null && !primary!.confident);

  VoiceAnalysis withDrafts(List<VoiceDraft> next, {String? error}) =>
      VoiceAnalysis(spoken: spoken, normalized: normalized, drafts: next, error: error);
}
