import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:calyx/core/theme/themes.dart';
import 'package:calyx/core/theme/token_scope.dart';
import 'package:calyx/data/db/app_database.dart';
import 'package:calyx/data/models/prefs.dart';
import 'package:calyx/data/repos/repos.dart';
import 'package:calyx/state/clock_providers.dart';
import 'package:calyx/state/providers.dart';
import 'package:calyx/ui/screens/screen_exports.dart';
import 'package:calyx/ui/sheets/composer_sheet.dart';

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

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.memory());
  tearDown(() async => db.close());

  Future<void> show(WidgetTester tester, Widget sheet) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clockProvider.overrideWithValue(Clock.fixed(DateTime(2026, 10, 14, 14, 30, 30))),
          databaseProvider.overrideWithValue(db),
          prefsRepoProvider.overrideWithValue(_Prefs(const Prefs())),
        ],
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: TokenScope(
            tokens: calm,
            density: 'comfortable',
            child: SingleChildScrollView(child: sheet),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets('New log opens the log form, not the event form', (tester) async {
    await show(tester, const ComposerSheet(mode: 'log'));

    // Log-form copy and fields.
    expect(find.text('Start tracking'), findsWidgets);
    expect(find.text('Aim to repeat every (days)'), findsOneWidget);
    expect(find.text('Last done'), findsOneWidget);
    expect(find.text('What do you track? e.g. Oil change'), findsOneWidget);

    // Nothing from the event form.
    expect(find.text('Create something'), findsNothing);
    expect(find.text('Does not repeat'), findsNothing);
    expect(find.text('Colour'), findsNothing);
    expect(find.text('Location'), findsNothing);
    expect(find.text('Notes'), findsNothing);
    expect(find.text('Event'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    // Drift finishes closing its streams on the next event-loop turn.
    await tester.pump(const Duration(milliseconds: 10));
  });

  testWidgets('the event composer still shows its own fields', (tester) async {
    await show(tester, const ComposerSheet(presetType: ItemType.event));
    expect(find.text('Create something'), findsOneWidget);
    expect(find.text('Does not repeat'), findsOneWidget);
    expect(find.text('Colour'), findsOneWidget);
    expect(find.text('Location'), findsOneWidget);
    expect(find.text('Aim to repeat every (days)'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    // Drift finishes closing its streams on the next event-loop turn.
    await tester.pump(const Duration(milliseconds: 10));
  });
}
