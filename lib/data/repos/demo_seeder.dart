import 'package:calyx/core/time/date_utils.dart';
import 'package:calyx/data/models/countdown.dart';
import 'package:calyx/data/models/item.dart';
import 'package:calyx/data/models/log_models.dart';
import 'package:calyx/core/recurrence/recurrence.dart';
import 'package:calyx/data/models/note_page.dart';

/// The mock's `seedAll()` converted into rows with every date anchored to the
/// real clock. Used by the optional "Demo data" setting and by tests.
///
/// The mock's anchor is 2026-10-14. Every key is shifted by
/// `7 * round((today − anchor) / 7)` days so weekday relationships survive.
class DemoSeeder {
  const DemoSeeder();

  static const String anchor = '2026-10-14';

  static int shiftDays(String today) => 7 * jsRound(diffD(anchor, today) / 7);

  String key(String mockKey, String today) => addKey(mockKey, shiftDays(today));

  Seed build(String today) {
    final s = shiftDays(today);
    String k(String mock) => addKey(mock, s);
    int i = 0;
    String id() => demoId('${i++}');

    Item ev(String title, String date, String? start, String? end, int kk,
        {Repeat? repeat, String? loc, String? notes}) {
      return Item(
        id: id(),
        type: ItemType.event,
        title: title,
        date: k(date),
        start: start,
        end: end,
        k: kk,
        repeat: repeat,
        loc: loc,
        notes: notes,
      );
    }

    Item tk(String title, String? date, String pri, {bool done = false, List<Sub> subs = const <Sub>[], String? notes}) {
      return Item(
        id: id(),
        type: ItemType.task,
        title: title,
        date: date == null ? null : k(date),
        pri: pri,
        done: done,
        subs: subs,
        notes: notes,
      );
    }

    final items = <Item>[
      ev('Team standup', '2026-10-05', '09:30', '09:45', 3,
          repeat: kRepeatPresets['weekdays'], loc: 'Huddle room 2'),
      ev('Piano lesson', '2026-10-04', '17:00', '18:00', 4,
          repeat: kRepeatPresets['weekly'], loc: 'Studio Gamut'),
      ev('Yoga flow', '2026-10-07', '12:00', '13:00', 2,
          repeat: kRepeatPresets['weekly'], loc: 'Cult, Koramangala'),
      ev('1-on-1 with Lead', '2026-10-07', '14:00', '14:45', 1,
          repeat: kRepeatPresets['weekly'], notes: 'Bring Q4 hiring plan and the roadmap draft.'),
      ev('Dentist visit', '2026-10-14', '13:00', '14:00', 2,
          loc: "Dr. Rao's clinic", notes: 'Bring insurance card. Cleaning plus a quick x-ray.'),
      ev('Sprint planning', '2026-10-14', '16:30', '17:30', 5, loc: 'Meet, 4th floor'),
      ev('Dinner with Meera', '2026-10-14', '19:30', '21:00', 4, loc: 'Toit, Indiranagar'),
      ev('Design review', '2026-10-11', '10:00', '11:00', 5),
      ev('Team lunch', '2026-10-16', '13:00', '14:00', 2, loc: 'Truffles'),
      ev('Farmers market', '2026-10-17', '09:00', '10:30', 2),
      ev('Quarterly review', '2026-10-20', '11:00', '12:30', 1, loc: 'Boardroom'),
      ev('Design review', '2026-10-21', '15:00', '16:00', 5),
      ev('Flight to Delhi', '2026-10-28', '06:15', '09:00', 1, notes: 'Terminal 1, gate opens 05:30.'),
      ev('Diwali dinner', '2026-11-08', '20:00', '22:30', 3, loc: 'Home'),
      Item(
        id: id(),
        type: ItemType.birthday,
        title: "Meera's birthday",
        date: k('2026-10-22'),
        allDay: true,
        k: 4,
        repeat: kRepeatPresets['yearly'],
      ),
      Item(id: id(), type: ItemType.reminder, title: "Pick up Meera's gift", date: k('2026-10-14'), start: '18:00', k: 4),
      Item(id: id(), type: ItemType.reminder, title: 'Call insurance about the claim', date: k('2026-10-15'), start: '10:00', k: 3),
      Item(
        id: id(),
        type: ItemType.reminder,
        title: 'Water the plants',
        date: k('2026-10-04'),
        start: '08:00',
        k: 2,
        repeat: kRepeatPresets['weekly'],
      ),
      tk('Return Amazon package', '2026-10-13', 'low', done: true),
      tk('Pay electric bill', '2026-10-14', 'med'),
      tk('Review PR #42 & merge feature branch', '2026-10-14', 'high', subs: const <Sub>[
        Sub(t: 'Read the diff', d: true),
        Sub(t: 'Run the test suite', d: true),
        Sub(t: 'Merge to main'),
      ]),
      tk('Submit quarterly budget proposal', '2026-10-14', 'high', done: true),
      tk('Order new mechanical keyboard switches', '2026-10-15', 'low'),
      tk('Reply to landlord about renewal', '2026-10-15', 'med'),
      tk('Renew domain registration', '2026-10-16', 'med'),
      tk('Call mom', '2026-10-18', 'med'),
      tk('Plan Q4 roadmap', '2026-10-20', 'high', subs: const <Sub>[
        Sub(t: 'Collect team input'),
        Sub(t: 'Draft themes'),
        Sub(t: 'Review with Lead'),
      ]),
      tk('Book Goa flights', null, 'med'),
      tk('Back up phone photos', null, 'low'),
      tk('Read chapter 7 of the DDIA book', null, 'low'),
    ];

    final entries = <LogEntry>[];
    LogDef log(String name, String icon, int target, int kk, String lastMock, List<int> gaps, double cost, List<String> notes) {
      final logId = id();
      var d = k(lastMock);
      final occ = <LogEntry>[];
      occ.add(LogEntry(id: id(), logId: logId, d: d, cost: cost, note: notes[0]));
      for (var i2 = 0; i2 < gaps.length; i2++) {
        d = addKey(d, -gaps[i2]);
        occ.add(LogEntry(id: id(), logId: logId, d: d, cost: cost, note: notes[(i2 + 1) % notes.length]));
      }
      entries.addAll(occ);
      return LogDef(id: logId, name: name, icon: icon, target: target, k: kk);
    }

    final logs = <LogDef>[
      log('Haircut', 'scissors', 28, 4, '2026-09-17', const <int>[27, 28, 27, 28, 27, 28, 28], 35, const <String>['Salon cut & trim']),
      log('Car wash', 'car', 14, 1, '2026-10-01', const <int>[12, 14, 13, 15, 12, 13], 12, const <String>['Full exterior wash', 'Wash + vacuum']),
      log('Gym workout', 'dumbbell', 2, 5, '2026-10-12', const <int>[2, 3, 2, 1, 2, 3, 2, 2, 3, 2, 2, 1, 2, 3, 2, 2], 0,
          const <String>['Push day', 'Pull day', 'Legs', 'Cardio']),
      log('Water filter', 'drop', 60, 2, '2026-08-17', const <int>[60, 57, 59], 18, const <String>['Replaced cartridge']),
      log('Petrol', 'fuel', 9, 3, '2026-10-06', const <int>[8, 9, 7, 10, 8, 9], 42, const <String>['Full tank']),
      log('Water plants', 'leaf', 3, 2, '2026-10-11', const <int>[3, 4, 3, 3, 4, 3, 3, 3], 0, const <String>['All plants']),
    ];

    final countdowns = <Countdown>[
      Countdown(id: id(), title: 'Product launch', date: k('2026-11-03'), emoji: '🚀', created: k('2026-09-15')),
      Countdown(id: id(), title: 'Diwali', date: k('2026-11-08'), emoji: '🪔', created: k('2026-09-01')),
      Countdown(id: id(), title: "Mom's birthday", date: k('2026-12-02'), emoji: '🎂', created: k('2026-10-01')),
      Countdown(id: id(), title: 'Goa trip', date: k('2026-12-19'), emoji: '🏖️', created: k('2026-08-20')),
      Countdown(id: id(), title: 'New Year', date: k('2027-01-01'), emoji: '🎆', created: k('2026-10-01')),
    ];

    final folders = <PageFolder>[
      PageFolder(id: id(), name: 'Work', emoji: '💼', k: 1, sortOrder: 0),
      PageFolder(id: id(), name: 'Personal', emoji: '🌿', k: 2, sortOrder: 1),
      PageFolder(id: id(), name: 'Reading', emoji: '📚', k: 3, sortOrder: 2),
    ];

    final pages = <NotePage>[
      NotePage(
        id: id(),
        title: 'Q4 Product Vision & Notes',
        emoji: '🚀',
        folderId: folders[0].id,
        style: PageStyle.editorial,
        cover: CoverPattern.gradient,
        k: 5,
        pinned: true,
        tags: const <String>['strategy', 'q4'],
        blocks: <PageBlock>[
          PageBlock(id: id(), type: PageBlockType.callout, icon: '🎯', text: 'Ship calm, speed-obsessed mobile workflows.', k: 5),
          PageBlock(id: id(), type: PageBlockType.h2, text: 'Core pillars'),
          PageBlock(id: id(), type: PageBlockType.todo, text: 'Finalize Q4 design polish', checked: true),
          PageBlock(id: id(), type: PageBlockType.todo, text: 'Run weekly team retro'),
          PageBlock(id: id(), type: PageBlockType.quote, text: 'Simplicity is about subtracting the obvious and adding the meaningful.'),
          PageBlock(id: id(), type: PageBlockType.toggle, text: 'Architecture notes', detail: 'Local-first Drift SQLite with optimistic cloud sync.'),
        ],
      ),
      NotePage(
        id: id(),
        title: 'Morning Clarity',
        emoji: '🌿',
        folderId: folders[1].id,
        style: PageStyle.journal,
        cover: CoverPattern.waves,
        k: 2,
        pinned: true,
        tags: const <String>['journal'],
        blocks: <PageBlock>[
          PageBlock(id: id(), type: PageBlockType.callout, icon: '✨', text: 'Slow mornings make fast, calm afternoons.', k: 2),
          PageBlock(id: id(), type: PageBlockType.bullet, text: 'Espresso outside for 10 minutes without phone'),
          PageBlock(id: id(), type: PageBlockType.bullet, text: 'Pick 2 non-negotiables for the day'),
        ],
      ),
      NotePage(
        id: id(),
        title: 'Designing Data-Intensive Apps',
        emoji: '📚',
        folderId: folders[2].id,
        style: PageStyle.mono,
        cover: CoverPattern.dots,
        k: 3,
        tags: const <String>['reading', 'systems'],
        blocks: <PageBlock>[
          PageBlock(id: id(), type: PageBlockType.h2, text: 'Ch 7 · Transactions'),
          PageBlock(id: id(), type: PageBlockType.paragraph, text: 'Serializable snapshot isolation avoids write skew without heavy two-phase locking.'),
          PageBlock(id: id(), type: PageBlockType.code, text: 'BEGIN ISOLATION LEVEL SERIALIZABLE;\n-- optimistic conflict detection\nCOMMIT;'),
        ],
      ),
    ];

    return Seed(items: items, logs: logs, entries: entries, countdowns: countdowns, folders: folders, pages: pages);
  }
}

/// A full set of demo rows.
class Seed {
  Seed({
    required this.items,
    required this.logs,
    required this.entries,
    required this.countdowns,
    this.folders = const <PageFolder>[],
    this.pages = const <NotePage>[],
  });
  final List<Item> items;
  final List<LogDef> logs;
  final List<LogEntry> entries;
  final List<Countdown> countdowns;
  final List<PageFolder> folders;
  final List<NotePage> pages;
  static final Seed empty = Seed(items: <Item>[], logs: <LogDef>[], entries: <LogEntry>[], countdowns: <Countdown>[]);
}

/// Deterministic ids so demo rows replaced twice keep their identity.
String demoId(String name) => 'demo-$name';
