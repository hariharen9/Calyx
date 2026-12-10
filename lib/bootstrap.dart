import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/db/app_database.dart';
import 'data/notifications/alarm_service.dart';
import 'data/notifications/background_handlers.dart';
import 'data/notifications/notification_service.dart';
import 'data/repos/prefs_repo.dart';

import 'app.dart';
import 'state/clock_providers.dart';
import 'state/providers.dart';
import 'state/scheduler_providers.dart';

/// Boot sequence (PLAN.md 6.1): edge-to-edge UI, preferences, the SQLite
/// database, notifications and alarms, then `runApp`. Anything that needs a
/// platform channel (plugins, timezone) degrades gracefully so the local app
/// still opens.
Future<void> bootstrap({DateTime? freezeClock}) async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb) {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
  }

  final prefs = await SharedPrefsRepo.open();
  final db = AppDatabase();

  final notifications = NotificationService(clock: const Clock());
  final alarms = AlarmService(clock: const Clock());
  if (!kIsWeb) {
    try {
      await notifications.init();
      await alarms.init();
    } on MissingPluginException {
      // Desktop/test host: notifications are simply unavailable.
    }
  }

  runApp(
    ProviderScope(
      overrides: [
        prefsRepoProvider.overrideWithValue(prefs),
        databaseProvider.overrideWithValue(db),
        notificationServiceProvider.overrideWithValue(notifications),
        alarmServiceProvider.overrideWithValue(alarms),
        if (freezeClock != null) clockProvider.overrideWithValue(Clock.fixed(freezeClock)),
      ],
      child: const CalyxApp(),
    ),
  );

  // After the first frame: schedule the daily refresh. The schedule itself is
  // rebuilt whenever the item stream first emits (see AppShell).
  if (!kIsWeb) {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        await scheduleDailyRefresh();
      } on MissingPluginException {
        // No platform scheduler on this host.
      }
    });
  }
}
