import 'package:calyx/core/recurrence/recurrence.dart';
import 'package:calyx/core/time/date_utils.dart';
import 'package:calyx/core/time/formatters.dart';
import 'package:calyx/data/models/item.dart';
import 'package:flutter_test/flutter_test.dart';

Item ev(String date, Repeat? repeat) =>
    Item(id: 'x', type: ItemType.event, title: 'T', date: date, start: '09:00', repeat: repeat);

void main() {
  group('occursOn', () {
    test('plain events only on their date', () {
      final it = ev('2026-10-14', null);
      expect(occursOn(it, '2026-10-14'), isTrue);
      expect(occursOn(it, '2026-10-15'), isFalse);
    });

    test('daily', () {
      final it = ev('2026-10-14', kRepeatPresets['daily']);
      expect(occursOn(it, '2026-10-20'), isTrue);
      expect(occursOn(it, '2026-10-13'), isFalse);
    });

    test('weekdays', () {
      final it = ev('2026-10-12', kRepeatPresets['weekdays']); // Monday
      expect(occursOn(it, '2026-10-16'), isTrue); // Friday
      expect(occursOn(it, '2026-10-17'), isFalse); // Saturday
      expect(occursOn(it, '2026-10-19'), isTrue); // next Monday
    });

    test('weekly with days and interval from the start week', () {
      final it = ev('2026-10-12', const Repeat(unit: 'week', every: 2, days: <int>[1, 3]));
      expect(occursOn(it, '2026-10-14'), isTrue); // same week Wednesday
      expect(occursOn(it, '2026-10-21'), isFalse); // skipped week
      expect(occursOn(it, '2026-10-26'), isTrue); // two weeks later Monday
      expect(occursOn(it, '2026-10-28'), isTrue);
    });

    test('monthly only on months that have the day', () {
      final it = ev('2026-01-31', kRepeatPresets['monthly']);
      expect(occursOn(it, '2026-03-31'), isTrue);
      expect(occursOn(it, '2026-02-28'), isFalse);
      expect(occursOn(it, '2026-04-30'), isFalse);
      expect(occursOn(it, '2026-05-31'), isTrue);
    });

    test('yearly', () {
      final it = ev('2026-10-22', kRepeatPresets['yearly']);
      expect(occursOn(it, '2027-10-22'), isTrue);
      expect(occursOn(it, '2027-10-21'), isFalse);
    });
  });

  test('nextOcc finds the next occurrence from today', () {
    final it = ev('2026-10-07', kRepeatPresets['weekly']);
    expect(nextOcc(it, today: '2026-10-14'), '2026-10-14');
    expect(nextOcc(it, today: '2026-10-15'), '2026-10-21');
  });

  test('nextAfter finds the next occurrence strictly after a given date', () {
    final t = Item(
      id: 't1',
      type: ItemType.task,
      title: 'Vitamins',
      date: '2026-10-14',
      repeat: kRepeatPresets['daily'],
    );
    expect(nextAfter(t, '2026-10-14'), '2026-10-15');
    expect(nextAfter(t, '2026-10-20'), '2026-10-21');
  });

  test('repKey and repLabel', () {
    expect(repKey(kRepeatPresets['weekdays']), 'weekdays');
    expect(repLabel(kRepeatPresets['weekdays']), 'Weekdays');
    expect(repLabel(const Repeat(unit: 'day', every: 3)), 'Every 3 days');
    expect(repLabel(null), '');
  });

  group('date helpers', () {
    test('diffD is DST safe and rounds toward +∞', () {
      expect(diffD('2026-03-28', '2026-03-30'), 2); // DST in many zones
      expect(diffD('2026-10-31', '2026-11-01'), 1);
      expect(addKey('2026-02-28', 1), '2026-03-01');
      expect(dayOfWeek('2026-10-14'), 3); // Wednesday
    });

    test('formatters', () {
      expect(fmtT('09:05', hour: '24h'), '09:05');
      expect(fmtT('09:05', hour: '12h'), '9:05 am');
      expect(fmtT('13:00', hour: '12h'), '1 pm');
      expect(fmtT('12:00', hour: '12h'), '12 pm');
      expect(fmtT('00:30', hour: '12h'), '12:30 am');
      expect(fmtLeft(90), '01:30');
      expect(fmtLeft(3900), '1h 05m');
      expect(dur(345), '5h 45m');
      expect(dur(60), '1h');
      expect(dur(45), '45m');
      expect(dayLabel('2026-10-14', today: '2026-10-14'), 'Today');
      expect(dayLabel('2026-10-15', today: '2026-10-14'), 'Tomorrow');
      expect(dayLabel('2026-10-13', today: '2026-10-14'), 'Yesterday');
      expect(dayLabel('2026-10-16', today: '2026-10-14'), 'Fri 16 Oct');
      expect(dayLabel('2026-10-16', today: '2026-10-14', short: true), 'Fri 16');
      expect(longDate('2026-10-14'), 'Wednesday, 14 October');
      expect(relIn(5), 'in 5m');
      expect(hm(1500), '01:00');
    });
  });
}
