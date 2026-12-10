import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../core/constants.dart';
import '../models/prefs.dart';
import 'alarm_service.dart';
import 'schedule_planner.dart';

/// Channels from PLAN.md 5.7.
class Channels {
  const Channels._();
  static const String reminders = 'calyx_reminders';
  static const String events = 'calyx_events';
  static const String tasks = 'calyx_tasks';
  static const String rituals = 'calyx_rituals';
  static const String focus = 'calyx_focus';

  static String label(String channel) => switch (channel) {
        reminders => 'Reminders',
        events => 'Events',
        rituals => 'Daily rituals',
        focus => 'Deep focus',
        _ => 'Tasks and birthdays',
      };
}

/// The full rebuild pipeline: plan → cancel → schedule standard alerts here
/// and loud ones through [AlarmService]. Debounced 500 ms after each write.
class NotificationScheduler {
  NotificationScheduler({
    NotificationService? notifications,
    AlarmService? alarms,
    Clock? clock,
  })  : notifications = notifications ?? NotificationService(clock: clock),
        alarms = alarms ?? AlarmService(clock: clock),
        _clock = clock ?? const Clock();

  final NotificationService notifications;
  final AlarmService alarms;
  final Clock _clock;
  Timer? _debounce;
  bool _busy = false;
  bool _again = false;

  /// Rebuilds the schedule for [alerts]; loud alerts go to the alarm service.
  Future<void> apply(List<PlannedAlert> alerts, Prefs prefs) async {
    if (kIsWeb) return;
    if (_busy) {
      _again = true;
      return;
    }
    _busy = true;
    try {
      await notifications.init();
      if (alerts.isNotEmpty) await notifications.ensurePermission();
      await notifications.schedule(alerts, prefs);
      await alarms.schedule(alerts);
    } on MissingPluginException {
      // Running without the native side (tests, hot reload edge cases).
    } finally {
      _busy = false;
      if (_again) {
        _again = false;
        await apply(alerts, prefs);
      }
    }
  }

  /// Debounced entry point used by every repository write.
  void requestRebuild(List<PlannedAlert> Function() plan, Prefs Function() prefs) {
    _debounce?.cancel();
    _debounce = Timer(Assumptions.rebuildDebounce, () {
      apply(plan(), prefs());
    });
  }

  /// Caps the plan the same way the planner does before handing it over.
  List<PlannedAlert> planEnabled(List<PlannedAlert> alerts) => alerts.take(Assumptions.pendingCap).toList();

  void dispose() {
    _debounce?.cancel();
    alarms.dispose();
  }

  /// The zone currently used, so the app notices a time-zone change on resume.
  Future<String> currentZone() => notifications.currentZone();

  DateTime now() => _clock.now();
}

/// Owns the local notification plugin: channels, permission request,
/// scheduling and cancellation.
class NotificationService {
  NotificationService({FlutterLocalNotificationsPlugin? plugin, Clock? clock})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
        _clock = clock ?? const Clock();

  static const int focusOngoingId = 990001;
  static const int focusCompleteId = 990002;

  final FlutterLocalNotificationsPlugin _plugin;
  final Clock _clock;
  bool _ready = false;
  bool _askedPermission = false;
  String _zone = 'UTC';
  void Function(String payload)? onTap;
  void Function(String actionId, String? payload)? onAction;
  String? _launchPayload;
  DateTime? _activeFocusEnd;
  String? _activeFocusTitle;

  String? takeLaunchPayload() {
    final p = _launchPayload;
    _launchPayload = null;
    return p;
  }

  AndroidFlutterLocalNotificationsPlugin? get android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  String get zone => _zone;

  Future<void> init({void Function(String payload)? onTap}) async {
    this.onTap = onTap ?? this.onTap;
    if (_ready) return;
    tzdata.initializeTimeZones();
    // Android reports zone names like "Asia/Kolkata" or "Etc/UTC"; the timezone
    // database has no plain "UTC", so every lookup falls back to a real location.
    tz.setLocalLocation(tz.UTC);
    _zone = 'UTC';
    try {
      final name = await FlutterTimezone.getLocalTimezone();
      final identifier = name.identifier.replaceFirst('Etc/UTC', 'UTC');
      tz.setLocalLocation(tz.getLocation(identifier));
      _zone = tz.local.name;
    } on Object {
      tz.setLocalLocation(tz.UTC);
      _zone = 'UTC';
    }
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    await _plugin.initialize(
      settings: const InitializationSettings(android: android),
      onDidReceiveNotificationResponse: (response) {
        final actionId = response.actionId;
        final payload = response.payload;
        if (actionId != null && actionId.isNotEmpty) {
          onAction?.call(actionId, payload);
          return;
        }
        if (payload != null) this.onTap?.call(payload);
      },
    );
    try {
      final details = await _plugin.getNotificationAppLaunchDetails();
      if (details?.didNotificationLaunchApp == true) {
        _launchPayload = details?.notificationResponse?.payload;
      }
    } on Object {
      // Ignore in tests or unsupported hosts.
    }
    await _createChannels();
    _ready = true;
  }

