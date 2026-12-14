import 'package:clock/clock.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../../core/recurrence/recurrence.dart';
import '../../core/time/date_utils.dart';
import '../db/app_database.dart';
import '../models/item.dart';
import '../models/prefs.dart';
import '../repos/drift_repos.dart';
import '../repos/prefs_repo.dart';
import 'alarm_service.dart';
import 'notification_service.dart';
import 'schedule_planner.dart';

/// `shared_preferences` keys reused by the background isolate.
const String kPrefsKey = SharedPrefsRepo.prefsKey;

/// Task name for the daily schedule refresh (PLAN.md 6.7).
const String kDailyRefreshTask = 'calyx.dailyRefresh';

/// Entry points for notification actions and the daily refresh. Everything here
/// runs without a UI: it opens the shared Drift database directly and reads
/// preferences from `shared_preferences`.
@pragma('vm:entry-point')
Future<void> calyxBackgroundEntry() async {
  WorkmanagerPluginFacade.initialize();
}

/// Dispatches a plan refresh: used after every local write.
Future<List<PlannedAlert>> planForDatabase() async {
  final prefs = await readPrefs();
  final db = AppDatabase();
  try {
    final items = await DriftItemsRepo(db).watchAll().first;
    return planAlerts(items, prefs, const Clock().now());
  } finally {
    await db.close();
  }
}

Future<Prefs> readPrefs() async {
  final raw = await SharedPreferences.getInstance();
  return Prefs.decode(raw.getString(kPrefsKey));
}

/// Snooze from a notification action button.
Future<void> snoozeFromPayload(String payload) async {
  final info = AlertPayload.decode(payload);
  if (info == null) return;
  final prefs = await readPrefs();
  final minutes = prefs.snooze > 0 ? prefs.snooze : 10;
  final service = NotificationService();
  await service.init();
  final alert = service.alertFromPayload(payload);
  if (alert != null) await service.scheduleSnooze(alert, minutes, prefs);
  await service.cancel(notificationId(info.itemId, info.date, info.kind));
}

/// "Done" on a task notification: mark the task done and drop its alert.
Future<void> markDoneFromPayload(String payload) async {
  final info = AlertPayload.decode(payload);
  if (info == null) return;
  final db = AppDatabase();
  try {
    final repo = DriftItemsRepo(db);
    final items = await repo.watchAll().first;
    Item? target;
    for (final it in items) {
      if (it.id == info.itemId) {
        target = it;
        break;
      }
    }
    if (target != null && target.type == ItemType.task && target.repeat != null) {
      final today = ymd(const Clock().now());
      final base = target.date == null ? target.copyWith(date: today) : target;
      final anchor = base.date!.compareTo(today) >= 0 ? base.date! : today;
      final next = nextAfter(base, anchor);
      if (next != null) {
        await repo.upsert(
          base.copyWith(
            date: next,
            done: false,
            subs: base.subs.map((s) => s.copyWith(d: false)).toList(growable: false),
          ),
        );
      } else {
        await repo.setDone(info.itemId, true);
      }
    } else {
      await repo.setDone(info.itemId, true);
    }
  } finally {
    await db.close();
  }
  final service = NotificationService();
  await service.init();
  await service.cancel(notificationId(info.itemId, info.date, info.kind));
}

/// The `workmanager` callback: replans and reschedules both standard alerts and
/// loud alarms so the 45-day window keeps rolling forward.
@pragma('vm:entry-point')
void calyxDailyRefresh() {
  Workmanager().executeTask((task, inputData) async {
    if (task != kDailyRefreshTask) return true;
    final prefs = await readPrefs();
    final db = AppDatabase();
    try {
      final alerts = planAlerts(await DriftItemsRepo(db).watchAll().first, prefs, const Clock().now());
      final notifications = NotificationService();
      await notifications.init();
      await notifications.schedule(alerts, prefs);
      await AlarmService().schedule(alerts);
    } finally {
      await db.close();
    }
    return true;
  });
}

/// Schedules the daily refresh (nothing else in Workmanager needs the task).
Future<void> scheduleDailyRefresh() async {
  await Workmanager().initialize(calyxDailyRefresh);
  await Workmanager().registerPeriodicTask(
    kDailyRefreshTask,
    kDailyRefreshTask,
    frequency: const Duration(hours: 24),
    initialDelay: const Duration(minutes: 15),
    constraints: Constraints(networkType: NetworkType.notRequired),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
  );
}

/// A no-op Workmanager facade so a notification action isolate can initialise
/// the plugin before refreshing the schedule.
class WorkmanagerPluginFacade {
  const WorkmanagerPluginFacade._();
  static void initialize() {}
}
