import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/time/date_utils.dart';

/// The real clock the whole app reads (`clock.now()`). The parity capture tool
/// overrides this provider with a frozen clock; production never simulates time.
final clockProvider = Provider<Clock>((ref) => const Clock());

/// A single pending periodic tick owned by a provider. `Timer.periodic` is
/// never left alive after the provider rebuilds or disposes, which matters in
/// `flutter test` where a leaked timer fails the test.
class PeriodicTicks {
  PeriodicTicks(this.ctl, this.tick);

  final StreamController<DateTime> ctl;
  final Clock tick;
  Timer? _timer;
  bool _closed = false;

  void start(Duration every) {
    _timer?.cancel();
    _timer = Timer.periodic(every, (_) => _emit());
  }

  void _emit() {
    if (!_closed && !ctl.isClosed) ctl.add(tick.now());
  }

  void dispose() {
    _closed = true;
    _timer?.cancel();
    _timer = null;
    if (!ctl.isClosed) ctl.close();
  }
}

/// 1 Hz tick used only by the hero, countdown cards and the free-time glance.
final clockTickProvider = StreamProvider<DateTime>((ref) {
  final clock = ref.watch(clockProvider);
  final ctl = StreamController<DateTime>();
  final ticks = PeriodicTicks(ctl, clock);
  ctl.add(clock.now());
  ticks.start(const Duration(seconds: 1));
  ref.onDispose(ticks.dispose);
  return ctl.stream;
});

/// Today's date key; refreshed at midnight and on resume.
class DayTicker extends Notifier<DateTime> {
  Timer? _timer;

  @override
  DateTime build() {
    ref.onDispose(() => _timer?.cancel());
    final now = ref.watch(clockProvider).now();
    _arm(now);
    return now;
  }

  void _arm(DateTime now) {
    _timer?.cancel();
    final next = DateTime(now.year, now.month, now.day).add(const Duration(days: 1));
    var wait = next.difference(now);
    if (wait.isNegative || wait == Duration.zero) wait = const Duration(minutes: 1);
    _timer = Timer(wait, () {
      state = ref.read(clockProvider).now();
      _arm(state);
    });
  }

  /// Called on app resume: re-reads the clock and re-arms the midnight timer.
  void fire() {
    state = ref.read(clockProvider).now();
    _arm(state);
  }
}

final dayProvider = NotifierProvider<DayTicker, DateTime>(DayTicker.new);

final todayProvider = Provider<String>((ref) => ymd(ref.watch(dayProvider)));