  Future<void> _createChannels() async {
    final a = android;
    if (a == null) return;
    for (final channel in <String>[Channels.reminders, Channels.events, Channels.tasks, Channels.rituals, Channels.focus]) {
      try {
        await a.createNotificationChannel(AndroidNotificationChannel(
          channel,
          Channels.label(channel),
          description: switch (channel) {
            Channels.reminders => 'Reminders at the time you set',
            Channels.events => 'Upcoming event alerts',
            Channels.rituals => 'Scheduled Morning Briefing and Evening Rollover',
            Channels.focus => 'Live Deep Focus countdown and completion alert',
            _ => 'Tasks due today and birthdays',
          },
          importance: switch (channel) {
            Channels.focus => Importance.low,
            Channels.tasks => Importance.defaultImportance,
            _ => Importance.high,
          },
        ));
      } on Object {
        // A channel that already exists with different settings is not fatal.
      }
    }
  }

  Future<bool> requestPermission() async {
    final a = android;
    if (a == null) return true;
    try {
      return await a.requestNotificationsPermission() ?? true;
    } on MissingPluginException {
      return true;
    } on PlatformException {
      return false;
    }
  }

  /// Requests notification permission once per session if notifications are not
  /// enabled yet (Android 13+ requires runtime POST_NOTIFICATIONS).
  Future<void> ensurePermission() async {
    if (_askedPermission) return;
    _askedPermission = true;
    try {
      if (!await areEnabled()) {
        await requestPermission();
      }
    } on MissingPluginException {
      // No platform side in tests.
    }
  }

  Future<bool> areEnabled() async => await android?.areNotificationsEnabled() ?? true;

  Future<bool> canScheduleExact() async => await android?.canScheduleExactNotifications() ?? true;

  Future<void> cancelAll() => _plugin.cancelAll();

  /// Cancels pending alerts but keeps anything already showing.
  Future<void> cancelPending() => _plugin.cancelAllPendingNotifications();

  Future<void> schedule(List<PlannedAlert> alerts, Prefs prefs) async {
    try {
      await cancelPending();
    } on MissingPluginException {
      return;
    }
    final exact = await canScheduleExact();
    for (final alert in alerts) {
      if (alert.loud) continue;
      try {
        await _scheduleOne(alert, exact: exact);
      } on MissingPluginException {
        return;
      } on PlatformException catch (e) {
        debugPrint('Failed to schedule notification ${alert.id}: $e');
      }
    }
    final focusEnd = _activeFocusEnd;
    final focusTitle = _activeFocusTitle;
    if (focusEnd != null && focusTitle != null && focusEnd.isAfter(_clock.now())) {
      await _scheduleFocusCompleteInternal(when: focusEnd, title: focusTitle, exact: exact);
    }
  }

