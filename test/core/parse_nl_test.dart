import 'package:calyx/core/nlp/parse_nl.dart';
import 'package:calyx/data/models/item.dart';
import 'package:calyx/core/recurrence/recurrence.dart';
import 'package:calyx/core/nlp/try_math.dart';
import 'package:flutter_test/flutter_test.dart';

/// The frozen clock required by PLAN.md Phase 2: Wednesday 14 October 2026,
/// 14:30:30.
final DateTime now = DateTime(2026, 10, 14, 14, 30, 30);

void main() {
  group('parseNL vectors', () {
    test('dentist next tue 4pm', () {
      final p = parseNL('dentist next tue 4pm', now);
      expect(p.type, ItemType.event);
      expect(p.title, 'Dentist');
      expect(p.date, '2026-10-20');
      expect(p.start, '16:00');
      expect(p.end, '17:00');
    });

    test('pay rent fri !high', () {
      final p = parseNL('pay rent fri !high', now);
      expect(p.type, ItemType.task);
      expect(p.title, 'Pay rent');
      expect(p.date, '2026-10-16');
      expect(p.pri, 'high');
      expect(p.start, isNull);
    });

    test('standup every weekday 9:30', () {
      final p = parseNL('standup every weekday 9:30', now);
      expect(p.type, ItemType.event);
      expect(p.title, 'Standup');
      expect(p.date, '2026-10-14');
      expect(p.start, '09:30');
      expect(p.end, '10:30');
      expect(p.repeat, kRepeatPresets['weekdays']);
    });

    test('remind me in 20m to stretch', () {
      final p = parseNL('remind me in 20m to stretch', now);
      expect(p.type, ItemType.reminder);
      expect(p.title, 'Stretch');
      expect(p.date, '2026-10-14');
      expect(p.start, '14:51');
    });

    test('a bare month-day becomes a jump card', () {
      final p = parseNL('dec 25', now);
      expect(p.pure, isTrue);
      expect(p.date, '2026-12-25');
      expect(p.valid, isFalse);
    });

    test('bare weekdays resolve without a type prefix', () {
      final p = parseNL('sunday', now);
      expect(p.pure, isTrue);
      expect(p.date, '2026-10-18');
    });

    test('parses location, duration, and trailing notes', () {
      final p = parseNL('lunch @Cafe 12:30 for 45m // bring laptop', now);
      expect(p.type, ItemType.event);
      expect(p.title, 'Lunch');
      expect(p.loc, 'Cafe');
      expect(p.start, '12:30');
      expect(p.end, '13:15');
      expect(p.notes, 'bring laptop');
    });

    test('parses 24-hour time ranges without am/pm', () {
      final p = parseNL('design sync 14:00 - 15:30', now);
      expect(p.type, ItemType.event);
      expect(p.title, 'Design sync');
      expect(p.start, '14:00');
      expect(p.end, '15:30');
    });

    test('parses countdown prefix as countdown', () {
      final p = parseNL('countdown to Japan trip dec 25', now);
      expect(p.isCountdown, isTrue);
      expect(p.title, 'Japan trip');
      expect(p.date, '2026-12-25');
      expect(p.valid, isTrue);
    });

    test('parses multi-weekday repeat, all day, p1 priority, slash date, and eom', () {
      final gym = parseNL('gym every mon wed fri 7am', now);
      expect(gym.repeat, const Repeat(unit: 'week', every: 1, days: <int>[1, 3, 5]));
      expect(gym.start, '07:00');

      final offsite = parseNL('team offsite all day fri', now);
      expect(offsite.type, ItemType.event);
      expect(offsite.allDay, isTrue);
      expect(offsite.start, isNull);

      final milk = parseNL('buy milk p1 12/25', now);
      expect(milk.type, ItemType.task);
      expect(milk.pri, 'high');
      expect(milk.date, '2026-12-25');
      expect(milk.title, 'Buy milk');

      final bills = parseNL('pay bills eom', now);
      expect(bills.date, '2026-10-31');

      final dat = parseNL('dentist day after tomorrow', now);
      expect(dat.date, '2026-10-16');

      final rel = parseNL('remind me in 1h 30m to call mom', now);
      expect(rel.type, ItemType.reminder);
      expect(rel.start, '16:01');
      expect(rel.title, 'Call mom');
    });

    test('infers inline birthdays, reminders, events, tasks, and countdowns naturally', () {
      final mom = parseNL("Mom's birthday dec 20", now);
      expect(mom.type, ItemType.birthday);
      expect(mom.title, "Mom's birthday");
      expect(mom.date, '2026-12-20');
      expect(mom.allDay, isTrue);
      expect(mom.repeat, kRepeatPresets['yearly']);

      final dad = parseNL("Dad's bday 14 feb", now);
      expect(dad.type, ItemType.birthday);
      expect(dad.date, '2027-02-14');

      final party = parseNL("Alex's birthday dinner 7pm", now);
      expect(party.type, ItemType.event);
      expect(party.start, '19:00');

      final stretch = parseNL('stretch in 20m', now);
      expect(stretch.type, ItemType.reminder);
      expect(stretch.start, '14:51');

      final rem = parseNL('remember to take vitamins', now);
      expect(rem.type, ItemType.reminder);
      expect(rem.title, 'Take vitamins');

      final mtg = parseNL('team meeting friday', now);
      expect(mtg.type, ItemType.event);
      expect(mtg.date, '2026-10-16');

      final book = parseNL('book dentist appointment friday', now);
      expect(book.type, ItemType.task);

      final cd = parseNL('days until Japan trip dec 25', now);
      expect(cd.isCountdown, isTrue);
      expect(cd.title, 'Japan trip');
      expect(cd.date, '2026-12-25');
    });
  });

  group('tryMath vectors', () {
    test('days until dec 25', () {
      final m = tryMath('days until dec 25', now)!;
      expect(m.big, '72 days');
      expect(m.small, 'until Friday, 25 December');
    });

    test('9am ist in new york', () {
      final m = tryMath('9am ist in new york', now, hour: '24h')!;
      expect(m.big, '23:30');
      expect(m.small, contains('09:00 IST'));
      expect(m.small, contains('previous day'));
    });

    test('calculator and relative dates', () {
      expect(tryMath('12 * 3 + 4', now)!.big, '40');
      expect(tryMath('3 weeks from today', now)!.date, '2026-11-04');
      expect(tryMath('10 days ago', now)!.date, '2026-10-04');
    });
  });
}
