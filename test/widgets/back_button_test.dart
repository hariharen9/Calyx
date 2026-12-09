import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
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

import '../helpers/fake_repos.dart';

void main() {
  testWidgets('Android back button closes overlays, pages, and tabs before exiting', (tester) async {
    final db = AppDatabase.memory();
    addTearDown(db.close);
    final prefs = InMemoryPrefsRepo(const Prefs(seen: true));
    addTearDown(prefs.dispose);

    var systemPopped = false;
    bool? frameworkHandlesBack;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemNavigator.pop') systemPopped = true;
        if (call.method == 'SystemNavigator.setFrameworkHandlesBack') {
          frameworkHandlesBack = call.arguments as bool?;
        }
        return null;
      },
    );
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));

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
    expect(frameworkHandlesBack, isTrue);

    final nav = container.read(navProvider.notifier);

    // 1. Command bar open -> back closes command bar, does not exit.
    nav.setCommand(true);
    await tester.pump();
    expect(container.read(navProvider).commandOpen, isTrue);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pump();
    expect(container.read(navProvider).commandOpen, isFalse);
    expect(systemPopped, isFalse);

    // 2. Sheet open -> back closes sheet, does not exit.
    nav.openSheet(const SheetRoute(kind: SheetKind.composer));
    await tester.pump();
    expect(container.read(navProvider).sheet, isNotNull);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pump();
    expect(container.read(navProvider).sheet, isNull);
    expect(systemPopped, isFalse);

    // 3. Settings page open -> back closes page, does not exit.
    nav.openPage(PageKind.settings);
    await tester.pump();
    expect(container.read(navProvider).page, isNotNull);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pump();
    expect(container.read(navProvider).page, isNull);
    expect(systemPopped, isFalse);

    // 4. Non-home tab -> back returns to home tab, does not exit.
    nav.go(Tab.tasks);
    await tester.pump();
    expect(container.read(navProvider).tab, Tab.tasks);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pump();
    expect(container.read(navProvider).tab, Tab.home);
    expect(systemPopped, isFalse);

    // 5. Home tab with nothing open -> exits via SystemNavigator.pop().
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pump();
    expect(systemPopped, isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 500));
    expect(frameworkHandlesBack, isTrue);
  });
}
