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

  /// A spoken/web "timer" rather than a Deep Focus session.
  bool get isTimer => session == null ? false : title.isNotEmpty && session!.title.startsWith(kTimerPrefix);

  String get title => session?.title ?? '';

  double get progress {
    final s = session;
    if (s == null || s.plannedSeconds <= 0) return 0;
    return (elapsedSeconds / s.plannedSeconds).clamp(0.0, 1.0);
  }
}

/// Session titles starting with this marker are plain countdown timers.
const String kTimerPrefix = '⏱ ';

/// Runs Deep Focus sessions and plain countdown timers on one live clock.
/// Sessions survive a restart: the stored session plus its started time is the
/// source of truth, so progress is recomputed from the wall clock after a
/// resume instead of drifting with the UI.
class FocusController extends Notifier<FocusState> {
  Timer? _ticker;
  bool _restored = false;
  ProviderSubscription<AsyncValue<List<FocusSession>>>? _listenSub;

  @override
  FocusState build() {
    ref.onDispose(() => _ticker?.cancel());
    return const FocusState();
  }

  /// Re-reads the newest persisted session on first use.
  Future<void> ensureRestored() async {
    if (_restored) return;
    _restored = true;
    final sessions = ref.read(focusSessionsProvider).value;
    if (sessions == null) {
      // Wait for the first database emission, then restore.
      final sub = ref.listen<AsyncValue<List<FocusSession>>>(
        focusSessionsProvider,
        (_, AsyncValue<List<FocusSession>> next) {
          final list = next.value;
          if (list != null) _restoreFrom(list);
        },
      );
      _listenSub?.close();
      _listenSub = sub;
      return;
    }
    _restoreFrom(sessions);
  }

  void _restoreFrom(List<FocusSession> sessions) {
    if (state.session != null || sessions.isEmpty) return;
    final newest = sessions.reduce((a, b) => a.startedAt >= b.startedAt ? a : b);
    if (newest.status != FocusStatus.running && newest.status != FocusStatus.paused) return;
    final elapsed = _elapsedFor(newest);
    final rem = (newest.plannedSeconds - elapsed).clamp(0, newest.plannedSeconds);
    if (rem <= 0 && newest.status == FocusStatus.running) {
      // The timer finished while the app was closed; record it quietly.
      _finishQuiet(newest);
      return;
    }
    state = FocusState(session: newest, remainingSeconds: rem, elapsedSeconds: elapsed);
    if (newest.status == FocusStatus.running) _startTicker();
  }

  int _elapsedFor(FocusSession s) {
    if (s.status == FocusStatus.paused) return s.actualSeconds;
    final nowMs = ref.read(clockProvider).now().millisecondsSinceEpoch;
    return ((nowMs - s.startedAt) ~/ 1000).clamp(0, 24 * 3600);
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
  }

  void _onTick() {
    final s = state.session;
    if (s == null || s.status != FocusStatus.running) {
      _ticker?.cancel();
      return;
    }
    final elapsed = _elapsedFor(s);
    final rem = (s.plannedSeconds - elapsed).clamp(0, s.plannedSeconds);
    state = FocusState(
      session: s.copyWith(actualSeconds: elapsed),
      elapsedSeconds: elapsed,
      remainingSeconds: rem,
    );
    if (rem <= 0) {
      unawaited(complete(naturalFinish: true));
    }
  }

  /// Syncs countdown with wall-clock time after the app resumes from background.
  Future<void> resyncNow() async {
    if (!state.running) {
      await ensureRestored();
      return;
    }
    _onTick();
  }

  Future<void> _syncNotificationsRunning(FocusSession s, int remainingSeconds, {bool timer = false}) async {
    if (kIsWeb) return;
    try {
      final now = ref.read(clockProvider).now();
      final endTime = now.add(Duration(seconds: remainingSeconds));
      final notif = ref.read(notificationServiceProvider);
      if (!timer) {
        await notif.showFocusOngoing(
          title: s.title,
          paused: false,
          endTime: endTime,
          remainingSeconds: remainingSeconds,
        );
      }
      await notif.scheduleFocusComplete(when: endTime, title: _displayTitle(s.title));
      final ringAlarm = ref.read(prefsProvider).value?.focusRingAlarm ?? true;
      final alarms = ref.read(alarmServiceProvider);
      if (ringAlarm) {
        await alarms.scheduleFocusComplete(when: endTime, title: _displayTitle(s.title));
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

  String _displayTitle(String title) => title.startsWith(kTimerPrefix) ? title.substring(kTimerPrefix.length) : title;

  Future<void> start({
    String? itemId,
    required String title,
    int minutes = 25,
    int k = 1,
    bool timer = false,
  }) async {
    if (state.active) await cancel();
    final now = ref.read(clockProvider).now();
    final session = FocusSession(
      id: newId(),
      itemId: itemId,
      title: timer ? '$kTimerPrefix$title' : title,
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
    await _syncNotificationsRunning(session, minutes * 60, timer: timer);
  }

  Future<void> pause() async {
    final s = state.session;
    if (s == null || s.status != FocusStatus.running) return;
    _ticker?.cancel();
    final elapsed = _elapsedFor(s);
    final rem = (s.plannedSeconds - elapsed).clamp(0, s.plannedSeconds);
    final updated = s.copyWith(
      status: FocusStatus.paused,
      actualSeconds: elapsed,
    );
    state = FocusState(
      session: updated,
      remainingSeconds: rem,
      elapsedSeconds: elapsed,
    );
    await ref.read(focusRepoProvider).upsert(updated);
    await _syncNotificationsPaused(updated, rem);
  }

  Future<void> resume() async {
    final s = state.session;
    if (s == null || s.status != FocusStatus.paused) return;
    // Re-anchor the start so elapsed time keeps growing from "now".
    final now = ref.read(clockProvider).now();
    final updated = s.copyWith(
      status: FocusStatus.running,
      startedAt: now.millisecondsSinceEpoch - s.actualSeconds * 1000,
    );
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
    final nextPlanned = (s.plannedMinutes + addMinutes).clamp(1, 240);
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

  /// Removes a session entirely (voice undo of "start focus").
  Future<void> discard(String sessionId) async {
    if (state.session?.id == sessionId) {
      _ticker?.cancel();
      state = const FocusState();
      await _clearNotifications();
    }
    await ref.read(focusRepoProvider).softDelete(sessionId);
  }

  void _finishQuiet(FocusSession s) {
    final done = s.copyWith(
      status: FocusStatus.completed,
      actualSeconds: s.plannedSeconds,
      endedAt: s.startedAt + s.plannedSeconds * 1000,
    );
    unawaited(ref.read(focusRepoProvider).upsert(done));
  }
}

final focusControllerProvider = NotifierProvider<FocusController, FocusState>(FocusController.new);
