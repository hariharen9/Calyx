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
import 'package:calyx/state/providers.dart';
import 'package:calyx/ui/sheets/item_sheet.dart';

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

void main() {
  testWidgets('ItemSheet adds, reorders, and removes task steps inline', (tester) async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await DriftItemsRepo(db).replaceAll(const <Item>[
      Item(
        id: 't1',
        type: ItemType.task,
        title: 'Ship release',
        date: '2026-10-14',
        pri: 'high',
        subs: <Sub>[
          Sub(t: 'Build APK'),
          Sub(t: 'Upload notes'),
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
        ],
        child: const Directionality(
          textDirection: TextDirection.ltr,
          child: TokenScope(
            tokens: calm,
            density: 'comfortable',
            child: MediaQuery(
              data: MediaQueryData(size: Size(420, 900)),
              child: ItemSheet(itemId: 't1'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('0/2'), findsOneWidget);
    expect(find.text('Build APK'), findsOneWidget);
    expect(find.text('Upload notes'), findsOneWidget);

    // Move second step up.
    await tester.tap(find.bySemanticsLabel('Move step up').first);
    await tester.pumpAndSettle();

    // Remove first step.
    await tester.tap(find.bySemanticsLabel('Remove step').first);
    await tester.pumpAndSettle();
    expect(find.text('0/1'), findsOneWidget);
    expect(find.text('Upload notes'), findsNothing);
    expect(find.text('Build APK'), findsOneWidget);

    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  });

  testWidgets('ItemSheet shows All day for all-day events', (tester) async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await DriftItemsRepo(db).replaceAll(const <Item>[
      Item(
        id: 'e1',
        type: ItemType.event,
        title: 'Team offsite',
        date: '2026-10-14',
        allDay: true,
      ),
    ]);
    final prefs = _TestPrefsRepo(const Prefs());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          prefsRepoProvider.overrideWithValue(prefs),
          clockProvider.overrideWithValue(Clock.fixed(DateTime(2026, 10, 14, 10, 0))),
        ],
        child: const Directionality(
          textDirection: TextDirection.ltr,
          child: TokenScope(
            tokens: calm,
            density: 'comfortable',
            child: MediaQuery(
              data: MediaQueryData(size: Size(420, 900)),
              child: ItemSheet(itemId: 'e1'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('All day'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  });
}
