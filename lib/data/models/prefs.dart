import 'dart:convert';

/// Haptic strength: the mock's three-way Off / Subtle / Full setting.
enum HapticsMode {
  off,
  subtle,
  full;

  static HapticsMode parse(Object? raw) {
    if (raw is bool) return raw ? HapticsMode.full : HapticsMode.off;
    return switch (raw) {
      'off' => HapticsMode.off,
      'subtle' => HapticsMode.subtle,
      _ => HapticsMode.full,
    };
  }

  /// What gets stored in `calyx.prefs`.
  String get id => name;
}

/// UI preferences. Stored as one JSON string under the key `calyx.prefs`.
class Prefs {
  const Prefs({
    this.theme = 'calm',
    this.hour = '24h',
    this.week = 1,
    this.haptics = HapticsMode.full,
    this.reduce = false,
    this.density = 'comfortable',
    this.alarm = 'standard',
    this.snooze = 10,
    this.seen = false,
    this.syncEnabled = false,
    this.lastZone,
    this.focusDefaultMinutes = 25,
    this.focusRingAlarm = true,
    this.morningBriefingEnabled = false,
    this.morningBriefingTime = '08:00',
    this.eveningRolloverEnabled = false,
    this.eveningRolloverTime = '20:30',
    this.briefingDismissedDate,
    this.rolloverDismissedDate,
    this.mirrorDeviceCalendar = false,
    this.mirroredCalendarIds = const <String>[],
    this.mirrorSelectionConfigured = false,
    this.mirrorIncludeAllDay = true,
    this.mirrorHideDeclined = true,
    this.mirrorDeduplicate = true,
    this.mirrorDaysAhead = 30,
    this.taskOrder = const <String>[],
    this.voiceOnDevice = true,
    this.voiceAutoAdd = false,
    this.voiceLocale,
    this.voiceEngine = 'whisper',
    this.voiceWhisperModel = 'tiny.en',
    this.voiceAutoAddSeconds = 4,
    this.voiceAutoAddOnWeb = false,
    this.floatingReminders = false,
  });

  final String theme;
  final String hour;
  final int week;
  final HapticsMode haptics;
  final bool reduce;
  final String density;
  final String alarm;
  final int snooze;
  final bool seen;
  final bool syncEnabled;

  /// Last time zone notifications were scheduled in, to detect a change.
  final String? lastZone;
  final int focusDefaultMinutes;
  final bool focusRingAlarm;
  final bool morningBriefingEnabled;
  final String morningBriefingTime;
  final bool eveningRolloverEnabled;
  final String eveningRolloverTime;
  final String? briefingDismissedDate;
  final String? rolloverDismissedDate;
  final bool mirrorDeviceCalendar;
  final List<String> mirroredCalendarIds;
  final bool mirrorSelectionConfigured;
  final bool mirrorIncludeAllDay;
  final bool mirrorHideDeclined;
  final bool mirrorDeduplicate;
  final int mirrorDaysAhead;
  final List<String> taskOrder;

  /// Prefer the OS on-device recognizer (Android silently falls back to the
  /// network recognizer when the language pack is missing).
  final bool voiceOnDevice;

  /// Commit a high-confidence voice capture without asking first.
  final bool voiceAutoAdd;

  /// How long the auto-add countdown runs before it commits.
  final int voiceAutoAddSeconds;

  /// Also auto-add confident captures when running in the browser.
  final bool voiceAutoAddOnWeb;

  /// BCP-47 locale for speech recognition; null uses the system language.
  final String? voiceLocale;

  /// Speech recognition backend: `'whisper'` (offline whisper.cpp) or `'system'`.
  final String voiceEngine;

  /// Selected Whisper GGML model: `'tiny.en'`, `'base.en'`, `'tiny'`, or `'base'`.
  final String voiceWhisperModel;

  /// Show a TickTick-style floating bottom overlay card when reminders fire.
  final bool floatingReminders;

  /// Convenience used by the scheduler and legacy call sites.
  bool get hapticsEnabled => haptics != HapticsMode.off;

