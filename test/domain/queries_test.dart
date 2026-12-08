import 'package:calyx/data/repos/demo_seeder.dart';
import 'package:calyx/data/repos/fake_repos.dart';
import 'package:calyx/domain/countdown_parts.dart';
import 'package:calyx/domain/log_stats.dart';
import 'package:calyx/domain/queries.dart';
import 'package:calyx/domain/task_groups.dart';
import 'package:calyx/domain/week_layout.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final seed = const DemoSeeder().build('2026-10-14');
  final store = FakeStore(seed, today: '2026-10-14');
  final now = DateTime(2026, 10, 14, 14, 30, 30);

  test('curNext matches the mock', () {
    final cn = curNext(seed.items, now);
    expect(cn.cur?.title, '1-on-1 with Lead');
    expect(cn.next?.title, 'Sprint planning');
  });

  test('freeLeft is 345 minutes', () {
    expect(freeLeft(seed.items, now), 345);
    expect(durOf(freeLeft(seed.items, now)), '5h 45m');
  });

  test('logStats since values', () {
    final expected = <String, int>{
      'Haircut': 27,
      'Car wash': 13,
      'Gym workout': 2,
      'Water filter': 58,
      'Petrol': 8,
      'Water plants': 3,
    };
    for (final def in seed.logs) {
      final stats = logStats(def, seed.entries.where((e) => e.logId == def.id).toList(), '2026-10-14');
      expect(stats.since, expected[def.name], reason: def.name);
    }
    final gym = seed.logs.firstWhere((l) => l.name == 'Gym workout');
    expect(logStats(gym, seed.entries.where((e) => e.logId == gym.id).toList(), '2026-10-14').ratio >= 1, isTrue);
    final plants = seed.logs.firstWhere((l) => l.name == 'Water plants');
    final plantsStats = logStats(plants, seed.entries.where((e) => e.logId == plants.id).toList(), '2026-10-14');
    expect(plantsStats.since, plants.target, reason: 'Water plants is due today');
  });

  test('week day density for the calendar dots', () {
    final dots = dotsFor(seed.items, '2026-10-14', (k) => Color(0xFF000000 + k), const Color(0x00000000), const Color(0x00000000), const Color(0x00000000));
    expect(dots.colors.isNotEmpty || dots.extra > 0, isTrue);
  });

  test('taskGroups counts', () {
    final g = taskGroups(seed.items, '2026-10-14');
    expect(g.open.length, 10);
    expect(g.today.length, 2);
    expect(g.upcoming.length, 5);
    expect(g.anytime.length, 3);
    expect(g.done.length, 2);
    expect(g.today.first.pri, 'high');
  });

  test('overlapping events share columns', () {
    final blocks = layoutCols(<TimedBlock>[
      TimedBlock(index: 0, s: 600, e: 660),
      TimedBlock(index: 1, s: 630, e: 690),
    ]);
    expect(blocks.map((b) => b.n).toSet(), <int>{2});
    expect(blocks.map((b) => b.col).toSet(), <int>{0, 1});
  });

  test('countdown parts tick down', () {
    final c = seed.countdowns.firstWhere((x) => x.title == 'Product launch');
    final p = cdParts(c, now);
    expect(p.d, 19); // midnight of 2026-11-03 from 14:30
    expect(p.clock, '19d 09:29:30');
  });

  test('store tombstones hide rows', () async {
    final repo = FakeItemsRepo(store);
    final first = store.liveItems.first;
    await repo.softDelete(first.id);
    expect(store.liveItems.any((i) => i.id == first.id), isFalse);
    await repo.restore(first.id);
    expect(store.liveItems.any((i) => i.id == first.id), isTrue);
  });
}

/// Small shim used by the vectors above.
String durOf(double v) => '${(v / 60).floor()}h ${(v % 60).round()}m';
