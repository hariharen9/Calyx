import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:calyx/core/theme/themes.dart';
import 'package:calyx/core/theme/token_scope.dart';
import 'package:calyx/data/db/app_database.dart';
import 'package:calyx/data/models/item.dart';
import 'package:calyx/data/models/prefs.dart';
import 'package:calyx/data/repos/drift_repos.dart';
import 'package:calyx/data/repos/repos.dart';
import 'package:calyx/state/clock_providers.dart';
import 'package:calyx/state/nav_state.dart';
import 'package:calyx/state/providers.dart';
import 'package:calyx/ui/screens/tasks/tasks_screen.dart';
import 'package:calyx/ui/widgets/check_box.dart';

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

void main() {
  testWidgets('tasks: subtasks are prominent and can be checked directly on TasksScreen', (tester) async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await DriftItemsRepo(db).replaceAll(<Item>[
      const Item(
        id: 't1',
        type: ItemType.task,
        title: 'Prepare launch',
        date: '2026-10-14',
        pri: 'high',
        subs: <Sub>[
          Sub(t: 'Write release notes'),
          Sub(t: 'Run smoke tests', d: true),
        ],
      ),
    ]);
    final prefs = _TestPrefsRepo(const Prefs());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          prefsRepoProvider.overrideWithValue(prefs),
          clockProvider.overrideWithValue(Clock.fixed(DateTime(2026, 10, 14, 10, 0))),
          navProvider.overrideWith(() => _TestNav(const NavState(taskTab: TaskTab.today, tabNavSeq: 1))),
        ],
        child: const Directionality(
          textDirection: TextDirection.ltr,
          child: TokenScope(
            tokens: calm,
            density: 'comfortable',
            child: MediaQuery(
              data: MediaQueryData(size: Size(420, 900)),
              child: SingleChildScrollView(child: TasksScreen(navSeq: 1)),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Both subtasks are visible directly under the task, with 1/2 progress.
    expect(find.text('Prepare launch'), findsOneWidget);
    expect(find.text('Write release notes'), findsOneWidget);
    expect(find.text('Run smoke tests'), findsOneWidget);
    expect(find.text('1/2'), findsOneWidget);

    // Tap the unchecked subtask directly to toggle it.
    await tester.tap(find.text('Write release notes'));
    await tester.pumpAndSettle();
    expect(find.text('2/2'), findsOneWidget);

    // Tap the progress pill to collapse subtasks, then again to expand.
    await tester.tap(find.text('2/2'));
    await tester.pumpAndSettle();
    expect(find.text('Write release notes'), findsNothing);

    await tester.tap(find.text('2/2'));
    await tester.pumpAndSettle();
    expect(find.text('Write release notes'), findsOneWidget);

    // Main task CheckBox stays square/circular (not stretched vertically into a pill).
    final mainCheckbox = tester.getSize(find.byType(CheckBox).first);
    expect(mainCheckbox.width, 26);
    expect(mainCheckbox.height, 26);

    // Completing the main task animates strikethrough first, then moves it out;
    // undoing via repository immediately restores it at full height.
    await tester.tap(find.byType(CheckBox).first);
    await tester.pump(const Duration(milliseconds: 50));
    final titleText = tester.widget<Text>(find.text('Prepare launch'));
    expect(titleText.style?.decoration, TextDecoration.lineThrough);

    await tester.pump(const Duration(milliseconds: 650));
    await tester.pumpAndSettle();
    expect(find.text('Prepare launch'), findsNothing);

    // Undo (set done = false) -> task immediately reappears with non-zero height.
    await DriftItemsRepo(db).setDone('t1', false);
    await tester.pumpAndSettle();
    expect(find.text('Prepare launch'), findsOneWidget);
    expect(tester.getSize(find.text('Prepare launch')).height, greaterThan(0));

    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  });
}
