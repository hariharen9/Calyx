import 'dart:convert';

import '../../core/constants.dart';
import '../../core/recurrence/recurrence.dart';
import '../../core/time/date_utils.dart';
import '../../core/time/formatters.dart';
import '../models/item.dart';
import '../models/prefs.dart';

/// One alert the OS should deliver (PLAN.md 5.8).
class PlannedAlert {
  const PlannedAlert({
    required this.id,
    required this.when,
    required this.title,
    required this.body,
    required this.itemId,
    required this.date,
    required this.kind,
    required this.loud,
  });

  /// 31-bit FNV-1a hash of `"<itemId>|<date>|<kind>"`.
  final int id;
  final DateTime when;
  final String title;
  final String body;
  final String itemId;
  final String date;

  /// `event|task|reminder|birthday|briefing|rollover|focus`.
  final String kind;
  final bool loud;

  String get payload => jsonEncode(<String, Object?>{
        'i': itemId,
        'd': date,
        'k': kind,
        'snooze': false,
      });

  @override
  String toString() => 'PlannedAlert($kind $title @ $when${loud ? ' loud' : ''})';
}

/// FNV-1a over the UTF-8 bytes, masked to 31 bits.
int fnv1a31(String input) {
  var hash = 0x811c9dc5;
  for (final byte in utf8.encode(input)) {
    hash ^= byte;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  return hash & 0x7FFFFFFF;
}

/// Notification id for an alert; snoozes append `"|snooze"`.
int notificationId(String itemId, String date, String kind, {bool snooze = false}) =>
    fnv1a31('$itemId|$date|$kind${snooze ? '|snooze' : ''}');

/// Whether this item rings as a loud alarm. A per-item alert overrides the
/// global preference; reminders and timed tasks can be loud.
bool isLoudAlert(Item item, Prefs prefs) =>
    (item.type == ItemType.reminder || (item.type == ItemType.task && item.start != null)) &&
    (item.alert == 'loud' || (item.alert == null && prefs.alarm == 'loud'));

/// Plans every alert in the horizon. Pure: same inputs, same list.
///
/// Rules (PLAN.md 5.8):
/// 1. Reminders fire at `date + start`, `loud` from the reminder style.
/// 2. Events (not all-day) 10 minutes before the start.
/// 3. Tasks (not done, dated) at 09:00 on the due date.
/// 4. Birthdays at 09:00 on the date.
/// 5. Repeating items expand with [occursOn]; past alerts are dropped; the
///    result is sorted by time and then capped.
List<PlannedAlert> planAlerts(
  List<Item> items,
  Prefs prefs,
  DateTime now, {
  int horizonDays = Assumptions.horizonDays,
  int cap = Assumptions.pendingCap,
  int loudCap = Assumptions.loudCap,
}) {
  final today = ymd(now);
  final out = <PlannedAlert>[];

  for (final item in items) {
    final date = item.date;
    if (date == null) continue;
    if (item.type == ItemType.task && item.done) continue;

    // Repeats expand over the horizon from the first occurrence on/after
    // today; the alert time filter below drops anything already past.
    final horizons = <String>[];
    for (var i = 0; i <= horizonDays; i++) {
      final k = addKey(today, i);
      if (k.compareTo(date) < 0) continue;
      if (k == date || occursOn(item, k)) horizons.add(k);
    }

    // An event's alert is 10 minutes before its start, which can fall on the
    // previous day (e.g. 00:05 start), so also consider that day.
    final days = <String>[
      if (item.type == ItemType.event && horizons.isNotEmpty) addKey(horizons.first, -1),
      ...horizons,
    ];

    for (final k in days) {
      DateTime? when;
      var body = '';
      var isLoud = false;
      switch (item.type) {
        case ItemType.reminder:
          final start = item.start;
          if (start == null) continue;
          when = atTime(k, start);
          body = 'Reminder';
          isLoud = isLoudAlert(item, prefs);
        case ItemType.event:
          final start = item.start;
          if (item.allDay || start == null) continue;
          when = atTime(k, start).subtract(const Duration(minutes: Assumptions.eventLeadMinutes));
          final loc = item.loc;
          body = 'Starts at ${fmtT(start, hour: prefs.hour)}${loc != null && loc.isNotEmpty ? ' · $loc' : ''}';
        case ItemType.task:
          final start = item.start;
          if (start != null) {
            when = atTime(k, start);
            body = item.repeat != null ? 'Recurring task' : 'Task reminder';
            isLoud = isLoudAlert(item, prefs);
          } else {
            when = atTime(k, Assumptions.taskAlertTime);
            body = 'Due today';
          }
        case ItemType.birthday:
          when = atTime(k, Assumptions.birthdayAlertTime);
          body = 'Today';
      }
      if (!when.isAfter(now)) continue;
      out.add(PlannedAlert(
        id: notificationId(item.id, k, item.type.name),
        when: when,
        title: item.title,
        body: body,
        itemId: item.id,
        date: k,
        kind: item.type.name,
        loud: isLoud,
      ));
    }
  }

  // Morning Briefing & Evening Rollover ritual alerts (up to 14 days ahead).
  final ritualHorizon = horizonDays < 14 ? horizonDays : 14;
  if (prefs.morningBriefingEnabled) {
    final openDue = items
        .where((i) => i.type == ItemType.task && !i.done && i.date != null && i.date!.compareTo(today) <= 0)
        .length;
    for (var i = 0; i <= ritualHorizon; i++) {
      final k = addKey(today, i);
      if (k == today && prefs.briefingDismissedDate == today) continue;
      final when = atTime(k, prefs.morningBriefingTime);
      if (!when.isAfter(now)) continue;
      final dayEvs = items.where((x) => x.type == ItemType.event && occursOn(x, k)).length;
      final body = i == 0
          ? '$dayEvs ${dayEvs == 1 ? 'event' : 'events'} · $openDue open ${openDue == 1 ? 'task' : 'tasks'} ready'
          : 'Tap to review your plan for the day';
      out.add(PlannedAlert(
        id: notificationId('ritual_briefing', k, 'briefing'),
        when: when,
        title: 'Morning briefing',
        body: body,
        itemId: 'ritual_briefing',
        date: k,
        kind: 'briefing',
        loud: false,
      ));
    }
  }

  if (prefs.eveningRolloverEnabled) {
    for (var i = 0; i <= ritualHorizon; i++) {
      final k = addKey(today, i);
      if (k == today && prefs.rolloverDismissedDate == today) continue;
      final when = atTime(k, prefs.eveningRolloverTime);
      if (!when.isAfter(now)) continue;
      final openForDay = items
          .where((x) => x.type == ItemType.task && !x.done && x.date != null && x.date!.compareTo(k) <= 0)
          .length;
      if (i == 0 && openForDay == 0) continue;
      out.add(PlannedAlert(
        id: notificationId('ritual_rollover', k, 'rollover'),
        when: when,
        title: 'Evening rollover',
        body: i == 0
            ? '$openForDay open ${openForDay == 1 ? 'task' : 'tasks'} — wrap up or move to tomorrow'
            : 'Review unfinished tasks and close out your day',
        itemId: 'ritual_rollover',
        date: k,
        kind: 'rollover',
        loud: false,
      ));
    }
  }

  out.sort((a, b) {
    final byTime = a.when.compareTo(b.when);
    return byTime != 0 ? byTime : a.id.compareTo(b.id);
  });

  final capped = <PlannedAlert>[];
  var loudCount = 0;
  for (final alert in out) {
    if (capped.length >= cap) break;
    if (alert.loud) {
      if (loudCount >= loudCap) continue;
      loudCount++;
    }
    capped.add(alert);
  }
  return capped;
}
