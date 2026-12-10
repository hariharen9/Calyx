import 'dart:async';

import 'package:alarm/alarm.dart' as alarm_plugin;
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../../core/constants.dart';
import '../../core/time/date_utils.dart';
import 'schedule_planner.dart';

/// One alert decoded from a notification payload (PLAN.md 5.7).
class AlertPayload {
  const AlertPayload({required this.itemId, required this.date, required this.kind, required this.loud});

  final String itemId;
  final String date;
  final String kind;
  final bool loud;

  /// Parses `{"i":…,"d":…,"k":…}`; malformed payloads return null.
  static AlertPayload? decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final json = _decodeJson(raw);
    if (json == null) return null;
    final i = json['i'];
    final d = json['d'];
    final k = json['k'];
    if (i is! String || d is! String || k is! String) return null;
    return AlertPayload(itemId: i, date: d, kind: k, loud: json['loud'] == true);
  }

  String get body => switch (kind) {
        'reminder' => 'Reminder',
        'event' => 'Upcoming event',
        'task' => 'Due today',
        'briefing' => 'Morning briefing',
        'rollover' => 'Evening rollover',
        'focus' => 'Focus session',
        _ => 'Today',
      };
}

Map<String, Object?>? _decodeJson(String raw) {
  try {
    final all = <String, Object?>{};
    // Minimal, dependency-free reader for the flat payload we write ourselves.
    for (final match in RegExp(r'"(\w+)"\s*:\s*("([^"]*)"|true|false)').allMatches(raw)) {
      final key = match[1]!;
      final literal = match[2]!;
      all[key] = literal.startsWith('"') ? match[3]! : literal == 'true';
    }
    return all;
  } on FormatException {
    return null;
  }
}

/// Owns the `alarm` package: loud alarms loop the bundled tone, vibrate, use a
/// full-screen intent and are rescheduled after a reboot by the plugin.
class AlarmService {
  AlarmService({Clock? clock}) : _clock = clock ?? const Clock();

  final Clock _clock;
  final StreamController<alarm_plugin.AlarmSettings> _ringing =
      StreamController<alarm_plugin.AlarmSettings>.broadcast();
  final Set<int> _scheduled = <int>{};
  bool _initialised = false;
  bool _listening = false;
  int _seq = 1;

  static const int focusAlarmId = 990002;

  /// Every loud alarm starts ringing a full-screen activity.
  Stream<alarm_plugin.AlarmSettings> get ringStream => _ringing.stream;

  Set<int> get scheduledIds => Set<int>.unmodifiable(_scheduled);

  Future<void> init() async {
    if (kIsWeb || _initialised) return;
    await alarm_plugin.Alarm.init(showDebugLogs: false);
    _listen();
    _initialised = true;
  }

  /// The plugin's `ringStream` is a single-subscription controller shared by
  /// every [AlarmService] in the isolate, so it is subscribed exactly once and
  /// fanned out to the currently open service.
  static bool _pluginListening = false;
  static AlarmService? _active;

  void _listen() {
    _active = this;
    if (_listening) return;
    _listening = true;
    if (_pluginListening) return;
    _pluginListening = true;
    alarm_plugin.Alarm.ringStream.stream.listen((alarm) {
      final target = _active;
      if (target != null && !target._ringing.isClosed) target._ringing.add(alarm);
    });
  }

  /// Replaces every scheduled loud alarm. A ringing alarm is left alone.
  Future<void> schedule(List<PlannedAlert> alerts) async {
    if (kIsWeb) return;
    if (!_initialised) await init();
    final ringing = await _ringingIds();
    for (final id in _scheduled.toList()) {
      if (ringing.contains(id)) continue;
      await alarm_plugin.Alarm.stop(id);
      _scheduled.remove(id);
    }
    var count = 0;
    for (final alert in alerts) {
      if (!alert.loud) continue;
      if (count >= Assumptions.loudCap) break;
      final ok = await alarm_plugin.Alarm.set(alarmSettings: _settingsFor(alert));
      if (ok) _scheduled.add(alert.id);
      count++;
    }
  }

