import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/ids.dart';
import '../core/time/date_utils.dart';
import '../data/models/focus_session.dart';
import 'clock_providers.dart';
import 'providers.dart';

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
  int _lastTickMs = 0;

  @override
  FocusState build() {
    ref.onDispose(() => _ticker?.cancel());
    return const FocusState();
  }

  void _startTicker() {
    _ticker?.cancel();
    _lastTickMs = ref.read(clockProvider).now().millisecondsSinceEpoch;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
  }

  void _onTick() {
    final s = state.session;
    if (s == null || s.status != FocusStatus.running) {
      _ticker?.cancel();
      return;
    }
    final nowMs = ref.read(clockProvider).now().millisecondsSinceEpoch;
    final deltaSec = ((nowMs - _lastTickMs) / 1000).round().clamp(1, 60);
    _lastTickMs = nowMs;
    final nextElapsed = state.elapsedSeconds + deltaSec;
    final rem = (s.plannedSeconds - nextElapsed).clamp(0, s.plannedSeconds);
    state = FocusState(
      session: s.copyWith(actualSeconds: nextElapsed),
      elapsedSeconds: nextElapsed,
      remainingSeconds: rem,
    );
    if (rem <= 0) {
      complete();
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
  }

  Future<void> pause() async {
    final s = state.session;
    if (s == null || s.status != FocusStatus.running) return;
    _ticker?.cancel();
    final updated = s.copyWith(
      status: FocusStatus.paused,
      actualSeconds: state.elapsedSeconds,
    );
    state = FocusState(
      session: updated,
      remainingSeconds: state.remainingSeconds,
      elapsedSeconds: state.elapsedSeconds,
    );
    await ref.read(focusRepoProvider).upsert(updated);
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
  }

  Future<void> complete({bool markItemDone = false}) async {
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
  }
}

final focusControllerProvider = NotifierProvider<FocusController, FocusState>(FocusController.new);
