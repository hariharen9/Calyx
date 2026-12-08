import 'package:flutter/services.dart';
import 'package:vibration/vibration.dart';

import '../data/models/prefs.dart';

export '../data/models/prefs.dart' show HapticsMode;

/// Maps the mock's `buzz(n)` / `buzz([18,40,18])` calls to real vibrations.
///
/// - full: the requested duration (minimum 4 ms) or the requested pattern.
/// - subtle: half the duration (minimum 4 ms), or the lightest impact for a
///   pattern, so taps are felt but not insistent.
/// - off: nothing at all.
///
/// Falls back to [HapticFeedback] when the device has no vibrator or the
/// `vibration` plugin is unavailable.
class Haptics {
  Haptics({HapticsMode? mode, bool enabled = true})
      : mode = mode ?? (enabled ? HapticsMode.full : HapticsMode.off);

  /// Back-compat constructor for the older boolean call sites.
  factory Haptics.legacy({required bool enabled}) =>
      Haptics(mode: enabled ? HapticsMode.full : HapticsMode.off);

  final HapticsMode mode;

  bool get enabled => mode != HapticsMode.off;

  Future<void> buzz(Object? spec) async {
    if (!enabled || spec == null) return;
    final subtle = mode == HapticsMode.subtle;

    if (spec is List<int>) {
      // A pattern is [on, off, on, ...]; subtle halves each pulse.
      final pattern = spec.map((v) => subtle ? (v / 2).round().clamp(4, 1000) : v).toList();
      if (await _vibrate(pattern: pattern)) return;
      await HapticFeedback.mediumImpact();
      return;
    }

    final requested = spec is num ? spec.toInt() : 8;
    final millis = subtle ? (requested / 2).round().clamp(4, 1000) : requested.clamp(4, 1000);
    if (await _vibrate(duration: millis)) return;

    // No vibrator: the closest platform feedback.
    if (requested >= 20 && !subtle) {
      await HapticFeedback.heavyImpact();
    } else if (requested >= 12 || subtle) {
      await HapticFeedback.mediumImpact();
    } else {
      await HapticFeedback.lightImpact();
    }
  }

  /// Returns false when the platform cannot vibrate (no vibrator, plugin
  /// missing, permission refused) so the caller can fall back.
  Future<bool> _vibrate({int? duration, List<int>? pattern}) async {
    try {
      if (!await Vibration.hasVibrator()) return false;
      if (pattern != null) {
        await Vibration.vibrate(pattern: pattern);
      } else {
        await Vibration.vibrate(duration: duration ?? 8);
      }
      return true;
    } on Object {
      return false;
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
