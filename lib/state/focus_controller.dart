import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/ids.dart';
import '../core/time/date_utils.dart';
import '../data/models/focus_session.dart';
import 'clock_providers.dart';
import 'providers.dart';
import 'scheduler_providers.dart';

@immutable
class FocusState {
  const FocusState({
    this.session,
    this.remainingSeconds = 0,
    this.elapsedSeconds = 0,
  });

  final FocusSession? session;
  final int remainingSeconds;
  final int elapsedSeconds;

  bool get active => session != null && (session!.status == FocusStatus.running || session!.status == FocusStatus.paused);
  bool get running => session?.status == FocusStatus.running;
  bool get paused => session?.status == FocusStatus.paused;

  double get progress {
    final s = session;
    if (s == null || s.plannedSeconds <= 0) return 0;
    return (elapsedSeconds / s.plannedSeconds).clamp(0.0, 1.0);
  }
}

class FocusController extends Notifier<FocusState> {
  Timer? _ticker;
  int _phaseStartedMs = 0;
  int _elapsedBeforePhaseSec = 0;

  @override
  FocusState build() {
    ref.onDispose(() => _ticker?.cancel());
    return const FocusState();
  }

  void _startTicker() {
    _ticker?.cancel();
    _phaseStartedMs = ref.read(clockProvider).now().millisecondsSinceEpoch;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
  }

  void _onTick() {
    final s = state.session;
    if (s == null || s.status != FocusStatus.running) {
      _ticker?.cancel();
      return;
    }
    final nowMs = ref.read(clockProvider).now().millisecondsSinceEpoch;
    final phaseSec = ((nowMs - _phaseStartedMs) ~/ 1000).clamp(0, 86400);
    final nextElapsed = _elapsedBeforePhaseSec + phaseSec;
    final rem = (s.plannedSeconds - nextElapsed).clamp(0, s.plannedSeconds);
    state = FocusState(
      session: s.copyWith(actualSeconds: nextElapsed),
      elapsedSeconds: nextElapsed,
      remainingSeconds: rem,
    );
    if (rem <= 0) {
      complete(naturalFinish: true);
    }
  }

  /// Syncs countdown with wall-clock time after the app resumes from background.
  Future<void> resyncNow() async {
    if (!state.running) return;
    _onTick();
  }

  Future<void> _syncNotificationsRunning(FocusSession s, int remainingSeconds) async {
    if (kIsWeb) return;
    try {
      final now = ref.read(clockProvider).now();
      final endTime = now.add(Duration(seconds: remainingSeconds));
      final notif = ref.read(notificationServiceProvider);
      await notif.showFocusOngoing(
        title: s.title,
        paused: false,
        endTime: endTime,
        remainingSeconds: remainingSeconds,
      );
      await notif.scheduleFocusComplete(when: endTime, title: s.title);
      final ringAlarm = ref.read(prefsProvider).value?.focusRingAlarm ?? true;
      final alarms = ref.read(alarmServiceProvider);
      if (ringAlarm) {
        await alarms.scheduleFocusComplete(when: endTime, title: s.title);
      } else {
        await alarms.stopFocusComplete();
      }
    } on Object {
      // Safe no-op in headless unit tests or unsupported hosts.
    }
  }

  Future<void> _syncNotificationsPaused(FocusSession s, int remainingSeconds) async {
    if (kIsWeb) return;
    try {
      final now = ref.read(clockProvider).now();
      final notif = ref.read(notificationServiceProvider);
      await notif.cancelFocusNotifications(keepCompletion: false);
      await notif.showFocusOngoing(
        title: s.title,
        paused: true,
        endTime: now,
        remainingSeconds: remainingSeconds,
      );
      await ref.read(alarmServiceProvider).stopFocusComplete();
    } on Object {
      // Safe no-op in headless unit tests.
    }
  }

  Future<void> _clearNotifications() async {
    if (kIsWeb) return;
    try {
      await ref.read(notificationServiceProvider).cancelFocusNotifications();
      await ref.read(alarmServiceProvider).stopFocusComplete();
    } on Object {
      // Safe no-op in headless unit tests.
    }
  }

