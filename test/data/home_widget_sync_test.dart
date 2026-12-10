import 'package:flutter_test/flutter_test.dart';

import 'package:calyx/core/theme/themes.dart';
import 'package:calyx/data/models/countdown.dart';
import 'package:calyx/data/models/item.dart';
import 'package:calyx/data/widgets/home_widget_sync.dart';

void main() {
  test('buildWidgetSnapshot populates tasks, calendar grid, countdowns, agenda, and theme', () {
    final snap = buildWidgetSnapshot(
      tokens: calm,
      today: '2026-12-09',
      hour: '24h',
      weekStart: 1,
      items: const <Item>[
        Item(
          id: 't1',
          type: ItemType.task,
          title: 'Overdue task',
          date: '2026-12-08',
          pri: 'low',
        ),
        Item(
          id: 't2',
          type: ItemType.task,
          title: 'Today high',
          date: '2026-12-09',
          pri: 'high',
          subs: <Sub>[Sub(t: 'Step 1', d: true), Sub(t: 'Step 2')],
        ),
        Item(
          id: 'e1',
          type: ItemType.event,
          title: 'Team standup',
          date: '2026-12-09',
          start: '09:30',
          end: '10:00',
        ),
      ],
      countdowns: const <Countdown>[
        Countdown(
          id: 'c1',
          title: 'Japan trip',
          date: '2026-12-25',
          emoji: '✈️',
          created: '2026-11-01',
        ),
      ],
      now: DateTime(2026, 12, 9, 18, 0),
    );

    final tasks = snap['tasks']! as List<Map<String, Object?>>;
    expect(tasks.length, 2);
    expect(tasks.first['id'], 't1'); // Overdue comes first
    expect(tasks.first['overdue'], isTrue);
    expect(tasks.last['subsDone'], 1);
    expect(tasks.last['subsTotal'], 2);

    final cds = snap['countdowns']! as List<Map<String, Object?>>;
    expect(cds.length, 1);
    expect(cds.first['days'], 16);
    expect(cds.first['emoji'], '✈️');

    final agenda = snap['agenda']! as List<Map<String, Object?>>;
    expect(agenda.any((a) => a['title'] == 'Team standup'), isTrue);

    final cal = snap['calendar']! as Map<String, Object?>;
    expect(cal['monthLabel'], 'December 2026');
    final cells = cal['cells']! as List<Map<String, Object?>>;
    expect(cells.length, 42);
    expect(cells.where((c) => c['isToday'] == true).length, 1);

    final glance = snap['glance']! as Map<String, Object?>;
    expect(glance['eventsCount'], 1);
    expect(glance['tasksDone'], 0);
    expect(glance['tasksTotal'], 1);
    expect(glance['freeLabel'], '5h 0m');
    final blocks = glance['blocks']! as List<Map<String, Object?>>;
    expect(blocks.single['title'], 'Team standup');
    expect(blocks.single['startMin'], 570);
  });
}
