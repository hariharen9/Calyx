import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:calyx/core/theme/themes.dart';
import 'package:calyx/core/theme/token_scope.dart';
import 'package:calyx/data/models/item.dart';
import 'package:calyx/data/models/prefs.dart';
import 'package:calyx/data/repos/demo_seeder.dart';
import 'package:calyx/state/clock_providers.dart';
import 'package:calyx/state/providers.dart';
import 'package:calyx/ui/screens/home/glance_and_timeline.dart';

import '../helpers/fake_repos.dart';

void main() {
  testWidgets('GlanceCard scrubs across past events, free gaps, and resets to live', (tester) async {
    final now = DateTime(2026, 10, 14, 15, 0, 0);
    final seed = Seed(
      items: <Item>[
        const Item(
          id: 'past-1',
          type: ItemType.event,
          title: 'Morning Standup',
          date: '2026-10-14',
          start: '09:00',
          end: '10:00',
          loc: 'Room A',
        ),
        const Item(
          id: 'later-1',
          type: ItemType.event,
          title: 'Evening Run',
          date: '2026-10-14',
          start: '19:00',
          end: '20:00',
        ),
      ],
      logs: const [],
      entries: const [],
      countdowns: const [],
    );
    final store = FakeStore(seed, today: '2026-10-14');
    addTearDown(store.dispose);
    final prefs = InMemoryPrefsRepo(const Prefs());
    addTearDown(prefs.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clockProvider.overrideWithValue(Clock.fixed(now)),
          itemsRepoProvider.overrideWithValue(FakeItemsRepo(store)),
          logsRepoProvider.overrideWithValue(FakeLogsRepo(store)),
          countdownsRepoProvider.overrideWithValue(FakeCountdownsRepo(store)),
          prefsRepoProvider.overrideWithValue(prefs),
        ],
        child: const Directionality(
          textDirection: TextDirection.ltr,
          child: TokenScope(
            tokens: calm,
            density: 'comfortable',
            child: SingleChildScrollView(
              child: GlanceCard(staggerIndex: 0),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Resting state: no inspector shown.
    expect(find.text('Morning Standup'), findsNothing);
    expect(find.text('Free window'), findsNothing);

    // Tap/drag onto the morning standup area (09:30 is ~15.6% across 07:00..23:00).
    final bar = find.byKey(const ValueKey<String>('glance-scrub-bar'));
    final rect = tester.getRect(bar);
    await tester.tapAt(Offset(rect.left + rect.width * (150 / 960), rect.center.dy));
    await tester.pumpAndSettle();

    expect(find.text('Morning Standup'), findsOneWidget);
    expect(find.text('Past'), findsOneWidget);
    expect(find.text('Reset'), findsOneWidget);

    // Drag to a free gap (13:00 is 360/960 = 37.5% across 07:00..23:00).
    await tester.dragFrom(
      Offset(rect.left + rect.width * (150 / 960), rect.center.dy),
      Offset(rect.width * (210 / 960), 0),
    );
    await tester.pumpAndSettle();

    expect(find.text('Free window'), findsOneWidget);

    // Tap Reset to return to live mode.
    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();
    expect(find.text('Free window'), findsNothing);
    expect(find.text('Calendar'), findsOneWidget);

    // Tap "free today" stat to jump to next upcoming event (Evening Run).
    await tester.tap(find.text('free today'));
    await tester.pumpAndSettle();
    expect(find.text('Evening Run'), findsOneWidget);
    expect(find.text('Later'), findsOneWidget);
  });
}
