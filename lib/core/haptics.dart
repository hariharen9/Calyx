import 'package:flutter/services.dart';

/// Haptic mapping from PLAN.md 6.3. The mock calls `buzz(n)` with either a
/// duration in ms or a pattern such as `[18, 40, 18]`.
///
/// On Android the built-in [HapticFeedback] covers the light impacts; the
/// `vibration` package is added in Phase 4 for numeric and pattern buzzes.
/// Until then, durations map to the closest platform feedback so taps still
/// feel right.
class Haptics {
  Haptics({required this.enabled});

  final bool enabled;

  Future<void> buzz(Object? spec) async {
    if (!enabled || spec == null) return;
    if (spec is List<int>) {
      await HapticFeedback.mediumImpact();
      return;
    }
    final n = spec is num ? spec.toInt() : 8;
    if (n >= 20) {
      await HapticFeedback.heavyImpact();
    } else if (n >= 12) {
      await HapticFeedback.mediumImpact();
    } else {
      await HapticFeedback.lightImpact();
    }
  }

  /// The mock's call sites, kept as named patterns.
  static const int tapTab = 8;
  static const int tapSmall = 6;
  static const int toggle = 14;
  static const int save = 16;
  static const int delete = 20;
  static const int titleShake = 30;
  static const List<int> logNow = <int>[18, 40, 18];
}
