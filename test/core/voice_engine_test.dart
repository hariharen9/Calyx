import 'package:calyx/core/voice/voice_engine.dart';
import 'package:calyx/core/voice/voice_models.dart';
import 'package:calyx/data/models/item.dart';
import 'package:calyx/data/models/log_models.dart';
import 'package:flutter_test/flutter_test.dart';

/// Wednesday 14 October 2026, 14:30:30 — the same anchor as the other tests.
final DateTime now = DateTime(2026, 10, 14, 14, 30, 30);

const List<Item> items = <Item>[
  Item(id: 'rent', type: ItemType.task, title: 'Pay rent', date: '2026-10-16', pri: 'high'),
  Item(id: 'dishes', type: ItemType.task, title: 'Do the dishes'),
  Item(id: 'report', type: ItemType.task, title: 'Write report', date: '2026-10-14'),
  Item(id: 'dentist', type: ItemType.event, title: 'Dentist visit', date: '2026-10-20', start: '16:00', end: '17:00'),
  Item(id: 'standup', type: ItemType.event, title: 'Standup', date: '2026-10-14', start: '09:30'),
];

const List<LogDef> logs = <LogDef>[
  LogDef(id: 'hair', name: 'Haircut', icon: 'scissors', target: 28),
  LogDef(id: 'car', name: 'Car wash', icon: 'car', target: 60),
  LogDef(id: 'plants', name: 'Water plants', icon: 'drop', target: 7),
  LogDef(id: 'gym', name: 'Gym', icon: 'dumbbell', target: 3),
  LogDef(id: 'petrol', name: 'Petrol', icon: 'fuel', target: 14),
];

const VoiceEngine engine = VoiceEngine();

VoiceDraft only(String text, {VoiceIntent? force, String? logId}) {
  final analysis = engine.analyze(
    text,
    items: items,
    logs: logs,
    now: now,
    forceIntent: force,
    forceLogId: logId,
    single: true,
  );
  expect(analysis.leads, isNotEmpty, reason: '"$text" produced ${analysis.error}');
  return analysis.leads.first;
}

/// Pulls one field value out of a draft by its id.
String field(VoiceDraft d, VoiceFieldId id) {
  for (final f in d.fields) {
    if (f.id == id) return f.value;
  }
  return '';
}