  Prefs copyWith({
    String? theme,
    String? hour,
    int? week,
    HapticsMode? haptics,
    bool? reduce,
    String? density,
    String? alarm,
    int? snooze,
    bool? seen,
    bool? syncEnabled,
    String? lastZone,
    int? focusDefaultMinutes,
    bool? focusRingAlarm,
    bool? morningBriefingEnabled,
    String? morningBriefingTime,
    bool? eveningRolloverEnabled,
    String? eveningRolloverTime,
    String? briefingDismissedDate,
    String? rolloverDismissedDate,
    bool? mirrorDeviceCalendar,
    List<String>? mirroredCalendarIds,
    bool? mirrorSelectionConfigured,
    bool? mirrorIncludeAllDay,
    bool? mirrorHideDeclined,
    bool? mirrorDeduplicate,
    int? mirrorDaysAhead,
    List<String>? taskOrder,
    bool? voiceOnDevice,
    bool? voiceAutoAdd,
    String? voiceLocale,
    String? voiceEngine,
    String? voiceWhisperModel,
    int? voiceAutoAddSeconds,
    bool? voiceAutoAddOnWeb,
    bool? floatingReminders,
  }) =>
      Prefs(
        theme: theme ?? this.theme,
        hour: hour ?? this.hour,
        week: week ?? this.week,
        haptics: haptics ?? this.haptics,
        reduce: reduce ?? this.reduce,
        density: density ?? this.density,
        alarm: alarm ?? this.alarm,
        snooze: snooze ?? this.snooze,
        seen: seen ?? this.seen,
        syncEnabled: syncEnabled ?? this.syncEnabled,
        lastZone: lastZone ?? this.lastZone,
        focusDefaultMinutes: focusDefaultMinutes ?? this.focusDefaultMinutes,
        focusRingAlarm: focusRingAlarm ?? this.focusRingAlarm,
        morningBriefingEnabled: morningBriefingEnabled ?? this.morningBriefingEnabled,
        morningBriefingTime: morningBriefingTime ?? this.morningBriefingTime,
        eveningRolloverEnabled: eveningRolloverEnabled ?? this.eveningRolloverEnabled,
        eveningRolloverTime: eveningRolloverTime ?? this.eveningRolloverTime,
        briefingDismissedDate: briefingDismissedDate ?? this.briefingDismissedDate,
        rolloverDismissedDate: rolloverDismissedDate ?? this.rolloverDismissedDate,
        mirrorDeviceCalendar: mirrorDeviceCalendar ?? this.mirrorDeviceCalendar,
        mirroredCalendarIds: mirroredCalendarIds ?? this.mirroredCalendarIds,
        mirrorSelectionConfigured: mirrorSelectionConfigured ?? this.mirrorSelectionConfigured,
        mirrorIncludeAllDay: mirrorIncludeAllDay ?? this.mirrorIncludeAllDay,
        mirrorHideDeclined: mirrorHideDeclined ?? this.mirrorHideDeclined,
        mirrorDeduplicate: mirrorDeduplicate ?? this.mirrorDeduplicate,
        mirrorDaysAhead: mirrorDaysAhead ?? this.mirrorDaysAhead,
        taskOrder: taskOrder ?? this.taskOrder,
        voiceOnDevice: voiceOnDevice ?? this.voiceOnDevice,
        voiceAutoAdd: voiceAutoAdd ?? this.voiceAutoAdd,
        voiceLocale: voiceLocale ?? this.voiceLocale,
        voiceEngine: voiceEngine ?? this.voiceEngine,
        voiceWhisperModel: voiceWhisperModel ?? this.voiceWhisperModel,
        voiceAutoAddSeconds: voiceAutoAddSeconds ?? this.voiceAutoAddSeconds,
        voiceAutoAddOnWeb: voiceAutoAddOnWeb ?? this.voiceAutoAddOnWeb,
        floatingReminders: floatingReminders ?? this.floatingReminders,
      );

  Map<String, Object?> toJson({bool includeLocal = true}) => <String, Object?>{
        'theme': theme,
        'hour': hour,
        'week': week,
        'haptics': haptics.id,
        'reduce': reduce,
        'density': density,
        'alarm': alarm,
        'snooze': snooze,
        if (includeLocal) 'seen': seen,
        if (includeLocal) 'syncEnabled': syncEnabled,
        if (lastZone != null) 'lastZone': lastZone,
        'focusDefaultMinutes': focusDefaultMinutes,
        'focusRingAlarm': focusRingAlarm,
        'morningBriefingEnabled': morningBriefingEnabled,
        'morningBriefingTime': morningBriefingTime,
        'eveningRolloverEnabled': eveningRolloverEnabled,
        'eveningRolloverTime': eveningRolloverTime,
        if (briefingDismissedDate != null) 'briefingDismissedDate': briefingDismissedDate,
        if (rolloverDismissedDate != null) 'rolloverDismissedDate': rolloverDismissedDate,
        'mirrorDeviceCalendar': mirrorDeviceCalendar,
        if (mirroredCalendarIds.isNotEmpty) 'mirroredCalendarIds': mirroredCalendarIds,
        if (mirrorSelectionConfigured) 'mirrorSelectionConfigured': mirrorSelectionConfigured,
        if (!mirrorIncludeAllDay) 'mirrorIncludeAllDay': mirrorIncludeAllDay,
        if (!mirrorHideDeclined) 'mirrorHideDeclined': mirrorHideDeclined,
        if (!mirrorDeduplicate) 'mirrorDeduplicate': mirrorDeduplicate,
        if (mirrorDaysAhead != 30) 'mirrorDaysAhead': mirrorDaysAhead,
        if (taskOrder.isNotEmpty) 'taskOrder': taskOrder,
        'voiceOnDevice': voiceOnDevice,
        'voiceAutoAdd': voiceAutoAdd,
        if (voiceLocale != null) 'voiceLocale': voiceLocale,
        if (voiceEngine != 'whisper') 'voiceEngine': voiceEngine,
        if (voiceWhisperModel != 'tiny.en') 'voiceWhisperModel': voiceWhisperModel,
        if (voiceAutoAddSeconds != 4) 'voiceAutoAddSeconds': voiceAutoAddSeconds,
        if (voiceAutoAddOnWeb) 'voiceAutoAddOnWeb': voiceAutoAddOnWeb,
        if (floatingReminders) 'floatingReminders': floatingReminders,
      };

