import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db/app_database.dart';
import '../data/notifications/alarm_service.dart';
import '../data/notifications/floating_overlay_service.dart';
import '../data/notifications/notification_service.dart';
import '../data/notifications/schedule_planner.dart';
import '../data/models/item.dart';
import '../data/repos/repos.dart';
import 'clock_providers.dart';
import 'providers.dart';

/// The scheduler singleton: standard notifications plus loud alarms. Every
/// write and preference change calls [SchedulerController.rebuild].
class SchedulerController extends Notifier<NotificationScheduler> {
  @override
  NotificationScheduler build() {
    final clock = Clock();
    final scheduler = NotificationScheduler(clock: clock);
    ref.onDispose(scheduler.dispose);
    return scheduler;
  }

  /// Plans from the current repositories and applies the result, debounced by
  /// the scheduler (500 ms) so a burst of writes schedules once.
  void rebuild() {
    final prefsRepo = ref.read(prefsRepoProvider);
    state.requestRebuild(
          () {
            // Synchronous best effort: keep the last known items if the stream
            // has not emitted; the daily refresh catches up otherwise.
            final items = ref.read(itemsProvider).value ?? const <Item>[];
            final alerts = planAlerts(items, prefsRepo.current, ref.read(clockProvider).now());
            unawaited(const FloatingOverlayService().syncAlerts(alerts, items, prefsRepo.current));
            return alerts;
          },
          () => prefsRepo.current,
        );
  }

  /// Applies a list immediately (used at startup and on resume).
  Future<void> applyNow(List<PlannedAlert> alerts) async {
    final prefs = ref.read(prefsRepoProvider).current;
    final items = ref.read(itemsProvider).value ?? const <Item>[];
    await state.apply(alerts, prefs);
    await const FloatingOverlayService().syncAlerts(alerts, items, prefs);
  }

  /// Full rebuild from the latest database snapshot (startup, resume, time-zone
  /// change and the daily refresh).
  Future<void> rebuildNow() async {
    final items = ref.read(itemsProvider).value ?? const <Item>[];
    final prefs = ref.read(prefsRepoProvider).current;
    final alerts = state.planEnabled(
          planAlerts(items, prefs, ref.read(clockProvider).now()),
        );
    await applyNow(alerts);
  }
}

final schedulerProvider = NotifierProvider<SchedulerController, NotificationScheduler>(SchedulerController.new);

/// The service that owns the notification plugin (for health checks and taps).
final notificationServiceProvider = Provider<NotificationService>((ref) => ref.watch(schedulerProvider).notifications);

/// The service that owns loud alarms.
final alarmServiceProvider = Provider<AlarmService>((ref) => ref.watch(schedulerProvider).alarms);

/// The service that owns the TickTick-style floating bottom overlay.
final floatingOverlayProvider = Provider<FloatingOverlayService>((ref) => const FloatingOverlayService());

/// Database handle for background helpers.
// ignore: unused_element
AppDatabase _dbOf(Ref ref) => ref.read(databaseProvider);

/// Repositories available to the scheduler planning step.
typedef RepoBundle = ({ItemsRepo items, LogsRepo logs, CountdownsRepo countdowns});
