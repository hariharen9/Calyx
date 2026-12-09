import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:calyx/app.dart';
import 'package:calyx/data/db/app_database.dart';
import 'package:calyx/data/models/prefs.dart';
import 'package:calyx/data/notifications/alarm_service.dart';
import 'package:calyx/data/notifications/notification_service.dart';
import 'package:calyx/state/clock_providers.dart';
import 'package:calyx/state/nav_state.dart';
import 'package:calyx/state/providers.dart';
import 'package:calyx/state/scheduler_providers.dart';
import 'package:calyx/ui/shell/dock.dart';

import '../helpers/fake_repos.dart';

void main() {
  testWidgets('+ FAB opens Create something sheet and CommandFab above it opens CommandBar', (tester) async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final prefs = InMemoryPrefsRepo(const Prefs(seen: true));
    addTearDown(prefs.dispose);
    final fixedClock = Clock.fixed(DateTime(2026, 10, 14, 14, 30, 30));

    late ProviderContainer container;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clockProvider.overrideWithValue(fixedClock),
          databaseProvider.overrideWithValue(db),
          prefsRepoProvider.overrideWithValue(prefs),
          notificationServiceProvider.overrideWithValue(NotificationService(clock: fixedClock)),
          alarmServiceProvider.overrideWithValue(AlarmService(clock: fixedClock)),
        ],
        child: Builder(
          builder: (context) {
            container = ProviderScope.containerOf(context, listen: false);
            return const CalyxApp();
          },
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));

    // CommandFab sits above the + FAB in Dock.
    final cmdFabRect = tester.getRect(find.byType(CommandFab));
    final dockRect = tester.getRect(find.byType(Dock));
    expect(cmdFabRect.bottom, lessThanOrEqualTo(dockRect.top));

    // Tap + FAB -> opens ComposerSheet ("Create something").
    await tester.tap(find.bySemanticsLabel('Create something'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(container.read(navProvider).sheet?.kind, SheetKind.composer);
    expect(find.text('Create something'), findsOneWidget);

    // Close sheet, then tap CommandFab -> opens CommandBar.
    container.read(navProvider.notifier).closeSheet();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byType(CommandFab));
    await tester.pump(const Duration(milliseconds: 400));
    expect(container.read(navProvider).commandOpen, isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 400));
  });
}