  Future<void> _scheduleOne(PlannedAlert alert, {required bool exact}) async {
    final isRitual = alert.kind == 'briefing' || alert.kind == 'rollover';
    final channel = switch (alert.kind) {
      'reminder' => Channels.reminders,
      'event' => Channels.events,
      'briefing' || 'rollover' => Channels.rituals,
      _ => Channels.tasks,
    };
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        channel,
        Channels.label(channel),
        importance: channel == Channels.tasks ? Importance.defaultImportance : Importance.high,
        priority: channel == Channels.tasks ? Priority.defaultPriority : Priority.high,
        category: channel == Channels.reminders ? AndroidNotificationCategory.reminder : AndroidNotificationCategory.event,
        icon: '@mipmap/ic_launcher',
        actions: isRitual
            ? null
            : <AndroidNotificationAction>[
                const AndroidNotificationAction('snooze', 'Snooze', showsUserInterface: false),
                if (alert.kind == 'task') const AndroidNotificationAction('done', 'Done', showsUserInterface: false),
              ],
      ),
    );
    await _plugin.zonedSchedule(
      id: alert.id,
      title: alert.title,
      body: alert.body,
      scheduledDate: tz.TZDateTime.from(alert.when, tz.local),
      notificationDetails: details,
      androidScheduleMode: exact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle,
      payload: alert.payload,
    );
  }

  /// The snooze copy of an alert, `minutes` from now.
  Future<void> scheduleSnooze(PlannedAlert alert, int minutes, Prefs prefs) async {
    final when = tz.TZDateTime.from(_clock.now().add(Duration(minutes: minutes)), tz.local);
    final channel = switch (alert.kind) {
      'reminder' => Channels.reminders,
      'event' => Channels.events,
      _ => Channels.tasks,
    };
    await _plugin.zonedSchedule(
      id: notificationId(alert.itemId, alert.date, alert.kind, snooze: true),
      title: alert.title,
      body: alert.body,
      scheduledDate: when,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(channel, 'Snoozed ${Channels.label(channel)}', importance: Importance.high, priority: Priority.high, icon: '@mipmap/ic_launcher'),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      payload: alert.payload,
    );
  }

  Future<void> cancel(int id) => _plugin.cancel(id: id);

  static const String _focusPayload = '{"i":"focus","d":"","k":"focus"}';

  /// Shows or updates the persistent lock-screen / status-bar Focus timer.
  Future<void> showFocusOngoing({
    required String title,
    required bool paused,
    required DateTime endTime,
    required int remainingSeconds,
  }) async {
    if (kIsWeb) return;
    try {
      if (!_ready) await init();
      final m = (remainingSeconds ~/ 60).toString().padLeft(2, '0');
      final s = (remainingSeconds % 60).toString().padLeft(2, '0');
      final details = NotificationDetails(
        android: AndroidNotificationDetails(
          Channels.focus,
          Channels.label(Channels.focus),
          importance: Importance.low,
          priority: Priority.low,
          ongoing: true,
          autoCancel: false,
          onlyAlertOnce: true,
          showWhen: !paused,
          when: paused ? null : endTime.millisecondsSinceEpoch,
          usesChronometer: !paused,
          chronometerCountDown: !paused,
          category: AndroidNotificationCategory.progress,
          visibility: NotificationVisibility.public,
          icon: '@mipmap/ic_launcher',
          actions: <AndroidNotificationAction>[
            AndroidNotificationAction(
              paused ? 'focus_resume' : 'focus_pause',
              paused ? 'Resume' : 'Pause',
              showsUserInterface: false,
            ),
            const AndroidNotificationAction('focus_finish', 'Finish', showsUserInterface: false),
          ],
        ),
      );
      await _plugin.show(
        id: focusOngoingId,
        title: paused ? 'Focus paused · $title' : 'Deep focus · $title',
        body: paused ? '$m:$s remaining — tap Resume to continue' : 'Counting down · Tap to open timer',
        notificationDetails: details,
        payload: _focusPayload,
      );
    } on MissingPluginException {
      // No native notification plugin in tests.
    } on Object catch (e) {
      debugPrint('Failed to show focus notification: $e');
    }
  }

  /// Schedules the background notification fired when the Focus session completes.
  Future<void> scheduleFocusComplete({required DateTime when, required String title}) async {
    if (kIsWeb) return;
    _activeFocusEnd = when;
    _activeFocusTitle = title;
    try {
      if (!_ready) await init();
      final exact = await canScheduleExact();
      await _scheduleFocusCompleteInternal(when: when, title: title, exact: exact);
    } on MissingPluginException {
      // No native notification plugin in tests.
    } on Object catch (e) {
      debugPrint('Failed to schedule focus completion: $e');
    }
  }

  Future<void> _scheduleFocusCompleteInternal({
    required DateTime when,
    required String title,
    required bool exact,
  }) async {
    await _plugin.zonedSchedule(
      id: focusCompleteId,
      title: 'Focus complete · $title',
      body: 'Nice work! Tap to finish or mark your task done.',
      scheduledDate: tz.TZDateTime.from(when, tz.local),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          Channels.reminders,
          'Deep focus complete',
          importance: Importance.max,
          priority: Priority.max,
          category: AndroidNotificationCategory.alarm,
          visibility: NotificationVisibility.public,
          icon: '@mipmap/ic_launcher',
        ),
      ),
      androidScheduleMode: exact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle,
      payload: _focusPayload,
    );
  }

  Future<void> cancelFocusNotifications({bool keepCompletion = false}) async {
    if (kIsWeb) return;
    if (!keepCompletion) {
      _activeFocusEnd = null;
      _activeFocusTitle = null;
    }
    try {
      await _plugin.cancel(id: focusOngoingId);
      if (!keepCompletion) await _plugin.cancel(id: focusCompleteId);
    } on MissingPluginException {
      // Ignore in tests.
    }
  }

  Future<String> currentZone() async {
    try {
      final name = await FlutterTimezone.getLocalTimezone();
      return name.identifier;
    } on Object {
      return _zone;
    }
  }

  /// Builds a [PlannedAlert] skeleton from a tapped notification payload.
  PlannedAlert? alertFromPayload(String payload) {
    final info = AlertPayload.decode(payload);
    if (info == null) return null;
    final today = _clock.now();
    return PlannedAlert(
      id: notificationId(info.itemId, info.date, info.kind),
      when: today,
      title: '',
      body: info.body,
      itemId: info.itemId,
      date: info.date,
      kind: info.kind,
      loud: false,
    );
  }

  DateTime now() => _clock.now();
}