  Future<Set<int>> _ringingIds() async {
    final ringing = alarm_plugin.Alarm.ringStream.stream;
    // The plugin exposes ringing alarms through the stream and the stored
    // alarm list; an alarm is "ringing" while `isRinging` reports it.
    final ids = <int>{};
    for (final id in _scheduled) {
      if (await alarm_plugin.Alarm.isRinging(id)) ids.add(id);
    }
    if (ringing.isBroadcast) return ids;
    return ids;
  }

  alarm_plugin.AlarmSettings _settingsFor(PlannedAlert alert) => alarm_plugin.AlarmSettings(
        id: alert.id,
        dateTime: alert.when,
        assetAudioPath: 'assets/audio/alarm.wav',
        loopAudio: true,
        vibrate: true,
        volume: 0.9,
        fadeDuration: 3,
        notificationSettings: alarm_plugin.NotificationSettings(
          title: alert.title,
          body: alert.body,
          stopButton: 'Dismiss',
          icon: 'ic_launcher',
        ),
        androidFullScreenIntent: true,
      );

  Future<void> stop(int id) async {
    _scheduled.remove(id);
    await alarm_plugin.Alarm.stop(id);
  }

  /// Snoozes a ringing alarm: it rings again [minutes] from now.
  Future<void> snooze(int id, int minutes, {required String title, required String body}) async {
    await stop(id);
    final again = alarm_plugin.AlarmSettings(
      id: id,
      dateTime: _clock.now().add(Duration(minutes: minutes)),
      assetAudioPath: 'assets/audio/alarm.wav',
      loopAudio: true,
      vibrate: true,
      volume: 0.9,
      fadeDuration: 3,
      notificationSettings: alarm_plugin.NotificationSettings(title: title, body: body, stopButton: 'Dismiss', icon: 'ic_launcher'),
      androidFullScreenIntent: true,
    );
    if (await alarm_plugin.Alarm.set(alarmSettings: again)) _scheduled.add(id);
  }

  /// Cancels any previous Focus completion alarm and schedules a new one.
  Future<void> scheduleFocusComplete({required DateTime when, required String title}) async {
    if (kIsWeb) return;
    if (!_initialised) await init();
    await alarm_plugin.Alarm.stop(focusAlarmId);
    final settings = alarm_plugin.AlarmSettings(
      id: focusAlarmId,
      dateTime: when,
      assetAudioPath: 'assets/audio/alarm.wav',
      loopAudio: true,
      vibrate: true,
      volume: 0.85,
      fadeDuration: 2,
      notificationSettings: alarm_plugin.NotificationSettings(
        title: 'Focus complete · $title',
        body: 'Tap to wrap up your session',
        stopButton: 'Dismiss',
        icon: 'ic_launcher',
      ),
      androidFullScreenIntent: true,
    );
    await alarm_plugin.Alarm.set(alarmSettings: settings);
  }

  Future<void> stopFocusComplete() async {
    if (kIsWeb) return;
    await alarm_plugin.Alarm.stop(focusAlarmId);
  }

  /// A fresh id for alarms created outside the planner.
  int nextId() => 1_000_000 + _seq++;

  /// The item title an alarm belongs to, falling back to its notification.
  static String titleFor(alarm_plugin.AlarmSettings alarm, {required String Function(String id) lookup}) {
    final payload = AlertPayload.decode(alarm.notificationSettings.body.isEmpty ? null : null);
    if (payload != null) {
      final t = lookup(payload.itemId);
      if (t.isNotEmpty) return t;
    }
    return alarm.notificationSettings.title;
  }

  /// `HH:mm` for a ringing alarm.
  static String ringTime(alarm_plugin.AlarmSettings alarm, String hour) =>
      fmtTAlarm(alarm.dateTime, hour);

  void dispose() {
    if (identical(_active, this)) _active = null;
    _ringing.close();
  }
}

/// Formats an alarm's time as `HH:mm`.
String fmtTAlarm(DateTime d, String hour) {
  final hhmm = '${pad2(d.hour)}:${pad2(d.minute)}';
  if (hour == '24h') return hhmm;
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final ap = d.hour >= 12 ? 'pm' : 'am';
  return d.minute == 0 ? '$h $ap' : '$h:${pad2(d.minute)} $ap';
}

/// Import anchor used by tests to build a comparable day key.
String alarmDayKey(DateTime d) => ymd(d);
