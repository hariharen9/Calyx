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
import 'package:calyx/ui/command_bar/command_bar.dart';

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
  @override
  NavState build() => const NavState(commandOpen: true);
}

Future<void> pumpBar(
  WidgetTester tester, {
  required Size size,
  double keyboard = 0,
  double topInset = 24,
}) async {
  final db = AppDatabase.memory();
  final seed = const DemoSeeder().build('2026-10-14');
  await DriftItemsRepo(db).replaceAll(seed.items);
  await DriftLogsRepo(db).replaceAll(seed.logs, seed.entries);
  await DriftCountdownsRepo(db).replaceAll(seed.countdowns);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        clockProvider.overrideWithValue(Clock.fixed(DateTime(2026, 10, 14, 14, 30, 30))),
        databaseProvider.overrideWithValue(db),
        prefsRepoProvider.overrideWithValue(_Prefs(const Prefs())),
        navProvider.overrideWith(_Nav.new),
      ],
      child: MediaQuery(
        data: MediaQueryData(size: size, padding: EdgeInsets.only(top: topInset), viewInsets: EdgeInsets.only(bottom: keyboard)),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: TokenScope(
            tokens: calm,
            density: 'comfortable',
            child: Stack(children: const <Widget>[Positioned.fill(child: CommandBar())]),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 700));
}

void main() {
  testWidgets('panel stays on screen on a short phone', (tester) async {
    tester.view.physicalSize = const Size(392, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await pumpBar(tester, size: const Size(392, 640));
    final rect = tester.getRect(find.byType(CommandBar));
    expect(rect.top, greaterThanOrEqualTo(0));
    expect(tester.getRect(find.text('Settings and themes')).bottom, lessThanOrEqualTo(640));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('panel shrinks above the keyboard', (tester) async {
    tester.view.physicalSize = const Size(392, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    const keyboard = 320.0;
    await pumpBar(tester, size: const Size(392, 852), keyboard: keyboard);
    // The example chips and footer must be reachable above the keyboard.
    final footer = find.text('close');
    expect(footer, findsOneWidget);
    expect(tester.getRect(footer).bottom, lessThanOrEqualTo(852 - keyboard));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  });
}
