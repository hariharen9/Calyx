import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:calyx/core/theme/themes.dart';
import 'package:calyx/core/theme/token_scope.dart';
import 'package:calyx/data/db/app_database.dart';
import 'package:calyx/data/models/countdown.dart';
import 'package:calyx/data/models/item.dart';
import 'package:calyx/data/models/prefs.dart';
import 'package:calyx/data/repos/drift_repos.dart';
import 'package:calyx/data/repos/repos.dart';
import 'package:calyx/state/clock_providers.dart';
import 'package:calyx/state/providers.dart';
import 'package:calyx/ui/screens/track/until_list.dart';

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
  test('mergeBirthdaysIntoCountdowns includes upcoming and rolled-over birthdays without duplicates', () {
    const today = '2026-12-09';
    final merged = mergeBirthdaysIntoCountdowns(
      const <Countdown>[
        Countdown(id: 'c1', title: "Mom's birthday", date: '2026-12-20', emoji: '🎂', created: '2026-01-01'),
      ],
      const <Item>[
        Item(id: 'b1', type: ItemType.birthday, title: "Mom's birthday", date: '2026-12-20'),
        Item(id: 'b2', type: ItemType.birthday, title: "Meera's birthday", date: '2026-10-15'),
        Item(id: 'b3', type: ItemType.birthday, title: "Alex's birthday", date: '2024-02-29'),
        Item(id: 'e1', type: ItemType.event, title: 'Dentist', date: '2026-12-12'),
      ],
      today,
    );

    // Mom's birthday was already a manual countdown -> not duplicated.
    expect(merged.where((c) => c.title == "Mom's birthday").length, 1);

    // Meera's birthday (Oct 15) passed in 2026 -> rolls over to 2027-10-15.
    final meera = merged.firstWhere((c) => c.id == '${birthdayCountdownPrefix}b2');
    expect(meera.date, '2027-10-15');
    expect(meera.emoji, '🎂');

    // Leap-day birthday rolls over safely to 2027-02-28 in non-leap year 2027.
    final alex = merged.firstWhere((c) => c.id == '${birthdayCountdownPrefix}b3');
    expect(alex.date, '2027-02-28');

    // Regular events are not added as countdowns.
    expect(merged.any((c) => c.title == 'Dentist'), isFalse);
  });

  testWidgets('UntilList displays birthday items from itemsProvider', (tester) async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    await DriftItemsRepo(db).replaceAll(const <Item>[
      Item(id: 'b1', type: ItemType.birthday, title: "Sara's birthday", date: '2026-12-25'),
    ]);
    final prefs = _TestPrefsRepo(const Prefs());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          prefsRepoProvider.overrideWithValue(prefs),
          clockProvider.overrideWithValue(Clock.fixed(DateTime(2026, 12, 9, 10, 0))),
        ],
        child: const Directionality(
          textDirection: TextDirection.ltr,
          child: TokenScope(
            tokens: calm,
            density: 'comfortable',
            child: MediaQuery(
              data: MediaQueryData(size: Size(420, 900)),
              child: SingleChildScrollView(child: UntilList()),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text("Sara's birthday"), findsOneWidget);
    expect(find.text('🎂'), findsOneWidget);
    expect(find.text('Birthday'), findsOneWidget);
    expect(find.text('DAYS'), findsOneWidget);
    expect(find.text('HRS'), findsOneWidget);
    expect(find.text('All (1)'), findsOneWidget);
    expect(find.text('Birthdays (1)'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  });
}
