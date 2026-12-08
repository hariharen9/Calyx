import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:calyx/core/theme/themes.dart';
import 'package:calyx/core/theme/token_scope.dart';
import 'package:calyx/data/models/prefs.dart';
import 'package:calyx/data/repos/demo_seeder.dart';
import 'package:calyx/data/repos/fake_repos.dart';
import 'package:calyx/data/repos/repos.dart';
import 'package:calyx/state/clock_providers.dart';
import 'package:calyx/state/nav_state.dart';
import 'package:calyx/state/providers.dart';
import 'package:calyx/ui/screens/calendar/calendar_screen.dart';
import 'package:calyx/ui/screens/settings/settings_page.dart';

class _Prefs implements PrefsRepo {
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

Widget app(String theme, FakeStore store, PrefsRepo prefs, {NavState? nav}) {
  return ProviderScope(
    overrides: [
      clockProvider.overrideWithValue(Clock.fixed(DateTime(2026, 10, 14, 14, 30, 30))),
      demoStoreProvider.overrideWithValue(store),
      prefsRepoProvider.overrideWithValue(prefs),
      if (nav != null) navProvider.overrideWith(() => _Nav(nav)),
    ],
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: TokenScope(tokens: themeById(theme), density: 'comfortable', child: const SettingsPage()),
    ),
  );
}

class _Nav extends NavController {
  _Nav(this.initial);
  final NavState initial;
  @override
  NavState build() => initial;
}

void main() {
  testWidgets('settings: theme switch finds the tiles and updates prefs', (tester) async {
    final store = FakeStore(const DemoSeeder().build('2026-10-14'), today: '2026-10-14');
    final prefs = _Prefs(const Prefs());
    await tester.pumpWidget(app('calm', store, prefs));
    await tester.pump(const Duration(seconds: 1));

    // The four theme tiles are visible and scrollable.
    expect(find.text('Calm'), findsWidgets);
    expect(find.text('Focus'), findsOneWidget);

    // Tap the Focus tile.
    await tester.tap(find.text('Focus'));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(seconds: 1));

    expect(prefs.current.theme, 'focus');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('calendar: segmented switch shows each view', (tester) async {
    final store = FakeStore(const DemoSeeder().build('2026-10-14'), today: '2026-10-14');
    final prefs = _Prefs(const Prefs());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clockProvider.overrideWithValue(Clock.fixed(DateTime(2026, 10, 14, 14, 30, 30))),
          demoStoreProvider.overrideWithValue(store),
          prefsRepoProvider.overrideWithValue(prefs),
        ],
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: TokenScope(
            tokens: calm,
            density: 'comfortable',
            child: const Scaffoldless(child: CalendarScreen(navSeq: 1)),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('December 2026'), findsOneWidget);
    await tester.tap(find.text('Agenda'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Show earlier'), findsOneWidget);
    await tester.tap(find.text('Week'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Show earlier'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

/// Two tabs around a widget so it gets the vertical constraints a screen has.
class Scaffoldless extends StatelessWidget {
  const Scaffoldless({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(children: <Widget>[Expanded(child: child)]);
}
