import 'dart:convert';

import '../../core/time/date_utils.dart';
import '../models/item.dart';

/// iCalendar export (written by hand) and import mapping (PLAN.md 5.5).
///
/// - Event → `VEVENT`, floating `DTSTART`/`DTEND` (or `VALUE=DATE` all day).
/// - Reminder → `VEVENT` with a 0-minute `VALARM`.
/// - Birthday → all-day `VEVENT` repeating yearly.
/// - Task → `VTODO` with `DUE`, `PRIORITY` (high 1, med 5, low 9) and
///   `STATUS:COMPLETED` when done.
/// - Countdowns and logs are not exported.
class IcsService {
  const IcsService();

  String fileName(DateTime now) {
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return 'calyx-$y$m$d.ics';
  }

  String export(List<Item> items, DateTime now, {String timeZone = 'Floating'}) {
    final out = StringBuffer()
      ..write(_fold('BEGIN:VCALENDAR'))
      ..write(_fold('VERSION:2.0'))
      ..write(_fold('PRODID:-//Calyx//Calyx//EN'))
      ..write(_fold('CALSCALE:GREGORIAN'))
      ..write(_fold('X-WR-CALNAME:Calyx'));
    for (final item in items) {
      switch (item.type) {
        case ItemType.task:
          out.write(_vtodo(item, now));
        case ItemType.event:
        case ItemType.reminder:
        case ItemType.birthday:
          out.write(_vevent(item));
      }
    }
    out.write(_fold('END:VCALENDAR'));
    return out.toString();
  }

