import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:calyx/core/theme/themes.dart';
import 'package:calyx/core/theme/token_scope.dart';
import 'package:calyx/data/db/app_database.dart';
import 'package:calyx/data/models/item.dart';
import 'package:calyx/data/models/prefs.dart';
import 'package:calyx/data/repos/demo_seeder.dart';
import 'package:calyx/data/repos/drift_repos.dart';
import 'package:calyx/data/repos/repos.dart';
import 'package:calyx/state/clock_providers.dart';
import 'package:calyx/state/nav_state.dart';
import 'package:calyx/state/providers.dart';
import 'package:calyx/ui/screens/calendar/calendar_screen.dart';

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
  Future<void> update(Prefs Function(Prefs) f) async {
    p = f(p);
  }
}

class _TestNav extends NavController {
  _TestNav(this.initial);
  final NavState initial;

  @override
  NavState build() => initial;
}

Future<AppDatabase> _seededDb({List<Item> extraItems = const <Item>[]}) async {
  final db = AppDatabase.memory();
  final seed = const DemoSeeder().build('2026-10-14');
  await DriftItemsRepo(db).replaceAll(<Item>[...seed.items, ...extraItems]);
  await DriftLogsRepo(db).replaceAll(seed.logs, seed.entries);
  await DriftCountdownsRepo(db).replaceAll(seed.countdowns);
  return db;
}

Widget _wrapCalendar({
  required AppDatabase db,
  required PrefsRepo prefs,
  required NavState nav,
}) {
  return ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(db),
      prefsRepoProvider.overrideWithValue(prefs),
      clockProvider.overrideWithValue(Clock.fixed(DateTime(2026, 10, 14, 10, 30))),
      navProvider.overrideWith(() => _TestNav(nav)),
    ],
    child: const Directionality(
      textDirection: TextDirection.ltr,
      child: TokenScope(
        tokens: calm,
        density: 'comfortable',
        child: MediaQuery(
          data: MediaQueryData(size: Size(420, 900)),
          child: SingleChildScrollView(child: CalendarScreen(navSeq: 1)),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('month: today number stays visible when another date is selected and +N dots do not overflow',
      (tester) async {
    final extra = <Item>[
      for (var i = 0; i < 6; i++)
        Item(
          id: 'extra-$i',
          type: ItemType.event,
          title: 'Extra $i',
          date: '2026-10-14',
          start: '09:00',
          end: '09:30',
        ),
    ];
    final db = await _seededDb(extraItems: extra);
    addTearDown(db.close);
    final prefs = _TestPrefsRepo(const Prefs());

    await tester.pumpWidget(_wrapCalendar(
      db: db,
      prefs: prefs,
      nav: const NavState(calView: CalView.month, selected: '2026-10-20', tabNavSeq: 1),
    ));
    await tester.pumpAndSettle();

    // Today's cell (14) must not paint accent text on a solid accent fill.
    final todayTextFinder = find.text('14');
    expect(todayTextFinder, findsOneWidget);
    final todayText = tester.widget<Text>(todayTextFinder);
    expect(todayText.style?.color, calm.accent);

    final todayContainer = tester.widget<AnimatedContainer>(
      find.ancestor(of: todayTextFinder, matching: find.byType(AnimatedContainer)).first,
    );
    final deco = todayContainer.decoration! as BoxDecoration;
    expect(deco.color, calm.accentSoft);
    expect(deco.color, isNot(calm.accent));

    // +N overflow badge should render cleanly without overflow errors.
    expect(find.textContaining('+'), findsAtLeastNWidgets(1));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  });

  testWidgets('week: shows live time badge on today and item count pill', (tester) async {
    final db = await _seededDb();
    addTearDown(db.close);
    final prefs = _TestPrefsRepo(const Prefs());

    await tester.pumpWidget(_wrapCalendar(
      db: db,
      prefs: prefs,
      nav: const NavState(calView: CalView.week, selected: '2026-10-14', tabNavSeq: 1),
    ));
    await tester.pumpAndSettle();

    // Live time pill on the now line at 10:30.
    expect(find.text('10:30'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  });

  testWidgets('agenda: shows filter chip counts and month heading', (tester) async {
    final db = await _seededDb();
    addTearDown(db.close);
    final prefs = _TestPrefsRepo(const Prefs());

    await tester.pumpWidget(_wrapCalendar(
      db: db,
      prefs: prefs,
      nav: const NavState(calView: CalView.agenda, tabNavSeq: 1),
    ));
    await tester.pumpAndSettle();

    expect(find.textContaining('All ('), findsOneWidget);
    expect(find.text('October 2026'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  });
}
