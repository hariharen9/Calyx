import 'package:calyx/data/models/countdown.dart';
import 'package:calyx/data/models/item.dart';
import 'package:calyx/data/models/log_models.dart';
import 'package:calyx/data/models/prefs.dart';
import 'package:calyx/data/repos/backup_service.dart';
import 'package:calyx/data/repos/ics_service.dart';
import 'package:flutter_test/flutter_test.dart';

const BackupService backup = BackupService();
const IcsService ics = IcsService();

final DateTime now = DateTime.utc(2026, 10, 14, 14, 30, 30);

BackupData sample() => const BackupData(
      items: <Item>[
        Item(id: 'i1', type: ItemType.event, title: 'Dentist visit', date: '2026-10-14', start: '13:00', end: '14:00', k: 2, loc: 'Clinic'),
        Item(id: 'i2', type: ItemType.task, title: 'Pay rent', date: '2026-10-16', pri: 'high'),
        Item(
          id: 'i3',
          type: ItemType.event,
          title: 'Standup',
          date: '2026-10-05',
          start: '09:30',
          end: '09:45',
          repeat: Repeat(unit: 'week', every: 1, days: <int>[1, 3]),
        ),
        Item(id: 'i4', type: ItemType.birthday, title: "Meera's birthday", date: '2026-10-22', allDay: true, k: 4),
      ],
      logs: <LogDef>[LogDef(id: 'l1', name: 'Haircut', icon: 'scissors', target: 28, k: 4)],
      entries: <LogEntry>[LogEntry(id: 'e1', logId: 'l1', d: '2026-09-17', cost: 35, note: 'Salon')],
      countdowns: <Countdown>[Countdown(id: 'c1', title: 'Trip', date: '2026-12-19', emoji: '🏖️', created: '2026-08-20')],
    );

