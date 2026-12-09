import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:calyx/app.dart';
import 'package:calyx/data/models/prefs.dart';
import 'package:calyx/data/notifications/notification_service.dart';
import 'package:calyx/data/notifications/schedule_planner.dart';
import 'package:calyx/data/repos/demo_seeder.dart';
import 'package:calyx/state/clock_providers.dart';
import 'package:calyx/state/providers.dart';
import 'package:calyx/state/scheduler_providers.dart';
import 'package:calyx/ui/command_bar/command_bar.dart';
import 'package:calyx/ui/sheets/composer_sheet.dart';
import 'package:calyx/ui/shell/dock.dart';

import '../helpers/fake_repos.dart';

class _NoopScheduler extends SchedulerController {
  @override
  NotificationScheduler build() => NotificationScheduler(clock: Clock.fixed(DateTime(2026, 10, 14, 14, 30, 30)));
  @override
  void rebuild() {}
  @override
  Future<void> applyNow(List<PlannedAlert> alerts) async {}
  @override
  Future<void> rebuildNow() async {}
}

void main() {
  testWidgets('Backspace deletes characters in QuickAddBar, CommandBar, and ComposerSheet, and QuickAddBar shows live chips',
      (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final store = FakeStore(Seed(items: const [], logs: const [], entries: const [], countdowns: const []), today: '2026-10-14');
    addTearDown(store.dispose);
    final prefs = InMemoryPrefsRepo(const Prefs(seen: true));
    addTearDown(prefs.dispose);
    final fixedClock = Clock.fixed(DateTime(2026, 10, 14, 14, 30, 30));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clockProvider.overrideWithValue(fixedClock),
          itemsRepoProvider.overrideWithValue(FakeItemsRepo(store)),
          logsRepoProvider.overrideWithValue(FakeLogsRepo(store)),
          countdownsRepoProvider.overrideWithValue(FakeCountdownsRepo(store)),
          prefsRepoProvider.overrideWithValue(prefs),
          schedulerProvider.overrideWith(_NoopScheduler.new),
        ],
        child: const CalyxApp(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));

    // 1. Tasks tab: QuickAddBar placeholder, live chips, and backspace.
    await tester.tap(find.text('Tasks'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(kQuickAddPlaceholder), findsOneWidget);

    final qaInput = find.descendant(of: find.byType(QuickAddBar), matching: find.byType(EditableText));
    await tester.tap(qaInput);
    await tester.pump();
    await tester.enterText(qaInput, 'pay rent today !high @home');
    await tester.pump();
    expect(find.text('Today'), findsWidgets);
    expect(find.text('High'), findsOneWidget);
    expect(find.text('@home'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(tester.widget<EditableText>(qaInput).controller.text, 'pay rent today !high @hom');

    // 2. CommandBar: backspace works.
    await tester.tap(find.byType(CommandFab));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final cmdInput = find.descendant(of: find.byType(CommandBar), matching: find.byType(EditableText));
    await tester.enterText(cmdInput, 'test');
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(tester.widget<EditableText>(cmdInput).controller.text, 'tes');
    await tester.tap(find.descendant(of: find.byType(CommandBar), matching: find.text('Clear')));
    await tester.pump();
    expect(tester.widget<EditableText>(cmdInput).controller.text, '');
    await tester.binding.handlePopRoute();
    await tester.pump();

    // 3. ComposerSheet Inp: backspace works.
    await tester.tap(find.bySemanticsLabel('Create something'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final compInput = find.descendant(of: find.byType(ComposerSheet), matching: find.byType(EditableText)).first;
    await tester.enterText(compInput, 'Hello');
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(tester.widget<EditableText>(compInput).controller.text, 'Hell');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('QuickAddBar moves above soft keyboard when viewInsets.bottom > 0', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.view.resetViewInsets();
    });
    final store = FakeStore(
      Seed(items: const [], logs: const [], entries: const [], countdowns: const []),
      today: '2026-10-14',
    );
    addTearDown(store.dispose);
    final prefs = InMemoryPrefsRepo(const Prefs(seen: true));
    addTearDown(prefs.dispose);
    final fixedClock = Clock.fixed(DateTime(2026, 10, 14, 14, 30, 30));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clockProvider.overrideWithValue(fixedClock),
          itemsRepoProvider.overrideWithValue(FakeItemsRepo(store)),
          logsRepoProvider.overrideWithValue(FakeLogsRepo(store)),
          countdownsRepoProvider.overrideWithValue(FakeCountdownsRepo(store)),
          prefsRepoProvider.overrideWithValue(prefs),
          schedulerProvider.overrideWith(_NoopScheduler.new),
        ],
        child: const CalyxApp(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    await tester.tap(find.text('Tasks'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    final closedRect = tester.getRect(find.byType(QuickAddBar));

    // Simulate soft keyboard (300 logical px).
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final openRect = tester.getRect(find.byType(QuickAddBar));
    expect(openRect.bottom, lessThanOrEqualTo(915 - 300));
    expect(openRect.bottom, lessThan(closedRect.bottom));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 500));
  });
}