  String encode() => jsonEncode(toJson());

  factory Prefs.fromJson(Map<String, Object?> j) {
    T pick<T>(String key, T fallback, bool Function(Object?) ok) {
      final v = j[key];
      return ok(v) ? v as T : fallback;
    }

    bool isBool(Object? v) => v is bool;
    bool isInt(Object? v) => v is num;
    bool isStr(Object? v) => v is String;

    final week = pick<int>('week', 1, isInt);
    final snooze = pick<int>('snooze', 10, isInt);
    final theme = pick<String>('theme', 'calm', isStr);
    final hour = pick<String>('hour', '24h', isStr);
    final density = pick<String>('density', 'comfortable', isStr);
    final alarm = pick<String>('alarm', 'standard', isStr);
    final zone = j['lastZone'];
    List<String> strList(String key) {
      final raw = j[key];
      if (raw is! List) return const <String>[];
      return raw.whereType<String>().toList(growable: false);
    }

    return Prefs(
      theme: const {'calm', 'editorial', 'friendly', 'focus'}.contains(theme) ? theme : 'calm',
      hour: hour == '12h' ? '12h' : '24h',
      week: const {0, 1, 6}.contains(week) ? week : 1,
      haptics: HapticsMode.parse(j['haptics']),
      reduce: pick<bool>('reduce', false, isBool),
      density: density == 'compact' ? 'compact' : 'comfortable',
      alarm: alarm == 'loud' ? 'loud' : 'standard',
      snooze: snooze,
      seen: pick<bool>('seen', false, isBool),
      syncEnabled: pick<bool>('syncEnabled', false, isBool),
      lastZone: zone is String ? zone : null,
      focusDefaultMinutes: pick<int>('focusDefaultMinutes', 25, isInt).clamp(5, 180),
      focusRingAlarm: pick<bool>('focusRingAlarm', true, isBool),
      morningBriefingEnabled: pick<bool>('morningBriefingEnabled', false, isBool),
      morningBriefingTime: pick<String>('morningBriefingTime', '08:00', isStr),
      eveningRolloverEnabled: pick<bool>('eveningRolloverEnabled', false, isBool),
      eveningRolloverTime: pick<String>('eveningRolloverTime', '20:30', isStr),
      briefingDismissedDate: j['briefingDismissedDate'] is String ? j['briefingDismissedDate'] as String : null,
      rolloverDismissedDate: j['rolloverDismissedDate'] is String ? j['rolloverDismissedDate'] as String : null,
      mirrorDeviceCalendar: pick<bool>('mirrorDeviceCalendar', false, isBool),
      mirroredCalendarIds: strList('mirroredCalendarIds'),
      mirrorSelectionConfigured: pick<bool>('mirrorSelectionConfigured', false, isBool),
      mirrorIncludeAllDay: pick<bool>('mirrorIncludeAllDay', true, isBool),
      mirrorHideDeclined: pick<bool>('mirrorHideDeclined', true, isBool),
      mirrorDeduplicate: pick<bool>('mirrorDeduplicate', true, isBool),
      mirrorDaysAhead: pick<int>('mirrorDaysAhead', 30, isInt).clamp(7, 90),
      taskOrder: strList('taskOrder'),
      voiceOnDevice: pick<bool>('voiceOnDevice', true, isBool),
      voiceAutoAdd: pick<bool>('voiceAutoAdd', false, isBool),
      voiceAutoAddSeconds: pick<int>('voiceAutoAddSeconds', 4, isInt).clamp(2, 10),
      voiceAutoAddOnWeb: pick<bool>('voiceAutoAddOnWeb', false, isBool),
      voiceLocale: j['voiceLocale'] is String ? j['voiceLocale'] as String : null,
      voiceEngine: j['voiceEngine'] == 'system' ? 'system' : 'whisper',
      voiceWhisperModel: const {'tiny.en', 'base.en', 'tiny', 'base'}.contains(j['voiceWhisperModel'])
          ? j['voiceWhisperModel'] as String
          : 'tiny.en',
      floatingReminders: pick<bool>('floatingReminders', false, isBool),
    );
  }

  /// Lenient decode used on startup; corrupt JSON falls back to defaults.
  static Prefs decode(String? raw) {
    if (raw == null || raw.isEmpty) return const Prefs();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const Prefs();
      return Prefs.fromJson(Map<String, Object?>.from(decoded));
    } on FormatException {
      return const Prefs();
    }
  }
}