void main() {
  group('normalization', () {
    test('strips wake words, fillers and politeness', () {
      final n = normalizeSpoken('Um, hey Calyx remind me to call mom in twenty minutes please');
      expect(n, contains('20 minutes'));
      expect(n, isNot(contains('um')));
      expect(n, isNot(contains('calyx')));
      expect(n, isNot(contains('please')));
    });

    test('turns spoken clock times into digits', () {
      expect(normalizeSpoken('call mom at four thirty pm'), contains('4:30 pm'));
      expect(normalizeSpoken('wake me at quarter past six'), contains('6:15'));
      expect(normalizeSpoken('wake me at half past six'), contains('6:30'));
      expect(normalizeSpoken('wake me at quarter to seven'), contains('6:45'));
      expect(normalizeSpoken('lunch at noon'), contains('noon'));
      expect(normalizeSpoken('stretch in half an hour'), contains('30 minutes'));
    });

    test('keeps possessives and only expands real contractions', () {
      expect(normalizeSpoken("Mom's birthday"), contains("mom's birthday"));
      expect(normalizeSpoken("I'm going to call mom"), contains('i am going'));
      expect(normalizeSpoken("don't forget milk"), contains('do not forget milk'));
    });

    test('is idempotent', () {
      const raw = 'hey calyx remind me in twenty five minutes to stretch, thanks';
      expect(normalizeSpoken(normalizeSpoken(raw)), normalizeSpoken(raw));
    });
  });

  group('reminders', () {
    test('remind me in N minutes gives a timed reminder', () {
      final d = only('remind me in 5 mins to cook');
      expect(d.intent, VoiceIntent.reminder);
      expect(d.date, '2026-10-14');
      expect(d.start, '14:36');
      expect(d.isLoud, isFalse);
      expect(d.valid, isTrue);
    });

    test('the same phrase without the article works', () {
      final d = only('remind me in 5 minutes to cook');
      expect(d.intent, VoiceIntent.reminder);
      expect(d.title, 'Cook');
      expect(d.start, '14:36');
    });

    test('the offset can come after the task', () {
      final d = only('remind me to cook in 5 minutes');
      expect(d.intent, VoiceIntent.reminder);
      expect(d.title, 'Cook');
      expect(d.start, '14:36');
    });

    test('a bare time without an action becomes a reminder', () {
      final d = only('cook in 5 minutes');
      expect(d.intent, VoiceIntent.reminder);
      expect(d.start, '14:36');
    });

    test('remind-me plus a relative offset', () {
      final d = only('remind me to stretch in 20 minutes');
      expect(d.intent, VoiceIntent.reminder);
      expect(d.date, '2026-10-14');
      expect(d.start, '14:51');
      expect(d.title, 'Stretch');
    });

    test('remind me in an hour handles the article', () {
      final d = only('remind me in an hour to call the bank');
      expect(d.intent, VoiceIntent.reminder);
      expect(d.title, 'Call the bank');
      expect(d.start, '15:31');
    });

    test('a reminder with no time asks instead of guessing', () {
      final d = only('remind me to take out the trash');
      expect(d.intent, VoiceIntent.reminder);
      expect(d.start, isNull);
      expect(d.reason, contains('No time'));
    });

    test('a past time rolls to tomorrow', () {
      final d = only('remind me at 9am to water the plants');
      expect(d.intent, VoiceIntent.reminder);
      expect(d.start, '09:00');
      expect(d.date, '2026-10-15');
    });

    test('remind-me wins over the word alarm', () {
      final d = only('remind me to set an alarm for 7');
      expect(d.intent, VoiceIntent.reminder);
      expect(d.isLoud, isFalse);
    });
  });

  group('timers and focus', () {
    test('a timer is a countdown focus session', () {
      final d = only('set a timer for 10 minutes');
      expect(d.intent, VoiceIntent.focus);
      expect(d.isTimer, isTrue);
      expect(d.focusMinutes, 10);
    });

    test('a timer can be named', () {
      final d = only('10 minute timer to stretch');
      expect(d.intent, VoiceIntent.focus);
      expect(d.isTimer, isTrue);
      expect(d.focusMinutes, 10);
      expect(d.title, 'Stretch');
    });

    test('focus sessions stay sessions', () {
      final d = only('start focus 25 minutes on writing');
      expect(d.intent, VoiceIntent.focus);
      expect(d.isTimer, isFalse);
      expect(d.focusMinutes, 25);
      expect(d.title, 'Writing');
    });
  });

  group('creating', () {
    test('event from a natural sentence', () {
      final d = only('add dentist appointment next tuesday at 4 pm');
      expect(d.intent, VoiceIntent.event);
      expect(d.date, '2026-10-20');
      expect(d.start, '16:00');
      expect(d.end, '17:00');
      expect(d.title.toLowerCase(), contains('dentist'));
    });

    test('an explicit range sets the end time', () {
      final d = only('hold a team sync tomorrow from 3 to 5 pm');
      expect(d.intent, VoiceIntent.event);
      expect(d.start, '15:00');
      expect(d.end, '17:00');
      expect(d.title, 'Hold a team sync');
    });

    test('a countdown born from a birthday stays all-day', () {
      final d = only('countdown to mom birthday december 20');
      expect(d.intent, VoiceIntent.countdown);
      expect(d.date, '2026-12-20');
    });

    test('task from an action and a day', () {
      final d = only('pay rent friday high priority');
      expect(d.intent, VoiceIntent.task);
      expect(d.date, '2026-10-16');
      expect(d.pri, 'high');
      expect(d.start, isNull);
      expect(d.title, 'Pay rent');
      expect(field(d, VoiceFieldId.priority), 'High priority');
    });

    test('the object of the sentence is not stolen as a location', () {
      final d = only('start a call with sam tomorrow at 3pm');
      expect(d.intent, VoiceIntent.event);
      expect(d.start, '15:00');
      expect(d.loc, isNull);
      expect(d.title, 'Call with sam');
      expect(field(d, VoiceFieldId.time), '15:00 – 16:00');
    });

    test('a place after "at the" is kept as a location', () {
      final d = only('dinner with sam at the italian place tomorrow at 7pm');
      expect(d.intent, VoiceIntent.event);
      expect(d.loc, contains('Italian'));
      expect(d.start, '19:00');
      expect(d.title.toLowerCase(), contains('dinner'));
    });

    test('event language wins over a bare time', () {
      final d = only('lunch with sam at 12:30 for 45 minutes');
      expect(d.intent, VoiceIntent.event);
      expect(d.start, '12:30');
      expect(d.end, '13:15');
    });

    test('countdown and birthday', () {
      final cd = only('countdown to japan trip december 25');
      expect(cd.intent, VoiceIntent.countdown);
      expect(cd.date, '2026-12-25');
      expect(cd.title, 'Japan trip');

      final bd = only("mom's birthday december 20");
      expect(bd.intent, VoiceIntent.birthday);
      expect(bd.date, '2026-12-20');
      expect(bd.allDay, isTrue);
      expect(bd.repeat?.unit, 'year');
    });

    test('explicit type prefixes are respected', () {
      final d = only('task call dentist tomorrow');
      expect(d.intent, VoiceIntent.task);
      expect(d.date, '2026-10-15');
      expect(d.title, 'Call dentist');
    });

    test('conversational wrappers are stripped', () {
      final t = only('I need to buy groceries tomorrow');
      expect(t.intent, VoiceIntent.task);
      expect(t.title, 'Buy groceries');
      expect(t.date, '2026-10-15');
    });

    test('a duration never leaks into the title', () {
      final d = only('read the book for 20 minutes');
      expect(d.intent, VoiceIntent.task);
      expect(d.title, 'Read the book');
    });

    test('a bare action with no time is a task', () {
      final d = only('buy milk and eggs');
      expect(d.intent, VoiceIntent.task);
      expect(d.title, 'Buy milk and eggs');
      expect(d.date, isNull);
    });
  });

  group('alarms', () {
    test('wake me becomes a loud alarm at the spoken time', () {
      final d = only('wake me up at 6:30 am tomorrow');
      expect(d.intent, VoiceIntent.alarm);
      expect(d.alert, 'loud');
      expect(d.date, '2026-10-15');
      expect(d.start, '06:30');
    });

    test('a past alarm time rolls to tomorrow', () {
      final d = only('set an alarm for 7 am');
      expect(d.intent, VoiceIntent.alarm);
      expect(d.date, '2026-10-15');
      expect(d.start, '07:00');
    });

    test('bare alarm hour is treated as morning', () {
      final d = only('alarm for gym at 6');
      expect(d.intent, VoiceIntent.alarm);
      expect(d.start, '06:00');
      expect(d.date, '2026-10-15');
    });

    test('spoken wake time without am/pm', () {
      final d = only('wake me at seven thirty');
      expect(d.intent, VoiceIntent.alarm);
      expect(d.start, '07:30');
      expect(d.date, '2026-10-15');
    });

    test('an alarm with no time says so', () {
      final d = only('set an alarm');
      expect(d.intent, VoiceIntent.alarm);
      expect(d.start, '07:00');
      expect(d.reason.toLowerCase(), contains('defaulted'));
    });
  });

  group('logs', () {
    test('recognizes a known tracker from a past-tense sentence', () {
      final d = only('i got a haircut today');
      expect(d.intent, VoiceIntent.logEntry);
      expect(d.logName, 'Haircut');
      expect(d.date, '2026-10-14');
    });

    test('fuzzy matches a speech-recognition split', () {
      final d = only('hair cut');
      expect(d.intent, VoiceIntent.logEntry);
      expect(d.logName, 'Haircut');
    });

    test('matches watered plants', () {
      final d = only('watered the plants');
      expect(d.intent, VoiceIntent.logEntry);
      expect(d.logName, 'Water plants');
    });

    test('extracts cost and backdates yesterday', () {
      final d = only('spent 40 on petrol yesterday');
      expect(d.intent, VoiceIntent.logEntry);
      expect(d.logName, 'Petrol');
      expect(d.cost, 40);
      expect(d.date, '2026-10-13');
    });

    test('creates a tracker when an explicit log name is new', () {
      final d = only('log oil change');
      expect(d.intent, VoiceIntent.logCreate);
      expect(d.title, 'Oil change');
      expect(d.icon, 'car');
      expect(d.logTarget, 60);
    });

    test('a future time makes an existing tracker name a reminder', () {
      final d = only('gym at 6');
      expect(d.intent, VoiceIntent.reminder);
      expect(d.options.any((o) => o.logId == 'gym'), isTrue);
    });
  });

  group('commands', () {
    test('completes the best matching task', () {
      final d = only('mark pay rent done');
      expect(d.intent, VoiceIntent.completeTask);
      expect(d.targetId, 'rent');
    });

    test('completes with a natural past-tense phrase', () {
      final d = only('i finished the dishes');
      expect(d.intent, VoiceIntent.completeTask);
      expect(d.targetId, 'dishes');
    });

    test('a completion can schedule a follow-up', () {
      final a = engine.analyze('mark the dishes done then email sam tomorrow', items: items, logs: logs, now: now, single: true);
      final d = a.leads.first;
      expect(d.intent, VoiceIntent.completeTask);
      expect(d.companions, hasLength(1));
      expect(d.companions.first.title, 'Email sam');
      expect(d.companions.first.date, '2026-10-15');
      expect(a.drafts.map((x) => x.intent), <VoiceIntent>[VoiceIntent.completeTask, VoiceIntent.task]);
    });

    test('adds a subtask to a task', () {
      final d = only('add a step buy milk to write report');
      expect(d.intent, VoiceIntent.addSubtask);
      expect(d.targetId, 'report');
      expect(d.subtask, 'Buy milk');
    });

    test('deletes the best matching item', () {
      final d = only('delete dentist');
      expect(d.intent, VoiceIntent.deleteItem);
      expect(d.targetId, 'dentist');
    });

    test('cancel my X is a delete, not a task', () {
      final d = only('cancel my dentist appointment');
      expect(d.intent, VoiceIntent.deleteItem);
      expect(d.targetId, 'dentist');
    });

    test('navigation, focus and pages', () {
      expect(only('open settings').navTarget, 'settings');
      expect(only('show my tasks').navTarget, 'tasks');
      expect(only('what is on my calendar tomorrow').navTarget, 'calendar');

      final page = only('new page weekly review');
      expect(page.intent, VoiceIntent.createPage);
      expect(page.title, 'Weekly review');
    });

    test('undo and cancel are recognized exactly', () {
      expect(only('undo').intent, VoiceIntent.undo);
      expect(only('never mind').intent, VoiceIntent.cancel);
    });
  });

  group('multiple captures', () {
    test('splits explicit sequencing', () {
      final a = engine.analyze('buy milk and then call mom tomorrow', items: items, logs: logs, now: now);
      expect(a.leads.length, 2);
      expect(a.leads[0].title, 'Buy milk');
      expect(a.leads[1].title, 'Call mom');
      expect(a.leads[1].date, '2026-10-15');
    });

    test('splits chained imperatives but not a shopping list', () {
      final a = engine.analyze('buy milk and pay rent friday', items: items, logs: logs, now: now);
      expect(a.leads.length, 2);
      final b = engine.analyze('buy milk and eggs', items: items, logs: logs, now: now);
      expect(b.leads.length, 1);
    });
  });

  test('empty speech is reported, not guessed', () {
    final a = engine.analyze('um uh', items: items, logs: logs, now: now);
    expect(a.leads, isEmpty);
    expect(a.error, isNotNull);
  });

  group('confidence and alternatives', () {
    test('a confident, complete capture can auto-add', () {
      expect(only('buy milk tomorrow').confident, isTrue);
      expect(only('buy milk').confident, isFalse);
    });

    test('an unconfirmed reminder never auto-adds', () {
      expect(only('remind me to take out the trash').confident, isFalse);
      expect(only('remind me in 5 minutes to cook').confident, isFalse);
    });

    test('competing readings surface as chips', () {
      final d = only('dentist friday 4pm');
      expect(d.options.any((o) => o.intent == VoiceIntent.task), isTrue);
      expect(d.confidence, lessThan(.9));
    });
  });

  group('conversational speech and self-corrections', () {
    test('resolves time, day, and full-phrase corrections', () {
      final t = only('dentist at 4pm no wait 5pm');
      expect(t.intent, VoiceIntent.event);
      expect(t.start, '17:00');

      final d = only('call sam tomorrow actually friday');
      expect(d.date, '2026-10-16');

      final s = only('pay rent scratch that buy groceries');
      expect(s.intent, VoiceIntent.task);
      expect(s.title, 'Buy groceries');
    });

    test('handles conversational task and schedule wrappers', () {
      final e = only('schedule a call with Sam tomorrow at 3pm');
      expect(e.intent, VoiceIntent.event);
      expect(e.start, '15:00');

      final r = only('I gotta stretch in 20 minutes');
      expect(r.start, '14:51');
      // A timed "gotta" reads as a reminder.
      expect(r.intent, VoiceIntent.reminder);
    });

    test('parses dropped prepositions, vague periods, and recurring timed tasks', () {
      final rem = only('Remind me to finish working 15 minutes.');
      expect(rem.intent, VoiceIntent.reminder);
      expect(rem.title, 'Finish working');
      expect(rem.start, '14:46');
      expect(rem.confidence, greaterThanOrEqualTo(0.86));

      final eve = only('call mom this evening');
      expect(eve.intent, VoiceIntent.reminder);
      expect(eve.title, 'Call mom');
      expect(eve.start, '18:00');

      final recTask = only('take vitamins every day at 8am');
      expect(recTask.intent, VoiceIntent.task);
      expect(recTask.title, 'Take vitamins');
      expect(recTask.start, '08:00');
      expect(recTask.repeat?.unit, 'day');
    });
  });
}