  String _stamp(DateTime now) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${now.toUtc().year}${two(now.toUtc().month)}${two(now.toUtc().day)}T'
        '${two(now.toUtc().hour)}${two(now.toUtc().minute)}${two(now.toUtc().second)}Z';
  }

  String _date(String key) => key.replaceAll('-', '');

  String _time(String key, String hhmm) => '${_date(key)}T${hhmm.replaceAll(':', '')}00';

  String _escape(String s) => s.replaceAll('\\', '\\\\').replaceAll(';', '\\;').replaceAll(',', '\\,').replaceAll('\n', '\\n');

  /// Fold long lines at 75 octets (RFC 5545).
  String _fold(String line) {
    if (line.length <= 75) return '$line\r\n';
    final parts = <String>[];
    var rest = line;
    parts.add(rest.substring(0, 75));
    rest = rest.substring(75);
    while (rest.isNotEmpty) {
      final take = rest.length > 74 ? 74 : rest.length;
      parts.add(' ${rest.substring(0, take)}');
      rest = rest.substring(take);
    }
    return parts.map((p) => '$p\r\n').join();
  }

  String _vevent(Item item) {
    final date = item.date;
    if (date == null) return '';
    final b = StringBuffer()
      ..write(_fold('BEGIN:VEVENT'))
      ..write(_fold('UID:${item.id}@calyx'))
      ..write(_fold('SUMMARY:${_escape(item.title)}'));
    if (item.allDay) {
      final end = addKey(date, 1);
      b
        ..write(_fold('DTSTART;VALUE=DATE:${_date(date)}'))
        ..write(_fold('DTEND;VALUE=DATE:${_date(end)}'));
    } else if (item.start != null) {
      final end = item.end ?? hm(minOf(item.start!) + 60);
      b
        ..write(_fold('DTSTART:${_time(date, item.start!)}'))
        ..write(_fold('DTEND:${_time(date, end)}'));
    }
    if (item.loc != null && item.loc!.isNotEmpty) b.write(_fold('LOCATION:${_escape(item.loc!)}'));
    if (item.notes != null && item.notes!.isNotEmpty) b.write(_fold('DESCRIPTION:${_escape(item.notes!)}'));
    // A birthday is always yearly, whether or not a repeat rule was stored.
    final rrule = item.type == ItemType.birthday ? 'RRULE:FREQ=YEARLY' : _rrule(item);
    if (rrule != null) b.write(_fold(rrule));
    if (item.type == ItemType.reminder) {
      b
        ..write(_fold('BEGIN:VALARM'))
        ..write(_fold('ACTION:DISPLAY'))
        ..write(_fold('DESCRIPTION:${_escape(item.title)}'))
        ..write(_fold('TRIGGER:PT0M'))
        ..write(_fold('END:VALARM'));
    }
    b.write(_fold('END:VEVENT'));
    return b.toString();
  }

  String _vtodo(Item item, DateTime now) {
    final b = StringBuffer()
      ..write(_fold('BEGIN:VTODO'))
      ..write(_fold('UID:${item.id}@calyx'))
      ..write(_fold('SUMMARY:${_escape(item.title)}'));
    if (item.date != null) b.write(_fold('DUE;VALUE=DATE:${_date(item.date!)}'));
    final pri = switch (item.pri) {
      'high' => 1,
      'low' => 9,
      _ => 5,
    };
    b.write(_fold('PRIORITY:$pri'));
    if (item.done) {
      b
        ..write(_fold('STATUS:COMPLETED'))
        ..write(_fold('COMPLETED:${_stamp(now)}'));
    }
    if (item.notes != null && item.notes!.isNotEmpty) b.write(_fold('DESCRIPTION:${_escape(item.notes!)}'));
    final rrule = _rrule(item);
    if (rrule != null) b.write(_fold(rrule));
    b.write(_fold('END:VTODO'));
    return b.toString();
  }

  String? _rrule(Item item) {
    final r = item.repeat;
    if (r == null) return null;
    const byday = <int, String>{1: 'MO', 2: 'TU', 3: 'WE', 4: 'TH', 5: 'FR', 6: 'SA', 0: 'SU'};
    final freq = switch (r.unit) {
      'day' => 'DAILY',
      'week' => 'WEEKLY',
      'month' => 'MONTHLY',
      'year' => 'YEARLY',
      _ => 'WEEKLY',
    };
    final b = StringBuffer('RRULE:FREQ=$freq');
    if (r.every > 1) b.write(';INTERVAL=${r.every}');
    if (r.unit == 'week' && r.days.isNotEmpty) {
      b.write(';BYDAY=${r.days.map((d) => byday[d] ?? 'MO').join(',')}');
    }
    return b.toString();
  }

  /// Parses a basic iCalendar file into Calyx items with fresh ids.
  ///
  /// Supports `VEVENT` (→ event, or birthday when yearly+all-day) and `VTODO`
  /// (→ task). Unsupported properties are ignored.
  List<Item> import(String raw, String Function() newId) {
    final lines = raw.replaceAll('\r\n', '\n').replaceAll('\n ', '').split('\n');
    final items = <Item>[];
    Map<String, String>? current;
    String? kind;

    void flush(String? k, Map<String, String>? props) {
      if (k == null || props == null) return;
      final summary = props['SUMMARY']?.trim();
      if (summary == null || summary.isEmpty) return;
      final start = _prop(props, 'DTSTART');
      final due = _prop(props, 'DUE');
      final rrule = props['RRULE'] ?? '';
      if (k == 'VEVENT') {
        final allDay = _isAllDay(props, 'DTSTART') || (start != null && !start.contains('T'));
        final key = _keyOf(start);
        if (key == null) return;
        final yearly = rrule.contains('FREQ=YEARLY');
        final isBirthday = allDay && yearly;
        final time = start != null && start.contains('T') ? start.substring(start.indexOf('T') + 1, start.indexOf('T') + 5) : null;
        final endRaw = _prop(props, 'DTEND');
        final endTime = endRaw != null && endRaw.contains('T') ? endRaw.substring(endRaw.indexOf('T') + 1, endRaw.indexOf('T') + 5) : null;
        final hhmm = time == null ? null : '${time.substring(0, 2)}:${time.substring(2, 4)}';
        final endHm = endTime == null ? null : '${endTime.substring(0, 2)}:${endTime.substring(2, 4)}';
        items.add(Item(
          id: newId(),
          type: isBirthday ? ItemType.birthday : ItemType.event,
          title: _unescape(summary),
          date: key,
          start: isBirthday ? null : hhmm,
          end: isBirthday ? null : (endHm ?? (hhmm != null ? hm(minOf(hhmm) + 60) : null)),
          allDay: allDay,
          repeat: _repeatOf(rrule),
          loc: props['LOCATION'] == null ? null : _unescape(props['LOCATION']!),
          notes: props['DESCRIPTION'] == null ? null : _unescape(props['DESCRIPTION']!),
        ));
      } else if (k == 'VTODO') {
        final date = _keyOf(due);
        if (date == null && due == null) {
          // Undated tasks are fine; fall through and import them.
        }
        final pri = switch (props['PRIORITY']) {
          '1' || '2' || '3' => 'high',
          '7' || '8' || '9' => 'low',
          _ => 'med',
        };
        items.add(Item(
          id: newId(),
          type: ItemType.task,
          title: _unescape(summary),
          date: date,
          pri: pri,
          done: (props['STATUS'] ?? '').toUpperCase() == 'COMPLETED',
          notes: props['DESCRIPTION'] == null ? null : _unescape(props['DESCRIPTION']!),
        ));
      }
    }

    for (final line in lines) {
      final upper = line.toUpperCase();
      if (upper.startsWith('BEGIN:VEVENT')) {
        kind = 'VEVENT';
        current = <String, String>{};
      } else if (upper.startsWith('BEGIN:VTODO')) {
        kind = 'VTODO';
        current = <String, String>{};
      } else if (upper.startsWith('END:VEVENT') || upper.startsWith('END:VTODO')) {
        flush(kind, current);
        kind = null;
        current = null;
      } else if (current != null && line.contains(':')) {
        final idx = line.indexOf(':');
        final name = line.substring(0, idx).toUpperCase();
        final value = line.substring(idx + 1);
        final key = name.split(';').first;
        // Keep the all-day marker (`DTSTART;VALUE=DATE:20261022`) so the
        // birthday detection can see it, and still expose the bare key.
        if (name.contains('VALUE=DATE')) {
          current['$key;VALUE=DATE'] = value;
        }
        current.putIfAbsent(key, () => value);
      }
    }
    return items;
  }

  /// All-day values are stored under the `KEY;VALUE=DATE` variant.
  String? _prop(Map<String, String> props, String key) => props[key] ?? props['$key;VALUE=DATE'];

  bool _isAllDay(Map<String, String> props, String key) => props.containsKey('$key;VALUE=DATE') || (props[key] ?? '').contains('VALUE=DATE');

  String? _keyOf(String? raw) {
    if (raw == null) return null;
    var v = raw;
    if (v.startsWith('VALUE=DATE:')) v = v.substring('VALUE=DATE:'.length);
    v = v.trim();
    if (v.length < 8) return null;
    return '${v.substring(0, 4)}-${v.substring(4, 6)}-${v.substring(6, 8)}';
  }

  Repeat? _repeatOf(String rrule) {
    if (rrule.isEmpty) return null;
    final freq = RegExp('FREQ=([A-Z]+)').firstMatch(rrule)?[1];
    final interval = int.tryParse(RegExp('INTERVAL=(\\d+)').firstMatch(rrule)?[1] ?? '1') ?? 1;
    final unit = switch (freq) {
      'DAILY' => 'day',
      'WEEKLY' => 'week',
      'MONTHLY' => 'month',
      'YEARLY' => 'year',
      _ => null,
    };
    if (unit == null) return null;
    final byday = RegExp('BYDAY=([A-Z,]+)').firstMatch(rrule)?[1];
    final days = <int>[];
    if (byday != null) {
      const map = <String, int>{'MO': 1, 'TU': 2, 'WE': 3, 'TH': 4, 'FR': 5, 'SA': 6, 'SU': 0};
      for (final d in byday.split(',')) {
        final v = map[d];
        if (v != null) days.add(v);
      }
    }
    return Repeat(unit: unit, every: interval, days: days);
  }

  String _unescape(String s) => s.replaceAll('\\n', '\n').replaceAll('\\,', ',').replaceAll('\\;', ';').replaceAll('\\\\', '\\');

  /// Debug helper: round-trip through JSON for tests.
  String asJson(List<Item> items) => const JsonEncoder().convert(items.map((i) => i.toJson()).toList());
}
