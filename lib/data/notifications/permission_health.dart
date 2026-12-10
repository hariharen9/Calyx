import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

/// One row of the Notification Health sheet.
class HealthCheck {
  const HealthCheck({required this.title, required this.detail, required this.ok, this.fix});

  final String title;
  final String detail;
  final bool ok;

  /// Opens the right system screen; null when nothing can be done in-app.
  final Future<void> Function()? fix;
}

/// The four checks from PLAN.md 3.K.3: notifications, exact alarms,
/// full-screen intents and battery optimization.
class PermissionHealth {
  PermissionHealth({PermissionHandler? handler}) : _handler = handler ?? const PermissionHandler();

  final PermissionHandler _handler;

  Future<List<HealthCheck>> check() async {
    if (kIsWeb) {
      return const <HealthCheck>[
        HealthCheck(
          title: 'Browser notifications',
          detail: 'Background alarms & exact scheduling are only available on Android.',
          ok: true,
        ),
      ];
    }
    final results = <HealthCheck>[];

    final notifications = await _handler.notifications;
    results.add(HealthCheck(
      title: 'Notifications',
      detail: notifications ? 'Notifications are enabled' : 'Notifications are blocked for Calyx',
      ok: notifications,
      fix: _handler.openNotificationSettings,
    ));

    final exact = await _handler.exactAlarms;
    results.add(HealthCheck(
      title: 'Exact alarms',
      detail: exact ? 'Exact alarms are allowed' : 'Alarms may arrive late without exact alarms',
      ok: exact,
      fix: _handler.openExactAlarmSettings,
    ));

    final fullScreen = await _handler.fullScreen;
    results.add(HealthCheck(
      title: 'Full-screen alarms',
      detail: fullScreen ? 'Full-screen alarms are allowed' : 'Loud alarms need full-screen intents',
      ok: fullScreen,
      fix: _handler.openFullScreenSettings,
    ));

    final battery = await _handler.ignoreBattery;
    results.add(HealthCheck(
      title: 'Battery optimization',
      detail: battery ? 'Battery optimization is off for Calyx' : 'Battery saver can delay alerts',
      ok: battery,
      fix: _handler.openBatterySettings,
    ));

    return results;
  }

  /// True when every check passes, which triggers the mock's "All good" toast.
  Future<bool> allGood() async => (await check()).every((c) => c.ok);
}

/// Thin wrapper over `permission_handler` and `calyx.permissions` so it can
/// be faked in tests.
class PermissionHandler {
  const PermissionHandler();

  static const MethodChannel _channel = MethodChannel('calyx.permissions');

  Future<bool> get notifications async => (await Permission.notification.status).isGranted;

  Future<bool> get exactAlarms async {
    try {
      return await _channel.invokeMethod<bool>('canScheduleExactAlarms') ?? true;
    } on MissingPluginException {
      return (await Permission.scheduleExactAlarm.status).isGranted;
    } on PlatformException {
      return (await Permission.scheduleExactAlarm.status).isGranted;
    }
  }

  Future<bool> get fullScreen async {
    try {
      return await _channel.invokeMethod<bool>('canUseFullScreenIntent') ?? true;
    } on MissingPluginException {
      return true;
    } on PlatformException {
      return true;
    }
  }

  Future<bool> get ignoreBattery async => (await Permission.ignoreBatteryOptimizations.status).isGranted;

  Future<bool> requestNotifications() async => (await Permission.notification.request()).isGranted;

  Future<void> openNotificationSettings() async {
    final status = await Permission.notification.request();
    if (!status.isGranted) await openAppSettings();
  }

  Future<void> openExactAlarmSettings() async {
    try {
      await _channel.invokeMethod<void>('openExactAlarms');
    } on Object {
      final status = await Permission.scheduleExactAlarm.request();
      if (!status.isGranted) await openAppSettings();
    }
  }

  Future<void> openFullScreenSettings() async {
    try {
      await _channel.invokeMethod<void>('openFullScreenIntent');
    } on Object {
      await openAppSettings();
    }
  }

  Future<void> openBatterySettings() async {
    final status = await Permission.ignoreBatteryOptimizations.request();
    if (!status.isGranted) await openAppSettings();
  }
}