  Future<void> start({
    String? itemId,
    required String title,
    int minutes = 25,
    int k = 1,
  }) async {
    if (state.active) await cancel();
    final now = ref.read(clockProvider).now();
    _elapsedBeforePhaseSec = 0;
    final session = FocusSession(
      id: newId(),
      itemId: itemId,
      title: title,
      plannedMinutes: minutes,
      actualSeconds: 0,
      startedAt: now.millisecondsSinceEpoch,
      date: ymd(now),
      startHm: hm(now.hour * 60 + now.minute),
      status: FocusStatus.running,
      k: k,
    );
    state = FocusState(
      session: session,
      remainingSeconds: minutes * 60,
      elapsedSeconds: 0,
    );
    _startTicker();
    await ref.read(focusRepoProvider).upsert(session);
    await _syncNotificationsRunning(session, minutes * 60);
  }

  Future<void> pause() async {
    final s = state.session;
    if (s == null || s.status != FocusStatus.running) return;
    _ticker?.cancel();
    final nowMs = ref.read(clockProvider).now().millisecondsSinceEpoch;
    final phaseSec = ((nowMs - _phaseStartedMs) ~/ 1000).clamp(0, 86400);
    final totalElapsed = (_elapsedBeforePhaseSec + phaseSec).clamp(0, s.plannedSeconds);
    _elapsedBeforePhaseSec = totalElapsed;
    final rem = (s.plannedSeconds - totalElapsed).clamp(0, s.plannedSeconds);
    final updated = s.copyWith(
      status: FocusStatus.paused,
      actualSeconds: totalElapsed,
    );
    state = FocusState(
      session: updated,
      remainingSeconds: rem,
      elapsedSeconds: totalElapsed,
    );
    await ref.read(focusRepoProvider).upsert(updated);
    await _syncNotificationsPaused(updated, rem);
  }

  Future<void> resume() async {
    final s = state.session;
    if (s == null || s.status != FocusStatus.paused) return;
    final updated = s.copyWith(status: FocusStatus.running);
    state = FocusState(
      session: updated,
      remainingSeconds: state.remainingSeconds,
      elapsedSeconds: state.elapsedSeconds,
    );
    _startTicker();
    await ref.read(focusRepoProvider).upsert(updated);
    await _syncNotificationsRunning(updated, state.remainingSeconds);
  }

  Future<void> extend(int addMinutes) async {
    final s = state.session;
    if (s == null) return;
    final nextPlanned = (s.plannedMinutes + addMinutes).clamp(5, 240);
    final nextRem = (nextPlanned * 60 - state.elapsedSeconds).clamp(0, nextPlanned * 60);
    final updated = s.copyWith(plannedMinutes: nextPlanned);
    state = FocusState(
      session: updated,
      remainingSeconds: nextRem,
      elapsedSeconds: state.elapsedSeconds,
    );
    await ref.read(focusRepoProvider).upsert(updated);
    if (updated.status == FocusStatus.running) {
      await _syncNotificationsRunning(updated, nextRem);
    } else if (updated.status == FocusStatus.paused) {
      await _syncNotificationsPaused(updated, nextRem);
    }
  }

  Future<void> complete({bool markItemDone = false, bool naturalFinish = false}) async {
    final s = state.session;
    if (s == null) return;
    _ticker?.cancel();
    _elapsedBeforePhaseSec = 0;
    final now = ref.read(clockProvider).now();
    final doneSession = s.copyWith(
      status: FocusStatus.completed,
      actualSeconds: state.elapsedSeconds > 0 ? state.elapsedSeconds : s.plannedSeconds,
      endedAt: now.millisecondsSinceEpoch,
      endHm: hm(now.hour * 60 + now.minute),
    );
    state = const FocusState();
    await ref.read(focusRepoProvider).upsert(doneSession);
    if (markItemDone && s.itemId != null) {
      await ref.read(itemsRepoProvider).setDone(s.itemId!, true);
    }
    if (naturalFinish) {
      try {
        await ref.read(notificationServiceProvider).cancelFocusNotifications(keepCompletion: false);
        ref.read(hapticsProvider).buzz(const <int>[0, 120, 80, 180]);
      } on Object {
        // Ignore in tests.
      }
    } else {
      await _clearNotifications();
    }
  }

  Future<void> cancel() async {
    final s = state.session;
    if (s == null) return;
    _ticker?.cancel();
    _elapsedBeforePhaseSec = 0;
    final now = ref.read(clockProvider).now();
    final canceled = s.copyWith(
      status: FocusStatus.canceled,
      actualSeconds: state.elapsedSeconds,
      endedAt: now.millisecondsSinceEpoch,
    );
    state = const FocusState();
    await ref.read(focusRepoProvider).upsert(canceled);
    await _clearNotifications();
  }
}

final focusControllerProvider = NotifierProvider<FocusController, FocusState>(FocusController.new);
