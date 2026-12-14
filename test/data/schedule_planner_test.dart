import 'package:calyx/core/time/date_utils.dart';
import 'package:calyx/data/models/item.dart';
import 'package:calyx/data/models/prefs.dart';
import 'package:calyx/data/notifications/schedule_planner.dart';
import 'package:flutter_test/flutter_test.dart';

/// Wednesday 14 October 2026.
final DateTime now = DateTime(2026, 10, 14, 14, 30, 30);

Item ev(String id, String date, {String? start, String? end, bool allDay = false, Repeat? repeat, String? loc}) => Item(
      id: id,
      type: ItemType.event,
      title: id,
      date: date,
      start: start,
      end: end,
      allDay: allDay,
      repeat: repeat,
      loc: loc,
    );

Item task(String id, String? date, {bool done = false}) =>
    Item(id: id, type: ItemType.task, title: id, date: date, done: done);

Item reminder(String id, String date, String start) =>
    Item(id: id, type: ItemType.reminder, title: id, date: date, start: start);

Item birthday(String id, String date) =>
    Item(id: id, type: ItemType.birthday, title: id, date: date, allDay: true, repeat: const Repeat(unit: 'year', every: 1));

void main() {
  test('reminders fire at their time', () {
    final alerts = planAlerts(<Item>[reminder('r', '2026-10-14', '18:00')], const Prefs(), now);
    expect(alerts.single.when, DateTime(2026, 10, 14, 18, 0));
    expect(alerts.single.body, 'Reminder');
    expect(alerts.single.loud, isFalse);
    expect(alerts.single.kind, 'reminder');
  });

  test('loud style only affects reminders', () {
    final alerts = planAlerts(
      <Item>[reminder('r', '2026-10-14', '18:00'), ev('e', '2026-10-14', start: '20:00')],
      const Prefs(alarm: 'loud'),
      now,
    );
    expect(alerts.firstWhere((a) => a.kind == 'reminder').loud, isTrue);
    expect(alerts.firstWhere((a) => a.kind == 'event').loud, isFalse);
  });

  test('a per-item alarm overrides the global standard style', () {
    final loud = Item(
      id: 'loud',
      type: ItemType.reminder,
      title: 'Wake up',
      date: '2026-10-14',
      start: '18:00',
      alert: 'loud',
    );
    final quiet = Item(
      id: 'quiet',
      type: ItemType.reminder,
      title: 'Stretch',
      date: '2026-10-14',
      start: '19:00',
      alert: 'standard',
    );
    final alerts = planAlerts(<Item>[loud, quiet], const Prefs(alarm: 'standard'), now);
    expect(alerts.firstWhere((a) => a.title == 'Wake up').loud, isTrue);
    expect(alerts.firstWhere((a) => a.title == 'Stretch').loud, isFalse);
  });

  test('a per-item standard alert overrides a global loud style', () {
    final quiet = Item(
      id: 'quiet',
      type: ItemType.reminder,
      title: 'Quiet reminder',
      date: '2026-10-14',
      start: '18:00',
      alert: 'standard',
    );
    final alerts = planAlerts(<Item>[quiet], const Prefs(alarm: 'loud'), now);
    expect(alerts.single.loud, isFalse);
  });

  test('events alert 10 minutes before the start with the location', () {
    final alerts = planAlerts(<Item>[ev('e', '2026-10-14', start: '16:30', loc: 'Meet, 4th floor')], const Prefs(), now);
    expect(alerts.single.when, DateTime(2026, 10, 14, 16, 20));
    expect(alerts.single.body, 'Starts at 16:30 · Meet, 4th floor');
  });

  test('all-day events never alert', () {
    final alerts = planAlerts(<Item>[ev('e', '2026-10-14', allDay: true)], const Prefs(), now);
    expect(alerts, isEmpty);
  });

  test('tasks and birthdays alert at 09:00 and skip done tasks', () {
    final alerts = planAlerts(
      <Item>[task('t', '2026-10-15'), task('done', '2026-10-15', done: true), birthday('b', '2026-10-22')],
      const Prefs(),
      now,
    );
    expect(alerts.map((a) => a.title), <String>['t', 'b']);
    expect(alerts[0].when, DateTime(2026, 10, 15, 9));
    expect(alerts[0].body, 'Due today');
    expect(alerts[1].when, DateTime(2026, 10, 22, 9));
    expect(alerts[1].body, 'Today');
  });

  test('timed and recurring tasks schedule at their start time and honor alert style', () {
    final vitamins = Item(
      id: 'vit',
      type: ItemType.task,
      title: 'Take vitamins',
      date: '2026-10-14',
      start: '20:30',
      alert: 'loud',
      repeat: const Repeat(unit: 'day', every: 1),
    );
    final alerts = planAlerts(<Item>[vitamins], const Prefs(), now, horizonDays: 2);
    expect(alerts.length, 3);
    expect(alerts[0].when, DateTime(2026, 10, 14, 20, 30));
    expect(alerts[0].body, 'Recurring task');
    expect(alerts[0].loud, isTrue);
    expect(alerts[1].when, DateTime(2026, 10, 15, 20, 30));
  });

  test('repeating items expand across the horizon', () {
    final standup = Item(
      id: 's',
      type: ItemType.event,
      title: 'Standup',
      date: '2026-10-05',
      start: '09:30',
      repeat: const Repeat(unit: 'week', every: 1, days: <int>[1, 3]),
    );
    final alerts = planAlerts(<Item>[standup], const Prefs(), now, horizonDays: 7);
    // Wed 14 (today), Mon 19 and Wed 21.
    expect(alerts.map((a) => a.date), <String>['2026-10-19', '2026-10-21']);
  });

  test('past alerts are dropped and the list is sorted', () {
    final alerts = planAlerts(
      <Item>[
        reminder('early', '2026-10-14', '09:00'),
        ev('later', '2026-10-14', start: '19:30'),
        task('next', '2026-10-15'),
      ],
      const Prefs(),
      now,
    );
    expect(alerts.map((a) => a.title), <String>['later', 'next']);
    for (var i = 1; i < alerts.length; i++) {
      expect(alerts[i].when.isBefore(alerts[i - 1].when), isFalse);
    }
  });

  test('caps the total and the loud alerts separately', () {
    final many = <Item>[
      for (var i = 0; i < 40; i++) reminder('r$i', addKey('2026-10-14', i ~/ 2), '${(i % 2) == 0 ? '18' : '20'}:00'),
      for (var i = 0; i < 10; i++) task('t$i', addKey('2026-10-14', i)),
    ];
    final alerts = planAlerts(many, const Prefs(alarm: 'loud'), now, cap: 12, loudCap: 3);
    expect(alerts.length, lessThanOrEqualTo(12));
    expect(alerts.where((a) => a.loud).length, lessThanOrEqualTo(3));
  });

  test('notification ids are stable and fit in 31 bits', () {
    final a = notificationId('item-1', '2026-10-14', 'event');
    final b = notificationId('item-1', '2026-10-14', 'event');
    final snooze = notificationId('item-1', '2026-10-14', 'event', snooze: true);
    expect(a, b);
    expect(a, isNot(snooze));
    expect(a, lessThan(1 << 31));
    expect(a, greaterThanOrEqualTo(0));
  });

  test('payload carries the item, date and kind', () {
    final alert = planAlerts(<Item>[task('t', '2026-10-15')], const Prefs(), now).single;
    expect(alert.payload, '{"i":"t","d":"2026-10-15","k":"task","snooze":false}');
  });
}
