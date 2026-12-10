import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:calyx/core/theme/themes.dart';
import 'package:calyx/core/theme/token_scope.dart';
import 'package:calyx/data/db/app_database.dart';
import 'package:calyx/data/models/focus_session.dart';
import 'package:calyx/data/models/item.dart';
import 'package:calyx/data/models/log_models.dart';
import 'package:calyx/data/models/prefs.dart';
import 'package:calyx/data/models/routine.dart';
import 'package:calyx/data/repos/drift_repos.dart';
import 'package:calyx/data/repos/repos.dart';
import 'package:calyx/domain/rhythm_stats.dart';
import 'package:calyx/state/clock_providers.dart';
import 'package:calyx/state/focus_controller.dart';
import 'package:calyx/state/providers.dart';
import 'package:calyx/ui/screens/insights/insights_page.dart';

class _TestPrefsRepo implements PrefsRepo {
  _TestPrefsRepo(this.p);
  Prefs p;
  @override
  String get deviceId => 'test-device';
  @override
  Prefs get current => p;
  @override
  Stream<Prefs> watch() async* {
    yield p;
  }

  @override
  Future<void> update(Prefs Function(Prefs) f) async => p = f(p);
}

void main() {
  test('computeRhythmStats aggregates streak, focus minutes, adherence, and spend', () {
    final stats = computeRhythmStats(
      items: const <Item>[
        Item(id: 't1', type: ItemType.task, title: 'A', date: '2026-12-09', pri: 'high', done: true),
        Item(id: 't2', type: ItemType.task, title: 'B', date: '2026-12-08', pri: 'low', done: true),
        Item(id: 't3', type: ItemType.task, title: 'C', date: '2026-12-09', pri: 'med', done: false),
        Item(id: 'e1', type: ItemType.event, title: 'Sync', date: '2026-12-09', start: '09:00', end: '10:00'),
      ],
      focusSessions: const <FocusSession>[
        FocusSession(
          id: 'f1',
          title: 'Deep work',
          plannedMinutes: 25,
          actualSeconds: 1500,
          startedAt: 1000,
          date: '2026-12-09',
          status: FocusStatus.completed,
        ),
      ],
      logDefs: const <LogDef>[
        LogDef(id: 'l1', name: 'Haircut', icon: 'scissors', target: 30, k: 1),
      ],
      logEntries: const <LogEntry>[
        LogEntry(id: 'le1', logId: 'l1', d: '2026-12-05', cost: 450, note: '', createdAt: 1, updatedAt: 1),
      ],
      today: '2026-12-09',
      periodDays: 7,
    );

    expect(stats.completedTasks, 2);
    expect(stats.openTasks, 1);
    expect(stats.highDone, 1);
    expect(stats.lowDone, 1);
    expect(stats.focusMinutes, 25);
    expect(stats.scheduledMinutes, 60);
    expect(stats.streakDays, 2);
    expect(stats.adherencePct, 100);
    expect(stats.monthSpend, 450);
    expect(stats.yearSpend, 450);
  });

  test('DriftFocusRepo & DriftRoutinesRepo persist and FocusController completes linked task', () async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await DriftItemsRepo(db).upsert(
      const Item(id: 't1', type: ItemType.task, title: 'Write spec', date: '2026-12-09'),
    );
    await DriftRoutinesRepo(db).upsert(kStarterRoutines.first);
    final routines = await DriftRoutinesRepo(db).watchAll().first;
    expect(routines.length, 1);

    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        prefsRepoProvider.overrideWithValue(_TestPrefsRepo(const Prefs())),
        clockProvider.overrideWithValue(Clock.fixed(DateTime(2026, 12, 9, 10, 0))),
      ],
    );
    addTearDown(container.dispose);

    final ctl = container.read(focusControllerProvider.notifier);
    await ctl.start(itemId: 't1', title: 'Write spec', minutes: 25);
    expect(container.read(focusControllerProvider).running, isTrue);

    await ctl.pause();
    expect(container.read(focusControllerProvider).paused, isTrue);

    await ctl.extend(5);
    expect(container.read(focusControllerProvider).session?.plannedMinutes, 30);

    await ctl.complete(markItemDone: true);
    expect(container.read(focusControllerProvider).active, isFalse);

    final sessions = await DriftFocusRepo(db).watchAll().first;
    expect(sessions.length, 1);
    expect(sessions.first.status, FocusStatus.completed);

    final items = await DriftItemsRepo(db).watchAll().first;
    expect(items.first.done, isTrue);
  });

  testWidgets('InsightsPage renders metrics and chart without errors', (tester) async {
    final db = AppDatabase.memory();
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          prefsRepoProvider.overrideWithValue(_TestPrefsRepo(const Prefs())),
          clockProvider.overrideWithValue(Clock.fixed(DateTime(2026, 12, 9, 10, 0))),
        ],
        child: const Directionality(
          textDirection: TextDirection.ltr,
          child: TokenScope(
            tokens: calm,
            density: 'comfortable',
            child: MediaQuery(
              data: MediaQueryData(size: Size(420, 900)),
              child: InsightsPage(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Life rhythm'), findsOneWidget);
    expect(find.text('Weekday rhythm'), findsOneWidget);
    expect(find.text('Days-since adherence'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  });
}
