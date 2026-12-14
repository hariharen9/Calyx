import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';

import '../../core/time/formatters.dart';
import '../models/item.dart';
import '../models/prefs.dart';
import 'schedule_planner.dart';

typedef OverlayActionCallback = Future<void> Function(
  String action,
  String itemId,
  String date,
  String kind,
  int minutes,
);

/// Bridges the native Android `WindowManager` floating bottom reminder card
/// (`calyx.overlay` channel). No-ops safely on web / desktop.
class FloatingOverlayService {
  const FloatingOverlayService({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel('calyx.overlay');

  final MethodChannel _channel;

  Future<bool> hasPermission() async {
    if (kIsWeb) return false;
    try {
      return await _channel.invokeMethod<bool>('hasPermission') ?? false;
    } on Object {
      return false;
    }
  }

  Future<bool> requestPermission() async {
    if (kIsWeb) return false;
    try {
      return await _channel.invokeMethod<bool>('requestPermission') ?? false;
    } on Object {
      return false;
    }
  }

  Future<bool> showOverlay({
    required String title,
    required String subtitle,
    String notes = '',
    String itemId = '',
    String date = '',
    String kind = 'task',
  }) async {
    if (kIsWeb) return false;
    try {
      return await _channel.invokeMethod<bool>('showOverlay', <String, Object?>{
            'title': title,
            'subtitle': subtitle,
            'notes': notes,
            'itemId': itemId,
            'date': date,
            'kind': kind,
          }) ??
          false;
    } on Object {
      return false;
    }
  }

  Future<void> syncAlerts(
    List<PlannedAlert> alerts,
    List<Item> items,
    Prefs prefs,
  ) async {
    if (kIsWeb) return;
    if (!prefs.floatingReminders) {
      try {
        await _channel.invokeMethod<void>('syncAlerts', const <Object?>[]);
      } on Object {
        // Channel unavailable in tests/non-Android.
      }
      return;
    }

    final byId = <String, Item>{for (final i in items) i.id: i};
    final payload = <Map<String, Object?>>[];
    for (final a in alerts) {
      if (a.kind != 'task' && a.kind != 'reminder' && a.kind != 'event') continue;
      if (payload.length >= 24) break;
      final it = byId[a.itemId];
      final subtitle = it != null && it.start != null
          ? '${a.body} · ${fmtT(it.start, hour: prefs.hour)}'
          : a.body;
      payload.add(<String, Object?>{
        'id': a.id,
        'whenMs': a.when.millisecondsSinceEpoch,
        'title': a.title,
        'subtitle': subtitle,
        'notes': it?.notes ?? '',
        'itemId': a.itemId,
        'date': a.date,
        'kind': a.kind,
      });
    }
    try {
      await _channel.invokeMethod<void>('syncAlerts', payload);
    } on Object {
      // Ignore on unsupported platforms.
    }
  }

  Future<void> attachActionHandler(OverlayActionCallback onAction) async {
    if (kIsWeb) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onOverlayAction' && call.arguments is Map) {
        final m = Map<Object?, Object?>.from(call.arguments as Map);
        await onAction(
          m['action']?.toString() ?? '',
          m['itemId']?.toString() ?? '',
          m['date']?.toString() ?? '',
          m['kind']?.toString() ?? 'task',
          (m['minutes'] as num?)?.toInt() ?? 0,
        );
      }
    });
    await drainPendingActions(onAction);
  }

  Future<void> drainPendingActions(OverlayActionCallback onAction) async {
    if (kIsWeb) return;
    try {
      final raw = await _channel.invokeListMethod<Object?>('consumePendingActions');
      if (raw == null) return;
      for (final entry in raw) {
        if (entry is! Map) continue;
        await onAction(
          entry['action']?.toString() ?? '',
          entry['itemId']?.toString() ?? '',
          entry['date']?.toString() ?? '',
          entry['kind']?.toString() ?? 'task',
          (entry['minutes'] as num?)?.toInt() ?? 0,
        );
      }
    } on Object {
      // Ignore.
    }
  }
}
