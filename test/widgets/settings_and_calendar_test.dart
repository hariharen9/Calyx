import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:calyx/core/theme/themes.dart';
import 'package:calyx/core/theme/token_scope.dart';
import 'package:calyx/data/db/app_database.dart';
import 'package:calyx/data/models/prefs.dart';
import 'package:calyx/data/repos/demo_seeder.dart';
import 'package:calyx/data/repos/drift_repos.dart';
import 'package:calyx/data/repos/repos.dart';
import 'package:calyx/state/clock_providers.dart';
import 'package:calyx/state/nav_state.dart';
import 'package:calyx/state/providers.dart';
import 'package:calyx/ui/screens/calendar/calendar_screen.dart';
import 'package:calyx/ui/screens/settings/settings_page.dart';

class _Prefs implements PrefsRepo {
  @override
  String get deviceId => 'test-device';

  _Prefs(this.p);
  Prefs p;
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

class _Nav extends NavController {
  _Nav(this.initial);
  final NavState initial;
  @override
  NavState build() => initial;
}

/// Seeds the in-memory database with the demo schedule.
Future<AppDatabase> seededDb() async {
  final db = AppDatabase.memory();
  final seed = const DemoSeeder().build('2026-10-14');
  await DriftItemsRepo(db).replaceAll(seed.items);
  await DriftLogsRepo(db).replaceAll(seed.logs, seed.entries);
  await DriftCountdownsRepo(db).replaceAll(seed.countdowns);
  return db;
}

void main() {
  testWidgets('settings: theme switch updates prefs against the real database', (tester) async {
    final db = await seededDb();
    addTearDown(db.close);
    final prefs = _Prefs(const Prefs());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clockProvider.overrideWithValue(Clock.fixed(DateTime(2026, 10, 14, 14, 30, 30))),
          databaseProvider.overrideWithValue(db),
          prefsRepoProvider.overrideWithValue(prefs),
        ],
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: TokenScope(tokens: calm, density: 'comfortable', child: const SettingsPage()),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Calm'), findsWidgets);
    expect(find.text('Focus'), findsOneWidget);

    await tester.tap(find.text('Focus'));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(seconds: 1));

    expect(prefs.current.theme, 'focus');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('calendar reads items from the database and swaps views', (tester) async {
    final db = await seededDb();
    addTearDown(db.close);
    final prefs = _Prefs(const Prefs());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clockProvider.overrideWithValue(Clock.fixed(DateTime(2026, 10, 14, 14, 30, 30))),
          databaseProvider.overrideWithValue(db),
          prefsRepoProvider.overrideWithValue(prefs),
          navProvider.overrideWith(() => _Nav(const NavState(selected: '2026-10-14', tabNavSeq: 1))),
        ],
        child: const Directionality(
          textDirection: TextDirection.ltr,
          child: TokenScope(
            tokens: calm,
            density: 'comfortable',
            child: SingleChildScrollView(child: CalendarScreen(navSeq: 1)),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));

    // The selected day list shows the seeded dentist appointment from SQLite.
    expect(find.text('Dentist visit'), findsOneWidget);
    expect(find.text('Show earlier'), findsNothing);

    await tester.tap(find.text('Agenda'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Show earlier'), findsOneWidget);

    await tester.tap(find.text('Week'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Show earlier'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    // Drift finishes closing its streams on the next event-loop turn.
    await tester.pump(const Duration(milliseconds: 10));
  });
}