void main() {
  group('backup', () {
    test('round trip keeps every field', () {
      final encoded = backup.encode(sample(), const Prefs(theme: 'focus'), now);
      final decoded = backup.decode(encoded);
      final original = sample();
      expect(decoded.items.length, original.items.length);
      for (var i = 0; i < original.items.length; i++) {
        expect(decoded.items[i].toJson(), original.items[i].toJson());
        expect(decoded.items[i].repeat, original.items[i].repeat);
      }
      expect(decoded.logs.single.name, 'Haircut');
      expect(decoded.entries.single.cost, 35);
      expect(decoded.entries.single.logId, 'l1');
      expect(decoded.countdowns.single.emoji, '🏖️');
      expect(backup.prefsFrom(encoded).theme, 'focus');
    });

    test('never imports seen or syncEnabled', () {
      final encoded = backup.encode(sample(), const Prefs(seen: false, syncEnabled: false), now);
      final prefs = backup.prefsFrom(encoded);
      expect(prefs.seen, isFalse);
      expect(prefs.syncEnabled, isFalse);
      final rawBody = encoded.replaceFirst('"version": 1', '"version": 1,"seen":true');
      expect(backup.prefsFrom(rawBody).seen, isFalse, reason: 'seen is never imported');
    });

    test('rejects bad files naming the field', () {
      expect(() => backup.decode('nope'), throwsA(isA<BackupFormatError>()));
      expect(
        () => backup.decode('{"app":"other","version":1}'),
        throwsA(predicate((Object e) => e is BackupFormatError && e.field == 'app')),
      );
      expect(
        () => backup.decode('{"app":"calyx","version":9}'),
        throwsA(predicate((Object e) => e is BackupFormatError && e.field == 'version')),
      );
      expect(
        () => backup.decode('{"app":"calyx","version":1,"items":[{"id":"a","type":"nope","title":"x"}]}'),
        throwsA(predicate((Object e) => e is BackupFormatError && e.field == 'items[0].type')),
      );
      expect(
        () => backup.decode('{"app":"calyx","version":1,"items":[{"id":"a","type":"task"}]}'),
        throwsA(predicate((Object e) => e is BackupFormatError && e.field == 'items[0].title')),
      );
    });

    test('unknown extra fields are ignored', () {
      final json = '{"app":"calyx","version":1,"future":123,"items":[{"id":"a","type":"task","title":"x","extra":true}],"logs":[],"countdowns":[]}';
      expect(backup.decode(json).items.single.title, 'x');
    });

    test('file name', () {
      expect(backup.fileName(DateTime(2026, 3, 4)), 'calyx-backup-20260304.json');
    });
  });

  group('ics', () {
    test('exports events, reminders, birthdays and tasks', () {
      final data = sample();
      final text = ics.export(data.items, now);
      expect(text, contains('BEGIN:VCALENDAR'));
      expect(text, contains('SUMMARY:Dentist visit'));
      expect(text, contains('DTSTART:20261014T130000'));
      expect(text, contains('DTEND:20261014T140000'));
      expect(text, contains('RRULE:FREQ=WEEKLY;BYDAY=MO,WE'));
      expect(text, contains('DTSTART;VALUE=DATE:20261022'));
      expect(text, contains('BEGIN:VTODO'));
      expect(text, contains('PRIORITY:1'));
      expect(text, contains('DUE;VALUE=DATE:20261016'));
      expect(text, contains('END:VCALENDAR'));
      // Logs and countdowns are never exported.
      expect(text, isNot(contains('Haircut')));
    });

    test('reminders carry a 0-minute VALARM', () {
      const reminder = Item(id: 'r', type: ItemType.reminder, title: 'Call mom', date: '2026-10-15', start: '10:00');
      final text = ics.export(const <Item>[reminder], now);
      expect(text, contains('BEGIN:VALARM'));
      expect(text, contains('TRIGGER:PT0M'));
    });

    test('long lines are folded at 75 octets', () {
      final long = Item(id: 'x', type: ItemType.event, title: 'A' * 120, date: '2026-10-14', start: '09:00');
      final text = ics.export(<Item>[long], now);
      for (final line in text.split('\r\n')) {
        expect(line.length, lessThanOrEqualTo(75), reason: line);
      }
    });

    test('round trip through import yields the same events with new ids', () {
      final text = ics.export(sample().items, now);
      var n = 0;
      final imported = ics.import(text, () => 'new${n++}');
      final events = imported.where((i) => i.type != ItemType.task).toList();
      expect(events.map((e) => e.title).toSet(), <String>{'Dentist visit', 'Standup', "Meera's birthday"});
      final dentist = events.firstWhere((e) => e.title == 'Dentist visit');
      expect(dentist.date, '2026-10-14');
      expect(dentist.start, '13:00');
      expect(dentist.end, '14:00');
      expect(dentist.loc, 'Clinic');
      final standup = events.firstWhere((e) => e.title == 'Standup');
      expect(standup.repeat?.unit, 'week');
      expect(standup.repeat?.days.toSet(), <int>{1, 3});
      final birthday = events.firstWhere((e) => e.title == "Meera's birthday");
      expect(birthday.type, ItemType.birthday);
      expect(birthday.allDay, isTrue);

      final task = imported.firstWhere((i) => i.type == ItemType.task);
      expect(task.title, 'Pay rent');
      expect(task.pri, 'high');
      expect(task.date, '2026-10-16');
      expect(imported.every((i) => i.id.startsWith('new')), isTrue);
    });

    test('unsupported properties are ignored', () {
      const raw = 'BEGIN:VCALENDAR\r\nBEGIN:VEVENT\r\nUID:1\r\nSUMMARY:Hi\r\nDTSTART:20261014T090000\r\nX-CUSTOM:whatever\r\nEND:VEVENT\r\nEND:VCALENDAR\r\n';
      final items = ics.import(raw, () => 'id');
      expect(items.single.title, 'Hi');
    });
  });
}
