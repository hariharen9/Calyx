import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';

import '../../core/time/date_utils.dart';
import '../models/item.dart';

const String mirroredItemPrefix = 'devcal:';

bool isMirroredItem(Item item) => item.id.startsWith(mirroredItemPrefix);

class DeviceCalendarInfo {
  const DeviceCalendarInfo({
    required this.id,
    required this.name,
    required this.account,
    required this.colorValue,
    required this.visible,
    required this.primary,
  });

  final String id;
  final String name;
  final String account;
  final int colorValue;
  final bool visible;
  final bool primary;

  factory DeviceCalendarInfo.fromMap(Map<Object?, Object?> m) => DeviceCalendarInfo(
        id: m['id']?.toString() ?? '',
        name: m['name']?.toString() ?? 'Calendar',
        account: m['account']?.toString() ?? '',
        colorValue: (m['color'] as num?)?.toInt() ?? 0xFF2D6A4F,
        visible: m['visible'] != false,
        primary: m['primary'] == true,
      );
}

/// Bridges Android `CalendarContract` over `calyx.calendar` to surface read-only
/// device & Google Calendar events inside Calyx's timeline, calendar and briefing.
class DeviceCalendarService {
  const DeviceCalendarService({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel('calyx.calendar');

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

  Future<List<DeviceCalendarInfo>> listCalendars() async {
    if (kIsWeb) return const <DeviceCalendarInfo>[];
    try {
      final raw = await _channel.invokeListMethod<Object?>('listCalendars');
      if (raw == null) return const <DeviceCalendarInfo>[];
      return raw
          .whereType<Map<Object?, Object?>>()
          .map(DeviceCalendarInfo.fromMap)
          .where((c) => c.id.isNotEmpty)
          .toList(growable: false);
    } on Object {
      return const <DeviceCalendarInfo>[];
    }
  }

  Future<List<Item>> queryEvents({
    required DateTime from,
    required DateTime to,
    List<String> calendarIds = const <String>[],
    bool includeAllDay = true,
    bool hideDeclined = true,
  }) async {
    if (kIsWeb) return const <Item>[];
    try {
      final raw = await _channel.invokeListMethod<Object?>(
        'queryEvents',
        <String, Object?>{
          'startMs': from.millisecondsSinceEpoch,
          'endMs': to.millisecondsSinceEpoch,
          'calendarIds': calendarIds,
          'includeAllDay': includeAllDay,
          'hideDeclined': hideDeclined,
        },
      );
      if (raw == null) return const <Item>[];
      final out = <Item>[];
      for (final row in raw) {
        if (row is! Map<Object?, Object?>) continue;
        final mapped = _mapInstance(row);
        if (mapped == null) continue;
        if (!includeAllDay && mapped.allDay) continue;
        out.add(mapped);
      }
      return out;
    } on Object {
      return const <Item>[];
    }
  }

  /// Picks sensible default calendars on first-time enable instead of dumping
  /// holidays, birthdays, and every secondary account into the schedule.
  static List<String> pickDefaultCalendarIds(List<DeviceCalendarInfo> calendars) {
    if (calendars.isEmpty) return const <String>[];
    final primaryVisible = calendars.where((c) => c.visible && c.primary).toList();
    if (primaryVisible.isNotEmpty) {
      return primaryVisible.map((c) => c.id).toList(growable: false);
    }
    bool isNoise(DeviceCalendarInfo c) {
      final n = c.name.toLowerCase();
      final a = c.account.toLowerCase();
      return a.contains('#holiday@group') ||
          a.contains('#contacts@group') ||
          n.contains('holiday') ||
          n.contains('birthday') ||
          n.contains('week number');
    }

    final personalVisible = calendars.where((c) => c.visible && !isNoise(c)).toList();
    if (personalVisible.isNotEmpty) {
      return <String>[personalVisible.first.id];
    }
    final anyVisible = calendars.where((c) => c.visible).toList();
    if (anyVisible.isNotEmpty) {
      return <String>[anyVisible.first.id];
    }
    return <String>[calendars.first.id];
  }

  /// Removes mirrored events that duplicate a local Calyx item or another
  /// mirrored event with the same normalized title, date, and start time.
  static List<Item> deduplicate(
    List<Item> mirrored, {
    Iterable<Item> existing = const <Item>[],
  }) {
    if (mirrored.isEmpty) return mirrored;
    final seen = <String>{};
    for (final item in existing) {
      if (item.date == null) continue;
      seen.add(_dedupeKey(item));
    }
    final out = <Item>[];
    for (final item in mirrored) {
      final key = _dedupeKey(item);
      if (seen.add(key)) out.add(item);
    }
    return out;
  }

  static String _dedupeKey(Item item) {
    final normTitle = item.title.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    final date = item.date ?? '';
    final time = item.allDay ? 'allday' : (item.start ?? '');
    return '$normTitle|$date|$time';
  }

  Item? _mapInstance(Map<Object?, Object?> row) {
    final key = row['id']?.toString();
    final title = row['title']?.toString().trim() ?? '';
    final startMs = (row['startMs'] as num?)?.toInt();
    final endMs = (row['endMs'] as num?)?.toInt();
    if (key == null || title.isEmpty || startMs == null) return null;

    final allDay = row['allDay'] == true;
    // Android CalendarContract stores all-day BEGIN/END in UTC midnight.
    final startDt = DateTime.fromMillisecondsSinceEpoch(startMs, isUtc: allDay);
    final endDt = endMs != null && endMs > startMs
        ? DateTime.fromMillisecondsSinceEpoch(endMs, isUtc: allDay)
        : startDt.add(const Duration(hours: 1));

    final date = ymd(allDay ? DateTime(startDt.year, startDt.month, startDt.day) : startDt);
    final startHm = allDay ? null : hm(startDt.hour * 60 + startDt.minute);
    final endHm = allDay ? null : hm(endDt.hour * 60 + endDt.minute);
    final locRaw = row['loc']?.toString().trim();
    final notesRaw = row['notes']?.toString().trim();
    final argb = (row['color'] as num?)?.toInt() ?? 0xFF4A7C59;

    return Item(
      id: '$mirroredItemPrefix$key',
      type: ItemType.event,
      title: title,
      date: date,
      start: startHm,
      end: endHm,
      allDay: allDay,
      loc: (locRaw != null && locRaw.isNotEmpty) ? locRaw : null,
      notes: (notesRaw != null && notesRaw.isNotEmpty) ? notesRaw : null,
      k: _nearestColorIndex(argb),
    );
  }

  static int _nearestColorIndex(int argb) {
    final r = (argb >> 16) & 0xFF;
    final g = (argb >> 8) & 0xFF;
    final b = argb & 0xFF;
    if (r >= g && r >= b) {
      return (g > b + 40) ? 3 : 4; // amber vs rose/red
    }
    if (g >= r && g >= b) return 2; // green
    return (r > g + 30) ? 5 : 1; // purple vs blue
  }
}
