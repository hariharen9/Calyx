import 'dart:convert';

/// UI preferences. Stored as one JSON string under the key `calyx.prefs`.
class Prefs {
  const Prefs({
    this.theme = 'calm',
    this.hour = '24h',
    this.week = 1,
    this.haptics = true,
    this.reduce = false,
    this.density = 'comfortable',
    this.alarm = 'standard',
    this.snooze = 10,
    this.seen = false,
    this.syncEnabled = false,
  });

  final String theme;
  final String hour;
  final int week;
  final bool haptics;
  final bool reduce;
  final String density;
  final String alarm;
  final int snooze;
  final bool seen;
  final bool syncEnabled;

  Prefs copyWith({
    String? theme,
    String? hour,
    int? week,
    bool? haptics,
    bool? reduce,
    String? density,
    String? alarm,
    int? snooze,
    bool? seen,
    bool? syncEnabled,
  }) =>
      Prefs(
        theme: theme ?? this.theme,
        hour: hour ?? this.hour,
        week: week ?? this.week,
        haptics: haptics ?? this.haptics,
        reduce: reduce ?? this.reduce,
        density: density ?? this.density,
        alarm: alarm ?? this.alarm,
        snooze: snooze ?? this.snooze,
        seen: seen ?? this.seen,
        syncEnabled: syncEnabled ?? this.syncEnabled,
      );

  Map<String, Object?> toJson({bool includeLocal = true}) => <String, Object?>{
        'theme': theme,
        'hour': hour,
        'week': week,
        'haptics': haptics,
        'reduce': reduce,
        'density': density,
        'alarm': alarm,
        'snooze': snooze,
        if (includeLocal) 'seen': seen,
        if (includeLocal) 'syncEnabled': syncEnabled,
      };

  String encode() => jsonEncode(toJson());

  factory Prefs.fromJson(Map<String, Object?> j) {
    T pick<T>(String key, T fallback, bool Function(Object?) ok) {
      final v = j[key];
      return ok(v) ? v as T : fallback;
    }

    bool isBool(Object? v) => v is bool;
    bool isInt(Object? v) => v is num;
    bool isStr(Object? v) => v is String;

    final week = pick<int>('week', 1, isInt);
    final snooze = pick<int>('snooze', 10, isInt);
    final theme = pick<String>('theme', 'calm', isStr);
    final hour = pick<String>('hour', '24h', isStr);
    final density = pick<String>('density', 'comfortable', isStr);
    final alarm = pick<String>('alarm', 'standard', isStr);
    return Prefs(
      theme: const {'calm', 'editorial', 'friendly', 'focus'}.contains(theme) ? theme : 'calm',
      hour: hour == '12h' ? '12h' : '24h',
      week: const {0, 1, 6}.contains(week) ? week : 1,
      haptics: pick<bool>('haptics', true, isBool),
      reduce: pick<bool>('reduce', false, isBool),
      density: density == 'compact' ? 'compact' : 'comfortable',
      alarm: alarm == 'loud' ? 'loud' : 'standard',
      snooze: snooze,
      seen: pick<bool>('seen', false, isBool),
      syncEnabled: pick<bool>('syncEnabled', false, isBool),
    );
  }

  /// Lenient decode used on startup; corrupt JSON falls back to defaults.
  static Prefs decode(String? raw) {
    if (raw == null || raw.isEmpty) return const Prefs();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const Prefs();
      return Prefs.fromJson(Map<String, Object?>.from(decoded));
    } on FormatException {
      return const Prefs();
    }
  }
}
